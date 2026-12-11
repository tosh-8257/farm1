import 'dart:math';

import 'package:flutter/material.dart';

import '/backend/services/api_service.dart';
import '/pages/business/ops/ops_ui.dart';
import 'business_intelligence_page.dart';

/// Entry types offered in the "Add record" sheet (server kind → label).
const biEntryKinds = <String, String>{
  'income': 'Money in (income)',
  'expense': 'Money out (expense)',
  'invoice': 'Customer owes me (invoice)',
  'invoice_payment': 'Customer paid invoice',
  'bill': 'I owe a supplier (bill)',
  'bill_payment': 'I paid a bill',
  'loan_received': 'Loan received',
  'loan_repayment': 'Loan repayment',
  'capital': 'Owner put money in',
  'draw': 'Owner took money out',
  'customer_refund': 'Refund to a customer',
  'supplier_refund': 'Refund from a supplier',
  'transfer': 'Move money (cash ↔ bank ↔ wallet)',
  'farm_income': 'FΛЯM sale (automatic)',
};

/// Kinds a person can add by hand (FΛЯM sales are posted automatically).
List<MapEntry<String, String>> get biManualKinds =>
    biEntryKinds.entries.where((e) => e.key != 'farm_income').toList();

const biMethods = <String, String>{'cash': 'Cash', 'bank': 'Bank', 'wallet': 'FΛЯM wallet'};

/// Which category type each entry kind needs (null = none).
String? biCategoryType(String kind) => switch (kind) {
      'income' || 'invoice' => 'income',
      'expense' || 'bill' => 'expense',
      _ => null,
    };

bool biNeedsMethod(String kind) => !const {'invoice', 'bill'}.contains(kind);

String biBooksPath(BiScope scope, String p) =>
    '/business-intelligence/books/$p${p.contains('?') ? '&' : '?'}business=${scope == BiScope.business}';

String _newKey() =>
    'app-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 32)}';

/// BOOKS: manual double-entry records (income, expenses, loans, capital,
/// draws, receivables, payables) with balance sheet, cash flow and monthly
/// reports. Records only; it never moves money.
class BiBooksPage extends StatefulWidget {
  const BiBooksPage({super.key, required this.scope});
  final BiScope scope;

  @override
  State<BiBooksPage> createState() => _BiBooksPageState();
}

class _BiBooksPageState extends State<BiBooksPage> {
  int _v = 0;

  Future<Map<String, dynamic>> _load() async {
    Future<dynamic> g(String p) async =>
        (await ApiService.request(method: 'GET', path: biBooksPath(widget.scope, p)))['data'];
    // Post completed FΛЯM sales into the books first (idempotent on the server).
    try {
      await ApiService.request(method: 'POST', path: biBooksPath(widget.scope, 'sync'), body: const {});
    } catch (_) {}
    final r = await Future.wait([
      g('balance-sheet'),
      g('cash-flow'),
      g('monthly'),
      g('entries'),
      g('accounts'),
      g('receivables'),
      g('payables'),
      g('tax-summary'),
    ]);
    return {
      'bs': r[0],
      'cf': r[1],
      'monthly': r[2],
      'entries': r[3],
      'accounts': r[4],
      'ar': r[5],
      'ap': r[6],
      'tax': r[7],
    };
  }

  Future<void> _add(List<Map<String, dynamic>> accounts) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BiEntrySheet(scope: widget.scope, accounts: accounts),
    );
    if (ok == true && mounted) setState(() => _v++);
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Books',
      body: BizAsync<Map<String, dynamic>>(
        key: ValueKey('books-${widget.scope.name}-$_v'),
        load: _load,
        builder: (c, d, reload) {
          final accounts = ((d['accounts'] as List?) ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          return _BooksBody(d, onAdd: () => _add(accounts));
        },
      ),
    );
  }
}

class _BooksBody extends StatelessWidget {
  const _BooksBody(this.d, {required this.onAdd});
  final Map<String, dynamic> d;
  final VoidCallback onAdd;

  Map<String, dynamic> _m(String k) =>
      d[k] is Map ? Map<String, dynamic>.from(d[k] as Map) : const {};
  List<Map<String, dynamic>> _l(dynamic v) =>
      ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: mutedColor(context));
    final bold = TextStyle(fontWeight: FontWeight.w700, color: fgColor(context));
    final bs = _m('bs');
    final cf = _m('cf');
    final entries = _l(d['entries']);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Record cash, bank and other money in or out. Reports update at once.', style: muted),
      const SizedBox(height: 12),
      FilledButton.icon(
        key: const Key('books-add'),
        onPressed: onAdd,
        icon: const Icon(Icons.add),
        label: const Text('Add record'),
      ),
      const SizedBox(height: 12),
      BizCard(
        key: const Key('books-bs'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Balance sheet', style: bold),
          const SizedBox(height: 8),
          for (final a in _l(bs['assets'])) KeyValue('${a['name']}', money(a['amount'])),
          KeyValue('Total assets', money(bs['total_assets'])),
          const Divider(),
          for (final a in _l(bs['liabilities'])) KeyValue('${a['name']}', money(a['amount'])),
          KeyValue('Total liabilities', money(bs['total_liabilities'])),
          const Divider(),
          for (final a in _l(bs['equity'])) KeyValue('${a['name']}', money(a['amount'])),
          KeyValue('Retained earnings', money(bs['retained_earnings'])),
          KeyValue('Total equity', money(bs['total_equity'])),
        ]),
      ),
      const SizedBox(height: 12),
      BizCard(
        key: const Key('books-cf'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Cash flow (this month)', style: bold),
          const SizedBox(height: 8),
          KeyValue('Opening cash', money(cf['opening_cash'])),
          KeyValue('Operating', money(cf['operating'])),
          KeyValue('Financing', money(cf['financing'])),
          KeyValue('Net change', money(cf['net_change'])),
          KeyValue('Closing cash', money(cf['closing_cash'])),
        ]),
      ),
      const SizedBox(height: 12),
      BizCard(
        key: const Key('books-monthly'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Monthly profit', style: bold),
          const SizedBox(height: 8),
          if (_l(d['monthly']).isEmpty) Text('No records yet.', style: muted),
          for (final m in _l(d['monthly']))
            KeyValue('${m['month']}', '${money(m['income'])} − ${money(m['expenses'])} = ${money(m['net'])}'),
        ]),
      ),
      const SizedBox(height: 12),
      BizCard(
        key: const Key('books-ar-ap'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Money owed', style: bold),
          const SizedBox(height: 8),
          KeyValue('Customers owe you', money(_m('ar')['total'])),
          for (final r in _l(_m('ar')['rows'])) KeyValue('  ${r['counterparty']}', money(r['open'])),
          KeyValue('You owe suppliers', money(_m('ap')['total'])),
          for (final r in _l(_m('ap')['rows'])) KeyValue('  ${r['counterparty']}', money(r['open'])),
        ]),
      ),
      const SizedBox(height: 12),
      BizCard(
        key: const Key('books-tax'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Tax summary (this month)', style: bold),
          const SizedBox(height: 8),
          KeyValue('Sales incl. VAT', money(_m('tax')['sales_incl_vat'])),
          KeyValue('VAT (${_m('tax')['vat_rate_pct'] ?? 0}%)', money(_m('tax')['output_vat'])),
          KeyValue('Taxes paid', money(_m('tax')['taxes_paid'])),
          if (_m('tax')['note'] != null) Text('${_m('tax')['note']}', style: muted),
        ]),
      ),
      const SizedBox(height: 12),
      Text('Recent records', style: bold),
      const SizedBox(height: 4),
      Text('Download a CSV from /business-intelligence/books/export.csv.', style: muted),
      const SizedBox(height: 8),
      if (entries.isEmpty)
        BizMessage(
          icon: Icons.menu_book_outlined,
          title: 'No records this month',
          message: 'Tap Add record to enter income, expenses, loans and more.',
        ),
      for (final e in entries)
        BizTile(
          title: biEntryKinds['${e['kind']}'] ?? '${e['kind']}',
          subtitle: '${e['date']}${e['memo'] != null ? ' · ${e['memo']}' : ''}',
          trailing: Text(
              money(_l(e['lines']).fold<num>(0, (s, l) => s + ((l['debit'] as num?) ?? 0))),
              style: bold),
        ),
    ]);
  }
}

class BiEntrySheet extends StatefulWidget {
  const BiEntrySheet({super.key, required this.scope, required this.accounts});
  final BiScope scope;
  final List<Map<String, dynamic>> accounts;

  @override
  State<BiEntrySheet> createState() => _BiEntrySheetState();
}

class _BiEntrySheetState extends State<BiEntrySheet> {
  String _kind = 'income';
  String _method = 'cash';
  String _toMethod = 'bank';
  final _party = TextEditingController();
  String? _category;
  final _amount = TextEditingController();
  final _memo = TextEditingController();
  final String _key = _newKey();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _memo.dispose();
    _party.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amt = double.tryParse(_amount.text.trim());
    if (amt == null || amt <= 0) {
      setState(() => _error = 'Enter an amount above 0.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.request(
        method: 'POST',
        path: biBooksPath(widget.scope, 'entries'),
        body: {
          'kind': _kind,
          'amount': amt,
          if (biNeedsMethod(_kind)) 'method': _method,
          if (_kind == 'transfer') 'to_method': _toMethod,
          if (_party.text.trim().isNotEmpty) 'counterparty': _party.text.trim(),
          if (_category != null && biCategoryType(_kind) != null) 'category': _category,
          if (_memo.text.trim().isNotEmpty) 'memo': _memo.text.trim(),
          'idempotency_key': _key,
        },
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catType = biCategoryType(_kind);
    final cats = widget.accounts.where((a) => a['type'] == catType).toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Add record', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fgColor(context))),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _kind,
          decoration: const InputDecoration(labelText: 'Type'),
          items: [for (final e in biManualKinds) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => setState(() {
            _kind = v ?? 'income';
            _category = null;
          }),
        ),
        if (catType != null)
          DropdownButtonFormField<String>(
            key: ValueKey('cat-$catType'),
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final a in cats)
                DropdownMenuItem(value: '${a['code']}', child: Text('${a['name']}')),
            ],
            onChanged: (v) => setState(() => _category = v),
          ),
        if (biNeedsMethod(_kind))
          DropdownButtonFormField<String>(
            initialValue: _method,
            decoration: InputDecoration(labelText: _kind == 'transfer' ? 'From' : 'Paid by'),
            items: [for (final e in biMethods.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _method = v ?? 'cash'),
          ),
        if (_kind == 'transfer')
          DropdownButtonFormField<String>(
            initialValue: _toMethod,
            decoration: const InputDecoration(labelText: 'To'),
            items: [for (final e in biMethods.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _toMethod = v ?? 'bank'),
          ),
        if (const {'invoice', 'invoice_payment', 'bill', 'bill_payment'}.contains(_kind))
          TextField(controller: _party, decoration: const InputDecoration(labelText: 'Customer or supplier name')),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Amount (KSh)'),
        ),
        TextField(controller: _memo, decoration: const InputDecoration(labelText: 'Note (optional)')),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Colors.redAccent)),
        ],
        const SizedBox(height: 12),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save')),
      ]),
    );
  }
}
