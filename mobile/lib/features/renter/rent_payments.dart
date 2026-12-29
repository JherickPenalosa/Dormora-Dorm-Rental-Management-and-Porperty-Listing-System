import 'package:flutter/material.dart';

import 'feed.dart';
import 'payment_widgets.dart';

class RentPayments extends StatefulWidget {
  const RentPayments({super.key, required this.records, required this.history});
  final List<Map> records;
  final VoidCallback history;
  @override
  State<RentPayments> createState() => _RentPaymentsState();
}

class _RentPaymentsState extends State<RentPayments> {
  final search = TextEditingController();
  String filter = 'all', sort = 'newest';
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  int? cents(dynamic amount) {
    final parts = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch('$amount');
    if (parts == null) return null;
    return int.tryParse(parts[1]! + (parts[2] ?? '').padRight(2, '0'));
  }

  String total(String key) {
    var sum = 0;
    for (final r in widget.records) {
      final amount = cents(r[key]);
      if (amount == null) return 'Unavailable';
      sum += amount;
    }
    return peso(sum / 100);
  }

  Widget charge(Map r) {
    final theme = Theme.of(context);
    final state = r['payment_status'];
    final tone = paymentTone(context, state);
    final due = cents(r['amount_due']), paid = cents(r['total_paid']);
    final progress = due != null && due > 0 && paid != null
        ? (paid / due).clamp(0.0, 1.0)
        : null;
    return PaymentCard(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Text(
                  date(r['billing_month'], month: true),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                PaymentBadge(state),
              ],
            ),
            const SizedBox(height: 8),
            Text("${r['property_name']} · ${r['room_label']}"),
            Text(
              "Due ${date(r['due_date'])} · Charge #${r['charge_id']}",
              style: theme.textTheme.bodySmall,
            ),
            const Divider(height: 24),
            PaymentLine('Monthly rent', peso(r['amount_due'])),
            PaymentLine('Owner recorded', peso(r['total_paid'])),
            PaymentLine('Balance', peso(r['balance_due']), color: tone),
            if (progress != null) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: progress,
                color: tone,
                borderRadius: BorderRadius.circular(6),
                minHeight: 9,
                semanticsLabel: 'Payment progress',
              ),
              const SizedBox(height: 6),
              Text(
                '${(progress * 100).floor()}% recorded',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: tone,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.end,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget choice(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> select,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label-$value'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    ),
    items: [
      for (final entry in options.entries)
        DropdownMenuItem(value: entry.key, child: Text(entry.value)),
    ],
    onChanged: (next) {
      if (next != null) setState(() => select(next));
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final records = widget.records;
    final overdue = records
        .where((r) => r['payment_status'] == 'overdue')
        .length;
    final settled =
        records.isNotEmpty &&
        records.every(
          (r) => r['payment_status'] == 'paid' && cents(r['balance_due']) == 0,
        );
    final outstanding = records.any((r) => (cents(r['balance_due']) ?? 0) > 0);
    final query = search.text.trim().toLowerCase();
    final matches =
        records.where((r) {
          if (filter == 'outstanding') {
            if ((cents(r['balance_due']) ?? 0) <= 0) return false;
          } else if (filter != 'all' && filter != r['payment_status']) {
            return false;
          }
          return query.isEmpty ||
              [
                r['property_name'],
                r['room_label'],
                r['billing_month'],
                date(r['billing_month'], month: true),
                r['charge_id'],
              ].any((v) => '$v'.toLowerCase().contains(query));
        }).toList()..sort((a, b) {
          if (sort == 'balance') {
            return (cents(b['balance_due']) ?? 0).compareTo(
              cents(a['balance_due']) ?? 0,
            );
          }
          final order = "${a['billing_month']}".compareTo(
            "${b['billing_month']}",
          );
          return sort == 'oldest' ? order : -order;
        });
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      itemCount: matches.length + 1,
      itemBuilder: (_, i) {
        if (i > 0) return charge(matches[i - 1]);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PaymentIntro(
              title: overdue > 0
                  ? 'You have overdue rent'
                  : settled
                  ? "You're all caught up!"
                  : outstanding
                  ? 'You have a remaining balance'
                  : 'Your rent overview',
              subtitle: 'Outstanding balance',
              amount: total('balance_due'),
              overdue: overdue > 0,
            ),
            PaymentCard(
              margin: const EdgeInsets.only(top: 12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Column(
                  children: [
                    PaymentLine('Total charges', total('amount_due')),
                    PaymentLine(
                      'Recorded paid',
                      total('total_paid'),
                      color: colors.primary,
                    ),
                    PaymentLine(
                      'Overdue charges',
                      '$overdue',
                      color: overdue > 0 ? colors.error : null,
                    ),
                  ],
                ),
              ),
            ),
            TextButton.icon(
              onPressed: widget.history,
              icon: const Icon(Icons.history),
              label: const Text('Payment History'),
            ),
            Text(
              'Monthly charges',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Payments are recorded by your property owner. Totals include all charges.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Property, room or month',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerLowest,
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () => setState(search.clear),
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (_, constraints) {
                final width = constraints.maxWidth;
                final field =
                    width >= 340 * MediaQuery.textScalerOf(context).scale(1)
                    ? (width - 10) / 2
                    : width;
                return Wrap(
                  spacing: 10,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: field,
                      child: choice('Status', filter, {
                        'all': 'All statuses',
                        'outstanding': 'Outstanding',
                        for (final key in [
                          'pending',
                          'partially_paid',
                          'paid',
                          'overdue',
                        ])
                          key: status(key),
                      }, (v) => filter = v),
                    ),
                    SizedBox(
                      width: field,
                      child: choice('Sort', sort, const {
                        'newest': 'Newest month',
                        'oldest': 'Oldest month',
                        'balance': 'Highest balance',
                      }, (v) => sort = v),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              '${matches.length} of ${records.length} shown',
              style: theme.textTheme.bodySmall,
            ),
            if (matches.isEmpty) ...[
              const SizedBox(height: 18),
              const Center(child: Text('No matching charges')),
              TextButton(
                onPressed: () => setState(() {
                  search.clear();
                  filter = 'all';
                }),
                child: const Text('Clear filters'),
              ),
            ],
          ],
        );
      },
    );
  }
}
