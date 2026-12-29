import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pinput/pinput.dart';

class OtpInput extends StatelessWidget {
  const OtpInput({super.key, required this.controller, required this.enabled});
  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Six-digit email code',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gap = constraints.maxWidth < 310 ? 6.0 : 10.0;
          final width = ((constraints.maxWidth - gap * 5) / 6).clamp(0.0, 56.0);
          PinTheme cell(Color border, Color fill, {double stroke = 1}) =>
              PinTheme(
                width: width,
                height: (width + 10).clamp(48.0, 62.0),
                textStyle: TextStyle(
                  color: colors.onSurface,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border, width: stroke),
                ),
              );
          return Pinput(
            length: 6,
            controller: controller,
            enabled: enabled,
            autofocus: true,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            separatorBuilder: (_) => SizedBox(width: gap),
            defaultPinTheme: cell(
              colors.outline,
              colors.surfaceContainerLowest,
            ),
            focusedPinTheme: cell(
              colors.primary,
              colors.primary.withValues(alpha: .12),
              stroke: 2,
            ),
            submittedPinTheme: cell(
              colors.primary.withValues(alpha: .65),
              colors.primary.withValues(alpha: .09),
            ),
            disabledPinTheme: cell(
              colors.outlineVariant,
              colors.surfaceContainer,
            ),
            cursor: Container(width: 2, height: 23, color: colors.primary),
          );
        },
      ),
    );
  }
}

class ResendCodeButton extends StatelessWidget {
  const ResendCodeButton({
    super.key,
    required this.seconds,
    required this.onPressed,
  });
  final int seconds;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        disabledForegroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      icon: Icon(seconds > 0 ? Icons.schedule : Icons.refresh, size: 18),
      label: Text(seconds > 0 ? 'Resend in ${seconds}s' : 'Resend code'),
    ),
  );
}
