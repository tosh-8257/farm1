import 'dart:async';

import 'package:flutter/foundation.dart';

import '/backend/services/api_service.dart';
import 'call_vad.dart';

/// One recorded user turn.
class CallClip {
  const CallClip(this.bytes, {required this.filename, required this.mimeType});
  final Uint8List bytes;
  final String filename;
  final String mimeType;
}

/// What Mkulima heard and said for one turn.
class CallTurnResult {
  const CallTurnResult({
    required this.transcript,
    this.reply = '',
    this.language,
    this.conversationId,
    this.actions = const [],
  });
  final String transcript;
  final String reply;
  final String? language;
  final String? conversationId;

  /// Payments or bookings Mkulima prepared. They only go through after the
  /// user confirms each one on screen with their PIN or biometrics.
  final List<Map<String, dynamic>> actions;
}

/// Thrown when the user says something that looks like their PIN.
class CallSpokenSecret implements Exception {
  const CallSpokenSecret();
  @override
  String toString() => 'Please do not say your PIN. Money is only sent after you confirm on screen.';
}

abstract class CallMic {
  Future<bool> ensurePermission();
  Future<void> start();
  Future<CallClip?> stop();
  Future<void> cancel();

  /// Microphone loudness in dBFS, about every 100 ms while recording.
  Stream<double> get levels;
  Future<void> dispose();
}

abstract class CallBrain {
  Future<CallTurnResult> turn(CallClip clip, {String? conversationId, String? language});
}

abstract class CallVoice {
  /// Completes when the reply finished playing or [stop] was called.
  Future<void> speak(String text, {String? language});
  Future<void> stop();
  Future<void> setSpeaker(bool on);

  /// True when [setSpeaker] really switches between earpiece and speaker.
  bool get canSwitchSpeaker;
  Future<void> dispose();
}

enum CallPhase { connecting, listening, hearing, thinking, speaking, reconnecting, onHold, ended }

class CallLine {
  const CallLine(this.fromUser, this.text);
  final bool fromUser;
  final String text;
}

/// Runs a hands-off, two-way voice call with Mkulima:
/// listen -> detect end of speech -> send -> speak reply -> listen again,
/// with barge-in (talking over Mkulima stops it) and network retries.
class CallEngine extends ChangeNotifier {
  CallEngine({
    required this.mic,
    required this.brain,
    required this.voice,
    CallVad? vad,
    this.conversationId,
    this.greeting = 'Habari! Mkulima here. How can I help you today?',
    DateTime Function()? clock,
    this.retryDelay = const Duration(seconds: 1),
    this.maxHold = const Duration(minutes: 2),
    this.silenceRestart = const Duration(seconds: 12),
    this.minClipBytes = 1200,
  }) : vad = vad ?? CallVad(),
       _now = clock ?? DateTime.now;

  final CallMic mic;
  final CallBrain brain;
  final CallVoice voice;
  final CallVad vad;
  final String? greeting;
  final DateTime Function() _now;
  final Duration retryDelay;
  final Duration maxHold;
  final Duration silenceRestart;
  final int minClipBytes;

  String? conversationId;
  String? language;
  CallPhase _phase = CallPhase.connecting;
  CallPhase get phase => _phase;
  bool muted = false;
  bool speaker = true;
  double level = 0;
  DateTime? startedAt;
  String? endReason;
  bool permissionDenied = false;
  final List<CallLine> lines = [];
  final List<Map<String, dynamic>> actions = [];

  StreamSubscription<double>? _levels;
  int _epoch = 0;
  int _failures = 0;
  DateTime? _clipStarted;
  DateTime? _holdSince;
  bool _disposed = false;
  bool _recording = false;

  bool get ended => _phase == CallPhase.ended;

  Duration get elapsed => startedAt == null ? Duration.zero : _now().difference(startedAt!);

  void _set(CallPhase p) {
    if (_disposed) return;
    _phase = p;
    notifyListeners();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> start() async {
    final epoch = _epoch;
    _set(CallPhase.connecting);
    bool ok;
    try {
      ok = await mic.ensurePermission();
    } catch (_) {
      ok = false;
    }
    if (epoch != _epoch || ended) return;
    if (!ok) {
      permissionDenied = true;
      await end(reason: 'Mkulima needs the microphone for calls. Allow it in settings and call again.');
      return;
    }
    _levels = mic.levels.listen(_onLevel, onError: (_) {});
    startedAt = _now();
    await voice.setSpeaker(speaker).catchError((_) {});
    final hello = greeting;
    if (hello != null && hello.isNotEmpty) {
      lines.add(CallLine(false, hello));
      await _say(hello, epoch);
    } else {
      await _listen(epoch);
    }
  }

  Future<void> _startMic() async {
    if (muted || ended || _phase == CallPhase.onHold) return;
    try {
      await mic.start();
      _recording = true;
      _clipStarted = _now();
    } catch (_) {
      _recording = false;
    }
  }

  Future<void> _restartMic() async {
    if (_recording) {
      _recording = false;
      await mic.cancel().catchError((_) {});
    }
    await _startMic();
  }

  Future<void> _listen(int epoch) async {
    if (epoch != _epoch || ended) return;
    vad.reset();
    _set(CallPhase.listening);
    await _restartMic();
  }

  void _onLevel(double db) {
    if (_disposed || ended || muted || !_recording) return;
    final now = _now();
    level = CallVad.level(db);
    final p = _phase;
    if (p != CallPhase.listening && p != CallPhase.hearing && p != CallPhase.speaking) {
      _notify();
      return;
    }
    final e = vad.add(db, now, assistantSpeaking: p == CallPhase.speaking);
    switch (e) {
      case VadEvent.speechStart:
        if (p == CallPhase.listening) _set(CallPhase.hearing);
      case VadEvent.bargeIn:
        unawaited(_bargeIn());
      case VadEvent.speechEnd:
        if (p == CallPhase.hearing) unawaited(_finishTurn(_epoch));
      case VadEvent.none:
        // Drop long silences so uploads stay small and fast.
        if (p == CallPhase.listening && _clipStarted != null && now.difference(_clipStarted!) >= silenceRestart) {
          unawaited(_restartMic());
        }
        _notify();
    }
  }

  /// The user talked over Mkulima: stop speaking and start hearing them.
  Future<void> _bargeIn() async {
    if (_phase != CallPhase.speaking) return;
    _epoch++; // drop the rest of the spoken reply
    _set(CallPhase.hearing);
    await voice.stop().catchError((_) {});
    // Start a fresh clip so Mkulima's own voice is not sent back.
    await _restartMic();
  }

  Future<void> _finishTurn(int epoch) async {
    if (epoch != _epoch || _phase != CallPhase.hearing) return;
    _set(CallPhase.thinking);
    CallClip? clip;
    try {
      _recording = false;
      clip = await mic.stop();
    } catch (_) {
      clip = null;
    }
    if (epoch != _epoch || ended) return;
    if (clip == null || clip.bytes.length < minClipBytes) {
      await _listen(epoch);
      return;
    }
    await _send(clip, epoch);
  }

  Future<void> _send(CallClip clip, int epoch) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final r = await brain.turn(clip, conversationId: conversationId, language: language);
        if (epoch != _epoch || ended) return;
        _failures = 0;
        await _handle(r, epoch);
        return;
      } on CallSpokenSecret catch (e) {
        if (epoch != _epoch || ended) return;
        lines.add(CallLine(false, e.toString()));
        await _say(e.toString(), epoch);
        return;
      } on ApiServiceException catch (e) {
        if (epoch != _epoch || ended) return;
        await _serverError(e, epoch);
        return;
      } catch (_) {
        if (epoch != _epoch || ended) return;
        if (attempt < 2) {
          _set(CallPhase.reconnecting);
          await Future<void>.delayed(retryDelay * (attempt + 1));
          if (epoch != _epoch || ended) return;
        }
      }
    }
    _failures++;
    if (_failures >= 2) {
      await end(reason: 'The call dropped. Check your connection and call Mkulima again.');
      return;
    }
    const sorry = 'Sorry, I lost you for a moment. Please say that again.';
    lines.add(const CallLine(false, sorry));
    await _say(sorry, epoch);
  }

  Future<void> _serverError(ApiServiceException e, int epoch) async {
    final code = e.statusCode;
    if (code == 402 || code == 503 || code == 401 || code == 403) {
      lines.add(CallLine(false, e.message));
      await _say(e.message, epoch, then: false);
      await end(reason: e.message);
      return;
    }
    if (code == 429 && e.message.toLowerCase().contains('daily')) {
      lines.add(CallLine(false, e.message));
      await _say(e.message, epoch, then: false);
      await end(reason: e.message);
      return;
    }
    if (code == 429) {
      const wait = 'One moment, please. Try again in a few seconds.';
      lines.add(const CallLine(false, wait));
      await _say(wait, epoch, then: false);
      await Future<void>.delayed(retryDelay * 3);
      await _listen(epoch);
      return;
    }
    final msg = e.message.isNotEmpty ? e.message : 'Sorry, I could not do that. Please try again.';
    lines.add(CallLine(false, msg));
    await _say(msg, epoch);
  }

  Future<void> _handle(CallTurnResult r, int epoch) async {
    if (r.conversationId != null && r.conversationId!.isNotEmpty) conversationId = r.conversationId;
    if (r.language != null && r.language!.isNotEmpty) language = r.language;
    final heard = r.transcript.trim();
    if (heard.isEmpty) {
      await _listen(epoch);
      return;
    }
    lines.add(CallLine(true, heard));
    if (r.actions.isNotEmpty) actions.addAll(r.actions);
    final reply = r.reply.trim();
    if (reply.isEmpty) {
      _notify();
      await _listen(epoch);
      return;
    }
    lines.add(CallLine(false, reply));
    await _say(reply, epoch);
  }

  /// Speaks while still listening, so the user can interrupt.
  Future<void> _say(String text, int epoch, {bool then = true}) async {
    if (epoch != _epoch || ended || _phase == CallPhase.onHold) return;
    vad.reset();
    _set(CallPhase.speaking);
    await _restartMic();
    try {
      await voice.speak(text, language: language);
    } catch (_) {}
    if (epoch != _epoch || ended || _phase != CallPhase.speaking) return;
    if (then) await _listen(epoch);
  }

  Future<void> toggleMute() async {
    if (ended) return;
    muted = !muted;
    if (muted) {
      vad.reset();
      level = 0;
      if (_recording) {
        _recording = false;
        await mic.cancel().catchError((_) {});
      }
      if (_phase == CallPhase.hearing) _phase = CallPhase.listening;
      _notify();
    } else {
      _notify();
      if (_phase == CallPhase.listening || _phase == CallPhase.speaking) await _restartMic();
    }
  }

  Future<void> toggleSpeaker() async {
    if (ended) return;
    speaker = !speaker;
    _notify();
    await voice.setSpeaker(speaker).catchError((_) {});
  }

  /// App went to the background: phones stop the mic there, so hold the call.
  Future<void> hold() async {
    if (ended || _phase == CallPhase.onHold || _phase == CallPhase.connecting) return;
    _epoch++;
    _holdSince = _now();
    _set(CallPhase.onHold);
    _recording = false;
    await voice.stop().catchError((_) {});
    await mic.cancel().catchError((_) {});
  }

  Future<void> resume() async {
    if (_phase != CallPhase.onHold) return;
    final since = _holdSince;
    if (since != null && _now().difference(since) > maxHold) {
      await end(reason: 'The call ended while the app was in the background.');
      return;
    }
    _phase = CallPhase.listening;
    await _listen(_epoch);
  }

  Future<void> end({String? reason}) async {
    if (ended) return;
    _epoch++;
    endReason = reason;
    _set(CallPhase.ended);
    _recording = false;
    final levels = _levels;
    _levels = null;
    unawaited(levels?.cancel());
    await voice.stop().catchError((_) {});
    await mic.cancel().catchError((_) {});
  }

  @override
  void dispose() {
    if (!ended) {
      _epoch++;
      _phase = CallPhase.ended;
      unawaited(_levels?.cancel());
      unawaited(voice.stop().catchError((_) {}));
      unawaited(mic.cancel().catchError((_) {}));
    }
    _disposed = true;
    unawaited(mic.dispose().catchError((_) {}));
    unawaited(voice.dispose().catchError((_) {}));
    super.dispose();
  }
}
