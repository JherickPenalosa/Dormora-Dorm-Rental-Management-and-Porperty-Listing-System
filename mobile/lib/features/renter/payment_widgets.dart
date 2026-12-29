import 'package:flutter/material.dart';

import 'feed.dart';
import 'renter_intro.dart';

Color paymentTone(BuildContext context, String? state) {
  final theme = Theme.of(context), colors = theme.colorScheme;
  final tone = switch (state) {
    'overdue' => colors.error,
    'paid' => colors.primary,
    'partially_paid' =>
      theme.brightness == Brightness.dark
          ? Colors.amber.shade200
          : Colors.brown.shade800,
    _ => colors.onSurfaceVariant,
  };
  return tone;
}

class PaymentBadge extends StatelessWidget {
  const PaymentBadge(this.state, {super.key});
  final String? state;
  @override
  Widget build(BuildContext context) {
    final tone = paymentTone(context, state);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          status(state),
          style: TextStyle(color: tone, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class PaymentIntro extends StatelessWidget {
  const PaymentIntro({
    super.key,
    required this.title,
    required this.subtitle,
    this.amount,
    this.footer,
    this.overdue = false,
  });
  final String title, subtitle;
  final String? amount;
  final Widget? footer;
  final bool overdue;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tone = overdue ? colors.error : colors.primary;
    return RenterIntro(
      title: title,
      subtitle: subtitle,
      footer: amount == null
          ? footer
          : Text(
              amount!,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: tone, fontWeight: FontWeight.w800),
            ),
      art: ExcludeSemantics(
        child: SizedBox.square(
          dimension: MediaQuery.sizeOf(context).width < 360 ? 68 : 92,
          child: FittedBox(
            child: SizedBox.square(
              dimension: 96,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: tone.withValues(alpha: .1),
                  ),
                  Transform.rotate(
                    angle: -.12,
                    child: Icon(
                      amount == null
                          ? Icons.receipt_long
                          : Icons.account_balance_wallet_rounded,
                      size: 68,
                      color: tone,
                    ),
                  ),
                  Positioned(
                    bottom: 4,
                    right: 2,
                    child: CircleAvatar(
                      radius: 17,
                      backgroundColor: colors.surface,
                      child: amount != null && !overdue
                          ? Text(
                              '₱',
                              style: TextStyle(
                                color: tone,
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : Icon(
                              overdue ? Icons.priority_high : Icons.history,
                              color: tone,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PaymentCard extends StatelessWidget {
  const PaymentCard({
    super.key,
    required this.child,
    this.margin = EdgeInsets.zero,
  });
  final Widget child;
  final EdgeInsets margin;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: margin,
      elevation: 0,
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: child,
    );
  }
}

class PaymentLine extends StatelessWidget {
  const PaymentLine(this.label, this.value, {super.key, this.color});
  final String label, value;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = Text(
      label,
      style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
    );
    final content = Text(
      value,
      style: TextStyle(color: color, fontWeight: FontWeight.bold),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: LayoutBuilder(
        builder: (_, c) {
          if (c.maxWidth < 250 ||
              MediaQuery.textScalerOf(context).scale(16) > 21) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [name, content],
            );
          }
          return Row(
            children: [
              Expanded(child: name),
              const SizedBox(width: 8),
              Flexible(
                child: Align(alignment: Alignment.centerRight, child: content),
              ),
            ],
          );
        },
      ),
    );
  }
}
