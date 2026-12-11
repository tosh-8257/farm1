import 'package:flutter/material.dart';

import '/backend/api_requests/fam_bridge_api.dart';
import '/pages/business/ops/ops_ui.dart';
import 'fam_wallet_connector.dart';

/// "Send FAM to another chain": Algorand <-> Base with Wormhole NTT.
/// Hidden behind the server flag FAM_MULTICHAIN_ENABLED (off by default).
class FamBridgePage extends StatefulWidget {
  const FamBridgePage({super.key, FamWalletConnector? wallet})
      : _wallet = wallet;
  final FamWalletConnector? _wallet;

  static String routeName = 'famBridge';
  static String routePath = '/fam-bridge';

  @override
  State<FamBridgePage> createState() => _FamBridgePageState();
}

class _FamBridgePageState extends State<FamBridgePage> {
  late final FamWalletConnector _wallet =
      widget._wallet ?? NotYetConnectedWallet();
  final _amount = TextEditingController();
  final _recipient = TextEditingController();
  bool _toBase = true;
  bool _loading = true;
  bool _busy = false;
  bool _enabled = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _recipient.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await FamBridgeApi.status();
      if (!mounted) return;
      setState(() {
        _enabled = s['enabled'] == true;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _enabled = false;
        _loading = false;
      });
    }
  }

  Future<void> _send() async {
    final amount = double.tryParse(_amount.text.trim());
    final recipient = _recipient.text.trim();
    if (amount == null || amount <= 0 || recipient.isEmpty) {
      setState(() => _message = 'Enter an amount and a receiving address.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await _wallet.connect(evm: !_toBase);
      final sender =
          (_toBase ? _wallet.algorandAddress : _wallet.evmAddress) ?? '';
      final plan = await FamBridgeApi.prepare(
        from: _toBase ? 'ALGORAND' : 'BASE',
        to: _toBase ? 'BASE' : 'ALGORAND',
        amount: amount,
        sender: sender,
        recipient: recipient,
      );
      final txId = await _wallet.signAndSubmit(plan);
      final links = await FamBridgeApi.track(
        chain: _toBase ? 'ALGORAND' : 'BASE',
        txId: txId,
      );
      if (!mounted) return;
      setState(() => _message =
          'Sent. Track it here: ${links['wormholeScan'] ?? txId}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _message = e is UnsupportedError
          ? '${e.message}'
          : 'Could not send FAM. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BizScaffold(
      title: 'Send FAM to another chain',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_enabled
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Coming soon: move FAM between Algorand and Base '
                    'with your Pera wallet.',
                    style: theme.textTheme.bodyLarge,
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                            value: true, label: Text('Algorand → Base')),
                        ButtonSegment(
                            value: false, label: Text('Base → Algorand')),
                      ],
                      selected: {_toBase},
                      onSelectionChanged: (s) =>
                          setState(() => _toBase = s.first),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _amount,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Amount (FAM)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _recipient,
                      decoration: InputDecoration(
                        labelText: _toBase
                            ? 'Receiving 0x address on Base'
                            : 'Receiving Algorand address (opted in to FAM)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _toBase
                          ? 'You sign in Pera. A small ALGO fee pays the bridge.'
                          : 'You sign in Pera on Base. You need a little ETH on Base for fees.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _send,
                      child: Text(_busy ? 'Working…' : 'Connect Pera and send'),
                    ),
                    if (_message != null) ...[
                      const SizedBox(height: 16),
                      Text(_message!),
                    ],
                  ],
                ),
    );
  }
}
