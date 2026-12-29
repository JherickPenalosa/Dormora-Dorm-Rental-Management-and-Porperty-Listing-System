import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:mobile/core/network/api.dart';
import 'package:mobile/features/admin/dashboard.dart';

class AdminApi extends DormoraApi {
  int reports = 0;
  bool denied = false;
  Map<String, String> query = {};
  @override
  Future<Map> adminData(AdminView view, Map<String, String> filters) async {
    query = filters;
    if (denied) {
      final request = RequestOptions(path: view.path);
      throw DioException(
        requestOptions: request,
        response: Response(requestOptions: request, statusCode: 403),
      );
    }
    if (view == AdminView.security) {
      reports++;
      return {
        'window_hours': 24,
        'generated_at': '2026-01-01T22:00:00Z',
        'summary': {'failed_logins': 15},
        'event_counts': [],
        'monitoring_flags_available': false,
        'monitoring_flags': [],
        'failed_logins_hourly': [
          {'hour_start': '2026-01-01T22:00:00Z', 'count': 2},
        ],
        'top_failing_ips': [],
      };
    }
    if (view == AdminView.events) {
      return {
        'events': [
          {
            'event_type': 'LOGIN_FAILED',
            'outcome': 'failure',
            'ip_address': '127.0.0.1',
            'user_agent': 'Test browser',
            'occurred_at': '2026-01-01T22:00:00Z',
          },
        ],
      };
    }
    return {
      'role': 'admin',
      'pagination': {'total_pages': 2, 'matched_users': 3},
      'filters': filters,
      'summary': {
        'total_renters': 1,
        'total_property_owners': 1,
        'total_listings': 1,
        'available_rooms': 5,
      },
      'users': [
        {
          'username': 'Sam',
          'user_id': 5,
          'role': filters['role'] == 'property_owner'
              ? 'property_owner'
              : 'renter',
          'account_status': 'active',
          'email_verified': filters['role'] != 'property_owner',
        },
      ],
      'properties': [
        {
          'property_name': 'Maple',
          'owner_username': 'Alex',
          'address': 'Main',
          'monthly_rent': '1200',
          'listing_status': filters['status'] == 'not_published'
              ? 'draft'
              : 'published',
          'available_rooms': filters['status'] == 'not_published' ? 0 : 2,
          'total_rooms': filters['status'] == 'not_published' ? 0 : 6,
        },
      ],
    };
  }
}

void main() {
  late AdminApi api;
  var expired = false;
  Future<void> open(WidgetTester t) async {
    api = AdminApi();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expired = false;
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: AdminDashboard(
          api: api,
          session: const Text('Session'),
          expired: () {
            expired = true;
          },
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Narrow dark overview shows hourly details and current restrictions',
    (t) async {
      await t.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final report = await AdminApi().adminData(AdminView.security, {});
      report['summary'] = {'active_ip_blocks': 1};
      report['monitoring_flags_available'] = true;
      report['monitoring_flags'] = [
        {
          'severity': 'HIGH',
          'event_count': 7,
          'flag_type': 'LOGIN_FAILED',
          'target': 'test',
          'description': 'Repeated attempts',
          'detected_at': report['generated_at'],
        },
      ];
      report['failed_logins_hourly'] = [
        for (var i = 0; i < 24; i++)
          {
            'hour_start': DateTime.utc(2026, 1, 1, i).toIso8601String(),
            'count': i == 12 ? 7 : 0,
          },
      ];
      report['top_failing_ips'] = [
        {'ip_address': '127.0.0.1', 'failed_logins': 7, 'blocked': true},
      ];
      report['event_counts'] = [
        {'event_type': 'LOGIN_FAILED', 'count': 7},
      ];
      Future<void> showReport() => t.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(child: SecurityReport(Map.of(report))),
          ),
        ),
      );
      await showReport();
      expect(find.text('HIGH'), findsOneWidget);
      expect(find.text('Blocked'), findsOneWidget);
      expect(find.text('Peak: 7 in one hour'), findsOneWidget);
      expect(find.byType(Tooltip), findsNWidgets(24));
      await tap(t, find.byType(Tooltip).at(12));
      expect(find.textContaining('20:00 PHT'), findsOneWidget);
      await t.pump(const Duration(seconds: 4));
      report['report_warnings'] = ['failed_logins_hourly'];
      await showReport();
      expect(find.text('Data unavailable for this report.'), findsOneWidget);
      expect(find.text('Peak: 7 in one hour'), findsNothing);
    },
  );

  testWidgets(
    'Security refresh runs only on overview and respects unavailable findings',
    (t) async {
      await open(t);
      expect(find.text('15'), findsOneWidget);
      expect(find.textContaining('06:00 PHT'), findsOneWidget);
      expect(find.text('Data unavailable for this report.'), findsOneWidget);
      await t.pump(const Duration(minutes: 1));
      await t.pumpAndSettle();
      expect(api.reports, 2);
      await tap(t, find.byIcon(Icons.history));
      await t.pump(const Duration(minutes: 1));
      expect(api.reports, 2);
      await tap(t, find.text('Search and filter'));
      await t.enterText(find.byType(TextFormField).first, 'login_failed');
      await t.enterText(find.byType(TextFormField).at(3), '2026-01-02 06:00');
      await tap(t, find.text('Apply filters'));
      expect(api.query, {
        'event_type': 'LOGIN_FAILED',
        'start_at': '2026-01-02T06:00:00+08:00',
      });
    },
  );
  testWidgets('Audit details and event picker work on a narrow screen', (
    t,
  ) async {
    await open(t);
    await tap(t, find.byIcon(Icons.history));
    expect(find.text('Failure'), findsOneWidget);
    expect(find.text('Browser / device'), findsNothing);
    await tap(t, find.text('Failed login'));
    expect(find.text('Browser / device'), findsOneWidget);
    expect(find.byType(SelectableText), findsNWidgets(3));
    await tap(t, find.text('Search and filter'));
    await tap(t, find.byTooltip('Choose event type'));
    await tap(t, find.text('Successful login'));
    await tap(t, find.text('Apply filters'));
    expect(api.query, {'event_type': 'LOGIN_SUCCESS'});
    await tap(t, find.textContaining('Filters applied'));
    await tap(t, find.text('Clear'));
    expect(api.query, isEmpty);
    await tap(t, find.text('Search and filter'));
    expect(
      t
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      isEmpty,
    );
  });
  testWidgets('User search combines role and username and resets pagination', (
    t,
  ) async {
    await open(t);
    await tap(t, find.byIcon(Icons.people_outline));
    expect(find.text('Email verified'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, -300));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Next'));
    await t.enterText(find.byType(TextField), ' Sam ');
    await tap(t, find.text('Owners'));
    expect(api.query, {
      'page': '1',
      'page_size': '20',
      'role': 'property_owner',
      'search': 'Sam',
    });
    await t.drag(find.byType(ListView), const Offset(0, -180));
    await t.pumpAndSettle();
    expect(find.text('Property owner'), findsOneWidget);
    expect(find.text('Email unverified'), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    await tap(t, find.text('Reset'));
    expect(api.query, {'page': '1', 'page_size': '20', 'role': 'all'});
    expect(find.text('Renter'), findsOneWidget);
  });
  testWidgets(
    'Listings combine owner search and publication filters and guard zero rooms',
    (t) async {
      await open(t);
      await tap(t, find.byIcon(Icons.apartment));
      await t.drag(find.byType(ListView), const Offset(0, -300));
      await t.pumpAndSettle();
      expect(find.text('2 of 6 rooms available'), findsOneWidget);
      expect(
        t
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        closeTo(1 / 3, .001),
      );
      await tap(t, find.byTooltip('Next'));
      await t.enterText(find.byType(TextField), ' Alex ');
      await tap(t, find.widgetWithText(ChoiceChip, 'Not published'));
      expect(api.query, {
        'page': '1',
        'page_size': '20',
        'status': 'not_published',
        'search': 'Alex',
      });
      await t.drag(find.byType(ListView), const Offset(0, -300));
      await t.pumpAndSettle();
      expect(find.text('No rooms listed'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tap(t, find.text('Reset'));
      expect(api.query, {'page': '1', 'page_size': '20', 'status': 'all'});
    },
  );
  testWidgets('Directories page independently and account stays accessible', (
    t,
  ) async {
    await open(t);
    await tap(t, find.byIcon(Icons.people_outline));
    expect(find.text('Sam'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, -300));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Next'));
    expect(api.query['page'], '2');
    await tap(
      t,
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(CircleAvatar),
      ),
    );
    expect(find.text('Session'), findsOneWidget);
    await tap(t, find.byType(BackButton));
    expect(find.text('User directory'), findsOneWidget);
    expect(api.query['page'], '2');
    await tap(t, find.byIcon(Icons.apartment));
    expect(api.query['page'], '1');
    expect(find.text('Maple'), findsOneWidget);
    await tap(t, find.byIcon(Icons.person_outline));
    expect(find.text('Session'), findsOneWidget);
  });
  testWidgets('Access denial clears previously loaded security data', (
    t,
  ) async {
    await open(t);
    api.denied = true;
    await tap(t, find.byTooltip('Refresh report'));
    expect(expired, isTrue);
    expect(find.text('15'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
