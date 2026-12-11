import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '/pages/business/ops/ops_ui.dart';
import 'lipa_na_farm_api.dart';
import 'lipa_na_farm_logic.dart';

/// Home Screen shortcut. Hidden unless platform status reports the
/// `lipa_na_farm` module as enabled.
class LipaNaFarmButton extends StatefulWidget {
  const LipaNaFarmButton({super.key, this.preview});

  /// Test hook: skips the status call.
  final bool? preview;

  @override
  State<LipaNaFarmButton> createState() => _LipaNaFarmButtonState();
}

class _LipaNaFarmButtonState extends State<LipaNaFarmButton> {
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    if (widget.preview != null) {
      _enabled = widget.preview!;
      return;
    }
    LipaNaFarmApi.enabled()
        .then((on) {
          if (mounted) setState(() => _enabled = on);
        })
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FloatingActionButton.extended(
        heroTag: 'lipa-na-farm',
        tooltip: 'Lipa na FARM',
        onPressed: () => pushPage(context, const LipaNaFarmPage()),
        icon: const Icon(Icons.payments_outlined),
        label: const Text('Lipa na FARM'),
      ),
    );
  }
}

class LipaNaFarmPage extends StatefulWidget {
  const LipaNaFarmPage({super.key, this.loadRecents = true});

  /// Test hook: skips the recent recipients call.
  final bool loadRecents;

  @override
  State<LipaNaFarmPage> createState() => _LipaNaFarmPageState();
}

class _LipaNaFarmPageState extends State<LipaNaFarmPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: LipaKind.values.length,
    vsync: this,
  );
  final _number = TextEditingController();
  final _account = TextEditingController();
  final _amount = TextEditingController();
  bool _save = false;
  String? _error;
  // One key per intended payment: a retry after a timeout reuses it so the
  // server returns the first result instead of paying twice.
  String? _pendingKey;
  String? _pendingSig;
  List<Map<String, dynamic>> _recents = const [];

  LipaKind get _kind => LipaKind.values[_tabs.index];

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging && mounted) setState(() => _error = null);
    });
    if (widget.loadRecents) {
      LipaNaFarmApi.recentRecipients()
          .then((r) {
            if (mounted) setState(() => _recents = r);
          })
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _number.dispose();
    _account.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _useRecipient(Map<String, dynamic> r) {
    final kind = lipaKindFrom(r['kind']);
    if (kind == null) return;
    setState(() {
      _tabs.index = kind.index;
      _number.text = '${r['destination'] ?? ''}';
      _account.text = '${r['account_reference'] ?? ''}';
      _error = null;
    });
  }

  Future<void> _continue() async {
    FocusScope.of(context).unfocus();
    final kind = _kind;
    final err = validateLipa(
      kind: kind,
      number: _number.text,
      account: _account.text,
      amount: _amount.text,
    );
    setState(() => _error = err);
    if (err != null) return;
    final amount = int.parse(_amount.text.trim().replaceAll(',', ''));
    final quote = await runBusy(
      context,
      () => LipaNaFarmApi.quote(
        kind: kind,
        number: _number.text,
        account: _account.text,
        amount: amount,
      ),
    );
    if (quote == null || !mounted) return;
    if (quote['sufficient_balance'] == false) {
      setState(
        () => _error =
            'Your FARM balance is too low for ${kes(asNum(quote['total']))} FARM.',
      );
      return;
    }
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LipaConfirmSheet(quote: quote),
    );
    if (confirmed != true || !mounted) return;
    final auth = await confirmWithPin(
      context,
      title: 'Confirm payment',
      message:
          'Pay KES ${kes(asNum(quote['amount']))} to ${lipaTarget(quote)}. ${kes(asNum(quote['total']))} FARM will leave your balance.',
    );
    if (auth == null || !mounted) return;
    final sig =
        '${kind.api}|${_number.text.trim()}|${_account.text.trim()}|$amount';
    if (_pendingSig != sig || _pendingKey == null) {
      _pendingSig = sig;
      _pendingKey = lipaIdempotencyKey();
    }
    final key = _pendingKey!;
    final receipt = await runBusy(
      context,
      () => LipaNaFarmApi.pay(
        kind: kind,
        number: _number.text,
        account: _account.text,
        amount: amount,
        idempotencyKey: key,
        auth: auth.authFields(),
        saveRecipient: _save,
      ),
    );
    if (receipt == null || !mounted) return;
    _pendingKey = null;
    _pendingSig = null;
    _amount.clear();
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => LipaReceiptPage(receipt: receipt)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kind;
    return BizScaffold(
      title: 'Lipa na FARM',
      actions: [
        IconButton(
          tooltip: 'Payment history',
          icon: const Icon(Icons.receipt_long_outlined),
          onPressed: () => pushPage(context, const LipaHistoryPage()),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Pay any M-Pesa till, paybill or phone number from your FARM balance. 1 FARM = 1 KES.',
            style: TextStyle(color: mutedColor(context)),
          ),
          const SizedBox(height: 12),
          BizCard(
            padding: const EdgeInsets.all(4),
            child: TabBar(
              controller: _tabs,
              labelColor: fgColor(context),
              unselectedLabelColor: mutedColor(context),
              indicatorColor: goldOn(context),
              tabs: [for (final k in LipaKind.values) Tab(text: k.label)],
            ),
          ),
          const SizedBox(height: 12),
          BizCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  key: const Key('lipa-number'),
                  controller: _number,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                  ],
                  decoration: bizInput(
                    context,
                    kind.numberLabel,
                    hint: kind == LipaKind.mobile ? '07XX XXX XXX' : null,
                  ),
                ),
                if (kind == LipaKind.paybill) ...[
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('lipa-account'),
                    controller: _account,
                    decoration: bizInput(context, 'Account number'),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  key: const Key('lipa-amount'),
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: bizInput(context, 'Amount (KES)'),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _save,
                    onChanged: (v) => setState(() => _save = v ?? false),
                    title: Text(
                      'Save this recipient',
                      style: TextStyle(color: fgColor(context)),
                    ),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ElevatedButton(
                  key: const Key('lipa-continue'),
                  style: primaryButtonStyle(context),
                  onPressed: _continue,
                  child: const Text('Continue'),
                ),
              ],
            ),
          ),
          if (_recents.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Recent and saved',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: fgColor(context),
              ),
            ),
            const SizedBox(height: 8),
            for (final r in _recents)
              BizTile(
                leading: switch (lipaKindFrom(r['kind'])) {
                  LipaKind.mobile => Icons.phone_iphone,
                  LipaKind.paybill => Icons.account_balance_outlined,
                  _ => Icons.storefront_outlined,
                },
                title: '${r['nickname'] ?? r['name'] ?? lipaTarget(r)}',
                subtitle: lipaTarget(r),
                trailing: r['saved'] == true
                    ? Icon(Icons.star, size: 18, color: goldOn(context))
                    : null,
                onTap: () => _useRecipient(r),
              ),
          ],
        ],
      ),
    );
  }
}

/// Shows recipient name, amount, fee and total before the PIN/biometric step.
class LipaConfirmSheet extends StatelessWidget {
  const LipaConfirmSheet({super.key, required this.quote});
  final Map<String, dynamic> quote;

  @override
  Widget build(BuildContext context) {
    final name = quote['recipient_name'];
    final verified = quote['name_verified'] == true;
    final bps = asNum(quote['fee_bps']);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: BizCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Confirm payment',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: fgColor(context),
                ),
              ),
              const SizedBox(height: 12),
              KeyValue('Pay to', lipaTarget(quote)),
              KeyValue(
                'Recipient',
                name == null || '$name'.isEmpty
                    ? 'Name not available. Check the number.'
                    : verified
                    ? '$name'
                    : '$name (from your saved payees)',
              ),
              KeyValue('Amount', 'KES ${kes(asNum(quote['amount']))}'),
              KeyValue(
                'Fee (${(bps / 100).toStringAsFixed(bps % 100 == 0 ? 0 : 1)}%)',
                '${kes(asNum(quote['fee']))} FARM',
              ),
              KeyValue('Total', '${kes(asNum(quote['total']))} FARM'),
              const SizedBox(height: 16),
              ElevatedButton(
                key: const Key('lipa-confirm'),
                style: primaryButtonStyle(context),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Confirm and pay'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: mutedColor(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LipaReceiptPage extends StatefulWidget {
  const LipaReceiptPage({super.key, required this.receipt});
  final Map<String, dynamic> receipt;

  @override
  State<LipaReceiptPage> createState() => _LipaReceiptPageState();
}

class _LipaReceiptPageState extends State<LipaReceiptPage> {
  late Map<String, dynamic> _r = widget.receipt;

  Future<void> _refresh() async {
    final id = _r['id'];
    if (id == null) return;
    final fresh = await runBusy(context, () => LipaNaFarmApi.receipt('$id'));
    if (fresh != null && mounted) setState(() => _r = fresh);
  }

  @override
  Widget build(BuildContext context) {
    final status = '${_r['status'] ?? ''}';
    final pending = ['held', 'processing', 'unknown'].contains(status);
    return BizScaffold(
      title: 'Receipt',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          BizCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'KES ${kes(asNum(_r['amount']))}',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: goldOn(context),
                        ),
                      ),
                    ),
                    StatusChip(
                      lipaStatusLabel(status),
                      filled: status == 'completed',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                KeyValue('Paid to', lipaTarget(_r)),
                KeyValue('Amount', 'KES ${kes(asNum(_r['amount']))}'),
                KeyValue('Recipient', lipaRecipientLine(_r)),
                KeyValue('Fee', '${kes(asNum(_r['fee']))} FARM'),
                KeyValue('Total', '${kes(asNum(_r['total']))} FARM'),
                KeyValue('Reference', '${_r['reference'] ?? '—'}'),
                KeyValue(
                  'Date and time',
                  lipaDateTime(_r['completed_at'] ?? _r['created_at']),
                ),
                KeyValue('Status', lipaStatusLabel(status)),
                if (_r['failure_reason'] != null &&
                    (status == 'refunded' || status == 'reversed'))
                  KeyValue('Reason', '${_r['failure_reason']}'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (pending)
            Text(
              'M-Pesa is processing this payment. If it fails, the full amount comes back to your balance automatically.',
              style: TextStyle(color: mutedColor(context)),
            ),
          const SizedBox(height: 12),
          if (pending)
            OutlinedButton(
              onPressed: _refresh,
              child: const Text('Refresh status'),
            ),
          ElevatedButton(
            style: primaryButtonStyle(context),
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

class LipaHistoryPage extends StatelessWidget {
  const LipaHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Lipa na FARM history',
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: LipaNaFarmApi.history(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text(friendlyError(snap.error!)));
          }
          final rows = snap.data ?? const [];
          if (rows.isEmpty) {
            return Center(
              child: Text(
                'No payments yet',
                style: TextStyle(color: mutedColor(context)),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final r in rows)
                BizTile(
                  leading: Icons.payments_outlined,
                  title: lipaHistoryTitle(r, 'KES ${kes(asNum(r['amount']))}'),
                  subtitle:
                      '${lipaStatusLabel(r['status'])} · ${lipaTarget(r)} · ${lipaDateTime(r['created_at'])}',
                  onTap: () => pushPage(context, LipaReceiptPage(receipt: r)),
                ),
            ],
          );
        },
      ),
    );
  }
}
