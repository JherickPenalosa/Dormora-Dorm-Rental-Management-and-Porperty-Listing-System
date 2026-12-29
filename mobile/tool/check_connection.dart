import 'dart:io';

import 'package:mobile/core/network/api.dart';

Future<void> main() async {
  final api = DormoraApi();
  try {
    final result = await api.check();
    stdout.writeln('Dormora connection: ${result.name}');
    if (result != ConnectionResult.ready) exitCode = 1;
  } finally {
    api.close();
  }
}
