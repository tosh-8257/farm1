import 'evm_wallet_stub.dart'
    if (dart.library.js_interop) 'evm_wallet_web.dart'
    as impl;

/// Browser EVM wallet (EIP-1193: MetaMask, Coinbase, Rabby, Pera EVM...).
/// On mobile builds there is no injected wallet, so [available] is false.
abstract class EvmWallet {
  bool get available;
  Future<String> connect();
  Future<void> switchChain(String chainIdHex);
  Future<String> send({
    required String from,
    required String to,
    required String data,
    required String value,
  });

  /// Waits until the tx is mined. Throws if it reverted.
  Future<void> waitMined(String hash);
}

EvmWallet createEvmWallet() => impl.createEvmWallet();
