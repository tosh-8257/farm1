// Web-only file behind a conditional import; package:web migration is tracked
// separately so this stays a no-risk change.
// ignore: deprecated_member_use
import 'dart:html' as html;

String getBrowserPlatformLabel() {
  try {
    final userAgent = html.window.navigator.userAgent;
    final isAndroid = userAgent.contains('Android');
    final isChrome = userAgent.contains('Chrome') && !userAgent.contains('Chromium') && !userAgent.contains('Edg');
    final isSafari = userAgent.contains('Safari') && !userAgent.contains('Chrome') && !userAgent.contains('Chromium') && !userAgent.contains('Edg');
    final isIOS = userAgent.contains('iPhone') || userAgent.contains('iPad') || userAgent.contains('iPod');

    if (isAndroid && isChrome) return 'Android Chrome';
    if (isIOS && isSafari) return 'iOS Safari';
    return 'Desktop browser';
  } catch (_) {
    return 'Web browser';
  }
}

String getBrowserHostname() {
  try {
    final hostname = html.window.location.hostname ?? '';
    return hostname.isEmpty ? 'unknown' : hostname;
  } catch (_) {
    return 'unknown';
  }
}
