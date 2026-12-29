import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/auth_layout.dart';
import 'package:mobile/features/auth/session_gate.dart';
import 'package:mobile/core/network/login_api.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session_test.dart' show TestApi;

void main() {
  testWidgets('Settings theme changes', (t) async {
    t.view.physicalSize = const Size(375, 812);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final api = TestApi(), service = LoginApi(api);
    bool dark = false;
    await t.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => MaterialApp(
          theme: ThemeData(
            fontFamily: 'Plus Jakarta Sans',
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xff087564),
              brightness: dark ? Brightness.dark : Brightness.light,
            ),
          ),
          builder: (_, child) => AuthThemeControl(
            onTheme: (v) => setState(() => dark = v),
            child: child!,
          ),
          home: SessionGate(
            service: service,
            identity: Identity('lebron1970', 'renter', api.until),
            child: const SizedBox(),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    expect(find.text('lebron1970'), findsOneWidget);
    await t.tap(find.text('Dark'));
    await t.pumpAndSettle();
    expect(dark, isTrue);
    expect(
      Theme.of(t.element(find.text('Settings'))).brightness,
      Brightness.dark,
    );
    expect(api.calls, isEmpty);
    api.close();
    await t.pumpWidget(const SizedBox());
  });
}
