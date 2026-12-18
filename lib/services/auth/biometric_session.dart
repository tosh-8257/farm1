import 'dart:async';

import 'package:flutter/foundation.dart';

import '/app_state.dart';
import '/services/secure_storage_service.dart';
import 'biometric_reauth.dart';
import 'refresh_manager.dart';
import 'session_store_service.dart';
import 'session_token.dart';

/// Turns a local biometric success into a server session.
///
/// The access token is refreshed with the stored refresh token, the rotated
/// refresh token is persisted by [RefreshManager], and a failed refresh does
/// not count as signed-in. Tokens already on the device are kept so the next
/// attempt can still use them.
///
/// With biometrics on, a password or SMS login is never required unless the
/// user logs out or the server explicitly ended the session. A network error,
/// a timeout, a 5xx, or a rate limit is transient: renewal is retried here,
/// and the unlock screen keeps retrying instead of falling back to a login.
class BiometricSession {
  /// Delays between renewal attempts for transient failures.
  static List<Duration> retryDelays = const [
    Duration(seconds: 1),
    Duration(seconds: 3),
  ];

  /// True when the last renewal failed only for transient reasons (offline,
  /// timeout, server error). The unlock screen keeps the user on unlock.
  static bool lastFailureWasTransient = false;

  /// Remaining access-token life that lets unlock skip the refresh call.
  static Duration fastPathMargin = const Duration(minutes: 2);

  /// Rehydrate tokens from secure storage / role session store if memory was cleared.
  static Future<void> hydrateStoredTokens() async {
    final state = FFAppState();
    if (state.refreshToken.trim().isNotEmpty && state.accessToken.trim().isNotEmpty) {
      return;
    }
    try {
      var role = state.role.trim().toLowerCase();
      if (role.isEmpty) {
        role = (await AuthSessionStore.readActiveRole() ?? '').trim().toLowerCase();
        if (role.isNotEmpty) state.role = role;
      }
      if (role.isNotEmpty) {
        final persisted = await AuthSessionStore.readRoleSession(role);
        if (persisted != null) {
          if (state.refreshToken.trim().isEmpty && persisted.refreshToken.trim().isNotEmpty) {
            state.refreshToken = persisted.refreshToken.trim();
          }
          if (state.accessToken.trim().isEmpty && persisted.accessToken.trim().isNotEmpty) {
            state.accessToken = persisted.accessToken.trim();
          }
          if (state.userId.trim().isEmpty && persisted.userId.trim().isNotEmpty) {
            state.userId = persisted.userId.trim();
          }
        }
      }
      if (state.refreshToken.trim().isEmpty) {
        final storedRefresh = (await SecureStorageService.readRefreshToken() ?? '').trim();
        if (storedRefresh.isNotEmpty) state.refreshToken = storedRefresh;
      }
      if (state.accessToken.trim().isEmpty) {
        final storedAccess = (await SecureStorageService.readAccessToken() ?? '').trim();
        if (storedAccess.isNotEmpty) state.accessToken = storedAccess;
      }
    } catch (e) {
      debugPrint('[BiometricSession] Token hydration warning: $e');
    }
  }

  static Future<bool> renewStoredSession() async {
    final state = FFAppState();
    lastFailureWasTransient = false;
    await hydrateStoredTokens();
    if (state.refreshToken.trim().isEmpty) {
      debugPrint('[BiometricSession] No refresh token in storage; trying device biometric re-auth.');
      try {
        final reauth = await BiometricReauth.exchange();
        if (reauth != null && accessTokenIsLive(state.accessToken)) {
          state.isLoggedIn = true;
          state.needsBiometricReauth = false;
          return true;
        }
      } catch (e) {
        debugPrint('[BiometricSession] Device re-auth without refresh token failed: $e');
      }
      state.needsBiometricReauth = true;
      return false;
    }

    // Fast path: the access token is still good for a while, so unlock
    // needs no network round trip. Renewal continues in the background and
    // never signs the user out (endSession: false).
    if (!state.needsBiometricReauth &&
        accessTokenValidFor(state.accessToken, fastPathMargin)) {
      state.isLoggedIn = true;
      debugPrint('[BiometricSession] Access token still valid; unlocked without a network call.');
      unawaited(
        RefreshManager()
            .refreshIfNeeded(endSession: false)
            .catchError((Object _) => false),
      );
      return true;
    }

    final sw = Stopwatch()..start();
    for (var attempt = 0; attempt <= retryDelays.length; attempt++) {
      var refreshed = false;
      try {
        refreshed = await RefreshManager().refreshIfNeeded(
          force: true,
          endSession: false,
        );
      } catch (e) {
        debugPrint('[BiometricSession] Refresh failed: $e');
      }

      if (refreshed && accessTokenIsLive(state.accessToken)) {
        state.isLoggedIn = true;
        state.needsBiometricReauth = false;
        debugPrint('[BiometricSession] Renewed in ${sw.elapsedMilliseconds} ms (attempt ${attempt + 1}).');
        return true;
      }
      // The server rejected this refresh token outright. Retrying the same
      // token cannot help; fall through to device re-auth.
      if (RefreshManager().lastFailureWasRevocation) break;
      if (attempt < retryDelays.length) {
        await Future<void>.delayed(retryDelays[attempt]);
      }
    }

    final terminal = RefreshManager().lastFailureWasRevocation;
    try {
      final reauth = await BiometricReauth.exchange();
      if (reauth != null && accessTokenIsLive(state.accessToken)) {
        state.isLoggedIn = true;
        state.needsBiometricReauth = false;
        return true;
      }
    } catch (e) {
      debugPrint('[BiometricSession] Device re-auth failed: $e');
    }

    lastFailureWasTransient = !terminal;
    state.needsBiometricReauth = true;
    state.isLoggedIn =
        state.refreshToken.trim().isNotEmpty || state.accessToken.trim().isNotEmpty;
    debugPrint(
      '[BiometricSession] Renewal did not produce a live access token '
      '(transient=$lastFailureWasTransient).',
    );
    return false;
  }
}
