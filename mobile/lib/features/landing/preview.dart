import 'package:flutter/material.dart';

import '../../core/dormora_mark.dart';
import '../../core/network/api.dart';

import '../auth/auth_layout.dart';

enum Entry { login, register, recovery }

class Preview extends StatefulWidget {
  const Preview(this.entry, {super.key});
  final Entry entry;
  @override
  State<Preview> createState() => _PreviewState();
}

class _PreviewState extends State<Preview> {
  String? role;
  final api = DormoraApi();
  bool checking = false;
  ConnectionResult? result;

  @override
  void dispose() {
    api.close();
    super.dispose();
  }

  Future<void> check() async {
    setState(() {
      checking = true;
      result = null;
    });
    final status = await api.check();
    if (mounted) {
      setState(() {
        checking = false;
        result = status;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.entry != Entry.login);
    final register = widget.entry == Entry.register;
    return Scaffold(
      appBar: AppBar(title: const DormoraWordmark()),
      body: AuthBackground(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 510),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(
                    register ? Icons.person_add_alt : Icons.key,
                    size: 36,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  register ? 'Create your account' : 'Forgot your password?',
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                const Text('Preview only. Account submission is disabled.'),
                const SizedBox(height: 24),
                if (register) ...[
                  const Text('Step 1 of 5 - Choose your account type'),
                  for (final name in ['Renter', 'Property Owner'])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        role == name
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                      ),
                      selected: role == name,
                      title: Text(name),
                      onTap: () => setState(() => role = name),
                    ),
                ] else ...[
                  TextField(
                    enabled: false,
                    decoration: InputDecoration(labelText: 'Username'),
                  ),
                ],
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: checking ? null : check,
                  icon: const Icon(Icons.dns_outlined),
                  label: Text(checking ? 'Checking...' : 'Check connection'),
                ),
                if (result != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(switch (result!) {
                        ConnectionResult.ready => 'Connected to Dormora. Database, CSRF token and cookie received.',
                        ConnectionResult.browserReady => 'Connected to Dormora. Database and CSRF token available. Cookies are managed by your browser.',
                        ConnectionResult.wrongService =>
                          'A different service is running on port 8100.',
                        ConnectionResult.unavailable => 'Cannot reach Dormora. Check the server and local connection.',
                        ConnectionResult.databaseUnavailable =>
                          'Dormora could not confirm the database connection.',
                        ConnectionResult.securityUnavailable =>
                          'Could not initialize CSRF protection. Please retry.',
                      }),
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton(onPressed: null, child: const Text('Continue')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
