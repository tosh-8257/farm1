import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'evm_wallet.dart';

extension type _Eip1193(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(JSObject args);
}

class _BrowserEvmWallet implements EvmWallet {
  JSObject? get _eth {
    final e = globalContext['ethereum'];
    return e is JSObject ? e : null;
  }

  @override
  bool get available => _eth != null;

  Future<Object?> _req(String method, [List<Object?>? params]) async {
    final eth = _eth;
    if (eth == null) {
      throw StateError('No browser wallet found. Install MetaMask or similar.');
    }
    final args = <String, Object?>{'method': method};
    if (params != null) args['params'] = params;
    try {
      final r = await _Eip1193(eth).request(args.jsify()! as JSObject).toDart;
      return r?.dartify();
    } catch (e) {
      final m = e.toString();
      if (m.contains('4001') || m.toLowerCase().contains('reject')) {
        throw StateError('You cancelled in your wallet.');
      }
      rethrow;
    }
  }

  @override
  Future<String> connect() async {
    final a = await _req('eth_requestAccounts');
    if (a is List && a.isNotEmpty) return a.first.toString();
    throw StateError('No wallet account was shared.');
  }

  @override
  Future<void> switchChain(String chainIdHex) async {
    final cur = await _req('eth_chainId');
    if (cur.toString().toLowerCase() == chainIdHex.toLowerCase()) return;
    await _req('wallet_switchEthereumChain', [
      {'chainId': chainIdHex},
    ]);
  }

  @override
  Future<String> send({
    required String from,
    required String to,
    required String data,
    required String value,
  }) async {
    final h = await _req('eth_sendTransaction', [
      {'from': from, 'to': to, 'data': data, 'value': value},
    ]);
    return h.toString();
  }

  @override
  Future<void> waitMined(String hash) async {
    for (var i = 0; i < 120; i++) {
      final r = await _req('eth_getTransactionReceipt', [hash]);
      if (r is Map) {
        if (r['status'].toString() == '0x1') return;
        throw StateError('The transaction failed on chain.');
      }
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    throw StateError('Still waiting for the transaction. Check your wallet.');
  }
}

EvmWallet createEvmWallet() => _BrowserEvmWallet();
