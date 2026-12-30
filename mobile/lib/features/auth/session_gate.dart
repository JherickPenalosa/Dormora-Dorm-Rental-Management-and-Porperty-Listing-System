import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/dormora_mark.dart';
import '../../core/network/login_api.dart';
import '../renter/dashboard.dart';
import '../owner/dashboard.dart';
import '../admin/dashboard.dart';
import '../workspace/account_settings.dart';
import '../workspace/logout_confirm_dialog.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({
    super.key,
    required this.service,
    required this.child,
    this.identity,
    this.onExit,
    this.now = DateTime.now,
  });
  final VoidCallback? onExit;
  final LoginApi service;
  final DateTime Function() now;
  final Widget child;
  final Identity? identity;
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> with WidgetsBindingObserver {
  Identity? user;
  bool busy = true, checking = true, hidden = false, finished = false;
  String note = '';
  Timer? timer;
  DialogRoute<void>? logoutRoute;

  void closeLogout() {
    final route = logoutRoute;
    logoutRoute = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  Future<void> requestLogout() async {
    if (busy || finished || logoutRoute != null) return;
    final route = DialogRoute<void>(
      context: context,
      builder: (_) => LogoutConfirmDialog(
        confirm: () async {
          if (!mounted || finished || busy || hidden) return false;
          await check(logout: true);
          return finished;
        },
      ),
    );
    logoutRoute = route;
    await Navigator.of(context).push(route);
    if (logoutRoute == route) logoutRoute = null;
  }

  LoginApi get service => widget.service;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    check(initial: true);
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (widget.identity == null) service.api.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (finished) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      setState(() => hidden = true);
      if (!busy) closeLogout();
    } else if (state == AppLifecycleState.resumed && hidden) {
      setState(() => hidden = false);
      if (!busy) check();
    }
  }

  Future<void> finish(String message) async {
    closeLogout();
    setState(() {
      busy = true;
      checking = true;
    });
    timer?.cancel();
    await service.forget();
    if (!mounted) return;
    setState(() => finished = true);
    widget.onExit?.call();
    if (message.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> check({
    bool initial = false,
    bool manual = false,
    bool renew = false,
    bool logout = false,
  }) async {
    setState(() {
      busy = true;
      checking = !renew && !logout && !manual;
      note = '';
    });
    try {
      if (logout) {
        await service.logout();
        if (mounted) {
          closeLogout();
          timer?.cancel();
          setState(() => finished = true);
          widget.onExit?.call();
        }
        return;
      }
      final identity = initial
          ? widget.identity ?? await service.restore()
          : renew
          ? await service.renew()
          : await service.me();
      if (!mounted) return;
      if (identity == null) {
        setState(() => finished = true);
        widget.onExit?.call();
        return;
      }
      user = identity;
      try {
        await service.api.cookies.save(identity.until);
      } catch (_) {
        note = 'Session available only while the app stays open.';
      }
      if (!mounted) return;
      checking = false;
      if (note.isEmpty && (manual || renew)) {
        note = renew
            ? 'Session refreshed.'
            : 'Session verified. Your deadline is unchanged.';
      }
      timer?.cancel();
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!user!.until.isAfter(widget.now()) && !busy) {
          timer?.cancel();
          setState(() {
            busy = true;
            checking = true;
          });
          finish('Session expired. Log in again.');
        } else {
          setState(() {});
        }
      });
    } on SessionExpired {
      await finish('Session expired. Log in again.');
    } catch (_) {
      if (!mounted) return;
      note = logout
          ? 'Sign-out unconfirmed. Check your connection and retry.'
          : 'Could not verify your session. Check your connection and retry.';
      checking = !logout;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String?> changePassword(Map<String, dynamic> fields) async {
    if (busy || finished) return 'Another account action is in progress.';
    setState(() {
      busy = true;
      note = '';
    });
    try {
      final result = await service.request('password/change', fields);
      if (!mounted) return null;
      if (result['authenticated'] != false || result['message'] is! String) {
        throw const FormatException();
      }
      await finish('Password changed. Sign in again on your devices.');
    } on SessionExpired {
      if (mounted) await finish('Session expired. Log in again.');
    } on AuthFailure catch (e) {
      return e.message;
    } catch (_) {
      if (mounted) {
        await finish(
          'Password change unconfirmed. Try signing in with your new password before retrying.',
        );
      }
    } finally {
      if (mounted && !finished) setState(() => busy = false);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (finished) return widget.child;
    final obscured = hidden || (checking && busy);
    if (obscured && user?.role != 'property_owner') {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final account = user;
    if ((checking && !obscured) || account == null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(note),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => check(initial: user == null),
                    child: const Text('Retry verification'),
                  ),
                  TextButton(
                    onPressed: () => finish(''),
                    child: const Text('Return to sign in'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final seconds = account.until
        .difference(widget.now())
        .inSeconds
        .clamp(0, 86400);
    final session = AccountSettings(
      identity: account,
      seconds: seconds,
      busy: busy,
      note: note,
      verify: () => check(manual: true),
      refresh: () => check(renew: true),
      logout: requestLogout,
      changePassword: changePassword,
    );
    if (account.role == 'admin') {
      return AdminDashboard(
        name: account.name,
        key: ValueKey(account.name),
        api: service.api,
        session: session,
        expired: () {
          if (!busy) finish('Admin access ended. Log in again.');
        },
      );
    }
    if (account.role == 'property_owner') {
      return Stack(
        children: [
          ExcludeFocus(
            excluding: obscured,
            child: Offstage(
              offstage: obscured,
              child: OwnerDashboard(
                key: ValueKey(account.name),
                name: account.name,
                api: service.api,
                session: session,
                expired: () {
                  if (!busy) finish('Session expired. Log in again.');
                },
              ),
            ),
          ),
          if (obscured)
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        ],
      );
    }
    if (account.role == 'renter') {
      return RenterDashboard(
        key: ValueKey(account.name),
        name: account.name,
        api: service.api,
        session: session,
        expired: () {
          if (!busy) finish('Session expired. Log in again.');
        },
      );
    }
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(title: const DormoraWordmark()),
        body: session,
      ),
    );
  }
}
