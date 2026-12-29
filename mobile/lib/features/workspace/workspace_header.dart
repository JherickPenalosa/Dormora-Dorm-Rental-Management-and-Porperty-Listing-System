import 'package:flutter/material.dart';

class WorkspaceHeader extends StatelessWidget implements PreferredSizeWidget {
  const WorkspaceHeader({
    super.key,
    required this.title,
    this.back,
    this.refresh,
    this.settings,
    this.name = '',
    this.notifications,
    this.unread = 0,
  });
  final String title, name;
  final VoidCallback? back, refresh, settings, notifications;
  final int unread;
  @override
  Size get preferredSize => const Size.fromHeight(62);
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 62,
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: Border(
        bottom: BorderSide(color: colors.outlineVariant.withValues(alpha: .55)),
      ),
      leading: back == null ? null : BackButton(onPressed: back),
      titleSpacing: back == null ? 16 : 0,
      title: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -.6,
          ),
        ),
      ),
      actions: [
        if (refresh != null)
          IconButton(
            tooltip: 'Refresh data',
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
        if (notifications != null)
          IconButton(
            tooltip: 'Notifications',
            onPressed: notifications,
            icon: Badge.count(
              count: unread,
              isLabelVisible: unread > 0,
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        if (settings != null)
          IconButton(
            tooltip: 'Settings',
            onPressed: settings,
            icon: CircleAvatar(
              radius: 17,
              backgroundColor: colors.primary.withValues(alpha: .13),
              foregroundColor: colors.primary,
              child: Text(
                name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        const SizedBox(width: 6),
      ],
    );
  }
}

class WorkspaceHero extends StatelessWidget {
  const WorkspaceHero({
    super.key,
    required this.title,
    required this.subtitle,
    required this.image,
  });
  final String title, subtitle, image;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colors.primary.withValues(alpha: .14),
            colors.primary.withValues(alpha: .04),
          ],
        ),
        border: Border.all(color: colors.primary.withValues(alpha: .18)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: TextStyle(color: colors.onSurfaceVariant, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Image.asset(
            'assets/images/$image',
            width: 78,
            height: 78,
            excludeFromSemantics: true,
          ),
        ],
      ),
    );
  }
}
