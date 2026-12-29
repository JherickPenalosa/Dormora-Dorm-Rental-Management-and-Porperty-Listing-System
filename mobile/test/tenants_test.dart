import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api.dart';
import 'package:mobile/features/owner/tenants.dart';

class FakeApi extends DormoraApi {
  Map<String, dynamic>? assigned;
  final record = <String, dynamic>{
    'id': 1,
    'property_id': 5,
    'property_name': 'Maple',
    'inquiry_id': 2,
    'renter_user_id': 3,
    'renter_username': 'Sam',
    'room_label': 'Room 1',
    'rent_due_day': 10,
    'monthly_rent': '123.00',
    'move_in_date': '2020-01-01',
    'status': 'active',
  };
  @override
  Future<List<Map>> ownerTenancies() async => [record];
  @override
  Future<Map> ownerInquiries() async {
    const row = {
      'id': 7,
      'property_id': 5,
      'property_name': 'Maple',
      'renter_user_id': 8,
      'renter_username': 'Alex',
      'status': 'accepted',
    };
    return {
      'inquiries': [
        row,
        {...row, 'id': 2},
        {...row, 'id': 4, 'renter_user_id': 3},
        {...row, 'id': 6, 'status': 'pending'},
      ],
    };
  }

  @override
  Future<void> assignTenant(Map<String, dynamic> terms) async {
    assigned = terms;
  }

  @override
  Future<void> endTenancy(int id) async {
    expect(id, 1);
    record['status'] = 'ended';
  }
}

Future<void> show(WidgetTester t, FakeApi api) async {
  await t.pumpWidget(
    MaterialApp(
      home: OwnerTenants(api: api, expired: () {}, back: () {}, changed: () {}),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, String label) async {
  final f = find.text(label);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'Narrow dark tenant filters and assignment keep the selected renter',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final api = FakeApi();
      addTearDown(api.close);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.4),
            ),
            child: OwnerTenants(
              api: api,
              expired: () {},
              back: () {},
              changed: () {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Tenant Management'), findsOneWidget);
      await tap(t, 'Ended 0');
      expect(find.text('No matching records.'), findsOneWidget);
      await tap(t, 'Active 1');
      await t.enterText(find.byType(TextField), 'other');
      await t.pumpAndSettle();
      expect(find.text('0 of 1'), findsOneWidget);
      await t.ensureVisible(find.byTooltip('Clear search'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Clear search'));
      await t.pumpAndSettle();
      expect(find.text('1 of 1'), findsOneWidget);
      await tap(t, 'Ready to assign · 1');
      await tap(t, 'Alex');
      expect(find.text('Room and rental terms'), findsOneWidget);
      await t.enterText(find.byType(TextFormField).first, 'Room 3');
      await t.enterText(find.byType(TextFormField).last, '4500.50');
      await tap(t, 'Assign tenant');
      expect(api.assigned?['inquiry_id'], 7);
      expect(api.assigned?['agreed_monthly_rent'], '4500.50');
    },
  );
  testWidgets(
    'Only eligible inquiries appear and duplicate rooms are rejected',
    (t) async {
      final api = FakeApi();
      await show(t, api);
      await tap(t, 'Ready to assign · 1');
      await tap(t, 'Alex');
      final room = find.byType(TextFormField).first;
      await t.enterText(room, 'room 1');
      await tap(t, 'Assign tenant');
      expect(api.assigned, isNull);
      expect(find.text('This room is already assigned.'), findsOneWidget);
      await t.enterText(room, ' Room   2 ');
      await tap(t, 'Assign tenant');
      expect(api.assigned?['room_label'], 'Room 2');
      expect(api.assigned?['inquiry_id'], 7);
      expect(api.assigned?['agreed_monthly_rent'], isNull);
    },
  );
  testWidgets('Ending a tenancy requires confirmation', (t) async {
    final api = FakeApi();
    await show(t, api);
    await tap(t, 'End tenancy');
    await tap(t, 'Cancel');
    expect(api.record['status'], 'active');
    await tap(t, 'End tenancy');
    await tap(t, 'Confirm end');
    expect(api.record['status'], 'ended');
    expect(find.text('End tenancy'), findsNothing);
  });
  testWidgets('Scheduled tenants cannot be ended early', (t) async {
    final api = FakeApi();
    api.record['move_in_date'] = '2099-01-01';
    await show(t, api);
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('End tenancy'), findsNothing);
  });
}
