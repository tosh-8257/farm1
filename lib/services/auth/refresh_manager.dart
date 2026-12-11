import '/services/auth/device_identity.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '/app_state.dart';
import 'session_store_service.dart';
import '/core/app_config.dart';
import '/services/secure_storage_service.dart';
import '/services/auth/session_end.dart';
import '/services/auth/session_token.dart';
import '/services/push_session_policy.dart';

class RefreshManager {
  static final RefreshManager _instance = RefreshManager._internal();
  factory RefreshManager() => _instance;
  RefreshManager._internal();

  static const int _expiryThresholdSeconds = 5 * 60;
  static Duration refreshTimeout = const Duration(seconds: 45);
  http.Client _client = http.Client();
  static const int _initialBackoffSeconds = 1;
  static const int _maxBackoffSeconds = 30;

  Completer<bool>? _refreshCompleter;
  int _consecutiveFailures = 0;
  DateTime? _nextAllowedRefreshTime;
  bool _lastFailureWasRevocation = false;
  bool _lastFailureWasTerminal = false;
  int _raceRetries = 0;

  bool get lastFailureWasRevocation => _lastFailureWasRevocation;

  /// True when the server rejected the session as revoked, expired, or stolen.
  bool get lastFailureWasTerminal => _lastFailureWasTerminal;

  static set client(http.Client value) => _instance._client = value;

  bool get isRefreshing => _refreshCompleter != null;

  bool get _hasRefreshToken => FFAppState().refreshToken.trim().isNotEmpty;

  bool get _isBackoffActive {
    final nextAllowed = _nextAllowedRefreshTime;
    return nextAllowed != null && DateTime.now().isBefore(nextAllowed);
  }

  Future<bool> refreshIfNeeded({bool force = false, bool endSession = true}) async {
    if (!_hasRefreshToken) {
      debugPrint(
          '[RefreshManager] No refresh token available. Skipping refresh.');
      return false;
    }

    if (isRefreshing) {
      debugPrint(
          '[RefreshManager] Refresh already in progress. Waiting for existing refresh.');
      return _refreshCompleter!.future;
    }

    if (!force && !_tokenNeedsRefresh()) {
      debugPrint('[RefreshManager] Access token does not need refresh yet.');
      return true;
    }

    if (!force && _isBackoffActive) {
      debugPrint(
          '[RefreshManager] Refresh backoff active until $_nextAllowedRefreshTime. Skipping refresh.');
      return false;
    }

    return _performRefresh(endSession: endSession);
  }

  Future<bool> _performRefresh({required bool endSession}) async {
    _refreshCompleter = Completer<bool>();
    try {
      final result = await _doRefresh(endSession: endSession);
      if (!_refreshCompleter!.isCompleted) {
        _refreshCompleter!.complete(result);
      }
      return result;
    } catch (e) {
      if (!_refreshCompleter!.isCompleted) {
        _refreshCompleter!.complete(false);
      }
      rethrow;
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<bool> _doRefresh({required bool endSession}) async {
    _lastFailureWasRevocation = false;
    _lastFailureWasTerminal = false;
    final refreshToken = FFAppState().refreshToken.trim();
    if (refreshToken.isEmpty) {
      debugPrint('[RefreshManager] refresh token empty, cannot refresh.');
      return false;
    }

    debugPrint(
      '[RefreshManager] Starting token refresh (failures=$_consecutiveFailures).',
    );

    String? deviceId;
    try {
      deviceId = await DeviceIdentity.instance.deviceId();
    } catch (_) {
      deviceId = null;
    }

    try {
      final response = await _client
          .post(
            Uri.parse('${AppConfig.api}/auth/refresh'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'refresh_token': refreshToken,
              if (deviceId != null) 'device_id': deviceId,
            }),
          )
          // A sleeping Render instance needs about a minute to answer. A 10 s
          // timeout abandoned the request and started over, so a cold start
          // cost several timeouts plus retry delays. Wait longer instead.
          .timeout(refreshTimeout);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = response.body.isNotEmpty
            ? jsonDecode(response.body)
            : <String, dynamic>{};
        final payload = refreshTokenPayload(decoded);
        final newAccessToken = stringField(payload, const [
          'access_token',
          'accessToken',
        ]);
        final newRefreshToken = stringField(payload, const [
          'refresh_token',
          'refreshToken',
        ]);

        if (newAccessToken.isEmpty) {
          debugPrint(
              '[RefreshManager] Refresh succeeded but returned no access token.');
          _registerFailure();
          return false;
        }

        FFAppState().accessToken = newAccessToken;
        FFAppState().isLoggedIn = true;
        final effectiveRefreshToken =
            newRefreshToken.isNotEmpty ? newRefreshToken : refreshToken;
        FFAppState().refreshToken = effectiveRefreshToken;
        // Persist the rotated refresh token before anything else. The server
        // already revoked the old one, so losing this write would strand a
        // biometric user. A write that still fails after retries is logged,
        // but the refresh itself succeeded and must not be reported as a
        // failure (that used to bounce the unlock screen to SMS login).
        // The secure-storage writes and the role session save are
        // independent, so they run together instead of one after another
        // (each keystore write is a slow platform-channel call on Android).
        Future<void> persistTokens() async {
          try {
            await Future.wait([
              SecureStorageService.writeRefreshToken(effectiveRefreshToken),
              SecureStorageService.writeAccessToken(newAccessToken),
            ]);
          } catch (e) {
            debugPrint('[RefreshManager] Could not persist rotated tokens: $e');
          }
        }

        // Persist refreshed tokens into role-specific session store so that
        // admin/superadmin sessions and other persisted sessions are kept
        // in sync with the in-memory token state.
        Future<void> persistRoleSession() async {
          try {
            var role = FFAppState().role.trim();
            if (role.isEmpty) {
              role = (await AuthSessionStore.readActiveRole() ?? '').trim();
              if (role.isNotEmpty) FFAppState().role = role;
            }
            if (role.isNotEmpty) {
              await AuthSessionStore.saveRoleSession(
                role: role,
                accessToken: newAccessToken,
                refreshToken: effectiveRefreshToken,
                userId: FFAppState().userId,
              );
            }
          } catch (e) {
            debugPrint('[RefreshManager] Failed to persist refreshed tokens: $e');
          }
        }

        await Future.wait([persistTokens(), persistRoleSession()]);

        if (!accessTokenIsLive(newAccessToken)) {
          debugPrint(
              '[RefreshManager] Refreshed access token is already expired.');
          if (FFAppState().biometricsEnabled) {
            FFAppState().needsBiometricReauth = true;
          }
          _registerFailure();
          return false;
        }

        _consecutiveFailures = 0;
        _raceRetries = 0;
        _nextAllowedRefreshTime = null;
        debugPrint('[RefreshManager] Token refresh succeeded.');
        return true;
      }

      if (response.statusCode == 403) {
        debugPrint(
            '[AUTH REFRESH] 403 is a permission error. Keeping the local session.');
        _registerFailure();
        return false;
      }

      if (response.statusCode == 401) {
        final failure = readSessionError(response.body);
        final message = failure.message;
        if (_isRefreshRace(message)) {
          debugPrint('[RefreshManager] Concurrent refresh rejected. Keeping the latest token.');
          final latest = FFAppState().refreshToken.trim();
          if (latest.isNotEmpty && latest != refreshToken && _raceRetries < 1) {
            _raceRetries++;
            return await _doRefresh(endSession: endSession);
          }
          // The token we sent was already rotated and this process never
          // stored the replacement. A non-empty access token here is the
          // revoked one, so this is not a successful renewal.
          if (FFAppState().biometricsEnabled) {
            FFAppState().needsBiometricReauth = true;
            FFAppState().isLoggedIn = true;
          }
          _registerFailure();
          return false;
        }
        final endSessionNow = shouldForceLocalSignOut(
          statusCode: 401,
          message: message,
          code: failure.code,
          sessionInvalid: failure.sessionInvalid,
          biometricsOn: FFAppState().biometricsEnabled,
        );
        if (endSessionNow) {
          _lastFailureWasTerminal = true;
          _lastFailureWasRevocation = true;
          final end = endSession &&
              shouldForceLocalSignOut(
                statusCode: 401,
                message: message,
                code: failure.code,
                sessionInvalid: failure.sessionInvalid,
                biometricsOn: FFAppState().biometricsEnabled,
              );
          if (end) {
            debugPrint(
                '[AUTH REFRESH] Session revoked or expired. Clearing local session.');
            await SessionEnd.forceLocalSignOut('revoked or expired session');
          } else {
            FFAppState().isLoggedIn = true;
            if (FFAppState().biometricsEnabled) {
              FFAppState().needsBiometricReauth = true;
            }
            debugPrint(
                '[AUTH REFRESH] Terminal refresh kept locally (biometrics or caller asked to keep the session).');
          }
          _registerFailure();
          return false;
        }
        _lastFailureWasRevocation = true;
        // A generic rejection keeps the local session. Closing the app must
        // not sign out someone who unlocks with biometrics. Only an explicit
        // revoked or expired session clears it.
        FFAppState().isLoggedIn = true;
        FFAppState().needsBiometricReauth = true;
        debugPrint(
            '[AUTH REFRESH] Refresh rejected. Local session kept for biometric unlock.');
        _registerFailure();
        return false;
      }

      debugPrint(
        '[RefreshManager] Refresh request failed with status ${response.statusCode}. Keeping existing auth state.',
      );
      _registerFailure();
      return false;
    } catch (e) {
      debugPrint(
          '[RefreshManager] Refresh request failed: $e. Preserving existing auth state.');
      _registerFailure();
      return false;
    }
  }

  void reset() {
    _consecutiveFailures = 0;
    _nextAllowedRefreshTime = null;
    _refreshCompleter = null;
    _lastFailureWasRevocation = false;
    _lastFailureWasTerminal = false;
  }

  void _registerFailure() {
    _consecutiveFailures++;
    final backoffSeconds = min(
      _initialBackoffSeconds * pow(2, _consecutiveFailures - 1).toInt(),
      _maxBackoffSeconds,
    );
    _nextAllowedRefreshTime =
        DateTime.now().add(Duration(seconds: backoffSeconds));
    debugPrint(
        '[RefreshManager] Next refresh allowed after $_nextAllowedRefreshTime.');
  }

  bool _isRefreshRace(String message) {
    final lower = message.toLowerCase();
    return lower.contains('already in progress') ||
        lower.contains('retry with the latest');
  }

  bool _tokenNeedsRefresh() {
    final token = FFAppState().accessToken.trim();
    if (token.isEmpty) {
      return true;
    }

    final expiry = _getJwtExpiry(token);
    if (expiry == null) {
      return true;
    }

    return expiry.isBefore(
        DateTime.now().add(const Duration(seconds: _expiryThresholdSeconds)));
  }

  DateTime? _getJwtExpiry(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final payload = parts[1];
      var normalized = payload.replaceAll('-', '+').replaceAll('_', '/');
      while (normalized.length % 4 != 0) {
        normalized += '=';
      }
      final decoded = utf8.decode(base64Url.decode(normalized));
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      final exp = map['exp'];
      if (exp is int) {
        return DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true)
            .toLocal();
      }
      if (exp is String) {
        final expInt = int.tryParse(exp);
        if (expInt != null) {
          return DateTime.fromMillisecondsSinceEpoch(expInt * 1000, isUtc: true)
              .toLocal();
        }
      }
    } catch (e) {
      debugPrint('[RefreshManager] Failed to parse JWT expiry: $e');
    }
    return null;
  }
}
