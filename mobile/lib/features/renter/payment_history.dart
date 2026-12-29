import 'package:flutter/material.dart';

import 'feed.dart';
import 'payment_widgets.dart';

class PaymentHistory extends StatefulWidget {
  const PaymentHistory({super.key, required this.records, required this.fetch});
  final List<Map> records;
  final Future<List<Map>?> Function(int) fetch;
  @override
  State<PaymentHistory> createState() => _PaymentHistoryState();
}

class _PaymentHistoryState extends State<PaymentHistory> {
  late Map charge;
  late Future<List<Map>?> payments;

  @override
  void initState() {
    super.initState();
    select(widget.records.first);
  }

  @override
  void didUpdateWidget(PaymentHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.records != widget.records) {
      select(
        widget.records.firstWhere(
          (r) => r['charge_id'] == charge['charge_id'],
          orElse: () => widget.records.first,
        ),
      );
    }
  }

  void select(Map row) {
    charge = row;
    final id = row['charge_id'];
    payments = id is int && id > 0 ? widget.fetch(id) : Future.value(null);
  }

  String month(Map r) => date(r['billing_month'], month: true);
  String location(Map r) =>
      "${r['property_name'] ?? 'Property'} · ${r['room_label'] ?? 'Room unavailable'}";

  Future<void> choose() async {
    final id = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Select billing month')),
            for (final r in widget.records)
              ListTile(
                selected: r['charge_id'] == charge['charge_id'],
                title: Text(month(r)),
                subtitle: Text(
                  "${location(r)}\nCharge #${r['charge_id']} · ${status(r['payment_status'])}",
                ),
                onTap: () => Navigator.pop(context, r['charge_id']),
              ),
          ],
        ),
      ),
    );
    if (!mounted || id == null || id == charge['charge_id']) return;
    final row = widget.records.where((r) => r['charge_id'] == id).firstOrNull;
    if (row != null) setState(() => select(row));
  }

  Widget receipt(Map p) {
    final theme = Theme.of(context);
    final method =
        const {
          'cash': 'Cash',
          'bank_transfer': 'Bank transfer',
          'e_wallet': 'E-wallet',
          'other': 'Other',
        }["${p['payment_method']}".toLowerCase()] ??
        'Not specified';
    return PaymentCard(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text(
                  p['id'] == null ? 'Payment' : "Payment #${p['id']}",
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  peso(p['amount']),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(),
            PaymentLine('Date received', date(p['paid_on'])),
            PaymentLine('Method', method),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reference or note',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(p['reference_note'] ?? 'None'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    return FutureBuilder<List<Map>?>(
      future: payments,
      builder: (context, snapshot) {
        final ready = snapshot.connectionState == ConnectionState.done;
        final entries = ready ? snapshot.data : null;
        return ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          itemCount: 1 + (entries?.length ?? 0),
          itemBuilder: (_, index) {
            if (index > 0) return receipt(entries![index - 1]);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  button: true,
                  child: InkWell(
                    onTap: choose,
                    borderRadius: BorderRadius.circular(22),
                    child: PaymentIntro(
                      title: month(charge),
                      subtitle: 'Billing month',
                      footer: Row(
                        children: [
                          Icon(Icons.expand_more, color: colors.primary),
                          Expanded(
                            child: Text(
                              'Change month',
                              style: TextStyle(
                                color: colors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                PaymentCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          location(charge),
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          "Due ${date(charge['due_date'])} · Charge #${charge['charge_id']}",
                        ),
                        const Divider(height: 24),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text('Status'),
                            PaymentBadge(charge['payment_status']),
                          ],
                        ),
                        PaymentLine('Monthly rent', peso(charge['amount_due'])),
                        PaymentLine(
                          'Recorded paid',
                          peso(charge['total_paid']),
                        ),
                        PaymentLine(
                          'Remaining balance',
                          peso(charge['balance_due']),
                          color: paymentTone(context, charge['payment_status']),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Recorded payments',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Your property owner recorded these payments. Contact them if a record looks incorrect.',
                ),
                const SizedBox(height: 10),
                if (!ready)
                  const LinearProgressIndicator()
                else if (entries == null) ...[
                  const Text('Could not load payments.'),
                  OutlinedButton(
                    onPressed: () => setState(() => select(charge)),
                    child: const Text('Retry'),
                  ),
                ] else if (entries.isEmpty)
                  const Text('No payments recorded for this charge.'),
              ],
            );
          },
        );
      },
    );
  }
}
