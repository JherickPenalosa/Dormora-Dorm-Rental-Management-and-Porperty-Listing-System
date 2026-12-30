import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_layout.dart';

Future<void> openPrivacy(BuildContext context) async {
  final sections = (jsonDecode(
    await rootBundle.loadString('assets/privacy.json'),
  ) as Map).cast<String, String>();
  if (!context.mounted) return;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => _PrivacyNotice(sections)),
  );
}

class _PrivacyNotice extends StatefulWidget {
  const _PrivacyNotice(this.sections);
  final Map<String, String> sections;
  @override
  State<_PrivacyNotice> createState() => _PrivacyNoticeState();
}

class _PrivacyNoticeState extends State<_PrivacyNotice> {
  final scroll = ScrollController();
  final progress = ValueNotifier<double>(0);
  void update(ScrollMetrics metrics) {
    final end = metrics.maxScrollExtent;
    progress.value = end <= 0 ? 0 : (metrics.pixels / end).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    progress.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: const AuthHeader(back: true),
      body: AuthBackground(
        child: Column(
          children: [
            ValueListenableBuilder<double>(
              valueListenable: progress,
              builder: (_, value, _) => ExcludeSemantics(
                child: LinearProgressIndicator(value: value, minHeight: 3),
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (n) {
                  if (n.depth == 0) update(n.metrics);
                  return false;
                },
                child: NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (n.depth == 0) update(n.metrics);
                    return false;
                  },
                  child: SingleChildScrollView(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _PrivacyHero(),
                            const SizedBox(height: 16),
                            const AuthNoticeCard(
                              title: 'Development draft',
                              message: 'Not ready for public consent. Reading this notice does not record consent.',
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Privacy information',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 12),
                            for (final (index, section)
                                in widget.sections.entries.indexed)
                              _PrivacySection(index: index, section: section),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: () {
                                if (MediaQuery.disableAnimationsOf(context)) {
                                  scroll.jumpTo(0);
                                } else {
                                  scroll.animateTo(
                                    0,
                                    duration: const Duration(milliseconds: 320),
                                    curve: Curves.easeOut,
                                  );
                                }
                              },
                              icon: const Icon(Icons.arrow_upward),
                              label: const Text('Back to top'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyHero extends StatelessWidget {
  const _PrivacyHero();
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.primary.withValues(alpha: .18)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary.withValues(alpha: .14),
            colors.primary.withValues(alpha: .025),
          ],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final wide = bounds.maxWidth >= 480;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 18,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Transparency and security',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Privacy Notice',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.9,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Learn how Dormora plans to handle your personal information when you create an account and manage rentals.',
                style: TextStyle(height: 1.5),
              ),
              const Divider(height: 26),
              Text(
                'Data Privacy Act of 2012 (RA 10173)\nDraft prepared November 5, 2026',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          );
          final art = AuthArtwork(
            image: 'privacy-illustration.png',
            height: wide ? 184 : 112,
          );
          return wide
              ? Row(
                  children: [
                    Expanded(flex: 3, child: copy),
                    Expanded(flex: 2, child: art),
                  ],
                )
              : Column(children: [art, const SizedBox(height: 12), copy]);
        },
      ),
    );
  }
}

class _PrivacySection extends StatelessWidget {
  const _PrivacySection({required this.index, required this.section});
  final int index;
  final MapEntry<String, String> section;
  static const icons = [
    (Icons.description_outlined, Colors.blue),
    (Icons.storage_outlined, Colors.teal),
    (Icons.assignment_outlined, Colors.deepPurple),
    (Icons.share_outlined, Colors.blue),
    (Icons.shield_outlined, Colors.teal),
    (Icons.schedule, Colors.orange),
    (Icons.balance, Colors.deepPurple),
    (Icons.mail_outline, Colors.teal),
  ];
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (icon, swatch) = icons[index % icons.length];
    final night = colors.brightness == Brightness.dark;
    final tint = night ? swatch.shade200 : swatch.shade800;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: colors.outlineVariant),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        shape: shape.copyWith(side: BorderSide(color: colors.primary)),
        collapsedShape: shape,
        collapsedBackgroundColor: night
            ? colors.surfaceContainerLow
            : Colors.white,
        backgroundColor: colors.primary.withValues(alpha: .04),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: .11),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 20, color: tint),
        ),
        title: Text(
          section.key,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 1.4,
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        children: [
          const Divider(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: SelectableText(
              section.value,
              style: const TextStyle(height: 1.6),
            ),
          ),
        ],
      ),
    );
  }
}
