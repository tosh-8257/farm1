import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '/core/app_config.dart';

/// Wakes the backend while the user is still touching the fingerprint sensor.
///
/// The backend runs on a Render instance that sleeps after idle time and
/// takes about a minute to start again (measured: 76 s for the first
/// /health call, then about 0.2 s). Starting this request before the
/// biometric prompt overlaps that start-up with the prompt instead of
/// adding it afterwards. Calls within [window] share one request.
class BackendWarmup {
  BackendWarmup._();

  static http.Client client = http.Client();
  static Duration window = const Duration(seconds: 60);
  static Future<bool>? _inFlight;
  static DateTime? _lastOk;

  static bool get recentlyWarm {
    final t = _lastOk;
    return t != null && DateTime.now().difference(t) < window;
  }

  /// Fire-and-forget safe. Never throws.
  static Future<bool> wake() {
    if (recentlyWarm) return Future.value(true);
    return _inFlight ??= _ping().whenComplete(() => _inFlight = null);
  }

  static Future<bool> _ping() async {
    final sw = Stopwatch()..start();
    try {
      final res = await client
          .get(Uri.parse('${AppConfig.baseUrl}/health'))
          .timeout(const Duration(seconds: 90));
      final ok = res.statusCode == 200;
      if (ok) _lastOk = DateTime.now();
      debugPrint('[Warmup] /health ${res.statusCode} in ${sw.elapsedMilliseconds} ms');
      return ok;
    } catch (e) {
      debugPrint('[Warmup] /health failed after ${sw.elapsedMilliseconds} ms: $e');
      return false;
    }
  }

  @visibleForTesting
  static void reset() {
    _inFlight = null;
    _lastOk = null;
  }
}
