import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/landing/landing.dart';
import 'features/auth/auth_layout.dart';
import 'features/auth/session_gate.dart';
import 'core/network/api.dart';
import 'core/network/login_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Plus Jakarta Sans',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(Dormora(await SharedPreferences.getInstance()));
}

class Dormora extends StatefulWidget {
  const Dormora(this.preferences, {super.key});
  final SharedPreferences preferences;
  @override
  State<Dormora> createState() => _DormoraState();
}

class _DormoraState extends State<Dormora> {
  final service = LoginApi(DormoraApi());
  late bool? dark = widget.preferences.getBool('dark');
  ThemeData theme(bool night) {
    final accent = night ? const Color(0xff59daba) : const Color(0xff087564);
    final canvas = night ? const Color(0xff101716) : const Color(0xfff8fbfa);
    final colors =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: night ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: accent,
          onPrimary: night ? Colors.black : Colors.white,
          surface: canvas,
        );
    return ThemeData(
      colorScheme: colors,
      fontFamily: 'Plus Jakarta Sans',
      scaffoldBackgroundColor: canvas,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          side: BorderSide(color: accent),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Dormora',
    debugShowCheckedModeBanner: false,
    theme: theme(false),
    darkTheme: theme(true),
    themeMode: dark == null
        ? ThemeMode.system
        : dark!
        ? ThemeMode.dark
        : ThemeMode.light,
    builder: (_, child) => AuthThemeControl(
      onTheme: (value) {
        setState(() => dark = value);
        widget.preferences.setBool('dark', value);
      },
      child: child!,
    ),
    home: SessionGate(service: service, child: const Landing()),
  );
}
