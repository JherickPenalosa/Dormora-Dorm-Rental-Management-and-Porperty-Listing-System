import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/network/api.dart';
import '../../core/network/login_api.dart';
import 'auth_layout.dart';
import 'captcha_screen.dart';
import 'otp_input.dart';

class Recovery extends StatefulWidget {
  const Recovery({
    super.key,
    this.api,
    this.now = DateTime.now,
    this.challenge = completeCaptcha,
  });
  final DormoraApi? api;
  final DateTime Function() now;
  final Future<String?> Function(BuildContext) challenge;
  @override
  State<Recovery> createState() => _RecoveryState();
}

class _RecoveryState extends State<Recovery> {
  late final service = LoginApi(widget.api ?? DormoraApi());
  final first = TextEditingController(), second = TextEditingController();
  final questions = <int, String>{};
  int? question;
  int step = 0;
  bool busy = false;
  final shown = <int>{};
  String error = '', notice = '';
  Timer? timer;
  DateTime? resend, blocked;
  int left(DateTime? until) => until == null
      ? 0
      : (until.difference(widget.now()).inMilliseconds / 1000).ceil().clamp(
          0,
          86400,
        );
  void tick() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (left(resend) == 0 && left(blocked) == 0) t.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    service.api.close();
    first.dispose();
    second.dispose();
    super.dispose();
  }

  void move(int next) {
    FocusScope.of(context).unfocus();
    first.clear();
    second.clear();
    setState(() {
      step = next;
      question = null;
      if (next != 1) questions.clear();
      shown.clear();
      error = '';
      notice = '';
      if (next != 2) resend = null;
    });
  }

  Future<void> submit({bool again = false}) async {
    if (busy || left(blocked) > 0 || (again && left(resend) > 0)) return;
    setState(() {
      busy = true;
      error = '';
      notice = '';
    });
    try {
      final value = first.text;
      final confirm = second.text;
      String action;
      Map<String, dynamic>? payload;
      switch (step) {
        case 0:
          if (!RegExp(r'^[A-Za-z][A-Za-z0-9]{0,254}$').hasMatch(value.trim())) {
            throw const AuthFailure(
              'Enter your registered username using letters and numbers.',
            );
          }
          final token = await widget.challenge(context);
          if (!mounted || token == null || token.isEmpty) return;
          action = 'identify';
          payload = {'username': value.trim(), 'captcha_token': token};
        case 1:
          if (!questions.containsKey(question)) {
            throw const AuthFailure('Choose a security question.');
          }
          if (value.trim().isEmpty || value != confirm) {
            throw const AuthFailure('Enter the same answer twice.');
          }
          action = 'answer';
          payload = {
            'question_id': question,
            'answer': value,
            'confirm_answer': confirm,
          };
        case 2:
          action = again ? 'resend-otp' : 'verify-otp';
          if (!again) {
            if (!RegExp(r'^[0-9]{6}$').hasMatch(value)) {
              throw const AuthFailure('Enter all six digits.');
            }
            payload = {'otp': value};
          }
        case 3:
          if (value.length < 10 ||
              value.length > 64 ||
              RegExp(r'[\x00-\x1f\x7f]').hasMatch(value) ||
              ![
                r'[A-Z]',
                r'[a-z]',
                r'[0-9]',
                r'[^a-zA-Z0-9]',
              ].every((p) => RegExp(p).hasMatch(value))) {
            throw const AuthFailure('Check the password requirements.');
          }
          if (value != confirm) {
            throw const AuthFailure('Passwords must match.');
          }
          action = 'reset';
          payload = {'new_password': value, 'confirm_password': confirm};
        default:
          return;
      }
      final body = await service.request('password-recovery/$action', payload);
      if (!mounted) return;
      const invalid = AuthFailure(
        'Unexpected recovery response. Start over or check the server.',
      );
      if (step == 0) {
        final list = body['questions'];
        if (list is! List || list.isEmpty || list.length > 8) throw invalid;
        questions.clear();
        for (final q in list) {
          if (q is! Map) throw invalid;
          final id = q['question_id'], text = q['question_text'];
          if (id is! int ||
              id < 1 ||
              id > 8 ||
              questions.containsKey(id) ||
              text is! String ||
              text.trim().isEmpty) {
            throw invalid;
          }
          questions[id] = text;
        }
      } else if (body['message'] is! String) {
        throw invalid;
      }
      move(again ? 2 : step + 1);
      if (step == 2) {
        resend = widget.now().add(const Duration(minutes: 1));
        notice = again ? 'Check your inbox for the latest code.' : 'If eligible, you will receive an email code. Check your spam folder too.';
        tick();
      }
    } on AuthFailure catch (e) {
      if (!mounted) return;
      error = e.message;
      if (e.retry > 0) {
        final until = widget.now().add(Duration(seconds: e.retry));
        if (again) {
          resend = until;
        } else {
          blocked = until;
        }
        tick();
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(String label, int i, {bool secret = true}) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: TextField(
      key: ValueKey('$step-$i'),
      controller: i == 0 ? first : second,
      enabled: !busy,
      autocorrect: false,
      enableSuggestions: false,
      obscureText: secret && !shown.contains(i),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(
          !secret
              ? Icons.person_outline
              : step == 1
              ? Icons.key_outlined
              : Icons.lock_outline,
        ),
        suffixIcon: secret
            ? IconButton(
                tooltip: shown.contains(i) ? 'Hide' : 'Show',
                onPressed: () => setState(() {
                  if (!shown.add(i)) shown.remove(i);
                }),
                icon: Icon(
                  shown.contains(i)
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              )
            : null,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final title = const [
      'Forgot your password?',
      'Security question',
      'Verify your email',
      'New password',
      'Password reset',
    ][step];
    final wait = left(blocked);
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: const AuthHeader(back: true),
        body: AuthFormSurface(
          patterned: true,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (step == 2 || step == 4)
                  AuthStatusHeader(
                    title,
                    icon: step == 2
                        ? Icons.mark_email_unread_outlined
                        : Icons.check_circle_outline,
                  )
                else
                  AuthBanner(title: title, image: 'recovery-workspace.png'),
                const SizedBox(height: 16),
                if (step < 4) ...[
                  AuthStepIndicator(step: step + 1, total: 4),
                  const SizedBox(height: 16),
                ],
                if (step == 0)
                  const AuthHint(
                    'Enter your registered username. Complete Google reCAPTCHA on the next screen.',
                  )
                else
                  Text(
                    const [
                      '',
                      'Choose one of the three questions you answered at registration.',
                      'Enter the six-digit code from your latest email.',
                      'Use 10–64 characters with uppercase and lowercase letters, a number and a symbol.',
                      'Your previous sessions have ended. Sign in with your new password.',
                    ][step],
                    style: const TextStyle(height: 1.5),
                  ),
                if (step == 0) field('Username', 0, secret: false),
                if (step == 1) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    itemHeight: null,
                    decoration: const InputDecoration(
                      labelText: 'Security question',
                    ),
                    items: [
                      for (final q in questions.entries)
                        DropdownMenuItem(value: q.key, child: Text(q.value)),
                    ],
                    onChanged: busy
                        ? null
                        : (v) {
                            question = v;
                            first.clear();
                            second.clear();
                          },
                  ),
                  field('Answer', 0),
                  field('Confirm answer', 1),
                ],
                if (step == 2) ...[
                  const SizedBox(height: 16),
                  OtpInput(controller: first, enabled: !busy),
                  ResendCodeButton(
                    seconds: left(resend),
                    onPressed: busy || left(resend) > 0 || wait > 0
                        ? null
                        : () => submit(again: true),
                  ),
                ],
                if (step == 3) ...[
                  field('New password', 0),
                  field('Confirm password', 1),
                ],
                if (error.isNotEmpty || notice.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: AuthHint(
                        error.isEmpty ? notice : error,
                        error: error.isNotEmpty,
                        icon: Icons.info_outline,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: busy || wait > 0
                      ? null
                      : step == 4
                      ? () => Navigator.pop(context)
                      : () => submit(),
                  child: AuthActionLabel(
                    busy: busy,
                    wait > 0
                        ? 'Retry in ${wait}s'
                        : const [
                            'Continue',
                            'Send email code',
                            'Verify code',
                            'Reset password',
                            'Back to login',
                          ][step],
                  ),
                ),
                if (step > 0 && step < 4)
                  TextButton(
                    onPressed: busy ? null : () => move(0),
                    child: const Text('Start over'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
