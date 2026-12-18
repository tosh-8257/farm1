import 'dart:convert';

import 'package:farm/app_state.dart';
import 'package:farm/backend/api_requests/wallet_api_service.dart';
import 'package:farm/backend/services/api_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _liveJwt() {
  final header = base64Url.encode(utf8.encode('{"alg":"none"}'));
  final exp =
      DateTime.now().toUtc().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
          1000;
  final payload = base64Url.encode(utf8.encode('{"exp":$exp,"sub":"user-1"}'));
  return '$header.$payload.sig';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    dotenv.loadFromString(
      envString: 'API_BASE_URL=https://api.example.com/api/v1',
      isOptional: true,
    );
    FFAppState.reset();
    await FFAppState().initializePersistedState();
    FFAppState().accessToken = _liveJwt();
  });

  tearDown(() {
    ApiService.client = http.Client();
    FFAppState.reset();
  });

  test('WalletApiService.getTransaction calls /transactions/:id', () async {
    Uri? requestedUri;
    String? requestedMethod;

    ApiService.client = MockClient((request) async {
      requestedUri = request.url;
      requestedMethod = request.method;
      return http.Response(
        jsonEncode({
          'data': {'id': 'tx-42', 'status': 'completed'},
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final result = await WalletApiService.getTransaction(txId: 'tx-42');

    expect(requestedMethod, 'GET');
    expect(requestedUri?.path, endsWith('/transactions/tx-42'));
    expect(requestedUri?.path, isNot(contains('/wallet/transactions/')));
    expect(result['id'], 'tx-42');
  });
}
