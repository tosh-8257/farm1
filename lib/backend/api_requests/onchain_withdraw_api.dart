import '/backend/services/api_service.dart';

/// On-chain withdrawals: ALGO, FARM or USDC on Algorand. The server decides
/// fee, rate, limits and opt-in; the app only previews what it returns.
class OnchainWithdrawApi {
  static Map<String, dynamic> _data(Map<String, dynamic> r) {
    final d = r['data'];
    return d is Map ? Map<String, dynamic>.from(d) : r;
  }

  static Future<Map<String, dynamic>> options() async =>
      _data(await ApiService.request(method: 'GET', path: '/withdraw/onchain/options'));

  static Future<Map<String, dynamic>> quote({
    required String asset,
    required double amount,
    String? address,
  }) async =>
      _data(await ApiService.request(
        method: 'POST',
        path: '/withdraw/onchain/quote',
        body: {
          'asset': asset,
          'amount': amount,
          if (address != null && address.isNotEmpty) 'address': address,
        },
      ));

  /// [body] carries asset, amount, address, idempotency_key and the PIN or
  /// biometric fields from PaymentConfirmation.authFields().
  static Future<Map<String, dynamic>> create(Map<String, dynamic> body) =>
      ApiService.request(method: 'POST', path: '/withdraw/onchain', body: body);

  static Future<Map<String, dynamic>> status(String reference) async =>
      _data(await ApiService.request(method: 'GET', path: '/withdraw/onchain/$reference'));
}
