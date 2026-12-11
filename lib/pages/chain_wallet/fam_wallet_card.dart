import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:farm/core/glass.dart';

import '/backend/services/api_service.dart';

/// What the FAM card should show, from GET /fam `data`.
enum FamCardState { hidden, noWallet, needsOptIn, ready, unknown }

FamCardState famCardState(Map<String, dynamic>? data) {
  if (data == null || data['enabled'] != true) return FamCardState.hidden;
  final w = data['wallet'];
  if (w is! Map) return FamCardState.noWallet;
  final o = w['opted_in'];
  if (o == true) return FamCardState.ready;
  if (o == false) return FamCardState.needsOptIn;
  return FamCardState.unknown;
}

/// FAM (FARM Coin) balance and receive set-up, shown under the Algorand
/// address. Kept apart from the FARM balance. Hidden while FAM is off.
class FamWalletCard extends StatefulWidget {
  const FamWalletCard({super.key});

  @override
  State<FamWalletCard> createState() => _FamWalletCardState();
}

class _FamWalletCardState extends State<FamWalletCard> {
  Map<String, dynamic>? _data;
  bool _busy = false;
  String? _msg;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await ApiService.getFam();
      if (!mounted) return;
      setState(
        () => _data = r['data'] is Map
            ? Map<String, dynamic>.from(r['data'] as Map)
            : null,
      );
    } catch (_) {
      if (mounted) setState(() => _data = null);
    }
  }

  Future<void> _optIn() async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      await ApiService.famOptIn();
      await _load();
    } catch (e) {
      if (mounted) {
        setState(
          () => _msg = e is ApiServiceException
              ? e.message
              : 'Could not set up FAM. Try again later.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _action(String kind) async {
    final input = await showModalBottomSheet<FamActionInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FamActionSheet(kind: kind),
    );
    if (input == null || !mounted) return;
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      final r = kind == 'send'
          ? await ApiService.famSend(
              amount: input.amount,
              toAddress: input.address,
              toUsername: input.username,
            )
          : await ApiService.famTrade(kind, input.amount);
      final st = r['data'] is Map ? (r['data'] as Map)['status'] : null;
      if (mounted) {
        setState(() => _msg = famResultMessage(kind, input.amount, '$st'));
      }
      await _load();
    } catch (e) {
      if (mounted) {
        setState(
          () => _msg = e is ApiServiceException
              ? e.message
              : 'Could not complete that. Try again later.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = famCardState(_data);
    if (state == FamCardState.hidden) return const SizedBox.shrink();
    final ink = themedInk(context);
    final muted = themedMutedInk(context, const Color(0xFF6B6B6B));
    final w = _data?['wallet'];
    final balance = w is Map ? w['balance']?.toString() : null;
    return GlassCard(
      key: const Key('fam-wallet-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'FAM (FARM Coin)',
                  style: TextStyle(color: ink, fontWeight: FontWeight.w700),
                ),
              ),
              if (state == FamCardState.ready)
                Text(
                  '${balance ?? '—'} FAM',
                  style: TextStyle(
                    color: ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (state == FamCardState.ready)
            Text(
              'Receive FAM (asset ${_data?['asset_id']}) at the address above. FAM is separate from your FARM balance. 1 FAM = 1 FARM.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          if (state == FamCardState.ready &&
              (_data?['buy_sell_enabled'] == true ||
                  _data?['send_enabled'] == true)) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_data?['buy_sell_enabled'] == true) ...[
                  OutlinedButton(
                    key: const Key('fam-buy'),
                    onPressed: _busy ? null : () => _action('buy'),
                    child: const Text('Buy FAM'),
                  ),
                  OutlinedButton(
                    key: const Key('fam-sell'),
                    onPressed: _busy ? null : () => _action('sell'),
                    child: const Text('Sell FAM'),
                  ),
                ],
                if (_data?['send_enabled'] == true)
                  OutlinedButton(
                    key: const Key('fam-send'),
                    onPressed: _busy ? null : () => _action('send'),
                    child: const Text('Send FAM'),
                  ),
              ],
            ),
          ],
          if (state == FamCardState.ready) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('fam-bridge'),
              icon: const Icon(Icons.swap_horiz),
              onPressed: () => context.push('/fam-bridge'),
              label: const Text('Bridge to other chains'),
            ),
          ],
          if (state == FamCardState.needsOptIn) ...[
            Text(
              'Turn on FAM to receive referral rewards and FAM payments in this wallet. It is free for you.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('fam-optin-button'),
              onPressed: _busy ? null : _optIn,
              child: Text(_busy ? 'Setting up…' : 'Turn on FAM'),
            ),
          ],
          if (state == FamCardState.noWallet)
            Text(
              'Your wallet is still being set up.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          if (state == FamCardState.unknown)
            Text(
              'Could not check FAM right now. Pull to refresh later.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          if (_msg != null) ...[
            const SizedBox(height: 6),
            Text(_msg!, style: TextStyle(color: muted, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

/// Plain message after a FAM action, from the order status.
String famResultMessage(String kind, double amount, String status) {
  final a = amount == amount.roundToDouble()
      ? amount.toStringAsFixed(0)
      : amount.toString();
  if (status == 'completed') {
    switch (kind) {
      case 'buy':
        return 'Bought $a FAM for $a FARM.';
      case 'sell':
        return 'Sold $a FAM for $a FARM.';
      default:
        return 'Sent $a FAM.';
    }
  }
  return 'Processing. Your balance updates in a minute.';
}

class FamActionInput {
  FamActionInput(this.amount, {this.address, this.username});
  final double amount;
  final String? address;
  final String? username;
}

/// Parses "to": an Algorand address (58 chars, A-Z2-7) or a @username.
({String? address, String? username}) parseFamRecipient(String raw) {
  final v = raw.trim();
  if (RegExp(r'^[A-Z2-7]{58}$').hasMatch(v))
    return (address: v, username: null);
  if (v.isEmpty) return (address: null, username: null);
  return (address: null, username: v.replaceFirst('@', ''));
}

class FamActionSheet extends StatefulWidget {
  const FamActionSheet({super.key, required this.kind});
  final String kind;

  @override
  State<FamActionSheet> createState() => _FamActionSheetState();
}

class _FamActionSheetState extends State<FamActionSheet> {
  final _amount = TextEditingController();
  final _to = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _amount.dispose();
    _to.dispose();
    super.dispose();
  }

  void _submit() {
    final a = double.tryParse(_amount.text.trim());
    if (a == null || a <= 0) {
      setState(() => _err = 'Enter an amount above 0.');
      return;
    }
    if (widget.kind == 'send') {
      final r = parseFamRecipient(_to.text);
      if (r.address == null && r.username == null) {
        setState(() => _err = 'Enter an Algorand address or @username.');
        return;
      }
      Navigator.pop(
        context,
        FamActionInput(a, address: r.address, username: r.username),
      );
      return;
    }
    Navigator.pop(context, FamActionInput(a));
  }

  @override
  Widget build(BuildContext context) {
    final ink = themedInk(context);
    final muted = themedMutedInk(context, const Color(0xFF6B6B6B));
    final a = double.tryParse(_amount.text.trim()) ?? 0;
    final title = switch (widget.kind) {
      'buy' => 'Buy FAM',
      'sell' => 'Sell FAM',
      _ => 'Send FAM',
    };
    final summary = switch (widget.kind) {
      'buy' =>
        'You pay ${a > 0 ? a : 0} FARM, you get ${a > 0 ? a : 0} FAM. No fee.',
      'sell' =>
        'You give ${a > 0 ? a : 0} FAM, you get ${a > 0 ? a : 0} FARM. No fee.',
      _ => 'Network fee is paid by FΛЯM.',
    };
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: GlassCard(
        margin: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: TextStyle(
                color: ink,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('fam-amount'),
              controller: _amount,
              style: TextStyle(color: ink),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Amount (FAM)'),
              onChanged: (_) => setState(() => _err = null),
            ),
            if (widget.kind == 'send') ...[
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('fam-send-bridge'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.push('/fam-bridge');
                  },
                  child: const Text(
                    'Send to another chain (Base, BNB, Polygon…)',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('fam-to'),
                controller: _to,
                style: TextStyle(color: ink),
                decoration: const InputDecoration(
                  labelText: 'To: Algorand address or @username',
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(summary, style: TextStyle(color: muted, fontSize: 12)),
            if (_err != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _err!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            const SizedBox(height: 12),
            ElevatedButton(
              key: const Key('fam-confirm'),
              onPressed: _submit,
              child: Text(title),
            ),
          ],
        ),
      ),
    );
  }
}
