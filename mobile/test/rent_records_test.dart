import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api.dart';
import 'package:mobile/features/owner/rent_records.dart';
import 'package:mobile/features/renter/feed.dart' show peso;

class RentApi extends DormoraApi {
  final row = <String, dynamic>{
    'id': 1,
    'property_name': 'Maple',
    'room_label': 'Room 1',
    'renter_username': 'Sam',
    'status': 'active',
    'monthly_rent': '150.00',
    'move_in_date': '2024-01-10',
    'rent_due_day': 10,
  };
  final saved = <Map>[];
  String? month;
  bool uncertain = false;
  @override
  Future<List<Map>> ownerTenancies() async => [row];
  @override
  Future<List<Map>> ownerRentRecords() async => [
    {
      ...row,
      'charge_id': 4,
      'tenancy_id': 1,
      'billing_month': '2024-02-01',
      'due_date': '2024-02-10',
      'amount_due': '150.00',
      'total_paid': '50.00',
      'balance_due': '100.00',
      'payment_status': 'overdue',
    },
  ];
  @override
  Future<void> createCharge(int tenancy, String billing) async {
    expect(tenancy, 1);
    month = billing;
  }

  @override
  Future<void> recordPayment(Map<String, dynamic> data) async {
    saved.add(data);
    if (uncertain) throw const FormatException();
  }

  @override
  Future<List<Map>> chargePayments(int id) async => [
    {
      'id': 3,
      'payment_method': 'cash',
      'paid_on': '2024-02-09',
      'reference_note': 'First instalment',
      'amount': '50.00',
    },
  ];
}

void main() {
  late RentApi api;
  setUp(() => api = RentApi());
  Future<void> open(WidgetTester t, {ThemeData? theme}) async {
    await t.pumpWidget(
      MaterialApp(
        theme: theme,
        home: OwnerRentRecords(
          api: api,
          back: () {},
          expired: () {},
          changed: () {},
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text);
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        f,
        180,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Narrow dark ledger retains filters and previews the updated balance',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await open(t, theme: ThemeData.dark());
      await t.enterText(find.byType(TextField), 'Sam');
      await t.pumpAndSettle();
      await tap(t, 'Paid');
      expect(find.text('No matching charges.'), findsOneWidget);
      await tap(t, 'All');
      await tap(t, 'Record payment');
      await t.enterText(find.byType(TextFormField).first, '25.15');
      await tap(t, 'Review payment');
      expect(find.text(peso(74.85)), findsOneWidget);
      await tap(t, 'Edit details');
      expect(find.text('25.15'), findsOneWidget);
      expect(api.saved, isEmpty);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.text('Sam'), findsOneWidget);
    },
  );
  testWidgets('Rejects early and duplicate months before creating a charge', (
    t,
  ) async {
    await open(t);
    await tap(t, 'Create monthly charge');
    for (final month in ['2023-12', '2024-02', '2024-03']) {
      await t.enterText(find.byType(TextFormField), month);
      await tap(t, 'Create charge');
      expect(api.month, month == '2024-03' ? month : null);
    }
  });
  testWidgets(
    'Overpayment and future dates blocked, partial payment requires confirmation',
    (t) async {
      await open(t);
      await tap(t, 'Record payment');
      final fields = find.byType(TextFormField);
      await t.enterText(fields.first, '100.01');
      await t.enterText(fields.at(1), '2099-10-01');
      await tap(t, 'Review payment');
      expect(find.text('Amount exceeds the balance.'), findsOneWidget);
      expect(find.text('Enter a valid date through today.'), findsOneWidget);
      await t.enterText(fields.first, '25.15');
      await t.enterText(fields.at(1), '2024-02-10');
      await tap(t, 'Review payment');
      expect(api.saved, isEmpty);
      await tap(t, 'Confirm payment');
      expect(api.saved.single, {
        'charge_id': 4,
        'amount': '25.15',
        'paid_on': '2024-02-10',
        'payment_method': 'cash',
        'reference_note': null,
      });
    },
  );
  testWidgets(
    'Unknown write outcome prompts history check without resubmitting',
    (t) async {
      api.uncertain = true;
      await open(t);
      await tap(t, 'Record payment');
      await t.enterText(find.byType(TextFormField).first, '100');
      await tap(t, 'Review payment');
      await tap(t, 'Confirm payment');
      expect(find.textContaining('Payment unconfirmed'), findsOneWidget);
      await tap(t, 'Payment history');
      expect(find.textContaining('First instalment'), findsOneWidget);
      expect(api.saved, hasLength(1));
    },
  );
}
