part of 'dashboard.dart';

String pht(dynamic raw) {
  final instant = DateTime.tryParse('$raw');
  if (instant == null) return 'Unavailable';
  return DateFormat('MMM d, yyyy HH:mm')
      .format(instant.toUtc().add(const Duration(hours: 8)));
}

String readable(dynamic raw) =>
    raw.toString().replaceAll('_', ' ').toLowerCase();

class SecurityReport extends StatelessWidget {
  const SecurityReport(this.report, {super.key});
  final Map report;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final summary = report['summary'];

    final amber = theme.brightness == Brightness.dark
        ? Colors.amber.shade200
        : Colors.brown.shade700;
    Widget badge(String text, Color tone) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: tone,
          fontWeight: FontWeight.bold,
        ),
      ),
    );

    Widget metric(
      String label,
      String key,
      IconData icon, {
      bool tile = false,
      Color? alert,
    }) {
      final n = summary[key];
      final valid = n is int && n >= 0;
      final tone = !valid
          ? colors.onSurfaceVariant
          : n > 0 && alert != null
          ? alert
          : colors.primary;
      final value = Text(
        valid ? '$n' : '—',
        semanticsLabel: valid ? null : 'Unavailable',
        style: theme.textTheme.titleLarge?.copyWith(
          color: tone,
          fontWeight: FontWeight.w800,
        ),
      );
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: tile ? tone.withValues(alpha: .08) : colors.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: tone),
                const SizedBox(width: 6),
                if (!tile) Expanded(flex: 3, child: Text(label)),
                Flexible(
                  fit: FlexFit.tight,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(fit: BoxFit.scaleDown, child: value),
                  ),
                ),
              ],
            ),
            if (tile)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(label, style: theme.textTheme.bodyMedium),
              ),
          ],
        ),
      );
    }

    Widget panel(String title, List<Widget> items) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Row(
              children: [
                Icon(
                  switch (title) {
                    'Sign-in activity' => Icons.login,
                    'Current restrictions' => Icons.lock_outline,
                    'Monitoring findings' => Icons.radar,
                    'Failed logins by hour' => Icons.bar_chart,
                    _ => Icons.language,
                  },
                  color: colors.primary,
                  size: 21,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            ...items,
          ],
        ),
      ),
    );
    List<Widget> group(
      String key,
      String empty,
      List<Widget> Function(List<Map>) render,
    ) {
      final rows = report[key];
      if (rows is! List ||
          (report['report_warnings'] ?? []).contains(key) ||
          key == 'monitoring_flags' &&
              report['monitoring_flags_available'] != true) {
        return [const Text('Data unavailable for this report.')];
      }
      if (rows.any(
        (r) =>
            r is! Map ||
            key == 'failed_logins_hourly' &&
                (r['count'] is! int ||
                    r['count'] < 0 ||
                    pht(r['hour_start']) == 'Unavailable'),
      )) {
        return [const Text("Data unavailable for this report.")];
      }
      if (rows.isEmpty) return [Text(empty)];
      return render(rows.cast<Map>());
    }

    List<Widget> section(String key, String empty, Widget Function(Map) item) =>
        group(key, empty, (rows) => rows.map(item).toList());

    int maximum(String key) {
      final rows = report[key];
      if (rows is! List) return 0;
      return rows
          .whereType<Map>()
          .map((r) => r['count'])
          .whereType<int>()
          .fold<int>(0, (a, b) => a > b ? a : b);
    }

    final peak = maximum('failed_logins_hourly');
    final maxEvents = maximum('event_counts');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          "Updated ${pht(report['generated_at'])} PHT\nRefreshes every minute while visible.",
        ),
        panel('Sign-in activity', [
          LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth >= 540
                  ? 4
                  : box.maxWidth >= 230 &&
                        MediaQuery.textScalerOf(context).scale(14) < 21
                  ? 2
                  : 1;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in [
                    metric(
                      'Successful logins',
                      'successful_logins',
                      Icons.login,
                      tile: true,
                    ),
                    metric(
                      'Failed logins',
                      'failed_logins',
                      Icons.error_outline,
                      tile: true,
                      alert: amber,
                    ),
                    metric(
                      'Lockout events',
                      'lockout_tier_events',
                      Icons.lock_clock_outlined,
                      tile: true,
                      alert: amber,
                    ),
                    metric(
                      'IP block events',
                      'ip_block_events',
                      Icons.block,
                      tile: true,
                      alert: amber,
                    ),
                  ])
                    SizedBox(
                      width: (box.maxWidth - 8 * (columns - 1)) / columns,
                      child: item,
                    ),
                ],
              );
            },
          ),
          metric(
            'Blocked attempts',
            'blocked_login_attempts',
            Icons.gpp_bad_outlined,
          ),
          metric('Rate-limited requests', 'limited_requests', Icons.speed),
        ]),
        panel('Current restrictions', [
          metric(
            'Locked accounts',
            'currently_locked_accounts',
            Icons.lock_outline,
            alert: colors.error,
          ),
          metric(
            'Active IP blocks',
            'active_ip_blocks',
            Icons.block,
            alert: colors.error,
          ),
          metric(
            'Accounts with failed attempts',
            'accounts_with_failed_login_counter',
            Icons.person_search_outlined,
            alert: amber,
          ),
        ]),
        panel(
          'Monitoring findings',
          section(
            'monitoring_flags',
            'No saved findings in this window.',

            (f) => Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      badge("${f['severity']}", switch (f['severity']) {
                        'HIGH' => colors.error,
                        'MED' => amber,
                        _ => colors.primary,
                      }),
                      Text("${f['event_count']} events"),
                    ],
                  ),
                  Text(
                    readable(f['flag_type']),
                    style: theme.textTheme.titleSmall,
                  ),
                  Text("${f['target']}"),
                  Text("${f['description']}"),
                  Text(
                    "${pht(f['detected_at'])} PHT",
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
        panel(
          'Failed logins by hour',
          group('failed_logins_hourly', 'No hourly data.', (hours) {
            final rows = hours.map((h) => _HourBar(h, peak)).toList();
            return [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text(
                    peak == 0
                        ? 'No failures in these hours.'
                        : 'Peak: $peak in one hour',
                    style: theme.textTheme.titleSmall,
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [for (final bar in rows) Expanded(child: bar)],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(rows.first.time),
                      if (rows.length > 1) Text(rows.last.time),
                    ],
                  ),
                  Text(
                    'PHT · Current hour is partial. Tap a bar for details.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ];
          }),
        ),
        panel(
          'Top failing IP addresses',
          section(
            'top_failing_ips',
            'No failed logins by IP.',

            (i) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                SelectableText(
                  "${i['ip_address']}",
                  style: theme.textTheme.titleSmall,
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text("${i['failed_logins']} failures"),
                    i['blocked'] == true
                        ? badge('Blocked', colors.error)
                        : badge('Not blocked', colors.onSurfaceVariant),
                  ],
                ),
                const Divider(),
              ],
            ),
          ),
        ),
        panel(
          'Event breakdown',
          section(
            'event_counts',
            'No events.',
            (e) => Column(
              spacing: 4,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(readable(e['event_type']))),
                    Text("${e['count']}"),
                  ],
                ),
                if (maxEvents > 0 && e['count'] is int)
                  LinearProgressIndicator(
                    value: (e['count'] as int) / maxEvents,
                    borderRadius: BorderRadius.circular(6),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HourBar extends StatelessWidget {
  const _HourBar(this.hour, this.peak);
  final Map hour;
  final int peak;
  String get time => pht(hour['hour_start']).split(' ').last;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final n = hour['count'];
    final valid = n is int && n >= 0;
    return Tooltip(
      triggerMode: TooltipTriggerMode.tap,
      message:
          "${pht(hour['hour_start'])} PHT · ${valid ? '$n failed logins' : 'Unavailable'}",
      child: Container(
        height: 96,
        alignment: Alignment.bottomCenter,
        color: Colors.transparent,
        child: FractionallySizedBox(
          widthFactor: .72,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 24),
            height: valid && n > 0 ? 94 * n / peak : 2,
            decoration: BoxDecoration(
              color: !valid || n == 0
                  ? colors.outlineVariant
                  : n == peak
                  ? colors.primary
                  : colors.primary.withValues(alpha: .55),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ),
    );
  }
}
