import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'feed.dart';

class RenterWelcome extends StatelessWidget {
  const RenterWelcome({
    super.key,
    required this.name,
    required this.assigned,
    required this.browse,
  });
  final String name;
  final bool assigned;
  final VoidCallback browse;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final enlarged = MediaQuery.textScalerOf(context).scale(16) > 21;
    final art = Transform.scale(
      scale: 1.28,
      child: Image.asset(
        'assets/images/renter-home.png',
        width: narrow ? 82 : 104,
        height: narrow ? 82 : 104,
        excludeFromSemantics: true,
      ),
    );
    final greeting = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          assigned ? 'Welcome home,' : 'Welcome to Dormora,',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          '$name!',
          style: TextStyle(
            fontSize: narrow ? 23 : 27,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          assigned
              ? 'Track your rent and messages.'
              : 'Find a room and contact owners.',
          style: TextStyle(color: colors.onSurfaceVariant, height: 1.4),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary.withValues(alpha: .16),
            colors.primary.withValues(alpha: .04),
          ],
        ),
        border: Border.all(color: colors.primary.withValues(alpha: .2)),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (enlarged) ...[
            Center(child: art),
            greeting,
          ] else
            Row(
              children: [
                Expanded(child: greeting),
                const SizedBox(width: 6),
                art,
              ],
            ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: browse,
            icon: const Icon(Icons.search),
            label: const Text('Browse dorms'),
          ),
        ],
      ),
    );
  }
}

class OverviewGrid extends StatelessWidget {
  const OverviewGrid({super.key, required this.items});
  final List<Widget> items;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final count =
          c.maxWidth < 280 || MediaQuery.textScalerOf(context).scale(16) > 21
          ? 1
          : c.maxWidth >= 740
          ? 4
          : 2;
      return Column(
        spacing: 10,
        children: [
          for (int i = 0; i < items.length; i += count)
            IntrinsicHeight(
              child: Row(
                spacing: 10,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in items.skip(i).take(count))
                    Expanded(child: item),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class RenterTile extends StatelessWidget {
  const RenterTile({
    super.key,
    required this.icon,
    required this.tone,
    required this.label,
    this.value,
    this.onTap,
    this.highlight = false,
  });
  final IconData icon;
  final Color tone;
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final bool highlight;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    return Material(
      color: colors.brightness == Brightness.dark
          ? colors.surfaceContainerLow
          : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .65)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: value == null
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              Row(
                children: [
                  _TintIcon(icon, tone),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      style: value == null
                          ? theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            )
                          : theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                    ),
                  ),
                ],
              ),
              if (value != null) ...[
                const SizedBox(height: 9),
                Text(
                  value!,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: highlight ? tone : colors.onSurface,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TintIcon extends StatelessWidget {
  const _TintIcon(this.icon, this.tone);
  final IconData icon;
  final Color tone;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(
      color: tone.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(icon, size: 19, color: tone),
  );
}

class NoticeSummary extends StatelessWidget {
  const NoticeSummary({
    super.key,
    required this.unread,
    required this.onRead,
    required this.partial,
  });
  final int unread;
  final bool partial;
  final VoidCallback onRead;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _TintIcon(
                unread > 0
                    ? Icons.notifications_active_outlined
                    : Icons.done_all,
                colors.primary,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  unread == 0 && !partial ? 'All caught up' : '$unread unread',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (unread > 0)
            TextButton(onPressed: onRead, child: const Text('Mark all read')),
        ],
      ),
    );
  }
}

class NoticeTile extends StatelessWidget {
  const NoticeTile({
    super.key,
    required this.notice,
    required this.unread,
    required this.onTap,
  });
  final Notice notice;
  final bool unread;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final reply = notice.id.startsWith('reply:');
    final (icon, tone) = switch (notice.page) {
      PageId.rent =>
        notice.id.endsWith(':true')
            ? (Icons.warning_amber_rounded, colors.error)
            : (
                Icons.event_outlined,
                dark ? Colors.amber : Colors.orange.shade900,
              ),
      PageId.history => (Icons.receipt_long_outlined, colors.primary),
      _ =>
        reply
            ? (
                Icons.forum_outlined,
                dark ? Colors.lightBlueAccent : Colors.blue.shade800,
              )
            : notice.id.endsWith(':rejected')
            ? (Icons.cancel_outlined, colors.error)
            : (Icons.task_alt, colors.primary),
    };
    final hasTime = reply && notice.time.millisecondsSinceEpoch > 0;
    return Semantics(
      button: true,
      label: unread ? 'Unread' : 'Read',
      child: Material(
        color: unread
            ? Color.alphaBlend(
                colors.primary.withValues(alpha: .06),
                colors.surface,
              )
            : dark
            ? colors.surfaceContainerLow
            : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: unread
                ? colors.primary.withValues(alpha: .38)
                : colors.outlineVariant.withValues(alpha: .65),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Badge(isLabelVisible: unread, child: _TintIcon(icon, tone)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notice.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: unread
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notice.detail,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                      if (hasTime)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            "${DateFormat('MMM d, yyyy · h:mm a').format(notice.time.toUtc().add(const Duration(hours: 8)))} PHT",
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
