import '/backend/services/api_service.dart';

/// FAM multichain (Wormhole NTT). Server flag FAM_MULTICHAIN_ENABLED decides
/// if this is on. Algorand -> EVM is sent from the user's FΛЯM wallet by the
/// server; EVM -> Algorand is signed in the user's own browser wallet and then
/// redeemed automatically by the server relayer.
class FamBridgeApi {
  static Map<String, dynamic> _data(Map<String, dynamic> r) {
    final d = r['data'];
    return d is Map ? Map<String, dynamic>.from(d) : r;
  }

  static Future<Map<String, dynamic>> status() async => _data(
    await ApiService.request(method: 'GET', path: '/fam-bridge/status'),
  );

  /// FΛЯM Algorand wallet -> EVM chain.
  static Future<Map<String, dynamic>> send({
    required String to,
    required double amount,
    required String recipient,
    required String idempotencyKey,
  }) async => _data(
    await ApiService.request(
      method: 'POST',
      path: '/fam-bridge/send',
      timeoutSeconds: 60,
      body: {
        'to': to,
        'amount': amount,
        'recipient': recipient,
        'idempotency_key': idempotencyKey,
      },
    ),
  );

  /// approve + transfer calldata for the user's browser wallet.
  static Future<Map<String, dynamic>> walletCalls({
    required String from,
    required String to,
    required double amount,
    required String recipient,
  }) async => _data(
    await ApiService.request(
      method: 'POST',
      path: '/fam-bridge/wallet-calls',
      body: {'from': from, 'to': to, 'amount': amount, 'recipient': recipient},
    ),
  );

  static Future<Map<String, dynamic>> register({
    required String chain,
    required String txHash,
  }) async => _data(
    await ApiService.request(
      method: 'POST',
      path: '/fam-bridge/register',
      body: {'chain': chain, 'tx_hash': txHash},
    ),
  );

  static Future<List<Map<String, dynamic>>> transfers() async {
    final r = await ApiService.request(
      method: 'GET',
      path: '/fam-bridge/transfers',
    );
    final d = r['data'];
    final list = d is List
        ? d
        : (d is Map && d['data'] is List ? d['data'] as List : const []);
    return list
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  static Future<Map<String, dynamic>> claim(String id) async => _data(
    await ApiService.request(
      method: 'GET',
      path: '/fam-bridge/transfers/$id/claim',
    ),
  );
}
