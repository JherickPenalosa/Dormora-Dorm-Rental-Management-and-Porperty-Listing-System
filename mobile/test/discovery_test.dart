import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api.dart';
import 'package:mobile/features/renter/discovery.dart';

class Listings extends DormoraApi {
  bool pending = false, uncertain = false;
  int submissions = 0;
  String query = '';
  final property = {
    'id': 2,
    'name': 'Maple',
    'address': 'Purok 4',
    'monthly_rent': '3500',
    'available_rooms': 2,
    'photo_urls': ['a', 'b'],
  };
  @override
  Future<Map> searchDorms(String value) async {
    query = value;
    return {
      'properties': [
        if (value.isEmpty)
          {...property, 'id': 1, 'name': 'Full house', 'available_rooms': 0},
        property,
      ],
    };
  }

  @override
  Future<Uint8List> dormPhoto(String url) async =>
      throw const FormatException();
  @override
  Future<Map> renterData(String path) async => switch (path) {
    'renter/discovery/2' => {'property': property},
    'rental-inquiries/mine' => {
      'inquiries': [
        if (pending) {'property_id': 2, 'status': 'pending'},
      ],
    },
    _ => throw StateError(path),
  };
  @override
  Future<void> inquire(int propertyId, String message, String? moveIn) async {
    expect(propertyId, 2);
    expect(message, 'Is this available?');
    expect(moveIn, isNull);
    submissions++;
    pending = true;
    if (uncertain) throw const FormatException();
  }
}

void main() {
  late Listings api;
  setUp(() {
    api = Listings();
    addTearDown(api.close);
  });
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> open(WidgetTester t) async {
    t.view.physicalSize = const Size(320, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Discovery(
            api: api,
            expired: () => fail('expired'),
            onSent: () {},
            inbox: () {},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Find your next space.'), findsOneWidget);
    expect(find.text('Full house'), findsOneWidget);
    await tap(t, find.text('Available rooms only'));
    expect(find.text('Full house'), findsNothing);
    await t.enterText(find.byType(TextField), 'Maple');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(api.query, 'Maple');
    await tap(t, find.text('View details'));
  }

  testWidgets('Search, gallery and back preserve the filter', (t) async {
    await open(t);
    expect(find.text('About this property'), findsOneWidget);
    await tap(t, find.byTooltip('Next photo'));
    expect(find.text('2 / 2'), findsOneWidget);
    await tap(t, find.text('Back to results'));
    expect(find.text('Maple'), findsWidgets);
    expect(t.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isTrue);
  });
  testWidgets(
    'Narrow dark discovery supports enlarged text and clearing search',
    (t) async {
      t.view.physicalSize = const Size(320, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 720),
              textScaler: TextScaler.linear(1.5),
            ),
            child: Scaffold(
              body: Discovery(
                api: api,
                expired: () => fail('expired'),
                onSent: () {},
                inbox: () {},
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Maple');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(find.text('1 property found'), findsOneWidget);
      await tap(t, find.byTooltip('Clear search'));
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(find.text('2 properties found'), findsOneWidget);
    },
  );
  for (final lost in [false, true]) {
    testWidgets('Inquiry blocks duplicates with lost response = $lost', (
      t,
    ) async {
      api.uncertain = lost;
      await open(t);
      await t.enterText(find.byType(TextField), 'Is this available?');
      await tap(t, find.text('Send inquiry'));
      expect(api.submissions, 1);
      expect(find.text('Inquiry pending'), findsOneWidget);
      expect(find.text('Send inquiry'), findsNothing);
    });
  }
  testWidgets('Pending request disables submission', (t) async {
    api.pending = true;
    await open(t);
    expect(find.text('Inquiry pending'), findsOneWidget);
    expect(find.text('Send inquiry'), findsNothing);
  });
  testWidgets('Unavailable room cannot receive inquiries', (t) async {
    await open(t);
    api.property['available_rooms'] = 0;
    final state = t.state<DiscoveryState>(find.byType(Discovery));
    await state.refresh();
    await t.pumpAndSettle();
    expect(find.text('Send inquiry'), findsNothing);
    expect(find.text('No rooms available right now.'), findsOneWidget);
  });
}
