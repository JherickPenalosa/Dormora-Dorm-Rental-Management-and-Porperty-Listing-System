part of 'dashboard.dart';

const _auditLabels = {
  'LOGIN_REQUEST': 'Login request',
  'LOGIN_SUCCESS': 'Successful login',
  'LOGIN_FAILED': 'Failed login',
  'LOGIN_LOCKED': 'Login locked',
  'LOGIN_REQUEST_LIMITED': 'Rate-limited login',
  'LOGIN_PASSWORD_VERIFIED': 'Password verified',
  'LOGIN_NOT_ELIGIBLE': 'Login ineligible',
  'LOCKOUT_TIER_1': 'Lockout tier 1',
  'LOCKOUT_TIER_2': 'Lockout tier 2',
  'LOCKOUT_TIER_3': 'Lockout tier 3',
  'IP_BLOCKED': 'IP blocked',
  'OTP_SENT': 'OTP sent',
  'OTP_FAILED': 'OTP failed',
  'LOGOUT': 'Signed out',
  'ADMIN_VIEWED_DASHBOARD': 'Admin viewed dashboard',
  'ADMIN_ACCESS_DENIED': 'Admin access denied',
};

List<Widget> _auditEvents(BuildContext context, Map report) {
  final theme = Theme.of(context);
  final events = report['events'] as List;
  final count = events.length;
  final more = report['has_more'] == true;
  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 5,
        children: [
          Text(
            more
                ? 'Latest $count matches'
                : '$count ${count == 1 ? "event" : "events"}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            "${pht(report['window_start'])} – ${pht(report['window_end'])} PHT",
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (more) const Text('Narrow the date range or filters to see more.'),
        ],
      ),
    ),
    if (events.isEmpty)
      const Card(
        child: ListTile(
          leading: Icon(Icons.search_off),
          title: Text('No matching events.'),
          subtitle: Text('Try a wider date range or clear your filters.'),
        ),
      ),
    for (final event in events) _AuditEntry(event),
  ];
}

class _AuditEntry extends StatelessWidget {
  const _AuditEntry(this.event);
  final Map event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final (label, icon, tone) = switch (event['outcome']) {
      'success' => ('Success', Icons.check_circle_outline, colors.primary),
      'failure' => ('Failure', Icons.error_outline, colors.error),
      'blocked' => (
        'Blocked',
        Icons.block,
        theme.brightness == Brightness.dark
            ? Colors.amber.shade200
            : Colors.brown.shade800,
      ),
      'info' => (
        'Info',
        Icons.info_outline,
        theme.brightness == Brightness.dark
            ? Colors.blue.shade200
            : Colors.blue.shade800,
      ),
      _ => ('Other', Icons.help_outline, colors.onSurfaceVariant),
    };
    final type = event['event_type'];
    Widget detail(String title, String key) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        SelectableText(event[key] ?? 'Unavailable'),
      ],
    );
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 10),
      color: colors.surface,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        title: Text(
          _auditLabels[type] ?? readable(type),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(icon, size: 15, color: tone),
                        Text(
                          label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: tone,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(event['username'] ?? 'No username'),
                ],
              ),
              Text(
                "${pht(event['occurred_at'])} PHT",
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              const Divider(height: 1),
              detail('Event code', 'event_type'),
              detail('IP address', 'ip_address'),
              detail('Browser / device', 'user_agent'),
            ],
          ),
        ],
      ),
    );
  }
}
