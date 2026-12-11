import 'package:flutter/foundation.dart';

/// Phase timings for one biometric login (Section 4 instrumentation):
/// init (device capability), prompt (OS biometric dialog), keystore (secure
/// storage reads/writes) and backend (session renewal round trip).
class BiometricTimings {
  final Stopwatch _total = Stopwatch()..start();
  final Map<String, int> phases = {};

  /// Times [run] and records it under [phase] (accumulates repeats).
  Future<T> measure<T>(String phase, Future<T> Function() run) async {
    final sw = Stopwatch()..start();
    try {
      return await run();
    } finally {
      phases[phase] = (phases[phase] ?? 0) + sw.elapsedMilliseconds;
    }
  }

  int get totalMs => _total.elapsedMilliseconds;

  String summary({String outcome = 'ok'}) {
    final parts = [for (final p in const ['init', 'prompt', 'keystore', 'backend']) if (phases.containsKey(p)) '$p=${phases[p]}ms'];
    return '[BiometricTiming] $outcome ${parts.join(' ')} total=${totalMs}ms';
  }

  /// The last completed login's timings (for diagnostics and tests).
  static BiometricTimings? last;

  void finish({String outcome = 'ok'}) {
    last = this;
    debugPrint(summary(outcome: outcome));
  }
}
