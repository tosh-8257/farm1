import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:farm/app_state.dart';
import 'package:farm/services/auth/biometric_session.dart';
import 'package:farm/services/biometric_api_service.dart';
import 'package:farm/services/secure_storage_service.dart';
import 'package:farm/pages/business/business_kyb_logic.dart';
import 'package:farm/pages/ecosystem/ecosystem_logic.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Biometrics persistence & device binding', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FFAppState().accessToken = '';
      FFAppState().refreshToken = '';
      FFAppState().role = '';
      SecureStorageService.debugNoRetryDelay = true;
    });

    tearDown(() {
      SecureStorageService.debugSecureRead = null;
      SecureStorageService.debugSecureWrite = null;
      SecureStorageService.debugNoRetryDelay = false;
    });

    test('enableBiometricsBody includes client deviceId when provided', () {
      final body = BiometricApiService.enableBiometricsBody(
        deviceFingerprint: 'fp-abc',
        pin: '1234',
        biometricType: 'fingerprint',
        deviceId: 'farm-device-001',
      );
      expect(body['deviceId'], 'farm-device-001');
      expect(body['deviceFingerprint'], 'fp-abc');
      expect(body['pin'], '1234');
    });

    test('hydrateStoredTokens restores refresh and access tokens from secure storage', () async {
      SecureStorageService.debugSecureRead = (key) async {
        if (key == 'refresh_token') return 'stored-refresh-xyz';
        if (key == 'auth_token') return 'stored-access-xyz';
        return null;
      };
      await BiometricSession.hydrateStoredTokens();
      expect(FFAppState().refreshToken, 'stored-refresh-xyz');
      expect(FFAppState().accessToken, 'stored-access-xyz');
    });
  });

  group('Third-party vendor copy cleanup', () {
    test('business KYB copy does not expose third-party vendor names', () {
      for (final s in KybUiState.values) {
        expect(kybBody(s).toLowerCase(), isNot(contains('didit')));
        expect(kybStartLabel(s).toLowerCase(), isNot(contains('didit')));
      }
      expect(kybDiditRequiredMessage.toLowerCase(), isNot(contains('didit')));
    });

    test('cargo quote summary uses FARM-native route copy instead of Mapbox', () {
      final summary = cargoQuoteSummary({
        'data': {'price_farm': 300, 'eta': 20, 'distance_km': 10, 'maps_verified': true},
      });
      expect(summary.toLowerCase(), isNot(contains('mapbox')));
      expect(summary, contains('Verified route'));
    });
  });
}
