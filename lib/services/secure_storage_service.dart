import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecureStorageService {
  /// Keychain / Keystore. `resetOnError` stays off: a transient read after the
  /// process is swiped away must not delete the refresh token.
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: false,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  /// Previous installs stored secrets in the older Android cipher. Read them
  /// once and copy them forward. Never reset that store on a read error.
  static const FlutterSecureStorage _legacyStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
  );

  /// Android Keystore and the iOS Keychain can throw for a moment after a
  /// cold start, a device unlock, or a process restore. Those errors are
  /// transient: retry them instead of reporting "no token", which would send a
  /// biometric user to the password screen.
  static const List<Duration> _retryDelays = [
    Duration(milliseconds: 120),
    Duration(milliseconds: 400),
    Duration(milliseconds: 900),
  ];

  /// Test seam: replaces the platform read for one key.
  @visibleForTesting
  static Future<String?> Function(String key)? debugSecureRead;

  /// Test seam: replaces the platform write.
  @visibleForTesting
  static Future<void> Function(String key, String value)? debugSecureWrite;

  /// Test seam: skip the retry delays.
  @visibleForTesting
  static bool debugNoRetryDelay = false;

  /// True when the last read of a key failed on every attempt. Callers must
  /// treat that as "unknown", never as "signed out".
  static final Set<String> _unreadableKeys = <String>{};
  static bool get hadUnreadableAuthValue => _unreadableKeys.any(
        (key) => const {
          'auth_token',
          'refresh_token',
          'user_id',
          'user_role',
          'isLoggedIn',
          'auth_session_user',
          'auth_session_admin',
          'auth_session_super_admin',
        }.contains(key),
      );

  static Future<T> _withRetry<T>(Future<T> Function() op) async {
    Object? lastError;
    for (var attempt = 0; attempt <= _retryDelays.length; attempt++) {
      try {
        return await op();
      } catch (e) {
        lastError = e;
        if (attempt == _retryDelays.length) break;
        if (!debugNoRetryDelay) {
          await Future<void>.delayed(_retryDelays[attempt]);
        }
      }
    }
    throw lastError ?? StateError('secure storage unavailable');
  }

  static Future<String?> _platformRead(FlutterSecureStorage store, String key) {
    final seam = debugSecureRead;
    if (seam != null && identical(store, _secureStorage)) return seam(key);
    if (seam != null) return Future.value(null);
    return store.read(key: key);
  }

  static Future<String?> _readValue(String key) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    }

    var currentFailed = false;
    try {
      final current = await _withRetry(() => _platformRead(_secureStorage, key));
      if (current != null && current.isNotEmpty) {
        _unreadableKeys.remove(key);
        return current;
      }
    } catch (e) {
      currentFailed = true;
      debugPrint('[SecureStorage] read failed for $key after retries: $e');
    }
    try {
      final legacy = await _platformRead(_legacyStorage, key);
      if (legacy != null && legacy.isNotEmpty) {
        _unreadableKeys.remove(key);
        if (!currentFailed) {
          try {
            await _secureStorage.write(key: key, value: legacy);
          } catch (e) {
            debugPrint('[SecureStorage] migrate failed for $key: $e');
          }
        }
        return legacy;
      }
    } catch (e) {
      debugPrint('[SecureStorage] legacy read failed for $key: $e');
    }
    if (currentFailed) {
      _unreadableKeys.add(key);
    } else {
      _unreadableKeys.remove(key);
    }
    return null;
  }

  static Future<void> _writeValue(String key, String value) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
      return;
    }

    final seam = debugSecureWrite;
    await _withRetry(
      () => seam != null
          ? seam(key, value)
          : _secureStorage.write(key: key, value: value),
    );
    _unreadableKeys.remove(key);
  }

  static Future<void> _deleteValue(String key) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
      return;
    }

    try {
      await _secureStorage.delete(key: key);
    } catch (e) {
      debugPrint('[SecureStorage] delete failed for $key: $e');
    }
    try {
      await _legacyStorage.delete(key: key);
    } catch (_) {}
  }

  static Future<DateTime?> readBiometricLastVerified() async {
    final stored = await _readValue('biometric_last_verified');
    return stored == null ? null : DateTime.tryParse(stored);
  }

  static Future<void> writeBiometricLastVerified(String value) async {
    await _writeValue('biometric_last_verified', value);
  }

  static Future<void> deleteBiometricLastVerified() async {
    await _deleteValue('biometric_last_verified');
  }

  static Future<void> writeDeviceFingerprint(String value) async {
    await _writeValue('device_fingerprint', value);
  }

  static Future<void> writeDeviceId(String value) async {
    await _writeValue('device_id', value);
  }

  static Future<String?> readDeviceId() async {
    return _readValue('device_id');
  }

  static Future<String?> readDeviceFingerprint() async {
    return _readValue('device_fingerprint');
  }

  static Future<void> clearBiometricData() async {
    await _deleteValue('biometric_last_verified');
    await _deleteValue('device_fingerprint');
    await _deleteValue('device_id');
  }

  static Future<String?> readAccessToken() async {
    final token = await _readValue('auth_token');
    if (token != null && token.isNotEmpty) return token;

    final legacyToken = await _readValue('accessToken');
    if (legacyToken != null && legacyToken.isNotEmpty) {
      await writeAccessToken(legacyToken);
    }
    return legacyToken;
  }

  static Future<String?> readRefreshToken() async {
    final token = await _readValue('refresh_token');
    if (token != null && token.isNotEmpty) return token;

    final legacyToken = await _readValue('refreshToken');
    if (legacyToken != null && legacyToken.isNotEmpty) {
      await writeRefreshToken(legacyToken);
    }
    return legacyToken;
  }

  static Future<void> writeAccessToken(String token) async {
    await _writeValue('auth_token', token);
  }

  static Future<void> writeRefreshToken(String token) async {
    await _writeValue('refresh_token', token);
  }

  static Future<String?> readUserId() async {
    final userId = await _readValue('user_id');
    if (userId != null && userId.isNotEmpty) return userId;

    final legacyUserId = await _readValue('userId');
    if (legacyUserId != null && legacyUserId.isNotEmpty) {
      await writeUserId(legacyUserId);
    }
    return legacyUserId;
  }

  static Future<void> writeUserId(String userId) async {
    await _writeValue('user_id', userId);
  }

  static Future<String?> readRole() async {
    final role = await _readValue('user_role');
    if (role != null && role.isNotEmpty) return role;

    final legacyRole = await _readValue('role');
    if (legacyRole != null && legacyRole.isNotEmpty) {
      await writeRole(legacyRole);
    }
    return legacyRole;
  }

  static Future<void> writeRole(String role) async {
    await _writeValue('user_role', role);
  }

  static Future<bool> readIsLoggedIn() async {
    final storedValue = await _readValue('isLoggedIn');
    if (storedValue != null) return storedValue.toLowerCase() == 'true';

    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('isLoggedIn') ?? false;
  }

  static Future<void> writeIsLoggedIn(bool value) async {
    await _writeValue('isLoggedIn', value.toString());
  }

  static Future<String?> readValue(String key) => _readValue(key);

  static Future<void> writeValue(String key, String value) =>
      _writeValue(key, value);

  static Future<void> deleteValue(String key) => _deleteValue(key);

  static Future<String?> readLegacyPreference(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  static Future<void> removeLegacyAuthPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.remove('accessToken'),
      prefs.remove('refreshToken'),
      prefs.remove('userId'),
      prefs.remove('role'),
      prefs.remove('isLoggedIn'),
      prefs.remove('active_auth_role'),
      prefs.remove('user_session'),
      prefs.remove('admin_session'),
      prefs.remove('super_admin_session'),
      prefs.remove('adminToken'),
      prefs.remove('adminRefreshToken'),
      prefs.remove('adminRole'),
    ]);
  }

  static Future<String?> readLastAuthenticatedRoute() async =>
      _readValue('lastAuthenticatedRoute');

  static Future<void> writeLastAuthenticatedRoute(String route) async {
    await _writeValue('lastAuthenticatedRoute', route);
  }

  static Future<void> clearSessionMetadata() async {
    await _deleteValue('user_id');
    await _deleteValue('user_role');
    await _deleteValue('lastAuthenticatedRoute');
  }

  static Future<void> clearAuthData() async {
    await _deleteValue('auth_token');
    await _deleteValue('refresh_token');
    await _deleteValue('accessToken');
    await _deleteValue('refreshToken');
    await _deleteValue('isLoggedIn');
    await clearSessionMetadata();
    await removeLegacyAuthPreferences();
  }
}
