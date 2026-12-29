import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile/core/network/api.dart';
import 'package:mobile/features/owner/property_form.dart';
import 'package:mobile/features/owner/properties.dart';

class FakePicker extends Fake implements ImagePicker {
  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    bool requestFullMetadata = true,
    int? limit,
  }) async {
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    return List.generate(3, (i) => XFile.fromData(bytes, name: 'image$i.png'));
  }
}

class Listings extends DormoraApi {
  bool published = false;
  @override
  Future<List<Map>> ownerProperties() async => [
    {
      'id': 1,
      'name': 'Maple',
      'address': 'City',
      'monthly_rent': '1200',
      'total_rooms': 10,
      'available_rooms': 2,
      'status': published ? 'published' : 'draft',
      'description': 'Room',
    },
  ];
  @override
  Future<void> publishProperty(int id) async {
    expect(id, 1);
    published = true;
  }
}

Future<void> tap(WidgetTester t, String label) async {
  final target = find.text(label);
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  test('Reject unsupported and oversized photos', () async {
    for (final size in [12, 5242881]) {
      await expectLater(
        readPropertyPhoto(XFile.fromData(Uint8List(size))),
        throwsFormatException,
      );
    }
  });
  testWidgets('Validate room counts and upload three typed photos', (t) async {
    var submitted = false;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PropertyForm(
            row: null,
            picker: FakePicker(),
            saving: false,
            cancel: () {},
            save: (fields, photos) async {
              expect(fields['monthly_rent'], '1200.50');
              expect(photos.length, 3);
              expect(photos.first.contentType.toString(), 'image/png');
              submitted = true;
              return null;
            },
          ),
        ),
      ),
    );
    final inputs = find.byType(TextFormField);
    for (final (i, value) in [
      'Maple',
      'City',
      '1200.50',
      '10',
      '11',
      'Room',
    ].indexed) {
      await t.enterText(inputs.at(i), value);
    }
    await tap(t, 'Save draft');
    expect(find.text('Enter zero to the total room count.'), findsOneWidget);
    await t.enterText(inputs.at(4), '2');
    await tap(t, 'Save draft');
    expect(find.text('Choose at least three photos.'), findsOneWidget);
    await tap(t, 'Choose photos');
    expect(find.text('Cover'), findsOneWidget);
    await tap(t, 'Save draft');
    expect(submitted, isTrue);
  });
  testWidgets(
    'Narrow dark portfolio retains totals and opens edit with existing details',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final api = Listings();
      addTearDown(api.close);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.4),
            ),
            child: OwnerProperties(
              api: api,
              back: () {},
              changed: () {},
              expired: () {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Your property portfolio'), findsOneWidget);
      await tap(t, 'Published');
      expect(find.text('Property listings (0)'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      await tap(t, 'Draft');
      await t.scrollUntilVisible(
        find.text('Edit'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(t, 'Edit');
      expect(find.text('Maple'), findsOneWidget);
      expect(find.text('Existing photos will stay unchanged.'), findsOneWidget);
      expect(find.text('Choose photos'), findsNothing);
      await tap(t, 'Cancel');
      expect(find.text('Property listings (1)'), findsOneWidget);
    },
  );
  testWidgets('Search and confirm publication', (t) async {
    final api = Listings();
    await t.pumpWidget(
      MaterialApp(
        home: OwnerProperties(
          api: api,
          back: () {},
          changed: () {},
          expired: () {},
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'other');
    await t.pumpAndSettle();
    expect(find.text('No matching properties.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'City');
    await t.pumpAndSettle();
    await tap(t, 'Publish');
    expect(api.published, isFalse);
    await tap(t, 'Confirm publish');
    expect(api.published, isTrue);
    expect(find.text('PUBLISHED'), findsOneWidget);
  });
}
