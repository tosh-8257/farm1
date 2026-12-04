import '/backend/services/api_service.dart';
import '/pages/ecosystem/ecosystem_api.dart';
import 'lipa_na_farm_logic.dart';

class LipaNaFarmApi {
  static Future<bool> enabled() async {
    final status = await EcosystemApi.platformStatus();
    return lipaEnabledFromStatus(status);
  }

  static Future<Map<String, dynamic>> config() async =>
      ApiService.request(method: 'GET', path: '/lipa-na-farm/config');

  static Map<String, dynamic> _target(
    LipaKind kind,
    String number,
    String account,
    int amount,
  ) => {
    'kind': kind.api,
    'destination': kind == LipaKind.mobile
        ? (normalizeKenyanMobile(number) ?? number.trim())
        : number.trim(),
    if (kind == LipaKind.paybill) 'accountReference': account.trim(),
    'amount': amount,
  };

  static Future<Map<String, dynamic>> quote({
    required LipaKind kind,
    required String number,
    String account = '',
    required int amount,
  }) async {
    final r = await ApiService.request(
      method: 'POST',
      path: '/lipa-na-farm/quote',
      body: _target(kind, number, account, amount),
    );
    return lipaBody(r, 'total');
  }

  /// [auth] is PaymentConfirmation.authFields(): pin, or biometric_auth +
  /// device_fingerprint.
  static Future<Map<String, dynamic>> pay({
    required LipaKind kind,
    required String number,
    String account = '',
    required int amount,
    required String idempotencyKey,
    required Map<String, dynamic> auth,
    bool saveRecipient = false,
  }) async {
    final r = await ApiService.request(
      method: 'POST',
      path: '/lipa-na-farm/pay',
      timeoutSeconds: 45,
      body: {
        ..._target(kind, number, account, amount),
        'idempotencyKey': idempotencyKey,
        'saveRecipient': saveRecipient,
        ...auth,
      },
    );
    final body = lipaBody(r, 'receipt');
    final receipt = body['receipt'];
    return receipt is Map ? Map<String, dynamic>.from(receipt) : body;
  }

  static Future<Map<String, dynamic>> receipt(String id) async => lipaBody(
    await ApiService.request(method: 'GET', path: '/lipa-na-farm/payments/$id'),
    'reference',
  );

  static Future<List<Map<String, dynamic>>> history() async {
    final r = await ApiService.request(
      method: 'GET',
      path: '/lipa-na-farm/payments?limit=20',
    );
    final list = r['data'];
    return [
      if (list is List)
        for (final x in list)
          if (x is Map) Map<String, dynamic>.from(x),
    ];
  }

  static Future<List<Map<String, dynamic>>> recentRecipients() async {
    final r = lipaBody(
      await ApiService.request(method: 'GET', path: '/lipa-na-farm/recipients'),
      'recent',
    );
    final saved = r['saved'];
    final recent = r['recent'];
    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final list in [saved, recent]) {
      if (list is! List) continue;
      for (final x in list) {
        if (x is! Map) continue;
        final m = Map<String, dynamic>.from(x);
        if (seen.add('${m['id']}')) out.add(m);
      }
    }
    return out;
  }
}
