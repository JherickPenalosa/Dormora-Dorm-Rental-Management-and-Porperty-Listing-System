import 'package:flutter/material.dart';

import '../auth/auth_layout.dart';
import '../auth/registration.dart';
import '../auth/privacy.dart';
import '../auth/login.dart';

class Landing extends StatelessWidget {
  const Landing({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    void open(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    return Scaffold(
      appBar: const AuthHeader(),
      body: AuthBackground(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final wide = bounds.maxWidth >= 650;
            final compact = bounds.maxHeight < 650;
            final art = AuthArtwork(
              image: 'dormora-hero-laptop.png',
              room: true,
              height: wide
                  ? (bounds.maxHeight * .72).clamp(210.0, 370.0)
                  : (bounds.maxHeight * .36).clamp(156.0, 320.0),
            );
            final align = wide ? TextAlign.start : TextAlign.center;
            final content = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text.rich(
                  TextSpan(
                    text: 'Find your space.\n',
                    children: [
                      TextSpan(
                        text: 'Track your rent.',
                        style: TextStyle(color: colors.primary),
                      ),
                    ],
                  ),
                  textAlign: align,
                  style: TextStyle(
                    fontSize:
                        bounds.maxWidth < 370 || wide && bounds.maxWidth < 800
                        ? 29
                        : 36,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    letterSpacing: -1.3,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Discover rentals, manage payments, and keep your records in one place.',
                  textAlign: align,
                  style: TextStyle(
                    height: 1.5,
                    color: colors.onSurfaceVariant,
                    fontSize: 15,
                  ),
                ),
                SizedBox(height: compact ? 16 : 24),
                FilledButton.icon(
                  onPressed: () => open(const Login()),
                  label: const Text('Log In'),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  iconAlignment: IconAlignment.end,
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => open(const Registration()),
                  child: const Text('Create Account'),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  icon: const Icon(Icons.shield_outlined, size: 18),
                  label: const Text('Privacy Notice'),
                  onPressed: () => openPrivacy(context),
                ),
              ],
            );
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 960 : 460),
                  child: wide
                      ? Row(
                          children: [
                            Expanded(child: content),
                            const SizedBox(width: 24),
                            Expanded(child: art),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            art,
                            SizedBox(height: compact ? 16 : 24),
                            content,
                          ],
                        ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
