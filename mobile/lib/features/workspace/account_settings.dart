import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/login_api.dart';
import '../auth/auth_layout.dart';
import '../auth/privacy.dart';
import 'workspace_header.dart';

class AccountSettings extends StatefulWidget {
  const AccountSettings({
    super.key,
    required this.identity,
    required this.seconds,
    required this.busy,
    required this.note,
    required this.verify,
    required this.refresh,
    required this.logout,
    required this.changePassword,
  });
  final Identity identity;
  final int seconds;
  final bool busy;
  final String note;
  final VoidCallback verify, refresh, logout;
  final Future<String?> Function(Map<String, dynamic>) changePassword;
  @override
  State<AccountSettings> createState() => _AccountSettingsState();
}

class _AccountSettingsState extends State<AccountSettings> {
  static const maskKey = 'dormora.settings.hideDetails';
  bool? masked;
  bool editing = false;
  @override
  void initState() {
    super.initState();
    readMask();
  }

  Future<void> readMask() async {
    bool hide = false;
    try {
      hide = (await SharedPreferences.getInstance()).getBool(maskKey) ?? false;
    } catch (_) {
      hide = true;
    }
    if (mounted) setState(() => masked = hide);
  }

  Future<void> setMask(bool value) async {
    setState(() => masked = value);
    try {
      final saved = await (await SharedPreferences.getInstance()).setBool(
        maskKey,
        value,
      );
      if (saved) return;
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save this preference on your device.'),
        ),
      );
    }
  }

  Widget section(IconData icon, String title, List<Widget> children) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(top: 14),
      color: colors.brightness == Brightness.dark
          ? colors.surfaceContainerLow
          : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              children: [
                Icon(icon, color: colors.primary, size: 21),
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
            ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final control = context
        .dependOnInheritedWidgetOfExactType<AuthThemeControl>();
    final hidden = masked != false;
    final identity = widget.identity;
    final deadline = DateFormat('MMM d, yyyy · h:mm a')
        .format(identity.until.toUtc().add(const Duration(hours: 8)));
    final seconds = widget.seconds;
    return AuthFormSurface(
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WorkspaceHero(
              title: identity.role == 'admin'
                  ? 'Admin workspace'
                  : identity.role == 'renter'
                  ? 'Renter workspace'
                  : 'Property owner workspace',
              subtitle: 'Verified session',
              image: 'privacy-illustration.png',
            ),
            section(Icons.person_outline_rounded, 'Your account', [
              Text(
                hidden ? 'Username hidden' : identity.name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hide account details'),
                subtitle: const Text(
                  'Hide your username and session times in Settings on this device.',
                ),
                value: hidden,
                onChanged: masked == null ? null : setMask,
              ),
            ]),
            if (control != null)
              section(Icons.palette_outlined, 'Appearance', [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text('Light'),
                      icon: Icon(Icons.light_mode_outlined),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Dark'),
                      icon: Icon(Icons.dark_mode_outlined),
                    ),
                  ],
                  selected: {theme.brightness == Brightness.dark},
                  onSelectionChanged: (v) => control.onTheme(v.single),
                ),
              ]),
            section(Icons.shield_outlined, 'Account security', [
              if (hidden)
                const Text('Session times hidden')
              else ...[
                Text(
                  'Session remaining · ${seconds ~/ 60}m ${seconds % 60}s',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text('Session deadline\n$deadline PHT'),
              ],
              const Text('Only Refresh session extends your sign-in time.'),
              if (widget.note.isNotEmpty)
                Semantics(
                  liveRegion: true,
                  child: AuthHint(widget.note, icon: Icons.info_outline),
                ),
              OutlinedButton.icon(
                onPressed: widget.busy ? null : widget.verify,
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('Check session'),
              ),
              FilledButton.icon(
                onPressed: widget.busy ? null : widget.refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh session'),
              ),
              const Divider(height: 1),
              TextButton.icon(
                onPressed: widget.busy
                    ? null
                    : () => setState(() => editing = !editing),
                icon: const Icon(Icons.key_outlined),
                label: Text(
                  editing ? 'Cancel password change' : 'Change password',
                ),
              ),
              if (editing)
                _PasswordForm(submit: widget.changePassword, busy: widget.busy),
            ]),
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: widget.busy ? null : () => openPrivacy(context),
              icon: const Icon(Icons.policy_outlined),
              label: const Text('Privacy Notice'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: widget.busy ? null : widget.logout,
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
                side: BorderSide(color: theme.colorScheme.error),
              ),
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PasswordForm extends StatefulWidget {
  const _PasswordForm({required this.submit, required this.busy});
  final Future<String?> Function(Map<String, dynamic>) submit;
  final bool busy;
  @override
  State<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<_PasswordForm> {
  final controllers = List.generate(3, (_) => TextEditingController());
  final visible = <int>{};
  String error = '';
  @override
  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    final current = controllers[0].text, next = controllers[1].text;
    final issue = current.isEmpty
        ? 'Enter your current password.'
        : next.length < 10 ||
              next.length > 64 ||
              RegExp(r'[\x00-\x1f\x7f]').hasMatch(next) ||
              ![
                '[a-z]',
                '[A-Z]',
                '[0-9]',
                '[^a-zA-Z0-9]',
              ].every((p) => RegExp(p).hasMatch(next))
        ? 'Check the new password requirements.'
        : next != controllers[2].text
        ? 'Passwords must match.'
        : current == next
        ? 'Choose a different password.'
        : '';
    setState(() => error = issue);
    if (issue.isNotEmpty) return;
    FocusScope.of(context).unfocus();
    final result = await widget.submit({
      'current_password': current,
      'new_password': next,
      'confirm_password': controllers[2].text,
    });
    if (!mounted) return;
    for (final c in controllers) {
      c.clear();
    }
    setState(() {
      visible.clear();
      error = result ?? '';
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      const AuthNoticeCard(
        title: 'All devices will sign out',
        message: 'Use 10–64 characters with uppercase and lowercase letters, a number and a symbol. Avoid your last three passwords.',
      ),
      for (int i = 0; i < 3; i++)
        TextField(
          controller: controllers[i],
          enabled: !widget.busy,
          obscureText: !visible.contains(i),
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: i < 2 ? TextInputAction.next : TextInputAction.done,
          decoration: InputDecoration(
            labelText: const [
              'Current password',
              'New password',
              'Confirm password',
            ][i],
            suffixIcon: IconButton(
              tooltip: visible.contains(i) ? 'Hide password' : 'Show password',
              onPressed: widget.busy
                  ? null
                  : () => setState(() {
                      if (!visible.add(i)) visible.remove(i);
                    }),
              icon: Icon(
                visible.contains(i)
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
          ),
        ),
      if (error.isNotEmpty)
        Semantics(liveRegion: true, child: AuthHint(error, error: true)),
      FilledButton(
        onPressed: widget.busy ? null : save,
        child: const Text('Update password'),
      ),
    ],
  );
}
