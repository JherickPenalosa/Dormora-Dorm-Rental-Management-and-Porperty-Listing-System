import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/network/login_api.dart';
import 'auth_layout.dart';
import 'challenge.dart';
import 'native_challenge.dart'
    if (dart.library.js_interop) 'web_challenge.dart';

Future<String?> completeCaptcha(BuildContext context) async {
  if (!kDebugMode || !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(siteKey)) {
    throw const AuthFailure(
      'Start the local app with the public CAPTCHA site key. See mobile/README.md.',
    );
  }
  if (kIsWeb && Uri.base.origin != 'http://localhost:5173') {
    throw const AuthFailure('Open Flutter on http://localhost:5173.');
  }
  if (!kIsWeb &&
      ![
        TargetPlatform.android,
        TargetPlatform.iOS,
      ].contains(defaultTargetPlatform)) {
    throw const AuthFailure('Use Android or Chrome for CAPTCHA.');
  }
  FocusScope.of(context).unfocus();
  final dark = Theme.of(context).brightness == Brightness.dark;
  final token = await Navigator.push<String>(
    context,
    MaterialPageRoute(
      builder: (_) => CaptchaScreen(child: Challenge(dark: dark)),
    ),
  );
  if (token == null) return null;
  if (token.isEmpty) {
    throw const AuthFailure('CAPTCHA failed or expired. Please retry.');
  }
  return token;
}

class CaptchaScreen extends StatelessWidget {
  const CaptchaScreen({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      // Keep the theme selected when the provider widget was created.
      appBar: const AuthHeader(back: true, showTheme: false),
      body: AuthBackground(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: colors.primary.withValues(alpha: .08),
              child: Row(
                children: [
                  Icon(Icons.verified_user_outlined, color: colors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Security check',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (MediaQuery.sizeOf(context).height >= 560)
                          const Text('Complete Google reCAPTCHA to continue.'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}
