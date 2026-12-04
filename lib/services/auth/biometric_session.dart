import 'package:flutter/foundation.dart';

import '/app_state.dart';
import 'biometric_reauth.dart';
import 'refresh_manager.dart';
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

  static Future<bool> renewStoredSession() async {
    final state = FFAppState();
    lastFailureWasTransient = false;
    if (state.refreshToken.trim().isEmpty) {
      debugPrint('[BiometricSession] No refresh token to rotate.');
      state.needsBiometricReauth = true;
      return false;
    }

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
