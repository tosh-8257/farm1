import 'package:flutter/material.dart';

import '/backend/services/api_service.dart';
import '/pages/business/ops/ops_ui.dart';
import 'bi_books_page.dart';

/// Which account the shared Business Intelligence module reports on.
enum BiScope { merchant, business }

const biRanges = <String, String>{
  '7d': '7 days',
  '30d': '30 days',
  '90d': '90 days',
  '1y': '1 year',
};

String biPath(BiScope scope, String range) =>
    '/business-intelligence/${scope == BiScope.merchant ? 'merchant' : 'business'}?range=$range';

/// Parsed server summary. Only real records: no sample or demo figures.
class BiSummary {
  BiSummary(this.raw);
  final Map<String, dynamic> raw;

  Map<String, dynamic> get _income =>
      raw['income'] is Map ? Map<String, dynamic>.from(raw['income'] as Map) : const {};
  num get gross => (_income['gross'] as num?) ?? 0;
  num get fees => (_income['fees'] as num?) ?? 0;
  num get net => (_income['net'] as num?) ?? 0;
  int get count => (_income['count'] as num?)?.toInt() ?? 0;
  List<Map<String, dynamic>> get channels => ((_income['by_channel'] as List?) ?? const [])
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
  Map<String, dynamic> get pending =>
      raw['pending'] is Map ? Map<String, dynamic>.from(raw['pending'] as Map) : const {};
  Map<String, dynamic>? get refunds =>
      raw['refunds'] is Map ? Map<String, dynamic>.from(raw['refunds'] as Map) : null;
  Map<String, dynamic>? get dropship => raw['dropshipping_recorded'] is Map
      ? Map<String, dynamic>.from(raw['dropshipping_recorded'] as Map)
      : null;
  List<String> get notYet =>
      ((raw['not_yet_included'] as List?) ?? const []).map((e) => '$e').toList();
  String get basis => '${raw['basis'] ?? ''}';
  Map<String, dynamic>? get pnl =>
      raw['pnl'] is Map ? Map<String, dynamic>.from(raw['pnl'] as Map) : null;
  Map<String, dynamic> get pnlTax => pnl?['tax'] is Map
      ? Map<String, dynamic>.from(pnl!['tax'] as Map)
      : const {};
  bool get isEmpty => count == 0 && ((pending['count'] as num?) ?? 0) == 0;
}

/// BUSINESS INTELLIGENCE: one shared module for the Merchant Portal and
/// Business Accounts. Read-only; it never moves money.
class BusinessIntelligencePage extends StatefulWidget {
  const BusinessIntelligencePage({super.key, required this.scope, this.preview});
  final BiScope scope;

  /// Test hook: render this summary instead of calling the server.
  final Map<String, dynamic>? preview;

  @override
  State<BusinessIntelligencePage> createState() => _BusinessIntelligencePageState();
}

class _BusinessIntelligencePageState extends State<BusinessIntelligencePage> {
  String _range = '30d';

  Future<Map<String, dynamic>> _load() async {
    final p = widget.preview;
    if (p != null) return p;
    final r = await ApiService.request(method: 'GET', path: biPath(widget.scope, _range));
    return r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : r;
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Business Intelligence',
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(children: [
            for (final e in biRanges.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: _range == e.key,
                  onSelected: (_) => setState(() => _range = e.key),
                ),
              ),
          ]),
        ),
        Expanded(
          child: BizAsync<Map<String, dynamic>>(
            key: ValueKey('bi-${widget.scope.name}-$_range'),
            load: _load,
            builder: (c, d, reload) => _BiBody(BiSummary(d), scope: widget.scope),
          ),
        ),
      ]),
    );
  }
}

class _BiBody extends StatelessWidget {
  const _BiBody(this.s, {required this.scope});
  final BiSummary s;
  final BiScope scope;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: mutedColor(context));
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(
        scope == BiScope.merchant
            ? 'Your Merchant Portal sales. No registered business needed.'
            : 'Your business sales, for team members with analytics access.',
        style: muted,
      ),
      const SizedBox(height: 12),
      BizTile(
        key: const Key('bi-books-entry'),
        leading: Icons.menu_book_outlined,
        title: 'Books',
        subtitle: 'Cash and bank records, loans, balance sheet, cash flow, CSV',
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => BiBooksPage(scope: scope))),
      ),
      const SizedBox(height: 12),
      BizCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Net sales received', style: muted),
          const SizedBox(height: 4),
          Text(money(s.net),
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: goldOn(context))),
          const SizedBox(height: 12),
          KeyValue('Gross sales', money(s.gross)),
          KeyValue('FARM fees', money(s.fees)),
          KeyValue('Completed payments', '${s.count}'),
          if (s.refunds != null) KeyValue('Refunds', money(s.refunds!['amount'])),
        ]),
      ),
      if (s.pnl != null) ...[
        const SizedBox(height: 12),
        BizCard(
          key: const Key('bi-pnl-card'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Profit and loss (accrual)',
                style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
            const SizedBox(height: 8),
            KeyValue('Sales (incl. VAT)', money(s.pnl!['revenue'])),
            if (s.pnlTax['mode'] == 'vat')
              KeyValue('Sales excl. VAT', money(s.pnl!['revenueExVat'])),
            KeyValue('Cost of goods', money(s.pnl!['cogs'])),
            KeyValue('Gross profit', money(s.pnl!['grossProfit'])),
            KeyValue('Expenses (incl. FARM fees)', money(s.pnl!['expenses'])),
            KeyValue(
                s.pnlTax['mode'] == 'vat'
                    ? 'VAT (${s.pnlTax['ratePct']}%)'
                    : 'Tax',
                money(s.pnlTax['amount'])),
            KeyValue('Net profit', money(s.pnl!['netProfit'])),
            if ('${s.pnlTax['note'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('${s.pnlTax['note']}', style: muted),
            ],
          ]),
        ),
      ],
      const SizedBox(height: 12),
      if (s.isEmpty)
        BizMessage(
          icon: Icons.insights_outlined,
          title: 'No sales in this period',
          message: 'Completed QR, payment link and invoice sales will show here.',
        )
      else ...[
        Text('Income by channel', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
        const SizedBox(height: 8),
        for (final ch in s.channels)
          BizTile(
            title: '${ch['label']}',
            subtitle: '${ch['count']} payments · fees ${money(ch['fees'])}',
            trailing: Text(money(ch['net']),
                style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
          ),
      ],
      if (((s.pending['count'] as num?) ?? 0) > 0)
        BizTile(
          leading: Icons.hourglass_bottom_rounded,
          title: 'Pending: ${money(s.pending['gross'])}',
          subtitle: '${s.pending['count']} payments not finished yet. Not counted above.',
        ),
      if (s.dropship != null && ((s.dropship!['settlements'] as num?) ?? 0) > 0)
        BizTile(
          leading: Icons.storefront_outlined,
          title: 'Dropshipping recorded: ${money(s.dropship!['seller_net'])}',
          subtitle: '${s.dropship!['note'] ?? ''}',
        ),
      const SizedBox(height: 12),
      if (s.basis.isNotEmpty) Text(s.basis, style: muted),
      if (s.notYet.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('Coming next: ${s.notYet.join(', ')}.', style: muted),
      ],
    ]);
  }
}
