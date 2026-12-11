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
  });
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

const adminRanges = <String, int>{'7 days': 7, '30 days': 30, '90 days': 90};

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
                      if (t.actions.any((a) => a.show?.call(r) ?? true))
                        Wrap(spacing: 8, children: [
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
          path: (q) => '/admin/revenue/summary?$q',
          rowsKey: 'none',
          summary: (d) {
            final t = d['total'] is Map ? Map<String, dynamic>.from(d['total'] as Map) : const <String, dynamic>{};
            return [
              MapEntry('Gross fees', adminMoney(t['gross'])),
              MapEntry('Provider costs', adminMoney(t['provider_cost'])),
              MapEntry('Net revenue', adminMoney(t['net'])),
              MapEntry('Transactions', '${t['count'] ?? 0}'),
              ...groupLines('By service', d['by_service']),
              ...groupLines('By provider', d['by_provider']),
              ...groupLines('By country', d['by_country']),
              ...groupLines('By currency', d['by_currency']),
            ];
          },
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
            return [
              MapEntry('Members', '${d['members'] ?? 0}'),
              MapEntry('New this week', '${d['new_members_7d'] ?? 0}'),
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
        ),
        AdminTab(
          label: 'Campaigns',
          path: (_) => '/admin/community/campaigns',
          title: (r) => '${r['title']}',
          subtitle: (r) => '${r['status']} · ${'${r['starts_at']}'.split('T').first} → ${'${r['ends_at']}'.split('T').first}',
          trailing: (r) => '${adminMoney(r['reward_pool_fam'])} FAM',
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
