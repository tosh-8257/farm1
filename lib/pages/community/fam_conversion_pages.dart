import 'package:flutter/material.dart';
import '/backend/api_requests/community_campaigns_api.dart';
import '/pages/business/ops/ops_ui.dart';

const _kGold = Color(0xFFD4AF37);

String _fmtNum(dynamic v, [int decimals = 2]) {
  if (v is num) {
    return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(decimals);
  }
  return (v ?? 0).toString();
}

class FAMConversionQuoteCard extends StatelessWidget {
  const FAMConversionQuoteCard({super.key, required this.quote});
  final Map<String, dynamic> quote;

  @override
  Widget build(BuildContext context) {
    return BizCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Conversion Quote', style: TextStyle(fontWeight: FontWeight.w700, color: _kGold)),
        const SizedBox(height: 8),
        KeyValue('FAM to convert', _fmtNum(quote['fam_amount']) + ' FAM'),
        KeyValue('Authorised rate', _fmtNum(quote['rate_fam_to_farm'], 6) + ' FARM / FAM'),
        KeyValue('Gross FARM Coin', _fmtNum(quote['gross_farm_amount'], 4) + ' FARM'),
        KeyValue('Disclosed fee', _fmtNum(quote['fee_farm_amount'], 4) + ' FARM'),
        KeyValue('Estimated FARM Coin output', _fmtNum(quote['net_farm_amount'], 4) + ' FARM'),
        if (quote['expires_at'] != null)
          KeyValue('Quote expires', quote['expires_at'].toString().split('.').first),
      ]),
    );
  }
}

class FAMConversionPage extends StatefulWidget {
  const FAMConversionPage({super.key, this.initialSummary});
  final Map<String, dynamic>? initialSummary;

  @override
  State<FAMConversionPage> createState() => _FAMConversionPageState();
}

class _FAMConversionPageState extends State<FAMConversionPage> {
  final _amtCtrl = TextEditingController();
  Map<String, dynamic>? _summary;
  Map<String, dynamic>? _quote;
  bool _loading = true;
  bool _quoting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialSummary != null) {
      _summary = widget.initialSummary;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await CommunityCampaignsApi.getFamRewards();
      if (!mounted) return;
      setState(() {
        _summary = r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : <String, dynamic>{};
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _requestQuote() async {
    final amt = double.tryParse(_amtCtrl.text.trim()) ?? 0;
    if (amt <= 0) {
      bizSnack(context, 'Enter a valid FAM amount');
      return;
    }
    setState(() => _quoting = true);
    try {
      final r = await CommunityCampaignsApi.getConversionQuote(amt);
      if (!mounted) return;
      setState(() {
        _quote = r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : null;
        _quoting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _quoting = false);
      bizSnack(context, e.toString());
    }
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _summary ?? const <String, dynamic>{};
    final conv = s['conversion'] is Map ? Map<String, dynamic>.from(s['conversion'] as Map) : const <String, dynamic>{};
    final enabled = conv['enabled'] == true && conv['liquidity_ready'] == true;
    return BizScaffold(
      title: 'Convert FAM to FARM Coin',
      actions: [
        IconButton(
          tooltip: 'Conversion history',
          icon: const Icon(Icons.history_rounded),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const FAMConversionHistoryPage(),
          )),
        ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : ListView(padding: const EdgeInsets.all(16), children: [
                  BizCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Your FAM Balances', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
                      const SizedBox(height: 8),
                      KeyValue('Available to convert', _fmtNum(s['available_to_convert_fam']) + ' FAM'),
                      KeyValue('Waiting for review (not convertible)', _fmtNum(s['waiting_for_review_fam']) + ' FAM'),
                      KeyValue('Previously converted', _fmtNum(s['fam_converted_to_farm_coin']) + ' FAM'),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  if (!enabled)
                    BizCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const StatusChip('Temporarily unavailable'),
                        const SizedBox(height: 8),
                        Text(
                          (conv['paused_reason'] ?? 'FAM to FARM Coin conversion is currently disabled until authorised rate and treasury liquidity are active.').toString(),
                          style: TextStyle(color: mutedColor(context)),
                        ),
                      ]),
                    )
                  else ...[
                    BizCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        KeyValue('Authorised rate', _fmtNum(conv['rate_fam_to_farm'], 6) + ' FARM / FAM'),
                        KeyValue('Minimum / Maximum', _fmtNum(conv['min_fam']) + ' - ' + _fmtNum(conv['max_fam']) + ' FAM'),
                        KeyValue('Daily limit', _fmtNum(conv['daily_user_cap_fam']) + ' FAM'),
                        const SizedBox(height: 10),
                        TextField(
                          key: const Key('fam-convert-amount'),
                          controller: _amtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: bizInput(context, 'Enter FAM amount to convert'),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _quoting ? null : _requestQuote,
                            child: Text(_quoting ? 'Calculating quote...' : 'Get Authorised Quote'),
                          ),
                        ),
                      ]),
                    ),
                    if (_quote != null) ...[
                      const SizedBox(height: 12),
                      FAMConversionQuoteCard(quote: _quote!),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => FAMConversionConfirmationPage(quote: _quote!),
                        )),
                        child: const Text('Review & Confirm Conversion'),
                      ),
                    ],
                  ],
                ]),
    );
  }
}

class FAMConversionConfirmationPage extends StatefulWidget {
  const FAMConversionConfirmationPage({super.key, required this.quote});
  final Map<String, dynamic> quote;

  @override
  State<FAMConversionConfirmationPage> createState() => _FAMConversionConfirmationPageState();
}

class _FAMConversionConfirmationPageState extends State<FAMConversionConfirmationPage> {
  bool _submitting = false;
  Map<String, dynamic>? _receipt;
  late final String _idemKey = 'fam-conv-' + DateTime.now().microsecondsSinceEpoch.toString();

  Future<void> _confirm() async {
    setState(() => _submitting = true);
    try {
      final r = await CommunityCampaignsApi.executeConversion(
        quoteId: (widget.quote['quote_id'] ?? '').toString(),
        idempotencyKey: _idemKey,
        confirmed: true,
      );
      if (!mounted) return;
      setState(() {
        _receipt = r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : null;
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      bizSnack(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Confirm FAM Conversion',
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (_receipt != null)
          BizCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const StatusChip('Conversion Recorded', filled: true),
              const SizedBox(height: 8),
              KeyValue('FAM debited', _fmtNum(_receipt!['fam_amount']) + ' FAM'),
              KeyValue('FARM Coin credited', _fmtNum(_receipt!['net_farm_amount'], 4) + ' FARM'),
              KeyValue('FAM debit ref', (_receipt!['fam_debit_reference'] ?? '').toString()),
              KeyValue('FARM credit ref', (_receipt!['farm_credit_reference'] ?? '').toString()),
              KeyValue('Settlement', (_receipt!['settlement_status'] ?? 'pending').toString()),
            ]),
          )
        else ...[
          FAMConversionQuoteCard(quote: widget.quote),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _submitting ? null : _confirm,
            child: Text(_submitting ? 'Executing conversion...' : 'Confirm & Convert Now'),
          ),
        ],
      ]),
    );
  }
}

class FAMConversionHistoryPage extends StatelessWidget {
  const FAMConversionHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'FAM Conversion History',
      body: BizAsync<List<Map<String, dynamic>>>(
        load: () async {
          final r = await CommunityCampaignsApi.listConversions();
          return ((r['data'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        },
        builder: (ctx, rows, _) => ListView(padding: const EdgeInsets.all(16), children: [
          if (rows.isEmpty)
            const BizMessage(icon: Icons.swap_horiz_rounded, title: 'No conversions yet', message: 'Completed FAM to FARM Coin conversions will appear here.'),
          for (final c in rows)
            BizTile(
              title: _fmtNum(c['fam_amount']) + ' FAM -> ' + _fmtNum(c['net_farm_amount'], 4) + ' FARM',
              subtitle: (c['status'] ?? '').toString() + ' · ' + (c['farm_credit_reference'] ?? '').toString(),
            ),
        ]),
      ),
    );
  }
}