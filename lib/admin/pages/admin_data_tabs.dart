import 'package:flutter/material.dart';

import '/backend/services/api_service.dart';
import '/pages/business/ops/ops_ui.dart';

/// One action button on a row (e.g. Approve). Returns the POST path.
class AdminRowAction {
  const AdminRowAction(this.label, this.path, {this.show, this.body = const {}});
  final String label;
  final Map<String, dynamic> body;
  final String Function(Map<String, dynamic> row) path;
  final bool Function(Map<String, dynamic> row)? show;
}

/// One input in an admin form.
class AdminField {
  const AdminField(this.key, this.label, {this.kind = 'text', this.hint});
  final String key;
  final String label;
  /// text | number | bool | date | list (comma separated)
  final String kind;
  final String? hint;
}

/// A create/edit form opened from a tab or a row.
class AdminForm {
  const AdminForm(this.label, this.path, this.fields, {this.show, this.initial});
  final String label;
  final String Function(Map<String, dynamic> row) path;
  final List<AdminField> fields;
  final bool Function(Map<String, dynamic> row)? show;
  final Map<String, dynamic> Function(Map<String, dynamic> row)? initial;
}

/// Converts typed form text into the JSON body the API expects.
Map<String, dynamic> adminFormBody(List<AdminField> fields, Map<String, String> text, Map<String, bool> flags) {
  final out = <String, dynamic>{};
  for (final f in fields) {
    if (f.kind == 'bool') {
      out[f.key] = flags[f.key] ?? false;
      continue;
    }
    final v = (text[f.key] ?? '').trim();
    if (v.isEmpty) continue;
    switch (f.kind) {
      case 'number':
        final n = num.tryParse(v);
        if (n != null) out[f.key] = n;
      case 'date':
        out[f.key] = v.length == 10 ? '${v}T00:00:00Z' : v;
      case 'list':
        out[f.key] = v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      default:
        out[f.key] = v;
    }
  }
  return out;
}

class AdminFormDialog extends StatefulWidget {
  const AdminFormDialog({super.key, required this.form, required this.path, this.initial = const {}});
  final AdminForm form;
  final String path;
  final Map<String, dynamic> initial;

  @override
  State<AdminFormDialog> createState() => _AdminFormDialogState();
}

class _AdminFormDialogState extends State<AdminFormDialog> {
  late final Map<String, TextEditingController> _c = {
    for (final f in widget.form.fields)
      if (f.kind != 'bool')
        f.key: TextEditingController(
          text: widget.initial[f.key] == null
              ? ''
              : (f.kind == 'date' ? '${widget.initial[f.key]}'.split('T').first : (widget.initial[f.key] is List ? (widget.initial[f.key] as List).join(', ') : '${widget.initial[f.key]}')),
        ),
  };
  late final Map<String, bool> _flags = {
    for (final f in widget.form.fields)
      if (f.kind == 'bool') f.key: widget.initial[f.key] == true || (widget.initial[f.key] == null && f.key == 'active'),
  };
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.request(
        method: 'POST',
        path: widget.path,
        body: adminFormBody(widget.form.fields, {for (final e in _c.entries) e.key: e.value.text}, _flags),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.form.label),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final f in widget.form.fields)
              if (f.kind == 'bool')
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(f.label),
                  value: _flags[f.key] ?? false,
                  onChanged: (v) => setState(() => _flags[f.key] = v),
                )
              else
                TextField(
                  controller: _c[f.key],
                  keyboardType: f.kind == 'number' ? const TextInputType.numberWithOptions(decimal: true) : null,
                  decoration: InputDecoration(labelText: f.label, hintText: f.hint ?? (f.kind == 'date' ? 'YYYY-MM-DD' : null)),
                ),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Colors.redAccent))),
          ]),
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save')),
        ],
      );
}

/// One tab: loads [path], shows a header summary and rows.
class AdminTab {
  const AdminTab({
    required this.label,
    required this.path,
    this.rowsKey,
    this.title,
    this.subtitle,
    this.trailing,
    this.summary,
    this.actions = const [],
    this.create,
    this.rowForms = const [],
  });
  final AdminForm? create;
  final List<AdminForm> rowForms;
  final String label;
  final String Function(String range) path;
  /// Where the list lives inside `data` (null = `data` is the list).
  final String? rowsKey;
  final String Function(Map<String, dynamic> r)? title;
  final String Function(Map<String, dynamic> r)? subtitle;
  final String Function(Map<String, dynamic> r)? trailing;
  final List<MapEntry<String, String>> Function(Map<String, dynamic> data)? summary;
  final List<AdminRowAction> actions;
}

List<Map<String, dynamic>> adminRows(dynamic v) =>
    ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

/// Extracts rows from a typical `{data: [...]}` or `{data: {rowsKey: [...]}}` reply.
List<Map<String, dynamic>> adminExtract(Map<String, dynamic> reply, String? rowsKey) {
  final d = reply['data'];
  if (rowsKey == null) return adminRows(d);
  return d is Map ? adminRows(d[rowsKey]) : const [];
}

const adminRanges = <String, int>{'7 days': 7, '30 days': 30, '90 days': 90, '1 year': 365};

/// Generic read-mostly admin page: tabs, a date range and row actions.
class AdminDataTabsPage extends StatefulWidget {
  const AdminDataTabsPage({super.key, required this.title, required this.tabs, this.onGoBack, this.note});
  final String title;
  final List<AdminTab> tabs;
  final VoidCallback? onGoBack;
  final String? note;

  @override
  State<AdminDataTabsPage> createState() => _AdminDataTabsPageState();
}

class _AdminDataTabsPageState extends State<AdminDataTabsPage> {
  int _tab = 0;
  String _range = '30 days';
  int _v = 0;

  String get _rangeQuery {
    final to = DateTime.now().toUtc();
    final from = to.subtract(Duration(days: adminRanges[_range]!));
    String d(DateTime x) => x.toIso8601String().substring(0, 10);
    return 'from=${d(from)}&to=${d(to)}';
  }

  Future<Map<String, dynamic>> _load() =>
      ApiService.request(method: 'GET', path: widget.tabs[_tab].path(_rangeQuery));

  Future<void> _openForm(AdminForm f, Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AdminFormDialog(form: f, path: f.path(row), initial: f.initial?.call(row) ?? row),
    );
    if (ok == true && mounted) {
      bizSnack(context, 'Saved');
      setState(() => _v++);
    }
  }

  Future<void> _act(String path, Map<String, dynamic> body) async {
    try {
      await ApiService.request(method: 'POST', path: path, body: body);
      if (mounted) {
        bizSnack(context, 'Done');
        setState(() => _v++);
      }
    } catch (e) {
      if (mounted) bizSnack(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tabs[_tab];
    final muted = TextStyle(color: mutedColor(context));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        leading: widget.onGoBack == null
            ? null
            : IconButton(icon: const Icon(Icons.arrow_back), onPressed: widget.onGoBack),
      ),
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Row(children: [
            for (var i = 0; i < widget.tabs.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(widget.tabs[i].label),
                  selected: _tab == i,
                  onSelected: (_) => setState(() => _tab = i),
                ),
              ),
          ]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Row(children: [
            for (final r in adminRanges.keys)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(r),
                  selected: _range == r,
                  onSelected: (_) => setState(() => _range = r),
                ),
              ),
          ]),
        ),
        Expanded(
          child: BizAsync<Map<String, dynamic>>(
            key: ValueKey('admin-${widget.title}-$_tab-$_range-$_v'),
            load: _load,
            builder: (c, reply, reload) {
              final data = reply['data'] is Map ? Map<String, dynamic>.from(reply['data'] as Map) : <String, dynamic>{};
              final rows = adminExtract(reply, t.rowsKey);
              final sum = t.summary?.call(data) ?? const [];
              return ListView(padding: const EdgeInsets.all(12), children: [
                if (widget.note != null) Text(widget.note!, style: muted),
                if (t.create != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: () => _openForm(t.create!, const {}),
                      icon: const Icon(Icons.add),
                      label: Text(t.create!.label),
                    ),
                  ),
                if (sum.isNotEmpty)
                  BizCard(
                    child: Column(children: [for (final e in sum) KeyValue(e.key, e.value)]),
                  ),
                if (rows.isEmpty && sum.isEmpty)
                  BizMessage(icon: Icons.inbox_outlined, title: 'Nothing here yet', message: 'No records for this view.'),
                for (final r in rows)
                  BizCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: Text(t.title?.call(r) ?? '${r['id'] ?? ''}',
                              style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
                        ),
                        if (t.trailing != null) Text(t.trailing!(r)),
                      ]),
                      if (t.subtitle != null) Text(t.subtitle!(r), style: muted),
                      if (t.actions.any((a) => a.show?.call(r) ?? true) ||
                          t.rowForms.any((f) => f.show?.call(r) ?? true))
                        Wrap(spacing: 8, children: [
                          for (final f in t.rowForms)
                            if (f.show?.call(r) ?? true)
                              OutlinedButton(onPressed: () => _openForm(f, r), child: Text(f.label)),
                          for (final a in t.actions)
                            if (a.show?.call(r) ?? true)
                              OutlinedButton(onPressed: () => _act(a.path(r), a.body), child: Text(a.label)),
                        ]),
                    ]),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

String adminMoney(dynamic v) => v is num ? v.toStringAsFixed(2) : '${v ?? '—'}';

List<MapEntry<String, String>> groupLines(String title, dynamic list) => [
      MapEntry('— $title —', ''),
      for (final g in adminRows(list))
        MapEntry('${g['key']}', 'gross ${adminMoney(g['gross'])} · cost ${adminMoney(g['provider_cost'])} · net ${adminMoney(g['net'])}'),
    ];

/// Admin Revenue & Fee versions.
AdminDataTabsPage revenueAdminPage({VoidCallback? onGoBack}) => AdminDataTabsPage(
      title: 'Revenue',
      onGoBack: onGoBack,
      note: 'CSV: /admin/revenue/export.csv (same filters). Approving a fee version needs a super admin.',
      tabs: [
        AdminTab(
          label: 'Summary',
          path: (q) => '/admin/revenue/summary?$q&period=day',
          rowsKey: 'none',
          summary: (d) {
            final t = d['total'] is Map ? Map<String, dynamic>.from(d['total'] as Map) : const <String, dynamic>{};
            return [
              MapEntry('Gross fees', adminMoney(t['gross'])),
              MapEntry('Provider costs', adminMoney(t['provider_cost'])),
              MapEntry('Net revenue', adminMoney(t['net'])),
              MapEntry('Transactions', '${t['count'] ?? 0}'),
              ...groupLines('By day', d['by_period']),
              ...groupLines('By service', d['by_service']),
              ...groupLines('By provider', d['by_provider']),
              ...groupLines('By country', d['by_country']),
              ...groupLines('By currency', d['by_currency']),
            ];
          },
        ),
        for (final p in const ['week', 'month', 'year'])
          AdminTab(
            label: '${p[0].toUpperCase()}${p.substring(1)}ly',
            path: (q) => '/admin/revenue/summary?$q&period=$p',
            rowsKey: 'none',
            summary: (d) => groupLines('By $p', d['by_period']),
          ),
        AdminTab(
          label: 'Ledger',
          path: (q) => '/admin/revenue/ledger?$q&limit=200',
          title: (r) => '${r['service']} · ${r['provider']}',
          subtitle: (r) => '${r['reference']} · ${r['country']} · ${r['currency']} · ${'${r['created_at']}'.split('T').first}',
          trailing: (r) => 'net ${adminMoney(r['net'])}',
        ),
        AdminTab(
          label: 'Fee versions',
          path: (_) => '/admin/fees/versions',
          title: (r) => '${r['label']} (${r['kind']})',
          subtitle: (r) =>
              '${r['status']} · from ${'${r['effective_from']}'.split('T').first}${r['effective_to'] != null ? ' to ${'${r['effective_to']}'.split('T').first}' : ''} · ${(r['rules'] as List?)?.length ?? 0} rules',
          actions: [
            AdminRowAction('Approve', (r) => '/admin/fees/versions/${r['id']}/approve', show: (r) => r['status'] == 'draft'),
            AdminRowAction('Cancel', (r) => '/admin/fees/versions/${r['id']}/cancel', show: (r) => r['status'] == 'draft'),
            AdminRowAction('Retire', (r) => '/admin/fees/versions/${r['id']}/retire', show: (r) => r['status'] == 'approved'),
          ],
        ),
        AdminTab(
          label: 'Fee audit',
          path: (_) => '/admin/fees/audit',
          title: (r) => '${r['action']}',
          subtitle: (r) => 'version ${r['version_id']} · ${'${r['created_at']}'.split('T').first}',
        ),
      ],
    );

/// Admin Community.
AdminDataTabsPage communityAdminPage({VoidCallback? onGoBack}) => AdminDataTabsPage(
      title: 'Community',
      onGoBack: onGoBack,
      note: 'Rewards are records only. Approving does not send FAM.',
      tabs: [
        AdminTab(
          label: 'Stats',
          path: (_) => '/admin/community/stats',
          rowsKey: 'none',
          summary: (d) {
            final a = d['allocation'] is Map ? Map<String, dynamic>.from(d['allocation'] as Map) : const <String, dynamic>{};
            final types = d['members_by_account_type'] is Map ? Map<String, dynamic>.from(d['members_by_account_type'] as Map) : const <String, dynamic>{};
            final ref = d['referrals'] is Map ? Map<String, dynamic>.from(d['referrals'] as Map) : const <String, dynamic>{};
            return [
              MapEntry('Members', '${d['members'] ?? 0}'),
              MapEntry('New this week', '${d['new_members_7d'] ?? 0}'),
              MapEntry('Active (30 days)', '${d['active_members_30d'] ?? 0}'),
              MapEntry('Personal / Merchant / Business', '${types['personal'] ?? 0} / ${types['merchant'] ?? 0} / ${types['business'] ?? 0}'),
              MapEntry('Referral conversion', '${ref['qualified'] ?? 0} of ${ref['referred_users'] ?? 0} (${ref['conversion_pct'] ?? 0}%)'),
              MapEntry('FAM trading users', '${d['fam_trading_users'] ?? 0}'),
              MapEntry('Approved rewards', '${adminMoney(d['approved_rewards_fam'])} FAM'),
              MapEntry('Allocation (FAM)', adminMoney(a['total'])),
              MapEntry('Committed', adminMoney(a['committed'])),
              MapEntry('Remaining', adminMoney(a['remaining'])),
              MapEntry('Used', '${a['used_pct'] ?? 0}%'),
            ];
          },
        ),
        AdminTab(
          label: 'Pending rewards',
          path: (_) => '/admin/community/rewards?status=pending',
          title: (r) => '${r['activity_code']}',
          subtitle: (r) => 'user ${r['user_id']} · ${'${r['created_at']}'.split('T').first}',
          trailing: (r) => '${adminMoney(r['amount_fam'])} FAM',
          actions: [
            AdminRowAction('Approve', (r) => '/admin/community/rewards/${r['id']}/approve'),
            AdminRowAction('Reject', (r) => '/admin/community/rewards/${r['id']}/reject'),
          ],
        ),
        AdminTab(
          label: 'Activities',
          path: (_) => '/admin/community/activities',
          title: (r) => '${r['name']} (${r['code']})',
          subtitle: (r) => '${r['active'] == true ? 'on' : 'off'} · cap ${r['daily_cap']}/day · ${r['claimable'] == true ? 'members can claim' : 'admin grants'}',
          trailing: (r) => '${adminMoney(r['reward_fam'])} FAM',
          create: const AdminForm('New activity', _activitiesPath, _activityFields, initial: _empty),
          rowForms: const [AdminForm('Edit', _activitiesPath, _activityFields)],
        ),
        AdminTab(
          label: 'Grant reward',
          path: (_) => '/admin/community/rewards?status=approved',
          title: (r) => '${r['activity_code']}',
          subtitle: (r) => 'user ${r['user_id']} · ${'${r['created_at']}'.split('T').first}',
          trailing: (r) => '${adminMoney(r['amount_fam'])} FAM',
          create: AdminForm('Grant reward', (_) => '/admin/community/rewards', const [
            AdminField('username', 'Username'),
            AdminField('activity_code', 'Activity code'),
            AdminField('amount_fam', 'Amount (FAM, blank = activity amount)', kind: 'number'),
            AdminField('campaign_id', 'Campaign id (optional)'),
            AdminField('note', 'Note'),
            AdminField('idempotency_key', 'Unique key (e.g. event-2026-12-11-user)'),
          ], initial: _empty),
        ),
        AdminTab(
          label: 'Disputes',
          path: (_) => '/admin/community/rewards?status=disputed',
          title: (r) => '${r['activity_code']}',
          subtitle: (r) => '${r['note'] ?? ''} · user ${r['user_id']}',
          trailing: (r) => '${adminMoney(r['amount_fam'])} FAM',
          actions: [
            AdminRowAction('Approve', (r) => '/admin/community/rewards/${r['id']}/approve'),
            AdminRowAction('Reject', (r) => '/admin/community/rewards/${r['id']}/reject'),
          ],
        ),
        AdminTab(
          label: 'Audit',
          path: (_) => '/admin/community/audit',
          title: (r) => '${r['action']}',
          subtitle: (r) => 'by ${r['user_id']} · ${'${r['created_at']}'.split('T').first}',
        ),
        AdminTab(
          label: 'Campaigns',
          path: (_) => '/admin/community/campaigns',
          title: (r) => '${r['title']}',
          subtitle: (r) => '${r['status']} · ${'${r['starts_at']}'.split('T').first} → ${'${r['ends_at']}'.split('T').first}',
          trailing: (r) => '${adminMoney(r['reward_pool_fam'])} FAM',
          create: AdminForm('New campaign', (_) => '/admin/community/campaigns', _campaignFields, initial: _empty),
          rowForms: [
            AdminForm('Edit', (r) => '/admin/community/campaigns/${r['id']}', _campaignFields,
                show: (r) => r['status'] == 'draft'),
          ],
          actions: [
            AdminRowAction('Start', (r) => '/admin/community/campaigns/${r['id']}/status',
                show: (r) => r['status'] == 'draft', body: const {'status': 'active'}),
            AdminRowAction('End', (r) => '/admin/community/campaigns/${r['id']}/status',
                show: (r) => r['status'] == 'active', body: const {'status': 'ended'}),
          ],
        ),
      ],
    );

/// Admin Commerce & Cargo ops.
AdminDataTabsPage commerceOpsAdminPage({VoidCallback? onGoBack}) => AdminDataTabsPage(
      title: 'Commerce ops',
      onGoBack: onGoBack,
      tabs: [
        AdminTab(
          label: 'Listing approvals',
          path: (_) => '/admin/commerce-ops/listings/pending',
          title: (r) => '${r['product']} (${r['sku']})',
          subtitle: (r) => 'retail ${adminMoney(r['retail_price'])} · supplier ${adminMoney(r['wholesale_price'])}',
          actions: [
            AdminRowAction('Approve', (r) => '/admin/commerce-ops/listings/${r['id']}/approve'),
            AdminRowAction('Reject', (r) => '/admin/commerce-ops/listings/${r['id']}/reject'),
          ],
        ),
        AdminTab(
          label: 'Delivery jobs',
          path: (_) => '/admin/commerce-ops/delivery-jobs',
          title: (r) => 'Job ${'${r['id']}'.substring(0, 8)} · ${r['status']}',
          subtitle: (r) {
            final p = r['partner'] is Map ? r['partner'] as Map : null;
            return '${p?['legal_name'] ?? 'Unassigned'} · ${'${r['created_at']}'.split('T').first}';
          },
        ),
        AdminTab(
          label: 'Fleet documents',
          path: (_) => '/admin/commerce-ops/fleet-documents',
          title: (r) => '${r['kind']} · ${r['state']}',
          subtitle: (r) {
            final p = r['partner'] is Map ? r['partner'] as Map : null;
            return '${p?['legal_name'] ?? ''} · expires ${'${r['expires_at'] ?? '—'}'.split('T').first}';
          },
        ),
        AdminTab(
          label: 'Store sync logs',
          path: (_) => '/admin/commerce-ops/sync-jobs',
          title: (r) {
            final c = r['connection'] is Map ? r['connection'] as Map : null;
            return '${c?['platform'] ?? ''} ${c?['shop_domain'] ?? ''} · ${r['status']}';
          },
          subtitle: (r) => '${r['reason']} · ${'${r['created_at']}'.split('T').first}',
        ),
        AdminTab(
          label: 'Reconciliation',
          path: (q) => '/admin/commerce-ops/settlements/reconciliation?$q',
          rowsKey: 'rows',
          summary: (d) {
            final t = d['totals'] is Map ? Map<String, dynamic>.from(d['totals'] as Map) : const <String, dynamic>{};
            return [
              MapEntry('Settlements', '${d['count'] ?? 0}'),
              MapEntry('Matched', '${d['matched'] ?? 0}'),
              MapEntry('Need a look', '${d['unmatched'] ?? 0}'),
              MapEntry('Retail', adminMoney(t['retail'])),
              MapEntry('Supplier payable', adminMoney(t['supplier_payable'])),
              MapEntry('Commission', adminMoney(t['commission_farm'])),
              MapEntry('Seller net', adminMoney(t['seller_net'])),
            ];
          },
          title: (r) => 'Order ${'${r['order_id']}'.substring(0, 8)} · ${r['matched'] == true ? 'matched' : 'check'}',
          subtitle: (r) => (r['issues'] as List?)?.join(', ') ?? '',
          trailing: (r) => adminMoney(r['retail']),
        ),
      ],
    );

Map<String, dynamic> _empty(Map<String, dynamic> _) => const {};
String _activitiesPath(Map<String, dynamic> _) => '/admin/community/activities';

const _activityFields = [
  AdminField('code', 'Code', hint: 'e.g. produce_sale'),
  AdminField('name', 'Name'),
  AdminField('description', 'Eligibility and terms'),
  AdminField('reward_fam', 'Reward (FAM)', kind: 'number'),
  AdminField('daily_cap', 'Daily limit per member', kind: 'number'),
  AdminField('claimable', 'Members can claim (admin still approves)', kind: 'bool'),
  AdminField('active', 'Active', kind: 'bool'),
];

const _campaignFields = [
  AdminField('title', 'Title'),
  AdminField('description', 'Terms, eligibility and caps'),
  AdminField('starts_at', 'Starts', kind: 'date'),
  AdminField('ends_at', 'Ends', kind: 'date'),
  AdminField('reward_pool_fam', 'Reward pool (FAM)', kind: 'number'),
  AdminField('activity_codes', 'Activity codes (comma separated)', kind: 'list'),
];
