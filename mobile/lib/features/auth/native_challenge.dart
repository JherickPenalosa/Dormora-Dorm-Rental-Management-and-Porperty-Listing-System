import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'challenge.dart';

class Challenge extends StatefulWidget {
  const Challenge({super.key, required this.dark});
  final bool dark;
  @override
  State<Challenge> createState() => _ChallengeState();
}

class _ChallengeState extends State<Challenge> {
  late final controller = WebViewController();
  bool finished = false;
  @override
  void initState() {
    super.initState();
    start();
  }

  void finish(String token) {
    if (mounted && !finished && ModalRoute.of(context)?.isCurrent == true) {
      finished = true;
      Navigator.pop(context, token);
    }
  }

  Future<void> start() async {
    try {
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.addJavaScriptChannel(
        'DormoraCaptcha',
        onMessageReceived: (m) => finish(m.message),
      );
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (r) =>
              r.isMainFrame && !r.url.startsWith('http://localhost:5173/')
              ? NavigationDecision.prevent
              : NavigationDecision.navigate,
        ),
      );
      await controller.loadHtmlString(
        challengeHtml(false, dark: widget.dark),
        baseUrl: 'http://localhost:5173/',
      );
    } catch (_) {
      finish('');
    }
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: controller);
}
