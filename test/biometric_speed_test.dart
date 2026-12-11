import 'dart:convert';

import 'package:farm/app_state.dart';
import 'package:farm/services/auth/backend_warmup.dart';
import 'package:farm/services/auth/biometric_session.dart';
import 'package:farm/services/auth/refresh_manager.dart';
import 'package:farm/services/auth/session_token.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _jwt(int secondsFromNow) {
  final header = base64Url.encode(utf8.encode('{"alg":"none"}'));
  final exp = DateTime.now().toUtc().add(Duration(seconds: secondsFromNow)).millisecondsSinceEpoch ~/ 1000;
  final payload = base64Url.encode(utf8.encode('{"exp":$exp,"sub":"user-1"}'));
  return '$header.$payload.sig';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    dotenv.loadFromString(isOptional: true);
    FFAppState.reset();
    await FFAppState().initializePersistedState();
    RefreshManager().reset();
    BackendWarmup.reset();
    BiometricSession.retryDelays = const [Duration.zero, Duration.zero];
  });

  test('accessTokenValidFor needs a real expiry and enough time left', () {
    expect(accessTokenValidFor(_jwt(3600), const Duration(minutes: 2)), isTrue);
    expect(accessTokenValidFor(_jwt(60), const Duration(minutes: 2)), isFalse);
    expect(accessTokenValidFor('opaque', const Duration(minutes: 2)), isFalse);
  });

  test('unlock with a still-valid access token makes no blocking refresh call', () async {
    var calls = 0;
    RefreshManager.client = MockClient((req) async {
      calls++;
      return http.Response('{}', 500);
    });
    FFAppState().accessToken = _jwt(3600);
    FFAppState().refreshToken = 'refresh-1';
    final sw = Stopwatch()..start();
    expect(await BiometricSession.renewStoredSession(), isTrue);
    expect(sw.elapsedMilliseconds, lessThan(200));
    expect(FFAppState().isLoggedIn, isTrue);
    // The background renewal is not forced while the token is fresh.
    await Future<void>.delayed(Duration.zero);
    expect(calls, 0);
    expect(FFAppState().refreshToken, 'refresh-1');
  });

  test('a failing background renewal never logs the user out', () async {
    RefreshManager.client = MockClient((req) async => http.Response('{"message":"Session not found or expired"}', 401));
    FFAppState().biometricsEnabled = true;
    FFAppState().accessToken = _jwt(200);
    FFAppState().refreshToken = 'refresh-1';
    expect(await BiometricSession.renewStoredSession(), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(FFAppState().refreshToken, isNotEmpty);
    expect(FFAppState().isLoggedIn, isTrue);
  });

  test('warm-up shares one /health request and remembers a warm server', () async {
    var hits = 0;
    BackendWarmup.client = MockClient((req) async {
      hits++;
      expect(req.url.path, endsWith('/health'));
      return http.Response('ok', 200);
    });
    final a = BackendWarmup.wake();
    final b = BackendWarmup.wake();
    expect(await a, isTrue);
    expect(await b, isTrue);
    expect(await BackendWarmup.wake(), isTrue);
    expect(hits, 1);
  });
}
