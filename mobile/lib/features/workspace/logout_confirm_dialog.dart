import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

class LogoutConfirmDialog extends StatefulWidget {
  const LogoutConfirmDialog({super.key, required this.confirm});
  final Future<bool> Function() confirm;

  @override
  State<LogoutConfirmDialog> createState() => _LogoutConfirmDialogState();
}

class _LogoutConfirmDialogState extends State<LogoutConfirmDialog> {
  bool pending = false;
  bool failed = false;

  Future<void> submit() async {
    if (pending) return;
    setState(() {
      pending = true;
      failed = false;
    });
    if (await widget.confirm() || !mounted) return;
    setState(() {
      pending = false;
      failed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !pending,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 24,
          ),
          constraints: const BoxConstraints(maxWidth: 410),
          backgroundColor: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          icon: const CircleAvatar(
            radius: 27,
            backgroundColor: Color(0xfffee2e2),
            child: Icon(Icons.logout, color: Color(0xffb4232c)),
          ),
          title: const Text(
            'Are you sure you want to log out?',
            textAlign: TextAlign.center,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'You’ll need to sign in again to access your workspace.',
                textAlign: TextAlign.center,
              ),
              if (failed)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      'Logout couldn’t be confirmed. Check your connection and try again.',
                      style: TextStyle(color: theme.colorScheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actionsOverflowButtonSpacing: 8,
          actions: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(104, 46),
                foregroundColor: theme.colorScheme.onSurface,
              ),
              onPressed: pending ? null : () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(104, 46),
                backgroundColor: const Color(0xffbe2933),
                foregroundColor: Colors.white,
              ),
              onPressed: pending ? null : submit,
              child: pending
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'Logging out',
                      ),
                    )
                  : const Text('Log Out'),
            ),
          ],
        ),
      ),
    );
  }
}
