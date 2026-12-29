import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/renter/rent_payments.dart';
import 'package:mobile/features/renter/feed.dart';

void main() {
  final records = [
    for (final (i, state) in [
      'paid',
      'overdue',
      'pending',
      'partially_paid',
    ].indexed)
      {
        'charge_id': i + 1,
        'billing_month': '2026-0${i + 1}',
        'property_name': 'Maple',
        'room_label': 'Room $i',
        'amount_due': '100.20',
        'total_paid': ['100.20', '0', '0', '50.10'][i],
        'balance_due': ['0', '100.20', '100.20', '50.10'][i],
        'payment_status': state,
      },
  ];
  testWidgets('Only settled records show the paid heading', (t) async {
    for (final record in [
      records.first,
      records.last,
      {...records.first, 'balance_due': null},
    ]) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RentPayments(records: [record], history: () {}),
          ),
        ),
      );
      expect(
        find.text("You're all caught up!"),
        record == records.first ? findsOneWidget : findsNothing,
      );
      if (record == records.last) {
        expect(find.text('You have a remaining balance'), findsOneWidget);
      }
    }
  });
  testWidgets('Search and status filters retain all-charge totals', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RentPayments(records: records, history: () {}),
        ),
      ),
    );
    expect(find.text(peso(250.50)), findsOneWidget);
    expect(find.text('50% recorded'), findsOneWidget);
    await t.tap(find.text('All statuses'));
    await t.pumpAndSettle();
    await t.tap(find.text('Outstanding').last);
    await t.pumpAndSettle();
    expect(find.text('3 of 4 shown'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'January');
    await t.pumpAndSettle();
    expect(find.text('No matching charges'), findsOneWidget);
    await t.ensureVisible(find.text('Clear filters'));
    await t.pumpAndSettle();
    await t.tap(find.text('Clear filters'));
    await t.pumpAndSettle();
    expect(find.text('4 of 4 shown'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Room 1');
    await t.pumpAndSettle();
    expect(find.text('1 of 4 shown'), findsOneWidget);
    expect(find.text('You have overdue rent'), findsOneWidget);
    expect(find.text(peso(250.50)), findsOneWidget);
    expect(find.text('February 2026'), findsOneWidget);
  });
  testWidgets('Narrow dark layout supports oldest month first', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 850));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: RentPayments(records: records, history: () {}),
        ),
      ),
    );
    await t.tap(find.text('Newest month'));
    await t.pumpAndSettle();
    await t.tap(find.text('Oldest month').last);
    await t.pumpAndSettle();
    expect(find.text('January 2026'), findsOneWidget);
    expect(find.text('100% recorded'), findsOneWidget);
  });
}
