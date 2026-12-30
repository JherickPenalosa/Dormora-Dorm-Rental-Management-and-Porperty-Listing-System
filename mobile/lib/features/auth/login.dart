import 'dart:async';

import 'package:flutter/material.dart';

import 'auth_layout.dart';
import 'otp_input.dart';
import 'session_gate.dart';

import '../../core/network/api.dart';
import '../../core/network/login_api.dart';
import 'recovery.dart';
import 'captcha_screen.dart';
import 'registration.dart';

enum Stage { login, otp, confirm }

class Login extends StatefulWidget {
  const Login({super.key, this.service});
  final LoginApi? service;
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final id = TextEditingController(),
      password = TextEditingController(),
      code = TextEditingController();
  late final service = widget.service ?? LoginApi(DormoraApi());
  Stage stage = Stage.login;
  Identity? user;
  bool busy = false, hidden = true;
  String message = '';
  bool messageIsError = false;
  int rejected = 0;
  DateTime? retry, resend;
  Timer? timer;
  int left(DateTime? date) => date == null
      ? 0
      : (date.difference(DateTime.now()).inMilliseconds / 1000).ceil().clamp(
          0,
          2147483647,
        );
  void tick() {
    if (!mounted) return;
    setState(() {});
    if (left(retry) == 0 && left(resend) == 0) timer?.cancel();
  }

  void reset() {
    user = null;
    stage = Stage.login;
    code.clear();
    password.clear();
    message = '';
    resend = null;
    hidden = true;
  }

  @override
  void dispose() {
    timer?.cancel();
    id.dispose();
    password.dispose();
    code.dispose();
    service.api.close();
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy || left(retry) > 0) return;
    setState(() {
      busy = true;
      messageIsError = false;
      message = '';
    });
    try {
      await action();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      messageIsError = true;
      message = e.message;
      if (e.retry > 0) retry = DateTime.now().add(Duration(seconds: e.retry));
    } catch (_) {
      messageIsError = true;
      if (mounted) message = 'Unable to complete sign-in. Please try again.';
    } finally {
      if (mounted) {
        setState(() => busy = false);
        timer?.cancel();
        timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
      }
    }
  }

  Future<void> start() async {
    if (id.text.trim().isEmpty || password.text.isEmpty) {
      throw const AuthFailure('Enter your username or email and password.');
    }
    final token = await completeCaptcha(context);
    if (!mounted || token == null) return;
    try {
      await service.login(id.text, password.text, token);
    } on AuthFailure catch (e) {
      if (mounted && e.credentialsRejected) rejected++;
      rethrow;
    } finally {
      if (mounted) {
        password.clear();
        hidden = true;
      }
    }
    if (!mounted) return;
    stage = Stage.otp;
    rejected = 0;
    sent();
  }

  void sent() {
    code.clear();
    resend = DateTime.now().add(const Duration(seconds: 60));
    message =
        'Check your email for a six-digit code. It expires in five minutes.';
  }

  Future<void> confirm() async {
    final identity = await service.me();
    if (!mounted) return;
    reset();
    id.clear();
    user = identity;
  }

  Future<void> submit() async {
    switch (stage) {
      case Stage.login:
        await start();
      case Stage.otp:
        if (code.text.length != 6) {
          throw const AuthFailure('Enter all six digits.');
        }
        final value = code.text;
        code.clear();
        await service.verify(value);
        if (!mounted) return;
        stage = Stage.confirm;
        await confirm();
      case Stage.confirm:
        await confirm();
    }
  }

  void open(Widget screen) {
    password.clear();
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    if (user != null) {
      return SessionGate(
        service: service,
        identity: user,
        onExit: () => setState(reset),
        child: const SizedBox.shrink(),
      );
    }

    final enabled = !busy && left(retry) == 0;
    final login = stage == Stage.login;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: const AuthHeader(back: true),
        body: AuthFormSurface(
          patterned: true,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (login) ...[
                  const AuthBanner(
                    title: 'Welcome back',
                    subtitle: 'Sign in with your Dormora account.',
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: id,
                    enabled: !busy,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Username or email',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: password,
                    enabled: !busy,
                    obscureText: hidden,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: hidden ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() => hidden = !hidden),
                        icon: Icon(
                          hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: busy ? null : () => open(const Recovery()),
                      child: const Text('Forgot password?'),
                    ),
                  ),
                  const AuthHint(
                    'Complete Google reCAPTCHA on the next screen.',
                  ),
                  if (rejected > 0)
                    AuthHint('Rejected credentials: $rejected', error: true),
                ] else ...[
                  AuthStatusHeader(
                    stage == Stage.otp
                        ? 'Verify your email'
                        : 'Confirm your session',
                    icon: stage == Stage.otp
                        ? Icons.mark_email_unread_outlined
                        : Icons.shield_outlined,
                  ),
                  const SizedBox(height: 18),
                  if (stage == Stage.otp)
                    OtpInput(controller: code, enabled: !busy),
                ],
                if (message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Semantics(
                      liveRegion: true,
                      child: AuthHint(
                        message,
                        error: messageIsError,
                        icon: Icons.info_outline,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: enabled ? () => run(submit) : null,
                  child: AuthActionLabel(
                    left(retry) > 0
                        ? 'Retry in ${left(retry)}s'
                        : switch (stage) {
                            Stage.login => 'Log In',
                            Stage.otp => 'Verify code',
                            Stage.confirm => 'Retry confirmation',
                          },
                    busy: busy,
                  ),
                ),
                if (stage == Stage.otp) ...[
                  ResendCodeButton(
                    seconds: left(resend),
                    onPressed: enabled && left(resend) == 0
                        ? () => run(() async {
                            await service.request('login/resend-otp');
                            if (mounted) sent();
                          })
                        : null,
                  ),
                  TextButton(
                    onPressed: busy ? null : () => setState(reset),
                    child: const Text('Restart login'),
                  ),
                ],
                if (login) ...[
                  TextButton(
                    onPressed: busy ? null : () => open(const Registration()),
                    child: const Text('Create Account'),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant,
                    ),
                    icon: const Icon(Icons.dns_outlined, size: 18),
                    onPressed: enabled
                        ? () => run(() async {
                            final result = await service.api.check();
                            if (mounted) {
                              messageIsError = ![
                                ConnectionResult.ready,
                                ConnectionResult.browserReady,
                              ].contains(result);
                              message = !messageIsError
                                  ? 'Connected to Dormora.'
                                  : 'Connection check failed. Check the local server.';
                            }
                          })
                        : null,
                    label: const Text('Check connection'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
