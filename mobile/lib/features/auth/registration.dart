import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../core/network/api.dart';
import '../../core/network/login_api.dart';
import 'auth_layout.dart';
import 'captcha_screen.dart';
import 'login.dart';
import 'otp_input.dart';
import 'privacy.dart';
import 'registration_fields.dart';

class Registration extends StatefulWidget {
  const Registration({super.key});
  @override
  State<Registration> createState() => _RegistrationState();
}

class _RegistrationState extends State<Registration> {
  final service = LoginApi(DormoraApi());
  final code = TextEditingController();
  final form = GlobalKey<FormState>();
  final scroll = ScrollController();
  final data = <String, String>{'country': 'Philippines'};
  final visible = <String>{};
  int step = 0;
  bool pending = false;
  bool owner = false, consent = false, busy = false;
  String error = '';
  Timer? timer;
  DateTime? resend, blocked;
  int remaining(DateTime? end) => end == null
      ? 0
      : (end.difference(DateTime.now()).inMilliseconds / 1000).ceil().clamp(
          0,
          86400,
        );
  void refreshTimer() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (remaining(resend) == 0 && remaining(blocked) == 0) t.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    code.dispose();
    scroll.dispose();
    service.api.close();
    super.dispose();
  }

  void go(int next) {
    FocusScope.of(context).unfocus();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      step = next;
      error = '';
      visible.clear();
    });
  }

  Future<void> send({bool again = false}) async {
    if (busy || remaining(blocked) > 0) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      if (step == 4) {
        if (!consent) {
          throw const AuthFailure(
            'Review the notice and confirm consent first.',
          );
        }
        final token = await completeCaptcha(context);
        if (!mounted || token == null) return;
        final result = await service.request(
          'register',
          registrationBody(data, owner, consent, token),
        );
        if (!mounted) return;
        if (result['verification_required'] != true) {
          throw const AuthFailure('Registration could not be confirmed.');
        }
        data.clear();
        pending = true;
        go(5);
        resend = DateTime.now().add(const Duration(seconds: 60));
        refreshTimer();
      } else if (again) {
        final result = await service.request('registration/resend', {});
        if (!mounted) return;
        final seconds = result['resend_cooldown_seconds'];
        if (seconds is! num) {
          throw const AuthFailure('Delivery could not be confirmed.');
        }
        resend = DateTime.now().add(
          Duration(seconds: seconds.ceil().clamp(1, 900)),
        );
        code.clear();
        refreshTimer();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Use the newest email code.')),
        );
      } else {
        if (code.text.length != 6) {
          throw const AuthFailure('Enter all six digits.');
        }
        final result = await service.request('registration/verify', {
          'code': code.text,
        });
        if (!mounted) return;
        if (result['verified'] != true) {
          throw const AuthFailure('Verification could not be confirmed.');
        }
        code.clear();
        timer?.cancel();
        go(6);
      }
    } on AuthFailure catch (e) {
      if (!mounted) return;
      error = e.message;
      if (e.retry > 0) {
        blocked = DateTime.now().add(Duration(seconds: e.retry));
        refreshTimer();
      }
    } catch (_) {
      if (mounted) error = 'Unable to confirm your request. Check your inbox.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void advance() {
    if (step == 6) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const Login()),
      );
    } else if (step >= 4) {
      send();
    } else {
      final errors = form.currentState!.validateGranularly();
      if (errors.isEmpty) {
        go(step + 1);
      } else {
        Scrollable.ensureVisible(errors.first.context, alignment: 0.1);
      }
    }
  }

  Widget section(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
  Widget field(String key, String title) {
    final label = optional(key) ? '$title (optional)' : title;
    final secret =
        key.contains('password') || key.startsWith('security_answer');
    final date = key == 'birthdate' || key.endsWith('Date');
    final choices = key.startsWith('security_question')
        ? questions
        : options.containsKey(key)
        ? {for (final v in options[key]!) v: v}
        : null;
    String? validate(String? v) => validateField(key, v ?? '', data);
    void save(String? value) {
      data[key] = value ?? '';
      if (key == 'name_extension') {
        setState(() {
          if (value != 'Other') data.remove('other_extension');
        });
      }
    }

    final decoration = InputDecoration(
      labelText: label,
      errorMaxLines: 3,
      helperMaxLines: 8,
      helperText: key == 'password'
          ? 'Use 8-64 characters and at least three groups: uppercase, lowercase, numbers, symbols. Exclude your username.'
          : null,
    );
    return Padding(
      key: ValueKey(key),
      padding: const EdgeInsets.only(bottom: 18),
      child: choices != null
          ? DropdownButtonFormField<String>(
              initialValue: data[key],
              isExpanded: true,
              decoration: decoration,
              itemHeight: null,
              items: [
                if (optional(key))
                  const DropdownMenuItem(value: '', child: Text('None')),
                for (final e in choices.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: save,
              validator: validate,
            )
          : TextFormField(
              key: ValueKey(date ? data[key] : key),
              initialValue: data[key],
              onChanged: save,
              validator: validate,
              readOnly: date,
              autocorrect: false,
              enableSuggestions: !secret,
              obscureText: secret && !visible.contains(key),
              keyboardType: switch (key) {
                'email' => TextInputType.emailAddress,
                'contact_number' => TextInputType.phone,
                'zip_code' => TextInputType.number,
                'monthlyBudget' || 'expectedRent' =>
                  const TextInputType.numberWithOptions(decimal: true),
                _ => TextInputType.text,
              },
              onTap: !date
                  ? null
                  : () async {
                      final now = DateTime.now();
                      final birth = key == 'birthdate';
                      final selected = await showDatePicker(
                        context: context,
                        firstDate: birth ? DateTime(1900) : now,
                        lastDate: birth ? now : DateTime(now.year + 20),
                        initialDate:
                            DateTime.tryParse(data[key] ?? '') ??
                            (birth
                                ? DateTime(now.year - 18, now.month, now.day)
                                : now),
                      );
                      if (selected != null && mounted) {
                        setState(
                          () => data[key] = selected
                              .toIso8601String()
                              .split('T')
                              .first,
                        );
                      }
                    },
              decoration: decoration.copyWith(
                suffixIcon: secret
                    ? IconButton(
                        tooltip: visible.contains(key) ? 'Hide' : 'Show',
                        icon: Icon(
                          visible.contains(key)
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () => setState(() {
                          if (!visible.add(key)) visible.remove(key);
                        }),
                      )
                    : date
                    ? optional(key) && data[key] != null
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              tooltip: 'Clear date',
                              onPressed: () => setState(() => data.remove(key)),
                            )
                          : const Icon(Icons.calendar_today_outlined)
                    : null,
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const titles = [
      'Choose your\naccount type',
      'Your profile',
      'Sign-in details',
      'Account recovery',
      'Privacy and consent',
      'Verify your email',
      'Account verified',
    ];
    final wait = remaining(blocked);
    final cooldown = remaining(resend);
    return PopScope(
      canPop: !busy && (step == 0 || step == 6),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy && step > 0) {
          if (step == 5) {
            code.clear();
            consent = false;
            data['country'] = 'Philippines';
          }
          go(step == 5 ? 0 : step - 1);
        }
      },
      child: Scaffold(
        appBar: const AuthHeader(back: true),
        body: AuthFormSurface(
          patterned: true,
          child: SingleChildScrollView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (step < 5) ...[
                    AuthBanner(title: titles[step], image: 'register-room.png'),
                    const SizedBox(height: 16),
                    AuthStepIndicator(step: step + 1, total: 5),
                  ] else
                    AuthStatusHeader(
                      titles[step],
                      icon: step == 5
                          ? Icons.mark_email_unread_outlined
                          : Icons.check_circle_outline,
                    ),
                  const SizedBox(height: 18),
                  if (step == 0) ...[
                    for (final role in [false, true])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: owner == role
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context)
                                        .colorScheme
                                        .outlineVariant,
                            ),
                          ),
                          selected: owner == role,
                          selectedTileColor: Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: .08),
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: .1),
                            child: Icon(
                              role ? Icons.apartment : Icons.key_outlined,
                              size: 20,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          titleTextStyle: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                          title: Text(role ? 'Property Owner' : 'Renter'),
                          subtitle: Text(
                            role
                                ? 'Manage listings and tenants'
                                : 'Find a room and track rent',
                          ),
                          trailing: Icon(
                            owner == role
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                          ),
                          onTap: () => setState(() => owner = role),
                        ),
                      ),
                    const AuthNoticeCard(
                      title: 'Local testing only',
                      message: 'Use fictional details and an inbox you control. Registration stores data and sends real email.',
                    ),
                    if (kIsWeb || pending)
                      TextButton(
                        onPressed: () => go(5),
                        child: const Text('Already have a code? Verify email'),
                      ),
                  ] else if (step == 1) ...[
                    for (final e in profile.entries) ...[
                      if (e.key == "id_number") section("Personal details"),
                      if (e.key == "street") section("Address and contact"),
                      if (e.key != 'other_extension' ||
                          data['name_extension'] == 'Other')
                        field(e.key, e.value),
                    ],
                    section(owner ? 'Property details' : 'Rental preferences'),
                    for (final e
                        in (owner ? ownerFields : renterFields).entries)
                      field(e.key, e.value),
                  ] else if (step == 2) ...[
                    for (final e in credentials.entries) field(e.key, e.value),
                  ] else if (step == 3) ...[
                    for (int i = 1; i <= 3; i++) ...[
                      field('security_question_$i', 'Question $i'),
                      field('security_answer_$i', 'Answer $i'),
                    ],
                  ] else if (step == 4) ...[
                    const AuthNoticeCard(
                      title: 'Development draft',
                      message: 'Use fictional information for local testing. Consent is recorded when you register.',
                    ),
                    TextButton.icon(
                      onPressed: busy ? null : () => openPrivacy(context),
                      icon: const Icon(Icons.shield_outlined),
                      label: const Text('Read the Privacy Notice'),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: consent,
                      onChanged: busy
                          ? null
                          : (v) => setState(() => consent = v == true),
                      title: const Text(
                        'I have read the Privacy Notice and agree to the collection and processing of my personal data in accordance with the Data Privacy Act of 2012 (RA 10173).',
                      ),
                    ),
                    Offstage(
                      child: TextFormField(
                        enabled: !busy,
                        decoration: const InputDecoration(labelText: 'Website'),
                        onChanged: (v) => data['website'] = v,
                      ),
                    ),
                    const AuthHint(
                      'Complete CAPTCHA next. We will send a six-digit code to your email.',
                    ),
                  ] else if (step == 5) ...[
                    const AuthHint(
                      'Enter the latest code within three minutes. Stay on this screen while checking your email.',
                      icon: Icons.schedule,
                    ),
                    const SizedBox(height: 20),
                    OtpInput(controller: code, enabled: !busy),
                    ResendCodeButton(
                      seconds: cooldown,
                      onPressed: busy || cooldown > 0 || wait > 0
                          ? null
                          : () => send(again: true),
                    ),
                  ] else
                    const Text('Your email is verified. Log in to continue.'),
                  if (error.isNotEmpty)
                    Semantics(
                      liveRegion: true,
                      child: AuthHint(error, error: true),
                    ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed:
                        busy ||
                            (step >= 4 && wait > 0) ||
                            (step == 4 && !consent)
                        ? null
                        : advance,
                    child: AuthActionLabel(
                      step >= 4 && wait > 0
                          ? 'Retry in ${wait}s'
                          : switch (step) {
                              4 => 'Create account',
                              5 => 'Verify code',
                              6 => 'Log In',
                              _ => 'Continue',
                            },
                      busy: busy,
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
