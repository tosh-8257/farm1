import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '/backend/api_requests/ai_api.dart';
import '/backend/services/api_service.dart';
import '../hands_free.dart';
import 'call_engine.dart';

/// Phone/browser microphone using the `record` package, with echo
/// cancellation and noise suppression on so Mkulima can be interrupted.
class RecordCallMic implements CallMic {
  RecordCallMic({AudioRecorder? recorder}) : _rec = recorder ?? AudioRecorder();

  final AudioRecorder _rec;
  final _levels = StreamController<double>.broadcast();
  Timer? _poll;
  bool _active = false;
  bool _polling = false;

  @override
  Stream<double> get levels => _levels.stream;

  @override
  Future<bool> ensurePermission() async {
    if (!kIsWeb) {
      final s = await Permission.microphone.request();
      if (!s.isGranted) return false;
    }
    return _rec.hasPermission();
  }

  @override
  Future<void> start() async {
    if (_active) await cancel();
    final String path;
    if (kIsWeb) {
      path = '';
    } else {
      final dir = await getTemporaryDirectory();
      path = '${dir.path}/mkulima_call_${DateTime.now().millisecondsSinceEpoch}.m4a';
    }
    await _rec.start(
      kIsWeb
          ? const RecordConfig(
              encoder: AudioEncoder.opus,
              numChannels: 1,
              echoCancel: true,
              noiseSuppress: true,
              autoGain: true,
            )
          : const RecordConfig(
              encoder: AudioEncoder.aacLc,
              numChannels: 1,
              bitRate: 48000,
              sampleRate: 16000,
              echoCancel: true,
              noiseSuppress: true,
              autoGain: true,
              androidConfig: AndroidRecordConfig(audioSource: AndroidAudioSource.voiceCommunication),
            ),
      path: path,
    );
    _active = true;
    _poll ??= Timer.periodic(const Duration(milliseconds: 100), (_) => _sample());
  }

  Future<void> _sample() async {
    if (!_active || _polling || _levels.isClosed) return;
    _polling = true;
    try {
      final a = await _rec.getAmplitude();
      if (_active && !_levels.isClosed) _levels.add(a.current);
    } catch (_) {
    } finally {
      _polling = false;
    }
  }

  @override
  Future<CallClip?> stop() async {
    if (!_active) return null;
    _active = false;
    final path = await _rec.stop();
    if (path == null || path.isEmpty) return null;
    final bytes = await XFile(path).readAsBytes();
    if (bytes.isEmpty) return null;
    return CallClip(
      bytes,
      filename: kIsWeb ? 'voice.webm' : 'voice.m4a',
      mimeType: kIsWeb ? 'audio/webm' : 'audio/mp4',
    );
  }

  @override
  Future<void> cancel() async {
    _active = false;
    try {
      if (await _rec.isRecording()) await _rec.cancel();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    _active = false;
    _poll?.cancel();
    _poll = null;
    await cancel();
    await _levels.close();
    await _rec.dispose();
  }
}

List<Map<String, dynamic>> _actions(Object? raw) => raw is List
    ? raw.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
    : const <Map<String, dynamic>>[];

String _reply(Object? message) => message is Map ? '${message['content'] ?? ''}' : '';

/// Fast path: one server trip per turn (needs MKULIMA_CALL_ENABLED on the server).
class ServerCallBrain implements CallBrain {
  const ServerCallBrain();
  @override
  Future<CallTurnResult> turn(CallClip clip, {String? conversationId, String? language}) async {
    final r = await ApiService.mkulimaCallTurn(
      bytes: clip.bytes,
      filename: clip.filename,
      mimeType: clip.mimeType,
      conversationId: conversationId,
      language: language,
    );
    final conv = r['conversation_id'];
    return CallTurnResult(
      transcript: '${r['transcript'] ?? ''}',
      reply: _reply(r['message']),
      language: r['language'] as String?,
      conversationId: conv == null ? null : '$conv',
      actions: _actions(r['pending_actions']),
    );
  }
}

/// Works with today's server: the existing speech-to-text, then Mkulima chat.
class ChatCallBrain implements CallBrain {
  const ChatCallBrain({this.callMode = false});

  /// Ask for short spoken replies (only when the server understands it).
  final bool callMode;

  @override
  Future<CallTurnResult> turn(CallClip clip, {String? conversationId, String? language}) async {
    final heard = await ApiService.transcribeVoice(bytes: clip.bytes, filename: clip.filename, mimeType: clip.mimeType);
    final text = '${heard['transcript'] ?? ''}'.trim();
    final lang = (heard['language'] as String?) ?? language;
    if (text.isEmpty) return CallTurnResult(transcript: '', language: lang, conversationId: conversationId);
    if (voiceTextLooksLikeSecret(text)) throw const CallSpokenSecret();
    final r = await AiApi.chat(text, conversationId: conversationId, language: lang, call: callMode);
    final conv = r['conversation_id'];
    return CallTurnResult(
      transcript: text,
      reply: _reply(r['message']),
      language: lang,
      conversationId: conv == null ? conversationId : '$conv',
      actions: _actions(r['pending_actions']),
    );
  }
}

/// The phone's own text-to-speech voice.
class DeviceCallVoice implements CallVoice {
  DeviceCallVoice({FlutterTts? tts}) : _tts = tts ?? FlutterTts();
  final FlutterTts _tts;
  Completer<void>? _done;

  static String localeFor(String? language) {
    final l = (language ?? '').toLowerCase();
    if (l.startsWith('sw')) return 'sw-KE';
    if (l.startsWith('so')) return 'so-SO';
    return 'en-US';
  }

  @override
  Future<void> speak(String text, {String? language}) async {
    await stop();
    final clean = text.replaceAll(RegExp(r'[*_#`>]'), '').trim();
    if (clean.isEmpty) return;
    final done = Completer<void>();
    _done = done;
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    _tts
      ..setCompletionHandler(finish)
      ..setCancelHandler(finish)
      ..setErrorHandler((_) => finish());
    try {
      await _tts.setLanguage(localeFor(language));
    } catch (_) {}
    try {
      await _tts.speak(clean);
    } catch (_) {
      finish();
    }
    // Some engines never report completion; never hang the call.
    final cap = Duration(milliseconds: 4000 + clean.length * 90);
    await done.future.timeout(cap, onTimeout: () {});
  }

  @override
  Future<void> stop() async {
    final d = _done;
    if (d != null && !d.isCompleted) d.complete();
    try {
      await _tts.stop();
    } catch (_) {}
  }

  @override
  Future<void> setSpeaker(bool on) async {}

  @override
  bool get canSwitchSpeaker => false;

  @override
  Future<void> dispose() => stop();
}

/// Natural server voice (xAI TTS through the backend). Falls back to the
/// phone's voice if the server voice is off or fails.
class ServerCallVoice implements CallVoice {
  ServerCallVoice({required this.fallback, AudioPlayer? player, Future<Uint8List> Function(String, String?)? fetch})
    : _p = player,
      _fetch = fetch ?? ((t, l) => ApiService.mkulimaSpeak(t, language: l));

  final CallVoice fallback;
  AudioPlayer? _p;
  AudioPlayer get _player => _p ??= AudioPlayer();
  final Future<Uint8List> Function(String, String?) _fetch;
  int _token = 0;
  int _failures = 0;
  Completer<void>? _done;
  StreamSubscription<void>? _complete;

  @override
  Future<void> speak(String text, {String? language}) async {
    await stop();
    final token = ++_token;
    if (_failures >= 2) return fallback.speak(text, language: language);
    Uint8List bytes;
    try {
      bytes = await _fetch(text, language);
      _failures = 0;
    } catch (_) {
      _failures++;
      if (token != _token) return;
      return fallback.speak(text, language: language);
    }
    if (token != _token) return;
    final done = Completer<void>();
    _done = done;
    await _complete?.cancel();
    _complete = _player.onPlayerComplete.listen((_) {
      if (!done.isCompleted) done.complete();
    });
    try {
      await _player.play(BytesSource(bytes, mimeType: 'audio/mpeg'));
    } catch (_) {
      if (!done.isCompleted) done.complete();
      if (token == _token) return fallback.speak(text, language: language);
      return;
    }
    await done.future.timeout(const Duration(minutes: 2), onTimeout: () {});
  }

  @override
  Future<void> stop() async {
    _token++;
    final d = _done;
    if (d != null && !d.isCompleted) d.complete();
    try {
      await _p?.stop();
    } catch (_) {}
    await fallback.stop();
  }

  @override
  bool get canSwitchSpeaker => !kIsWeb;

  @override
  Future<void> setSpeaker(bool on) async {
    if (kIsWeb) return;
    try {
      await _player.setAudioContext(
        AudioContext(
          android: AudioContextAndroid(
            isSpeakerphoneOn: on,
            audioMode: AndroidAudioMode.inCommunication,
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.voiceCommunication,
            audioFocus: AndroidAudioFocus.gainTransient,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playAndRecord,
            options: {if (on) AVAudioSessionOptions.defaultToSpeaker, AVAudioSessionOptions.allowBluetooth},
          ),
        ),
      );
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _complete?.cancel();
    final p = _p;
    if (p != null) {
      if (!kIsWeb) {
        // Give the phone back its normal audio mode.
        try {
          await p.setAudioContext(AudioContext());
        } catch (_) {}
      }
      try {
        await p.dispose();
      } catch (_) {}
    }
    await fallback.dispose();
  }
}
