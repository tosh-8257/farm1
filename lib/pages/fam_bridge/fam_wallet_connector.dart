/// Signs a FAM bridge plan in the user's own wallet.
///
/// Draft: the production implementation connects Pera over WalletConnect v2
/// (Reown) — Algorand namespace `algorand:mainnet` for Algorand -> Base, and
/// EVM namespace `eip155:8453` (Pera Universal Wallet 0x account) for
/// Base -> Algorand — then builds the NTT transfer with the Folks Finance
/// Wormhole NTT SDK. Adding the WalletConnect package is held back until
/// Anthony approves the mainnet setup, so this draft ships no new dependency.
abstract class FamWalletConnector {
  /// Connected Algorand address, or null.
  String? get algorandAddress;

  /// Connected EVM (0x) address, or null.
  String? get evmAddress;

  Future<void> connect({required bool evm});

  /// Signs and submits the plan; returns the source-chain transaction id.
  Future<String> signAndSubmit(Map<String, dynamic> plan);
}

/// Placeholder used until WalletConnect is wired. Never signs anything.
class NotYetConnectedWallet implements FamWalletConnector {
  @override
  String? get algorandAddress => null;

  @override
  String? get evmAddress => null;

  @override
  Future<void> connect({required bool evm}) async {
    throw UnsupportedError('Pera connection is coming soon');
  }

  @override
  Future<String> signAndSubmit(Map<String, dynamic> plan) async {
    throw UnsupportedError('Pera connection is coming soon');
  }
}
