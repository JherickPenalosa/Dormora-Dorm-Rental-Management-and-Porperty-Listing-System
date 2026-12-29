const siteKey = String.fromEnvironment('DORMORA_SITE_KEY');
String challengeHtml(bool browser, {required bool dark}) {
  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(siteKey)) {
    throw StateError('Missing site key');
  }
  final send = browser
      ? "parent.postMessage(value,location.origin === 'null' ? 'http://localhost:5173' : location.origin)"
      : "DormoraCaptcha.postMessage(value)";
  return '''<!doctype html><html><head><meta name="viewport" content="width=device-width, initial-scale=1">
 <style>body{margin:0;padding:18px 0;background:${dark ? '#101716' : '#f8fbfa'}}.g-recaptcha{width:304px;margin:auto}</style>
 <script>function done(value){$send}function failed(){done('')}</script>
 <script src="https://www.google.com/recaptcha/api.js" async defer onerror="failed()"></script></head>
 <body><div class="g-recaptcha" data-theme="${dark ? 'dark' : 'light'}" data-sitekey="$siteKey" data-callback="done" data-error-callback="failed" data-expired-callback="failed"></div></body></html>''';
}
