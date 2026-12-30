import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile/features/auth/auth_layout.dart';

import 'dart:convert';

import 'package:mobile/features/renter/feed.dart';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api.dart';
import 'package:mobile/core/network/login_api.dart';
import 'package:mobile/core/network/native.dart';
import 'package:mobile/features/auth/session_gate.dart';

class TestApi extends DormoraApi {
  @override
  Future<Map> adminData(AdminView view, Map<String, String> filters) async => {
    'window_hours': 24,
    'generated_at': '2026-12-27T04:00:00Z',
    'summary': {'successful_logins': 7},
    'event_counts': [],
  };

  @override
  Future<List<Map>> ownerTenancies() async => [];
  @override
  Future<List<Map>> ownerRentRecords() async => [];

  @override
  Future<List<Map>> ownerProperties() async => [];
  @override
  Future<Map> ownerInquiries() async => {
    'inquiries': [
      {
        'id': 1,
        'property_name': 'Maple Apartments',
        'renter_username': 'Taylor',
        'status': 'accepted',
      },
    ],
  };

  int ownerRequests = 0;
  Map ownerSummary = {
    'role': 'property_owner',
    'total_listings': 1,
    'total_rooms': 10,
    'available_rooms': 2,
    'assigned_rooms': 8,
    'active_tenants': 1,
    'rent_charge_count': 3,
    'overdue_charge_count': 1,
    'outstanding_balance': '123.45',
  };

  @override
  Future<Map> dashboardSummary() async {
    ownerRequests++;
    return {'summary': ownerSummary};
  }

  @override
  Future<Map> renterData(String path) async => switch (path) {
    'tenancies/mine' => {
      'tenancies': [
        {
          'id': 7,
          'status': 'active',
          'property_name': 'Maple Apartments',
          'room_label': 'Suite 7',
          'move_in_date': '2099-01-01',
          'monthly_rent': '5673.00',
          'rent_due_day': 20,
        },
        {
          'id': 4,
          'status': 'ended',
          'property_name': 'Former residence',
          'move_in_date': '2024-01-01',
          'move_out_date': '2025-01-01',
        },
      ],
    },
    'dashboard/summary' => {
      'summary': {
        'role': 'renter',
        'tenancy_id': 1,
        'current_property_name': 'Maple Apartments',
        'monthly_rent': '5673.00',
        'payment_status': 'paid',
        'outstanding_balance': '0.00',
      },
    },
    'rental-inquiries/mine' => {
      'inquiries': [
        {'id': 1, 'status': 'accepted', 'property_name': 'Maple Apartments'},
      ],
    },
    'rental-inquiries/1/messages' => {
      'inquiry': {'id': 1, 'status': 'accepted', 'can_reply': true},
      'messages': [
        {
          'kind': 'reply',
          'id': 3,
          'message_text': 'Welcome',
          'sender_role': role == 'property_owner' ? 'renter' : 'property_owner',
        },
      ],
    },
    'renter/discovery' => {
      'properties': [
        {
          'name': 'Test dorm',
          'address': 'Test city',
          'monthly_rent': 2400,
          'available_rooms': 1,
        },
      ],
    },
    'rent-records/mine' => {
      'records': [
        {
          'charge_id': 4,
          'property_name': 'Maple Apartments',
          'room_label': 'Room 1',
          'billing_month': '2026-11',
          'amount_due': 5673,
          'balance_due': 0,
          'total_paid': 5673,
          'payment_status': 'paid',
        },
        {
          'charge_id': 5,
          'property_name': 'Maple Apartments',
          'room_label': 'Room 1',
          'billing_month': '2026-10',
          'amount_due': 5000,
          'balance_due': 5000,
          'total_paid': 0,
          'payment_status': 'pending',
        },
      ],
    },
    'rent-records/charges/5/payments' => {'payments': []},
    'rent-records/charges/4/payments' => {
      'payments': [
        {
          'paid_on': '2026-11-10',
          'amount': 5673,
          'payment_method': 'Cash',
          'reference_note': 'November reference',
        },
      ],
    },
    _ => throw StateError(path),
  };
  final calls = <String>[];
  bool ambiguous = false;
  bool offline = false, revoked = false;
  String role = 'renter';
  final until = DateTime.now().add(const Duration(minutes: 5));
  @override
  Future<dynamic> auth(String path, Map<String, dynamic>? payload) async {
    calls.add(path);
    if (offline) throw const AuthFailure('offline');
    if (revoked) throw const SessionExpired();
    if (path == 'password/change') {
      expect(payload, {
        'current_password': 'Example01!',
        'new_password': 'SampleNext02!',
        'confirm_password': 'SampleNext02!',
      });
      return ambiguous ? {} : {'authenticated': false, 'message': 'Updated'};
    }
    return {
      'authenticated': path != 'logout',
      'role': role,
      'username': 'Alex',
      'expires_at': until.toIso8601String(),
    };
  }
}

void main() {
  test('Owner reminders include open inquiries and balances without renter receipts', () {
    final feed = buildFeed(
      [
        {'id': 2, 'status': 'pending', 'property_name': 'Maple'},
        {'id': 3, 'status': 'accepted'},
      ],
      [
        {
          'charge_id': 9,
          'due_date': '2026-12-24',
          'balance_due': 500,
          'total_paid': 100,
          'room_label': 'Suite 7',
          'property_name': 'Maple',
        },
      ],
      {},
      DateTime.utc(2026, 12, 25),
      owner: true,
    );
    expect(feed.map((n) => n.title), ['Rent overdue', 'New rental inquiry']);
    expect(feed.first.detail, contains('Suite 7'));
    expect(feed.last.inquiryId, 2);
  });
  late TestApi api;
  setUp(() {
    api = TestApi();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({
      SessionCookies.key: jsonEncode({
        'value': 'test-token',
        'until': api.until.toIso8601String(),
      }),
    });
  });
  Future<void> open(WidgetTester t) async {
    final start = t.binding.clock.now();
    final base = DateTime.now();
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => AuthThemeControl(onTheme: (_) {}, child: child!),
        home: SessionGate(
          service: LoginApi(api),
          now: () => base.add(t.binding.clock.now().difference(start)),
          child: const Scaffold(body: Text('Landing')),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> select(WidgetTester t, String label) async {
    final f = find.text(label);
    await Scrollable.ensureVisible(t.element(f), alignment: .5);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Renter Settings masks locally and preserves the discovery search',
    (t) async {
      await t.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await open(t);
      await select(t, 'Browse dorms');
      await t.enterText(find.byType(TextField).first, 'Test');
      await t.tap(find.byTooltip('Settings'));
      await t.pumpAndSettle();
      await select(t, 'Hide account details');
      expect(find.text('Alex'), findsNothing);
      await select(t, 'Check session');
      expect(api.calls, ['me', 'me']);
      expect(find.text('Session times hidden'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Test'), findsOneWidget);
      await t.tap(find.byTooltip('Settings'));
      await t.pumpAndSettle();
      expect(find.text('Username hidden'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final ambiguous in [false, true]) {
    testWidgets(
      'Password change clears session, ambiguous response = $ambiguous',
      (t) async {
        api.ambiguous = ambiguous;
        await open(t);
        await t.tap(find.byTooltip('Settings'));
        await t.pumpAndSettle();
        await select(t, 'Change password');
        final fields = find.byType(TextField);
        await t.enterText(fields.first, 'Example01!');
        await t.enterText(fields.at(1), 'SampleNext02!');
        await t.enterText(fields.last, 'Different');
        await select(t, 'Update password');
        expect(api.calls, ['me']);
        expect(find.text('Passwords must match.'), findsOneWidget);
        await t.enterText(fields.last, 'SampleNext02!');
        await select(t, 'Update password');
        expect(api.calls, ['me', 'password/change']);
        expect(find.text('Landing'), findsOneWidget);
        expect(
          find.textContaining(ambiguous ? 'unconfirmed' : 'Password changed'),
          findsOneWidget,
        );
        expect(await SessionCookies().restore(), isFalse);
      },
    );
  }
  testWidgets('Restores only after me, renews manually, clears on logout', (
    t,
  ) async {
    await open(t);
    expect(find.text('Dashboard'), findsOneWidget);
    await t.tap(find.byTooltip('Refresh data'));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.person_outline));
    await t.pumpAndSettle();
    expect(find.text('Renter workspace'), findsWidgets);
    expect(api.calls, ['me']);
    await select(t, 'Refresh session');
    await t.pumpAndSettle();
    expect(api.calls, ['me', 'session/refresh', 'me']);
    await select(t, 'Log Out');
    expect(api.calls, ['me', 'session/refresh', 'me']);
    await select(t, 'Cancel');
    await select(t, 'Log Out');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await select(t, 'Log Out');
    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
    expect(api.calls, ['me', 'session/refresh', 'me']);
    await select(t, 'Log Out');
    api.offline = true;
    await t.tap(find.widgetWithText(FilledButton, 'Log Out'));
    await t.pumpAndSettle();
    expect(find.textContaining('Logout couldn’t'), findsOneWidget);
    api.offline = false;
    await t.tap(find.widgetWithText(FilledButton, 'Log Out'));
    await t.pumpAndSettle();
    expect(api.calls.last, 'logout');
    expect(find.text('Landing'), findsOneWidget);
    expect(await SessionCookies().restore(), isFalse);
  });
  testWidgets(
    'Offline startup hides identity, retry verifies role and resume checks revocation',
    (t) async {
      api.offline = true;
      await open(t);
      expect(find.textContaining('Alex'), findsNothing);
      api.offline = false;
      api.role = 'property_owner';
      await t.tap(find.text('Retry verification'));
      await t.pumpAndSettle();
      expect(find.text('Property owner workspace'), findsOneWidget);
      api.revoked = true;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('Landing'), findsOneWidget);
      expect(api.calls, ['me', 'me', 'me']);
    },
  );
  testWidgets(
    'Owner tabs remain visible across all pages and preserve drafts',
    (t) async {
      await t.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => t.binding.setSurfaceSize(null));
      api.role = 'property_owner';
      await open(t);
      final bar = find.byType(NavigationBar);
      void check(int index) {
        expect(bar, findsOneWidget);
        expect(t.widget<NavigationBar>(bar).selectedIndex, index);
      }

      Future<void> switchTab(int index) async {
        await t.tap(
          find
              .descendant(of: bar, matching: find.byType(NavigationDestination))
              .at(index),
        );
        await t.pumpAndSettle();
        check(index);
      }

      check(0);
      await t.tap(find.byTooltip('Notifications'));
      await t.pumpAndSettle();
      check(0);
      expect(find.text('Notifications'), findsOneWidget);
      await switchTab(1);
      await t.tap(find.text('Add property'));
      await t.pumpAndSettle();
      check(1);
      await t.enterText(find.byType(TextFormField).first, 'Unfinished listing');
      await switchTab(2);
      expect(find.text('Rental Inquiries'), findsOneWidget);
      await switchTab(3);
      expect(find.text('Tenant Management'), findsOneWidget);
      await switchTab(4);
      expect(find.text('Monthly rent ledger'), findsOneWidget);
      await switchTab(5);
      expect(find.text('Settings'), findsOneWidget);
      await switchTab(1);
      expect(find.text('Unfinished listing'), findsOneWidget);
      await switchTab(0);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(api.calls, ['me']);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Owner dashboard refreshes data separately from session', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    api.role = 'property_owner';
    await open(t);
    expect(find.text('Welcome back, Alex!'), findsOneWidget);
    expect(
      t
          .widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          )
          .value,
      .8,
    );
    await t.scrollUntilVisible(
      find.text('Outstanding rent'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(peso(123.45)), findsOneWidget);
    api.ownerSummary = {'role': 'renter'};
    await t.tap(find.byTooltip('Refresh data'));
    await t.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    api.ownerSummary = {
      'role': 'property_owner',
      'total_rooms': 0,
      'assigned_rooms': 0,
      'available_rooms': 0,
    };
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    expect(find.text('No rooms listed yet.'), findsOneWidget);
    expect(api.ownerRequests, 3);
    expect(api.calls, ['me']);
    await t.tap(find.text('Account'));
    await t.pumpAndSettle();
    expect(find.text('Log Out'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Owner navigates from dashboard to conversation and back', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    api.role = 'property_owner';
    await open(t);
    await t.tap(find.byIcon(Icons.receipt_long_outlined).last);
    await t.pumpAndSettle();
    expect(find.text('Monthly rent ledger'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, -450));
    await t.pumpAndSettle();
    expect(find.text('No rent charges yet.'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.inbox_outlined).last);
    await t.pumpAndSettle();
    await t.tap(find.text('Taylor'));
    await t.pumpAndSettle();
    expect(find.text('Welcome'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('Taylor'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Owner notification opens the renter reply and stays read', (
    t,
  ) async {
    api.role = 'property_owner';
    await open(t);
    await t.tap(find.byTooltip('Notifications'));
    await t.pumpAndSettle();
    expect(find.text('1 unread'), findsOneWidget);
    await select(t, 'Renter replied');
    expect(find.text('Welcome'), findsOneWidget);
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    expect(find.text('Property owner workspace'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Welcome'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
    }
    await t.tap(find.byTooltip('Notifications'));
    await t.pumpAndSettle();
    expect(find.text('All caught up'), findsOneWidget);
    expect(api.calls, ['me']);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Owner settings returns to an unfinished property', (t) async {
    api.role = 'property_owner';
    await open(t);
    await t.tap(find.text('Properties'));
    await t.pumpAndSettle();
    await t.tap(find.text('Add property'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, 'Draft property');
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    expect(find.text('Draft property'), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Draft property'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    // Paused bindings do not schedule normal frames after pumpAndSettle.
    t.binding.scheduleForcedFrame();
    await t.pump();
    expect(find.text('Draft property'), findsNothing);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('Draft property'), findsOneWidget);
    expect(api.calls, ['me', 'me']);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Owner draft is hidden during pause and survives verification', (
    t,
  ) async {
    api.role = 'property_owner';
    await open(t);
    await t.tap(find.text('Properties'));
    await t.pumpAndSettle();
    await t.tap(find.text('Add property'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, 'Draft property');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    expect(find.text('Draft property'), findsNothing);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(api.calls, ['me', 'me']);
    expect(find.text('Draft property'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Admin session expires without renewal', (t) async {
    api.role = 'admin';
    await open(t);
    expect(find.text('Admin workspace'), findsOneWidget);
    await t.tap(find.byIcon(Icons.person_outline));
    await t.pumpAndSettle();
    await select(t, 'Log Out');
    expect(find.byType(AlertDialog), findsOneWidget);
    await t.pump(const Duration(minutes: 6));
    await t.pumpAndSettle();
    expect(find.text('Landing'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(api.calls, ['me']);
  });

  testWidgets('Narrow dashboard shows real values and opens owner replies', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await open(t);
    expect(find.text(peso(5673)), findsWidgets);
    await t.tap(find.byTooltip('Notifications'));
    await t.pumpAndSettle();
    await t.tap(find.text('Property owner replied'));
    await t.pumpAndSettle();
    expect(find.text('Welcome'), findsOneWidget);
    expect(api.calls, ['me']);
    await t.pumpWidget(const SizedBox());
  });
  test('Due alerts use Philippine dates and skip settled balances', () {
    final notices = buildFeed(
      [],
      [
        {'charge_id': 1, 'balance_due': 10, 'due_date': '2026-12-25'},
        {
          'charge_id': 2,
          'balance_due': 0,
          'due_date': '2026-12-25',
          'total_paid': 120,
        },
        {'charge_id': 3, 'balance_due': 1, 'due_date': '2027-01-03'},
      ],
      {},
      DateTime.utc(2026, 12, 25, 16),
    );
    expect(notices.map((n) => n.title), [
      'Rent overdue',
      'Rent recorded as fully paid',
    ]);
  });

  testWidgets('Browse, rental and payment history use renter records', (
    t,
  ) async {
    await open(t);
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap(find.text('Browse dorms'));
    expect(find.text('Test dorm'), findsOneWidget);
    await tap(find.byIcon(Icons.meeting_room_outlined).last);
    expect(find.text('Suite 7'), findsOneWidget);
    expect(find.text('Upcoming move-in'), findsOneWidget);
    expect(find.text('Until move-in'), findsOneWidget);
    expect(find.text('Rental information'), findsOneWidget);
    expect(find.text('Previous rentals'), findsOneWidget);
    expect(find.text('Former residence'), findsOneWidget);
    await tap(find.byTooltip('Refresh data'));
    expect(find.text('Day 20'), findsOneWidget);
    await select(t, 'Rent Payments');
    expect(find.text('Recorded paid'), findsOneWidget);
    await select(t, 'Payment History');
    expect(find.text('Change month'), findsOneWidget);
    await t.drag(find.text('Recorded payments'), const Offset(0, -350));
    await t.pumpAndSettle();
    expect(find.textContaining('November reference'), findsOneWidget);
    await select(t, 'November 2026');
    await tap(find.text('October 2026'));
    expect(find.textContaining('November reference'), findsNothing);
    expect(find.text('No payments recorded for this charge.'), findsOneWidget);
    await tap(find.byTooltip('Refresh data'));
    expect(find.text('October 2026'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
