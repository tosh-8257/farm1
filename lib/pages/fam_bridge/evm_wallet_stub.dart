import 'evm_wallet.dart';

class _NoEvmWallet implements EvmWallet {
  @override
  bool get available => false;
  Never _no() => throw StateError(
    'Open the FΛЯM web app in a browser with an EVM wallet to do this.',
  );
  @override
  Future<String> connect() async => _no();
  @override
  Future<void> switchChain(String chainIdHex) async => _no();
  @override
  Future<String> send({
    required String from,
    required String to,
    required String data,
    required String value,
  }) async => _no();
  @override
  Future<void> waitMined(String hash) async => _no();
}

EvmWallet createEvmWallet() => _NoEvmWallet();
