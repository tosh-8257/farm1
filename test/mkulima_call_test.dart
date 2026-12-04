import 'dart:async';
import 'dart:convert';

import 'package:farm/app_state.dart';
import 'package:farm/backend/services/api_service.dart';
import 'package:farm/pages/assistant/assistant_pages.dart';
import 'package:farm/pages/assistant/call/call_engine.dart';
import 'package:farm/pages/assistant/call/call_platform.dart';
import 'package:farm/pages/assistant/call/call_vad.dart';
import 'package:farm/pages/assistant/call/mkulima_call_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeClock {
  DateTime now = DateTime(2026, 12, 4, 16);
  DateTime call() => now;
  void advance(int ms) => now = now.add(Duration(milliseconds: ms));
}

class FakeMic implements CallMic {
  FakeMic({this.allow = true});
  bool allow;
  final _c = StreamController<double>.broadcast(sync: true);
  int starts = 0;
  int stops = 0;
  int cancels = 0;
  bool recording = false;
  @override
  Stream<double> get levels => _c.stream;
  @override
  Future<bool> ensurePermission() async => allow;
  @override
  Future<void> start() async {
    starts++;
    recording = true;
  }

  @override
  Future<CallClip?> stop() async {
    stops++;
    recording = false;
    return CallClip(Uint8List(4000), filename: 'voice.m4a', mimeType: 'audio/mp4');
  }

  @override
  Future<void> cancel() async {
    cancels++;
    recording = false;
  }

  @override
  Future<void> dispose() async => _c.close();
  void level(double db) => _c.add(db);
}

class FakeVoice implements CallVoice {
  final said = <String>[];
  int stops = 0;
  bool speaker = true;
  Completer<void>? playing;
  bool hold = false; // keep "speaking" until stop()
  @override
  Future<void> speak(String text, {String? language}) async {
    said.add(text);
    if (!hold) return;
    final c = Completer<void>();
    playing = c;
    await c.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    final p = playing;
    if (p != null && !p.isCompleted) p.complete();
  }

  @override
  Future<void> setSpeaker(bool on) async => speaker = on;
  @override
  bool get canSwitchSpeaker => true;
  @override
  Future<void> dispose() async {}
}

class FakeBrain implements CallBrain {
  final results = <Object>[]; // CallTurnResult or an exception to throw
  final seen = <String?>[];
  @override
  Future<CallTurnResult> turn(CallClip clip, {String? conversationId, String? language}) async {
    seen.add(conversationId);
    final next = results.isEmpty ? const CallTurnResult(transcript: '') : results.removeAt(0);
    if (next is CallTurnResult) return next;
    throw next;
  }
}

Future<void> settle() => pumpEventQueue(times: 30);

/// Talks for [ms] at -20 dBFS then stays quiet for [quiet] ms (100 ms ticks).
Future<void> talk(FakeMic mic, FakeClock clock, {int ms = 1200, int quiet = 1100, double db = -20}) async {
  for (var t = 0; t < ms; t += 100) {
    clock.advance(100);
    mic.level(db);
    await settle();
  }
  for (var t = 0; t < quiet; t += 100) {
    clock.advance(100);
    mic.level(-70);
    await settle();
  }
}

CallEngine engine(FakeMic mic, FakeBrain brain, FakeVoice voice, FakeClock clock, {String? greeting}) =>
    CallEngine(mic: mic, brain: brain, voice: voice, greeting: greeting, clock: clock.call, retryDelay: Duration.zero);

void main() {
  group('CallVad', () {
    test('starts after sustained speech and ends after a pause', () {
      final c = FakeClock();
      final v = CallVad();
      for (var i = 0; i < 10; i++) {
        c.advance(100);
        expect(v.add(-65, c.now), VadEvent.none);
      }
      final events = <VadEvent>[];
      for (var i = 0; i < 6; i++) {
        c.advance(100);
        events.add(v.add(-20, c.now));
      }
      expect(events.where((e) => e == VadEvent.speechStart).length, 1);
      expect(v.inSpeech, isTrue);
      final after = <VadEvent>[];
      for (var i = 0; i < 12; i++) {
        c.advance(100);
        after.add(v.add(-68, c.now));
      }
      expect(after, contains(VadEvent.speechEnd));
      expect(v.inSpeech, isFalse);
    });

    test('ignores short clicks and quiet echo while Mkulima talks, but catches a real barge-in', () {
      final c = FakeClock();
      final v = CallVad();
      c.advance(100);
      expect(v.add(-15, c.now), VadEvent.none); // one 100 ms click
      c.advance(100);
      expect(v.add(-70, c.now), VadEvent.none);
      expect(v.inSpeech, isFalse);
      // Echo at -38 dB is under the barge-in bar.
      for (var i = 0; i < 10; i++) {
        c.advance(100);
        expect(v.add(-38, c.now, assistantSpeaking: true), VadEvent.none);
      }
      final events = <VadEvent>[];
      for (var i = 0; i < 6; i++) {
        c.advance(100);
        events.add(v.add(-18, c.now, assistantSpeaking: true));
      }
      expect(events, contains(VadEvent.bargeIn));
    });

    test('caps one utterance so a noisy room cannot hold the turn forever', () {
      final c = FakeClock();
      final v = CallVad(maxUtterance: const Duration(seconds: 2));
      final events = <VadEvent>[];
      for (var i = 0; i < 30; i++) {
        c.advance(100);
        events.add(v.add(-10, c.now));
      }
      expect(events, contains(VadEvent.speechEnd));
      expect(CallVad.level(-60), 0);
      expect(CallVad.level(0), 1);
      expect(CallVad.level(double.nan), 0);
    });
  });

  group('CallEngine', () {
    test('greets, hears a turn, shows captions, speaks the reply and listens again', () async {
      final mic = FakeMic(), voice = FakeVoice(), brain = FakeBrain(), clock = FakeClock();
      brain.results.add(
        const CallTurnResult(
          transcript: 'Salio langu ni ngapi?',
          reply: 'Salio lako ni shilingi mia tano.',
          language: 'sw',
          conversationId: 'c1',
        ),
      );
      final e = engine(mic, brain, voice, clock, greeting: 'Habari!');
      await e.start();
      await settle();
      expect(voice.said.first, 'Habari!');
      expect(e.phase, CallPhase.listening);
      expect(e.startedAt, isNotNull);
      await talk(mic, clock);
      expect(brain.seen, [null]);
      expect(e.lines.map((l) => l.text), ['Habari!', 'Salio langu ni ngapi?', 'Salio lako ni shilingi mia tano.']);
      expect(e.lines[1].fromUser, isTrue);
      expect(voice.said.last, 'Salio lako ni shilingi mia tano.');
      expect(e.conversationId, 'c1');
      expect(e.language, 'sw');
      expect(e.phase, CallPhase.listening);
      // The next turn continues the same conversation.
      brain.results.add(const CallTurnResult(transcript: 'Asante', reply: 'Karibu!'));
      await talk(mic, clock);
      expect(brain.seen.last, 'c1');
      e.dispose();
    });

    test('talking over Mkulima stops its voice and starts a fresh clip', () async {
      final mic = FakeMic(), voice = FakeVoice()..hold = true, brain = FakeBrain(), clock = FakeClock();
      final e = engine(mic, brain, voice, clock, greeting: 'Habari! How can I help you today?');
      unawaited(e.start());
      await settle();
      expect(e.phase, CallPhase.speaking);
      final startsBefore = mic.starts;
      for (var i = 0; i < 6; i++) {
        clock.advance(100);
        mic.level(-15);
        await settle();
      }
      expect(voice.stops, greaterThan(0));
      expect(e.phase, CallPhase.hearing);
      expect(mic.starts, greaterThan(startsBefore));
      e.dispose();
    });

    test('payments come back as cards to confirm on screen, never sent by voice', () async {
      final mic = FakeMic(), voice = FakeVoice(), brain = FakeBrain(), clock = FakeClock();
      brain.results.add(
        const CallTurnResult(
          transcript: 'Send 200 to Wanjiku',
          reply: 'It is waiting on your screen. Confirm with your PIN or fingerprint.',
          actions: [
            {'id': 'a1', 'status': 'pending', 'amount': 200, 'recipient_identifier': 'Wanjiku'},
          ],
        ),
      );
      final e = engine(mic, brain, voice, clock);
      await e.start();
      await settle();
      await talk(mic, clock);
      expect(e.actions.single['status'], 'pending');
      expect(voice.said.last, contains('PIN or fingerprint'));
      e.dispose();
    });

    test('a spoken PIN is refused and nothing is sent', () async {
      final mic = FakeMic(), voice = FakeVoice(), brain = FakeBrain(), clock = FakeClock();
      brain.results.add(const CallSpokenSecret());
      final e = engine(mic, brain, voice, clock);
      await e.start();
      await settle();
      await talk(mic, clock);
      expect(voice.said.last, contains('do not say your PIN'));
      expect(e.phase, CallPhase.listening);
      e.dispose();
    });

    test('network drops retry, then apologise, then end the call gracefully', () async {
      final mic = FakeMic(), voice = FakeVoice(), brain = FakeBrain(), clock = FakeClock();
      brain.results.addAll([Exception('offline'), Exception('offline'), Exception('offline')]);
      final e = engine(mic, brain, voice, clock);
      await e.start();
      await settle();
      await talk(mic, clock);
      expect(brain.seen.length, 3);
      expect(voice.said.last, contains('lost you'));
      expect(e.ended, isFalse);
      brain.results.addAll([Exception('offline'), Exception('offline'), Exception('offline')]);
      await talk(mic, clock);
      expect(e.ended, isTrue);
      expect(e.endReason, contains('call dropped'));
      e.dispose();
    });

    test('low balance and server errors end the call with the server message', () async {
      final mic = FakeMic(), voice = FakeVoice(), brain = FakeBrain(), clock = FakeClock();
      brain.results.add(const ApiServiceException(statusCode: 402, message: 'Top up to keep using Mkulima.'));
      final e = engine(mic, brain, voice, clock);
      await e.start();
      await settle();
      await talk(mic, clock);
      expect(e.ended, isTrue);
      expect(e.endReason, 'Top up to keep using Mkulima.');
      e.dispose();
    });

    test('silence is not sent, mute stops the mic, and the speaker can be switched', () async {
      final mic = FakeMic(), voice = FakeVoice(), brain = FakeBrain(), clock = FakeClock();
      final e = engine(mic, brain, voice, clock);
      await e.start();
      await settle();
      brain.results.add(const CallTurnResult(transcript: ''));
      await talk(mic, clock);
      expect(e.lines, isEmpty);
      await e.toggleMute();
      expect(e.muted, isTrue);
      expect(mic.recording, isFalse);
      await talk(mic, clock); // ignored while muted
      expect(brain.seen.length, 1);
      await e.toggleMute();
      expect(mic.recording, isTrue);
      await e.toggleSpeaker();
      expect(voice.speaker, isFalse);
      e.dispose();
    });

    test('backgrounding holds the call; a long hold ends it', () async {
      final mic = FakeMic(), voice = FakeVoice(), brain = FakeBrain(), clock = FakeClock();
      final e = engine(mic, brain, voice, clock);
      await e.start();
      await settle();
      await e.hold();
      expect(e.phase, CallPhase.onHold);
      expect(mic.recording, isFalse);
      clock.advance(5000);
      await e.resume();
      expect(e.phase, CallPhase.listening);
      expect(mic.recording, isTrue);
      await e.hold();
      clock.advance(3 * 60 * 1000);
      await e.resume();
      expect(e.ended, isTrue);
      e.dispose();
    });

    test('no microphone permission ends the call with a clear message', () async {
      final e = engine(FakeMic(allow: false), FakeBrain(), FakeVoice(), FakeClock());
      await e.start();
      expect(e.ended, isTrue);
      expect(e.permissionDenied, isTrue);
      expect(e.endReason, contains('microphone'));
      e.dispose();
    });
  });

  group('voices and brains', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      dotenv.loadFromString(isOptional: true);
      FFAppState.reset();
      await FFAppState().initializePersistedState();
    });

    test('server voice falls back to the phone voice when it fails', () async {
      final device = FakeVoice();
      final v = ServerCallVoice(fallback: device, fetch: (_, __) async => throw Exception('503'));
      await v.speak('Habari', language: 'sw');
      expect(device.said, ['Habari']);
      expect(DeviceCallVoice.localeFor('sw'), 'sw-KE');
      expect(DeviceCallVoice.localeFor('en'), 'en-US');
    });

    test('fallback brain transcribes then asks Mkulima in call mode', () async {
      final bodies = <String>[];
      ApiService.client = MockClient((req) async {
        if (req.url.path.endsWith('/ai/voice')) {
          return http.Response(jsonEncode({'transcript': 'Bei ya mahindi leo?', 'language': 'sw'}), 200);
        }
        bodies.add(req.body);
        return http.Response(
          jsonEncode({
            'conversation_id': 'c9',
            'message': {'content': 'Shilingi elfu tatu kwa gunia.'},
            'pending_actions': [],
          }),
          200,
        );
      });
      final r = await const ChatCallBrain(
        callMode: true,
      ).turn(CallClip(Uint8List(3000), filename: 'voice.m4a', mimeType: 'audio/mp4'));
      expect(r.transcript, 'Bei ya mahindi leo?');
      expect(r.reply, 'Shilingi elfu tatu kwa gunia.');
      expect(r.conversationId, 'c9');
      expect(jsonDecode(bodies.single), containsPair('mode', 'call'));
    });

    test('fallback brain refuses a spoken PIN before Mkulima sees it', () async {
      var chats = 0;
      ApiService.client = MockClient((req) async {
        if (req.url.path.endsWith('/ai/voice')) {
          return http.Response(jsonEncode({'transcript': 'send 500 my pin is 4321'}), 200);
        }
        chats++;
        return http.Response('{}', 200);
      });
      await expectLater(
        const ChatCallBrain().turn(CallClip(Uint8List(3000), filename: 'v.m4a', mimeType: 'audio/mp4')),
        throwsA(isA<CallSpokenSecret>()),
      );
      expect(chats, 0);
    });

    test('server call turn maps the reply and pending actions', () async {
      ApiService.client = MockClient.streaming((req, body) async {
        expect(req.url.path, endsWith('/ai/call/turn'));
        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              jsonEncode({
                'transcript': 'Pay 100 to Otieno',
                'language': 'en',
                'conversation_id': 'c2',
                'message': {'content': 'Confirm it on your screen.'},
                'pending_actions': [
                  {'id': 'p1', 'status': 'pending'},
                ],
              }),
            ),
          ),
          201,
        );
      });
      final r = await const ServerCallBrain().turn(
        CallClip(Uint8List(3000), filename: 'voice.m4a', mimeType: 'audio/mp4'),
        conversationId: 'c2',
      );
      expect(r.reply, 'Confirm it on your screen.');
      expect(r.actions.single['id'], 'p1');
    });
  });

  group('screens', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      dotenv.loadFromString(isOptional: true);
      FFAppState.reset();
      await FFAppState().initializePersistedState();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('flutter_tts'),
        (_) async => 1,
      );
    });

    testWidgets('chat shows Call Mkulima instead of the hands-free switch', (t) async {
      ApiService.client = MockClient((req) async {
        return http.Response(jsonEncode({'enabled': true, 'actions': [], 'voice_enabled': true}), 200);
      });
      await t.pumpWidget(const MaterialApp(home: AssistantChatPage()));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('mkulima-call')), findsOneWidget);
      expect(find.text('Call Mkulima'), findsOneWidget);
      expect(find.text('Hey Mkulima'), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
    });

    testWidgets('call screen shows timer, captions and controls; End returns the transcript', (t) async {
      final mic = FakeMic(), voice = FakeVoice(), brain = FakeBrain(), clock = FakeClock();
      MkulimaCallSummary? summary;
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  summary = await openMkulimaCall(
                    c,
                    engine: () => engine(mic, brain, voice, clock, greeting: 'Habari!'),
                    actionBuilder: (_, a) => Text('action ${a['id']}'),
                  );
                },
                child: const Text('call'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('call'));
      await t.pumpAndSettle();
      expect(find.text('Mkulima'), findsNWidgets(2)); // title + caption speaker
      expect(find.text('Habari!'), findsOneWidget);
      expect(find.byKey(const ValueKey('mkulima-call-mute')), findsOneWidget);
      expect(find.byKey(const ValueKey('mkulima-call-speaker')), findsOneWidget);
      expect(find.textContaining('00:00'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('mkulima-call-mute')));
      await t.pump();
      expect(find.text('Unmute'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('mkulima-call-end')));
      await t.pumpAndSettle();
      expect(find.text('call'), findsOneWidget);
      expect(summary, isNotNull);
      expect(summary!.lines.single.text, 'Habari!');
    });

    testWidgets('a denied microphone shows the reason and a way back', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: MkulimaCallPage(
            engine: () => engine(FakeMic(allow: false), FakeBrain(), FakeVoice(), FakeClock()),
            actionBuilder: (_, __) => const SizedBox(),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('needs the microphone'), findsOneWidget);
      expect(find.byKey(const ValueKey('mkulima-call-back')), findsOneWidget);
    });
  });
}
