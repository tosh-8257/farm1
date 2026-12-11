import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '/backend/api_requests/fam_bridge_api.dart';
import '/backend/services/api_service.dart';
import '/pages/business/ops/ops_ui.dart';
import 'evm_wallet.dart';

/// Bridge FAM between Algorand, Base, Arbitrum, Optimism, BNB Chain, Polygon
/// and Avalanche (Wormhole NTT), directly in the app:
///  - From Algorand: sent from the user's FΛЯM wallet by the server.
///  - From an EVM chain: signed in the user's browser wallet, then redeemed
///    automatically on Algorand by the server relayer.
class FamBridgePage extends StatefulWidget {
  const FamBridgePage({super.key, EvmWallet? wallet}) : _wallet = wallet;
  final EvmWallet? _wallet;

  static String routeName = 'famBridge';
  static String routePath = '/fam-bridge';

  @override
  State<FamBridgePage> createState() => _FamBridgePageState();
}

const famBridgeStepLabels = [
  'Sent on source',
  'Waiting for Wormhole finality',
  'Redeeming on destination',
  'Completed',
];

/// Human label of a transfer's progress, from GET /fam-bridge/transfers.
String famBridgeStepLabel(Map<String, dynamic> t) {
  if (t['status'] == 'failed') return 'Failed';
  if (t['claimable'] == true) return 'Ready to claim';
  final s = t['step'];
  final i = s is int ? s : 0;
  return famBridgeStepLabels[i.clamp(0, 3)];
}

class _FamBridgePageState extends State<FamBridgePage> {
  late final EvmWallet _wallet = widget._wallet ?? createEvmWallet();
  final _amount = TextEditingController();
  final _recipient = TextEditingController();
  final _txHash = TextEditingController();
  String _from = 'ALGORAND';
  String _to = 'BASE';
  List<Map<String, dynamic>> _chains = const [];
  List<Map<String, dynamic>> _transfers = const [];
  String? _famAddress;
  String? _evmAccount;
  bool _loading = true;
  bool _busy = false;
  bool _enabled = false;
  String? _message;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _amount.dispose();
    _recipient.dispose();
    _txHash.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await FamBridgeApi.status();
      Map<String, dynamic>? fam;
      try {
        final r = await ApiService.request(method: 'GET', path: '/fam');
        final d = r['data'];
        fam = d is Map ? Map<String, dynamic>.from(d) : null;
      } catch (_) {}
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
        if (_chains.isNotEmpty) _to = '${_chains.first['key']}';
        final w = fam?['wallet'];
        _famAddress = w is Map ? w['address']?.toString() : null;
        _loading = false;
      });
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = e.toString();
      });
    }
  }

  Future<void> _refresh() async {
    if (!_enabled) return;
    try {
      final t = await FamBridgeApi.transfers();
      if (mounted) setState(() => _transfers = t);
    } catch (_) {}
  }

  String _label(String k) => k == 'ALGORAND'
      ? 'Algorand'
      : '${_chains.firstWhere((c) => c['key'] == k, orElse: () => {'label': k})['label']}';

  Map<String, dynamic> _chain(String k) =>
      _chains.firstWhere((c) => c['key'] == k, orElse: () => {});

  void _setFrom(String v) {
    setState(() {
      _from = v;
      if (_to == _from) {
        _to = v == 'ALGORAND' ? '${_chains.first['key']}' : 'ALGORAND';
      }
      if (_from != 'ALGORAND' && _to == 'ALGORAND' && _famAddress != null) {
        _recipient.text = _famAddress!;
      } else if (_recipient.text == _famAddress) {
        _recipient.clear();
      }
    });
  }

  void _setTo(String v) {
    setState(() {
      _to = v;
      if (_to == 'ALGORAND' && _famAddress != null) {
        _recipient.text = _famAddress!;
      } else if (_recipient.text == _famAddress) {
        _recipient.clear();
      }
    });
  }

  Future<void> _run(Future<String> Function() job) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final m = await job();
      if (mounted) setState(() => _message = m);
    } catch (e) {
      if (mounted) {
        setState(() => _message = e.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      await _refresh();
    }
  }

  Future<String> _ensureEvm(String chainKey) async {
    final acct = _evmAccount ?? await _wallet.connect();
    _evmAccount = acct;
    final hex =
        '0x${(_chain(chainKey)['evmChainId'] as num).toInt().toRadixString(16)}';
    await _wallet.switchChain(hex);
    return acct;
  }

  Future<void> _useMyWallet() async {
    await _run(() async {
      final a = _evmAccount ?? await _wallet.connect();
      _evmAccount = a;
      _recipient.text = a;
      return 'Wallet connected.';
    });
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text.trim());
    final to = _recipient.text.trim();
    if (amount == null || amount <= 0) {
      setState(() => _message = 'Enter an amount.');
      return;
    }
    if (to.isEmpty) {
      setState(() => _message = 'Enter the receiving address.');
      return;
    }
    if (_from == 'ALGORAND') {
      final key =
          'br-${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(1 << 30)}';
      await _run(() async {
        await FamBridgeApi.send(
          to: _to,
          amount: amount,
          recipient: to,
          idempotencyKey: key,
        );
        _amount.clear();
        return 'Sent from your FΛЯM wallet. It arrives on ${_label(_to)} '
            'after Wormhole finality (a few minutes).';
      });
      return;
    }
    await _run(() async {
      final acct = await _ensureEvm(_from);
      final calls = await FamBridgeApi.walletCalls(
        from: _from,
        to: _to,
        amount: amount,
        recipient: to,
      );
      final ap = Map<String, dynamic>.from(calls['approve'] as Map);
      final tr = Map<String, dynamic>.from(calls['transfer'] as Map);
      final h1 = await _wallet.send(
        from: acct,
        to: '${ap['to']}',
        data: '${ap['data']}',
        value: '${ap['value']}',
      );
      await _wallet.waitMined(h1);
      final h2 = await _wallet.send(
        from: acct,
        to: '${tr['to']}',
        data: '${tr['data']}',
        value: '${tr['value']}',
      );
      await _wallet.waitMined(h2);
      await FamBridgeApi.register(chain: _from, txHash: h2);
      _amount.clear();
      return 'Sent from ${_label(_from)}. We deliver it to ${_label(_to)} '
          'automatically once Wormhole confirms it.';
    });
  }

  Future<void> _register() async {
    final h = _txHash.text.trim();
    if (h.isEmpty || _from == 'ALGORAND') return;
    await _run(() async {
      await FamBridgeApi.register(chain: _from, txHash: h);
      _txHash.clear();
      return 'Got it. We will deliver this transfer automatically.';
    });
  }

  Future<void> _claim(Map<String, dynamic> t) async {
    await _run(() async {
      final c = await FamBridgeApi.claim('${t['id']}');
      final acct = await _ensureEvm('${t['to']}');
      final h = await _wallet.send(
        from: acct,
        to: '${c['to']}',
        data: '${c['data']}',
        value: '${c['value']}',
      );
      await _wallet.waitMined(h);
      return 'Claimed on ${_label('${t['to']}')}.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color;
    final keys = ['ALGORAND', ..._chains.map((c) => '${c['key']}')];
    final fromItems = keys
        .map((k) => DropdownMenuItem(value: k, child: Text(_label(k))))
        .toList();
    final toItems = keys
        .where((k) => k != _from)
        .map((k) => DropdownMenuItem(value: k, child: Text(_label(k))))
        .toList();
    final evmSource = _from != 'ALGORAND';
    return BizScaffold(
      title: 'Bridge FAM',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_enabled
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Bridging is switched off right now. Please check back later.',
                style: theme.textTheme.bodyLarge,
              ),
            )
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  DropdownButtonFormField<String>(
                    key: ValueKey('fam-from-$_from'),
                    initialValue: _from,
                    decoration: const InputDecoration(labelText: 'From'),
                    items: fromItems,
                    onChanged: _busy ? null : (v) => _setFrom(v ?? _from),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('fam-to-$_to-$_from'),
                    initialValue: _to,
                    decoration: const InputDecoration(labelText: 'To'),
                    items: toItems,
                    onChanged: _busy ? null : (v) => _setTo(v ?? _to),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('fam-bridge-amount'),
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount (FAM)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('fam-bridge-recipient'),
                    controller: _recipient,
                    decoration: InputDecoration(
                      labelText: _to == 'ALGORAND'
                          ? 'Receiving Algorand address'
                          : 'Receiving 0x address on ${_label(_to)}',
                    ),
                  ),
                  if (_to != 'ALGORAND' && _wallet.available)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _busy ? null : _useMyWallet,
                        child: const Text('Use my browser wallet address'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    evmSource
                        ? 'You sign 2 steps in your browser wallet (approve, then '
                              'send) and pay a little ${_chain(_from)['gasToken'] ?? 'gas'}. '
                              'We deliver to ${_label(_to)} automatically.'
                        : 'Sent from your FΛЯM wallet. Network fees are on us.',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  if (evmSource && !_wallet.available)
                    Text(
                      'To send from ${_label(_from)}, open the FΛЯM web app '
                      'in a browser with an EVM wallet (MetaMask, Coinbase, '
                      'Rabby). From Algorand works right here.',
                      style: TextStyle(color: muted),
                    )
                  else
                    ElevatedButton(
                      key: const Key('fam-bridge-submit'),
                      onPressed: _busy ? null : _submit,
                      child: Text(_busy ? 'Working…' : 'Bridge FAM'),
                    ),
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(_message!, key: const Key('fam-bridge-message')),
                  ],
                  if (evmSource) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Already sent from ${_label(_from)}?',
                      style: theme.textTheme.titleSmall,
                    ),
                    TextField(
                      controller: _txHash,
                      decoration: const InputDecoration(
                        labelText: 'Paste the transaction hash (0x…)',
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _busy ? null : _register,
                        child: const Text('Deliver it for me'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text('Your transfers', style: theme.textTheme.titleMedium),
                  if (_transfers.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'No transfers yet.',
                        style: TextStyle(color: muted),
                      ),
                    ),
                  for (final t in _transfers) _transferTile(t, muted),
                ],
              ),
            ),
    );
  }

  Widget _transferTile(Map<String, dynamic> t, Color? muted) {
    final step = t['step'] is int ? t['step'] as int : 0;
    final failed = t['status'] == 'failed';
    final links = <Widget>[
      for (final e in [
        ['Source', t['source_explorer']],
        ['Wormhole', t['wormholescan']],
        ['Destination', t['dest_explorer']],
      ])
        if (e[1] != null)
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse('${e[1]}'),
              mode: LaunchMode.externalApplication,
            ),
            child: Text('${e[0]}'),
          ),
    ];
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${t['amount']} FAM · ${_label('${t['from']}')} → ${_label('${t['to']}')}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            if (!failed) LinearProgressIndicator(value: (step + 1) / 4),
            const SizedBox(height: 6),
            Text(
              famBridgeStepLabel(t),
              style: TextStyle(color: failed ? Colors.red : muted),
            ),
            if (failed && t['error'] != null)
              Text(
                '${t['error']}',
                style: TextStyle(color: muted, fontSize: 11),
              ),
            if (t['claimable'] == true && _wallet.available)
              ElevatedButton(
                onPressed: _busy ? null : () => _claim(t),
                child: Text('Claim on ${_label('${t['to']}')}'),
              ),
            Wrap(children: links),
          ],
        ),
      ),
    );
  }
}
