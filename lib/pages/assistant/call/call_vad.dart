/// Voice activity detection and turn-taking for Call Mkulima.
///
/// Fed with microphone levels in dBFS (about every 100 ms). It learns the room
/// noise, decides when the user starts and stops talking, and spots the user
/// talking over Mkulima (barge-in). Pure Dart so it can be unit tested.
enum VadEvent { none, speechStart, speechEnd, bargeIn }

class CallVad {
  CallVad({
    this.minSpeech = const Duration(milliseconds: 250),
    this.endSilence = const Duration(milliseconds: 900),
    this.bargeInHold = const Duration(milliseconds: 400),
    this.maxUtterance = const Duration(seconds: 25),
    this.margin = 12,
    this.bargeMargin = 20,
    this.speechFloor = -45,
    this.bargeFloor = -32,
  });

  final Duration minSpeech;
  final Duration endSilence;
  final Duration bargeInHold;
  final Duration maxUtterance;

  /// dB above the noise floor that counts as speech.
  final double margin;

  /// Higher bar while Mkulima talks, so its own voice (echo) is not a barge-in.
  final double bargeMargin;
  final double speechFloor;
  final double bargeFloor;

  double _noise = -55;
  bool _inSpeech = false;
  DateTime? _aboveSince;
  DateTime? _lastVoice;
  DateTime? _speechStart;

  bool get inSpeech => _inSpeech;
  double get noiseFloor => _noise;

  /// Clears any half-heard utterance (the noise estimate is kept).
  void reset() {
    _inSpeech = false;
    _aboveSince = null;
    _lastVoice = null;
    _speechStart = null;
  }

  /// Normalised 0..1 loudness for the UI.
  static double level(double db) {
    final v = db.isFinite ? db : -100.0;
    return ((v + 60) / 60).clamp(0.0, 1.0);
  }

  VadEvent add(double db, DateTime now, {bool assistantSpeaking = false}) {
    final v = db.isFinite ? db.clamp(-100.0, 0.0) : -100.0;
    final threshold = assistantSpeaking
        ? (_noise + bargeMargin) < bargeFloor
              ? bargeFloor
              : _noise + bargeMargin
        : (_noise + margin) < speechFloor
        ? speechFloor
        : _noise + margin;
    final loud = v > threshold;

    // Learn the room only from quiet moments while nobody is talking.
    if (!_inSpeech && !loud && !assistantSpeaking) {
      _noise = v < _noise ? _noise * 0.7 + v * 0.3 : _noise * 0.95 + v * 0.05;
      _noise = _noise.clamp(-80.0, -25.0);
    }

    if (loud) {
      _aboveSince ??= now;
      _lastVoice = now;
      if (!_inSpeech) {
        final hold = assistantSpeaking ? bargeInHold : minSpeech;
        if (now.difference(_aboveSince!) >= hold) {
          _inSpeech = true;
          _speechStart = _aboveSince;
          return assistantSpeaking ? VadEvent.bargeIn : VadEvent.speechStart;
        }
      }
    } else {
      _aboveSince = null;
    }

    if (_inSpeech) {
      final quietFor = now.difference(_lastVoice ?? now);
      final talkedFor = now.difference(_speechStart ?? now);
      if (quietFor >= endSilence || talkedFor >= maxUtterance) {
        reset();
        return VadEvent.speechEnd;
      }
    }
    return VadEvent.none;
  }
}
