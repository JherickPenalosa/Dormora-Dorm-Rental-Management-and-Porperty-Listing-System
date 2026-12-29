import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/session_gate.dart';
import 'package:mobile/features/renter/overview.dart';
import 'package:mobile/features/renter/feed.dart';
import 'package:mobile/core/network/login_api.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session_test.dart' show TestApi;

void main() {
  testWidgets(
    'Mark all read persists across a reload without renewing the session',
    (t) async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = TestApi();
      addTearDown(api.close);
      await t.pumpWidget(
        MaterialApp(
          home: SessionGate(
            service: LoginApi(api),
            identity: Identity('Alex', 'renter', api.until),
            child: const SizedBox(),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Notifications'));
      await t.pumpAndSettle();
      expect(find.text('3 unread'), findsOneWidget);
      await t.tap(find.text('Mark all read'));
      await t.pumpAndSettle();
      expect(find.text('All caught up'), findsOneWidget);
      expect(find.text('Mark all read'), findsNothing);
      expect(
        await const FlutterSecureStorage().read(
          key: 'dormora.renter.read.Alex',
        ),
        contains('reply:1:3'),
      );
      await t.tap(find.byTooltip('Refresh data'));
      await t.pumpAndSettle();
      expect(find.text('All caught up'), findsOneWidget);
      expect(api.calls, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Narrow overview supports long names, enlarged text and dated replies',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final reply = buildFeed(
        [
          {'id': 1, 'property_name': 'Maple'},
        ],
        [],
        {
          1: [
            {
              'id': 1,
              'kind': 'reply',
              'sender_role': 'property_owner',
              'created_at': '2026-11-09T18:30:00Z',
            },
          ],
        },
        DateTime.utc(2026, 11, 10),
      ).single;
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  RenterWelcome(
                    name: 'longrentername123456',
                    assigned: false,
                    browse: () {},
                  ),
                  NoticeSummary(unread: 2, onRead: () {}, partial: false),
                  NoticeTile(notice: reply, unread: true, onTap: () {}),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('longrentername123456!'), findsOneWidget);
      expect(find.textContaining('Nov 10, 2026 · 2:30 AM PHT'), findsOneWidget);
    },
  );
}
