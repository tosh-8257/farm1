import '/backend/services/api_service.dart';

/// FAM multichain (Wormhole NTT). Server flag FAM_MULTICHAIN_ENABLED decides
/// if this is on. The server never holds keys: the user signs in Pera.
class FamBridgeApi {
  static Map<String, dynamic> _data(Map<String, dynamic> r) {
    final d = r['data'];
    return d is Map ? Map<String, dynamic>.from(d) : r;
  }

  static Future<Map<String, dynamic>> status() async =>
      _data(await ApiService.request(method: 'GET', path: '/fam-bridge/status'));

  static Future<Map<String, dynamic>> prepare({
    required String from,
    required String to,
    required double amount,
    required String sender,
    required String recipient,
  }) async =>
      _data(await ApiService.request(
        method: 'POST',
        path: '/fam-bridge/prepare',
        body: {
          'from': from,
          'to': to,
          'amount': amount,
          'sender': sender,
          'recipient': recipient,
        },
      ));

  static Future<Map<String, dynamic>> track({
    required String chain,
    required String txId,
  }) async =>
      _data(await ApiService.request(
        method: 'GET',
        path: '/fam-bridge/track?chain=${Uri.encodeQueryComponent(chain)}'
            '&txId=${Uri.encodeQueryComponent(txId)}',
      ));
}
