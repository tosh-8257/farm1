import 'dart:convert';

import 'package:farm/app_state.dart';
import 'package:farm/backend/services/api_service.dart';
import 'package:farm/services/app_error_handler.dart';
import 'package:farm/services/auth/biometric_session.dart';
import 'package:farm/services/auth/refresh_manager.dart';
import 'package:farm/services/auth/session_store_service.dart';
import 'package:farm/services/secure_storage_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _jwt({required int secondsFromNow}) {
  final header = base64Url.encode(utf8.encode('{"alg":"none"}'));
  final exp = DateTime.now()
          .toUtc()
          .add(Duration(seconds: secondsFromNow))
          .millisecondsSinceEpoch ~/
      1000;
  final payload = base64Url.encode(utf8.encode('{"exp":$exp,"sub":"user-1"}'));
  return '$header.$payload.sig';
}

void _biometricUser(String access) {
  FFAppState().accessToken = access;
  FFAppState().refreshToken = 'stored-refresh';
  FFAppState().role = 'user';
  FFAppState().userId = 'user-1';
  FFAppState().isLoggedIn = true;
  FFAppState().biometricsEnabled = true;
  FFAppState().needsBiometricReauth = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    dotenv.loadFromString(isOptional: true);
    SecureStorageService.debugSecureRead = null;
    SecureStorageService.debugSecureWrite = null;
    SecureStorageService.debugNoRetryDelay = true;
    FFAppState.reset();
    await FFAppState().initializePersistedState();
    RefreshManager().reset();
    AppErrorHandler.resetForTests();
    BiometricSession.retryDelays = const [Duration.zero, Duration.zero];
  });

  tearDown(() {
    SecureStorageService.debugSecureRead = null;
    SecureStorageService.debugSecureWrite = null;
  });

  group('secure storage', () {
    test('a transient keystore error is retried, not read as "no token"',
        () async {
      var calls = 0;
      SecureStorageService.debugSecureRead = (key) async {
        calls++;
        if (calls < 3) throw Exception('KeyStoreException: not ready');
        return 'refresh-from-keystore';
      };
      expect(await SecureStorageService.readValue('refresh_token'),
          'refresh-from-keystore');
      expect(SecureStorageService.hadUnreadableAuthValue, isFalse);
    });

    test('a keystore that never answers is flagged unreadable, never wiped',
        () async {
      var writes = 0;
      SecureStorageService.debugSecureRead =
          (key) async => throw Exception('KeyStoreException');
      SecureStorageService.debugSecureWrite = (key, value) async => writes++;
      expect(await SecureStorageService.readValue('refresh_token'), isNull);
      expect(SecureStorageService.hadUnreadableAuthValue, isTrue);
      expect(writes, 0);
    });

    test('a failing write is retried', () async {
      var attempts = 0;
      final written = <String, String>{};
      SecureStorageService.debugSecureWrite = (key, value) async {
        attempts++;
        if (attempts < 2) throw Exception('transient');
        written[key] = value;
      };
      await SecureStorageService.writeRefreshToken('rotated');
      expect(written['refresh_token'], 'rotated');
    });
  });

  group('cold start', () {
    test('a session saved before an app kill is restored', () async {
      final live = _jwt(secondsFromNow: 3600);
      await AuthSessionStore.saveUserSession(
        accessToken: live,
        refreshToken: 'persisted-refresh',
        role: 'user',
        userId: 'user-1',
      );
      FFAppState.reset();
      await FFAppState().initializePersistedState();
      expect(FFAppState().refreshToken, 'persisted-refresh');
      expect(FFAppState().isLoggedIn, isTrue);
    });
  });

  group('biometric unlock', () {
    test('a transient server error is retried and then succeeds', () async {
      _biometricUser(_jwt(secondsFromNow: -300));
      final fresh = _jwt(secondsFromNow: 3600);
      var refreshCalls = 0;
      final mock = MockClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          refreshCalls++;
          if (refreshCalls == 1) return http.Response('busy', 503);
          return http.Response(
            jsonEncode({
              'data': {'access_token': fresh, 'refresh_token': 'rotated'},
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      });
      ApiService.client = mock;
      RefreshManager.client = mock;

      expect(await BiometricSession.renewStoredSession(), isTrue);
      expect(refreshCalls, 2);
      expect(FFAppState().refreshToken, 'rotated');
      expect(FFAppState().needsBiometricReauth, isFalse);
    });

    test('offline renewal is transient and keeps the session', () async {
      _biometricUser(_jwt(secondsFromNow: -300));
      final mock = MockClient((request) async {
        throw http.ClientException('Failed host lookup');
      });
      ApiService.client = mock;
      RefreshManager.client = mock;

      expect(await BiometricSession.renewStoredSession(), isFalse);
      expect(BiometricSession.lastFailureWasTransient, isTrue);
      expect(FFAppState().refreshToken, 'stored-refresh');
      expect(FFAppState().isLoggedIn, isTrue);
      expect(FFAppState().needsBiometricReauth, isTrue);
    });

    test('a server-ended session is not reported as transient', () async {
      _biometricUser(_jwt(secondsFromNow: -300));
      final mock = MockClient((request) async {
        if (request.url.path.endsWith('/auth/session/config')) {
          return http.Response(
            jsonEncode({'data': {'biometric_reauth': false}}),
            200,
          );
        }
        return http.Response(
          jsonEncode({'message': 'Session not found or expired'}),
          401,
        );
      });
      ApiService.client = mock;
      RefreshManager.client = mock;

      expect(await BiometricSession.renewStoredSession(), isFalse);
      expect(BiometricSession.lastFailureWasTransient, isFalse);
      // Tokens are still kept: only an explicit logout wipes them.
      expect(FFAppState().refreshToken, 'stored-refresh');
    });

    test('a refresh that cannot be persisted still counts as renewed',
        () async {
      _biometricUser(_jwt(secondsFromNow: -300));
      final fresh = _jwt(secondsFromNow: 3600);
      SecureStorageService.debugSecureWrite =
          (key, value) async => throw Exception('KeyStoreException');
      final mock = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'data': {'access_token': fresh, 'refresh_token': 'rotated'},
          }),
          200,
        );
      });
      ApiService.client = mock;
      RefreshManager.client = mock;

      expect(await BiometricSession.renewStoredSession(), isTrue);
      expect(FFAppState().accessToken, fresh);
    });
  });
}
