import 'dart:async';
import 'package:farm/core/glass.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '/backend/api_requests/onchain_withdraw_api.dart';
import '/pages/business/ops/ops_ui.dart';
import '/utils/user_error_message.dart';

const kOnchainAssets = ['ALGO', 'FARM', 'USDC'];

/// Algorand address shape (58 chars, base32). The server checks the checksum.
final RegExp kAlgorandAddressRe = RegExp(r'^[A-Z2-7]{58}$');

/// Pulls an Algorand address out of a scanned QR: a bare address or an
/// `algorand://ADDRESS?...` payment URI (Pera, Defly, etc.).
String? algorandAddressFromScan(String raw) {
  var v = raw.trim();
  if (v.toLowerCase().startsWith('algorand://')) {
    v = v.substring('algorand://'.length);
  }
  final q = v.indexOf('?');
  if (q >= 0) v = v.substring(0, q);
  v = v.replaceAll('/', '').trim().toUpperCase();
  return kAlgorandAddressRe.hasMatch(v) ? v : null;
}

String assetLabel(String asset) => asset == 'USDC' ? 'USDC (Algorand)' : asset;

/// Shared on-chain withdrawal form (personal withdrawals and business
/// payouts). [submit] gets the body with asset, amount, address and the
/// idempotency key, plus the PIN or biometric fields, and returns the
/// server's response.
class OnchainWithdrawForm extends StatefulWidget {
  const OnchainWithdrawForm({
    super.key,
    required this.submit,
    required this.onSubmitted,
    this.available,
    this.business = false,
  });

  final Future<Map<String, dynamic>> Function(Map<String, dynamic> body) submit;
  final void Function(Map<String, dynamic> response) onSubmitted;
  final double? available;
  final bool business;

  @override
  State<OnchainWithdrawForm> createState() => _OnchainWithdrawFormState();
}

class _OnchainWithdrawFormState extends State<OnchainWithdrawForm> {
  final _amount = TextEditingController();
  final _address = TextEditingController();
  String _asset = 'USDC';
  Map<String, dynamic>? _options;
  String? _optionsError;
  Map<String, dynamic>? _quote;
  String? _quoteError;
  bool _quoting = false;
  bool _sending = false;
  Timer? _debounce;
  String? _idempotencyKey;

  @override
  void initState() {
    super.initState();
    _loadOptions();
    _amount.addListener(_inputsChanged);
    _address.addListener(_inputsChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _amount.dispose();
    _address.dispose();
    super.dispose();
  }

  bool get _enabled => _options?['enabled'] == true;

  List<String> get _assets {
    final raw = _options?['assets'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((a) => '${a['asset']}')
        .where(kOnchainAssets.contains)
        .toList();
  }

  bool get _needsOptIn => _asset != 'ALGO';

  String get _addressText => _address.text.trim().toUpperCase();

  double get _amountValue => double.tryParse(_amount.text.trim()) ?? 0;

  Future<void> _loadOptions() async {
    try {
      final o = await OnchainWithdrawApi.options();
      if (!mounted) return;
      setState(() {
        _options = o;
        _optionsError = null;
        if (_assets.isNotEmpty && !_assets.contains(_asset)) _asset = _assets.first;
      });
    } catch (e) {
      if (mounted) setState(() => _optionsError = userErrorMessage(e));
    }
  }

  void _inputsChanged() {
    // A changed request is a new request: never reuse the old key.
    _idempotencyKey = null;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _refreshQuote);
  }

  Future<void> _refreshQuote() async {
    if (!_enabled || _amountValue <= 0) {
      if (mounted) setState(() => _quote = null);
      return;
    }
    final address = _addressText;
    setState(() {
      _quoting = true;
      _quoteError = null;
    });
    try {
      final q = await OnchainWithdrawApi.quote(
        asset: _asset,
        amount: _amountValue,
        address: kAlgorandAddressRe.hasMatch(address) ? address : null,
      );
      if (!mounted) return;
      setState(() => _quote = q);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _quote = null;
        _quoteError = userErrorMessage(e);
      });
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    final v = d?.text == null ? null : algorandAddressFromScan(d!.text!);
    if (!mounted) return;
    if (v == null) {
      bizSnack(context, 'The clipboard does not hold an Algorand address');
      return;
    }
    _address.text = v;
  }

  Future<void> _scan() async {
    final v = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const AlgorandAddressScanPage()),
    );
    if (v != null && mounted) _address.text = v;
  }

  String? _validationMessage() {
    if (!_enabled) return null;
    if (_amountValue <= 0) return 'Enter an amount in FARM';
    final avail = widget.available;
    if (avail != null && _amountValue > avail) return 'Amount is more than your available balance';
    if (!kAlgorandAddressRe.hasMatch(_addressText)) return 'Enter or scan an Algorand address';
    if (_quote == null) return _quoteError ?? (_quoting ? 'Checking…' : 'Checking…');
    if (_quote?['address_valid'] == false) return 'That is not a valid Algorand address';
    if (_needsOptIn && _quote?['opt_in'] == 'not_opted_in') {
      return 'This address has not opted in to $_asset yet';
    }
    return null;
  }

  Future<void> _send() async {
    final q = _quote;
    if (q == null || _validationMessage() != null || _sending) return;
    final amountText = '${q['asset_amount']} ${assetLabel(_asset)}';
    final auth = await confirmPayment(
      context,
      title: widget.business ? 'Confirm on-chain payout' : 'Confirm withdrawal',
      message:
          'Send $amountText to ${_shortAddress(_addressText)} on Algorand?\n\n'
          'You pay ${q['amount_farm']} FARM (fee ${q['fee_farm']} FARM). '
          'On-chain transfers cannot be reversed.',
      biometricSupported: true,
      localizedReason: 'Confirm on-chain withdrawal',
    );
    if (auth == null || !mounted) return;
    _idempotencyKey ??= const Uuid().v4();
    setState(() => _sending = true);
    try {
      final res = await widget.submit(withPaymentAuth({
        'asset': _asset,
        'amount': _amountValue,
        'address': _addressText,
        'idempotency_key': _idempotencyKey,
      }, auth));
      if (!mounted) return;
      _idempotencyKey = null;
      widget.onSubmitted(res);
    } catch (e) {
      if (mounted) bizSnack(context, userErrorMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_options == null) {
      return Center(
        child: _optionsError == null
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_optionsError!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _loadOptions, child: const Text('Try again')),
                ]),
              ),
      );
    }
    if (!_enabled) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '${_options?['message'] ?? 'On-chain withdrawals are not switched on yet.'}',
          key: const Key('onchain-disabled'),
          style: TextStyle(color: mutedColor(context)),
        ),
      );
    }
    final q = _quote;
    final msg = _validationMessage();
    final warnings = (q?['warnings'] is List) ? (q!['warnings'] as List).map((w) => '$w').toList() : <String>[];
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text('Asset', style: TextStyle(color: mutedColor(context))),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        for (final a in _assets)
          ChoiceChip(
            key: Key('onchain-asset-$a'),
            label: Text(assetLabel(a)),
            selected: _asset == a,
            onSelected: (_) {
              setState(() => _asset = a);
              _inputsChanged();
            },
          ),
      ]),
      const SizedBox(height: 16),
      TextField(
        key: const Key('onchain-amount'),
        controller: _amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
        decoration: InputDecoration(
          labelText: 'Amount (FARM)',
          helperText: widget.available == null ? null : 'Available: ${widget.available!.toStringAsFixed(2)} FARM',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        key: const Key('onchain-address'),
        controller: _address,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        maxLines: 2,
        minLines: 1,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z2-7]'))],
        decoration: InputDecoration(
          labelText: 'Algorand address',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              key: const Key('onchain-paste'),
              tooltip: 'Paste',
              icon: const Icon(Icons.content_paste),
              onPressed: _paste,
            ),
            IconButton(
              key: const Key('onchain-scan'),
              tooltip: 'Scan QR',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: _scan,
            ),
          ]),
        ),
      ),
      if (_needsOptIn) ...[
        const SizedBox(height: 12),
        _Notice(
          key: const Key('onchain-optin-warning'),
          icon: Icons.info_outline,
          text: 'The receiving wallet must opt in to ${assetLabel(_asset)}'
              '${_asset == 'USDC' ? ' (ASA 31566704)' : ''} before you send. '
              'In Pera or Defly, add the asset first.',
        ),
      ],
      const SizedBox(height: 16),
      if (_quoting) const LinearProgressIndicator(),
      if (q != null) ...[
        _row(context, 'You pay', '${q['amount_farm']} FARM'),
        _row(context, 'Withdrawal fee', '${q['fee_farm']} FARM'),
        _row(context, 'Sent value', '${q['settlement_farm']} FARM'),
        if (_asset != 'FARM') _row(context, 'Rate', '1 $_asset = ${q['rate_kes']} KSh'),
        _row(context, 'They receive', '${q['asset_amount']} ${assetLabel(_asset)}', bold: true),
        _row(context, 'Network fee', 'Paid by FARM'),
      ],
      for (final w in warnings) ...[
        const SizedBox(height: 8),
        _Notice(icon: Icons.warning_amber_rounded, text: w),
      ],
      if (msg != null) ...[
        const SizedBox(height: 8),
        Text(msg, key: const Key('onchain-validation'), style: TextStyle(color: mutedColor(context), fontSize: 12)),
      ],
      const SizedBox(height: 20),
      ElevatedButton(
        key: const Key('onchain-send'),
        style: primaryButtonStyle(context),
        onPressed: msg == null && !_sending ? _send : null,
        child: _sending
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(widget.business ? 'Send payout' : 'Withdraw'),
      ),
      const SizedBox(height: 12),
      Text(
        'Only ALGO, FARM and USDC on Algorand. Sending to the wrong address cannot be undone.',
        style: TextStyle(color: mutedColor(context), fontSize: 12),
      ),
    ]);
  }

  Widget _row(BuildContext c, String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: TextStyle(color: mutedColor(c)))),
          Text(v, style: TextStyle(color: fgColor(c), fontWeight: bold ? FontWeight.w700 : FontWeight.w500)),
        ]),
      );
}

String _shortAddress(String a) => a.length > 12 ? '${a.substring(0, 6)}…${a.substring(a.length - 6)}' : a;

class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: glassify(context, BoxDecoration(
          border: Border.all(color: borderColor(context)),
          borderRadius: BorderRadius.circular(12),
        )),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: fgColor(context)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: fgColor(context), fontSize: 13))),
        ]),
      );
}

/// Full-screen camera that returns the first Algorand address it reads.
class AlgorandAddressScanPage extends StatefulWidget {
  const AlgorandAddressScanPage({super.key});
  @override
  State<AlgorandAddressScanPage> createState() => _AlgorandAddressScanPageState();
}

class _AlgorandAddressScanPageState extends State<AlgorandAddressScanPage> {
  bool _done = false;
  String? _hint;

  @override
  Widget build(BuildContext context) => FarmGlassBackdrop(child: Scaffold(
        appBar: AppBar(title: const Text('Scan address')),
        body: Column(children: [
          Expanded(
            child: MobileScanner(
              key: const Key('onchain-scanner'),
              onDetect: (c) {
                if (_done) return;
                final raw = c.barcodes.isEmpty ? null : c.barcodes.first.rawValue;
                if (raw == null) return;
                final a = algorandAddressFromScan(raw);
                if (a == null) {
                  setState(() => _hint = 'That QR is not an Algorand address');
                  return;
                }
                _done = true;
                Navigator.of(context).pop(a);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_hint ?? 'Point the camera at an Algorand address QR'),
          ),
        ]),
      ));
}

/// Status after submit: txId, explorer link, and polling until final.
class OnchainWithdrawStatusPage extends StatefulWidget {
  const OnchainWithdrawStatusPage({super.key, required this.initial, this.poll = true});
  final Map<String, dynamic> initial;

  /// Personal withdrawals poll GET /withdraw/onchain/:reference. Business
  /// payouts sent by a team member show the submit result only.
  final bool poll;

  @override
  State<OnchainWithdrawStatusPage> createState() => _OnchainWithdrawStatusPageState();
}

class _OnchainWithdrawStatusPageState extends State<OnchainWithdrawStatusPage> {
  late Map<String, dynamic> _s = widget.initial;
  Timer? _timer;

  static const _final = {'confirmed', 'failed'};

  @override
  void initState() {
    super.initState();
    if (widget.poll) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
      _refresh();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _status => '${_s['status'] ?? 'queued'}'.toLowerCase();

  Future<void> _refresh() async {
    final ref = '${_s['reference'] ?? ''}';
    if (ref.isEmpty || _final.contains(_status)) {
      _timer?.cancel();
      return;
    }
    try {
      final s = await OnchainWithdrawApi.status(ref);
      if (!mounted) return;
      setState(() => _s = {..._s, ...s});
      if (_final.contains(_status)) _timer?.cancel();
    } catch (_) {
      /* keep the last known state; next tick retries */
    }
  }

  String get _label {
    switch (_status) {
      case 'confirmed':
        return 'Sent';
      case 'failed':
        return 'Not sent. Your FARM was returned.';
      case 'submitted':
        return 'Sent to the network. Waiting for confirmation…';
      case 'processing':
      case 'sending':
      case 'queued':
      default:
        return 'Preparing the transfer…';
    }
  }

  @override
  Widget build(BuildContext context) {
    final txId = _s['tx_id']?.toString();
    final url = _s['explorer_url']?.toString();
    final done = _status == 'confirmed';
    final failed = _status == 'failed';
    return BizScaffold(
      title: 'Withdrawal status',
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Icon(
          done ? Icons.check_circle : (failed ? Icons.error_outline : Icons.hourglass_top),
          size: 56,
          color: fgColor(context),
        ),
        const SizedBox(height: 12),
        Text(_label,
            key: const Key('onchain-status-label'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fgColor(context))),
        if (!done && !failed) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
        const SizedBox(height: 20),
        if (_s['asset_amount'] != null)
          _kv(context, 'Amount', '${_s['asset_amount']} ${assetLabel('${_s['asset'] ?? ''}')}'),
        if (_s['amount_farm'] != null) _kv(context, 'FARM paid', '${_s['amount_farm']} FARM'),
        if (_s['fee_farm'] != null) _kv(context, 'Fee', '${_s['fee_farm']} FARM'),
        if (_s['to_address'] != null) _kv(context, 'To', '${_s['to_address']}'),
        if (_s['reference'] != null) _kv(context, 'Reference', '${_s['reference']}'),
        if (txId != null && txId.isNotEmpty) ...[
          _kv(context, 'Transaction ID', txId),
          const SizedBox(height: 8),
          Row(children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copy ID'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: txId));
                bizSnack(context, 'Transaction ID copied');
              },
            ),
            const SizedBox(width: 8),
            if (url != null && url.isNotEmpty)
              OutlinedButton.icon(
                key: const Key('onchain-explorer'),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('View on explorer'),
                onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
              ),
          ]),
        ],
        if (failed && _s['error'] != null) ...[
          const SizedBox(height: 12),
          Text('${_s['error']}', style: TextStyle(color: mutedColor(context))),
        ],
        const SizedBox(height: 24),
        ElevatedButton(
          style: primaryButtonStyle(context),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ]),
    );
  }

  Widget _kv(BuildContext c, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 120, child: Text(k, style: TextStyle(color: mutedColor(c)))),
          Expanded(child: SelectableText(v, style: TextStyle(color: fgColor(c)))),
        ]),
      );
}
