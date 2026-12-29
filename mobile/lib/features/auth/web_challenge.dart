import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import 'challenge.dart';

class Challenge extends StatefulWidget {
  const Challenge({super.key, required this.dark});
  final bool dark;
  @override
  State<Challenge> createState() => _ChallengeState();
}

class _ChallengeState extends State<Challenge> {
  web.HTMLIFrameElement? frame;
  late final listener = ((web.MessageEvent event) {
    if (frame != null &&
        event.origin == web.window.location.origin &&
        event.source == frame!.contentWindow &&
        event.data.typeofEquals('string') &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context, (event.data as JSString).toDart);
    }
  }).toJS;
  @override
  void initState() {
    super.initState();
    web.window.addEventListener('message', listener);
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      frame = element as web.HTMLIFrameElement;
      frame!
        ..style.border = '0'
        ..title = 'Google reCAPTCHA'
        ..srcdoc = challengeHtml(true, dark: widget.dark).toJS;
    },
  );
}
