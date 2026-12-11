import 'package:flutter/material.dart';

import '/backend/api_requests/fam_bridge_api.dart';
import '/pages/business/ops/ops_ui.dart';
import 'fam_wallet_connector.dart';

/// "Send FAM to another chain": Algorand, Base, Arbitrum, Optimism, BNB Chain,
/// Polygon and Avalanche with Wormhole NTT.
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
  String _from = 'ALGORAND';
  String _to = 'BASE';
  List<Map<String, dynamic>> _chains = const [];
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
        final c = s['chains'];
        _chains = c is List
            ? c
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList()
            : const [];
        if (_chains.isNotEmpty && !_chains.any((e) => e['key'] == _to)) {
          _to = _chains.first['key'].toString();
        }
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
      final fromAlgo = _from == 'ALGORAND';
      await _wallet.connect(evm: !fromAlgo);
      final sender =
          (fromAlgo ? _wallet.algorandAddress : _wallet.evmAddress) ?? '';
      final plan = await FamBridgeApi.prepare(
        from: _from,
        to: _to,
        amount: amount,
        sender: sender,
        recipient: recipient,
      );
      final txId = await _wallet.signAndSubmit(plan);
      final links = await FamBridgeApi.track(chain: _from, txId: txId);
      if (!mounted) return;
      setState(
        () =>
            _message = 'Sent. Track it here: ${links['wormholeScan'] ?? txId}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _message = e is UnsupportedError
            ? '${e.message}'
            : 'Could not send FAM. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final toAlgo = _to == 'ALGORAND';
    final fromAlgo = _from == 'ALGORAND';
    final options = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: 'ALGORAND', child: Text('Algorand')),
      for (final c in _chains)
        DropdownMenuItem(
          value: c['key'].toString(),
          child: Text('${c['label']}'),
        ),
    ];
    String label(String k) => k == 'ALGORAND'
        ? 'Algorand'
        : '${_chains.firstWhere((c) => c['key'] == k, orElse: () => {'label': k})['label']}';
    String gas(String k) => k == 'ALGORAND'
        ? 'ALGO'
        : '${_chains.firstWhere((c) => c['key'] == k, orElse: () => {'gasToken': 'gas'})['gasToken']}';
    return BizScaffold(
      title: 'Send FAM to another chain',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_enabled
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Coming soon: move FAM between Algorand, Base, Arbitrum, '
                'Optimism, BNB Chain, Polygon and Avalanche with your '
                'Pera wallet.',
                style: theme.textTheme.bodyLarge,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey('fam-from-$_from'),
                  initialValue: _from,
                  decoration: const InputDecoration(labelText: 'From'),
                  items: options,
                  onChanged: (v) => setState(() {
                    _from = v ?? _from;
                    if (_to == _from) {
                      _to = options
                          .map((o) => o.value!)
                          .firstWhere((k) => k != _from);
                    }
                  }),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('fam-to-$_to-$_from'),
                  initialValue: _to,
                  decoration: const InputDecoration(labelText: 'To'),
                  items: options.where((o) => o.value != _from).toList(),
                  onChanged: (v) => setState(() => _to = v ?? _to),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Amount (FAM)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _recipient,
                  decoration: InputDecoration(
                    labelText: toAlgo
                        ? 'Receiving Algorand address (opted in to FAM)'
                        : 'Receiving 0x address on ${label(_to)}',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  (fromAlgo
                          ? 'You sign in Pera. A small ALGO fee pays the bridge. '
                          : 'You sign in Pera on ${label(_from)}. You need a little ${gas(_from)} for fees. ') +
                      'After the Wormhole guardians confirm, finish the transfer on ${label(_to)}'
                          '${toAlgo ? '' : ' (you need a little ${gas(_to)} there too)'}. '
                          'Limit: 50,000 FAM per day.',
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
