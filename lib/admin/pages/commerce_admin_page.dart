import 'package:flutter/material.dart';

import '/backend/services/api_service.dart';
import '/pages/business/ops/ops_ui.dart';

/// Admin sections for Commerce and Cargo, in the order the admin sees them.
const commerceAdminSections = <String, String>{
  'suppliers': 'Suppliers',
  'partners': 'Delivery partners',
  'vehicles': 'Fleet',
  'shipments': 'Cargo',
  'orders': 'Dropship orders',
  'listings': 'Listings',
  'settlements': 'Settlements',
  'stores': 'Store integrations',
};

/// Review states where the existing audited decision endpoints accept a move.
const _reviewable = {'submitted', 'under_review', 'more_information_required'};

bool commerceAdminCanDecide(String section, Map row) =>
    (section == 'suppliers' || section == 'partners') && _reviewable.contains('${row['status']}');

String commerceAdminPath(String section, int page) =>
    '/admin/commerce/overview?section=$section&page=$page&limit=25';

/// Title and detail for one record. Shows only fields the server returned.
(String, String) commerceAdminRow(String section, Map r) {
  String id(Object? v) => v == null ? '-' : '$v'.split('-').first;
  final date = shortDate(r['created_at']);
  switch (section) {
    case 'suppliers':
      return ('${r['legal_name'] ?? 'Supplier'}', [r['kind'], r['region'], date].where((e) => e != null).join(' · '));
    case 'partners':
      return ('${r['legal_name'] ?? 'Partner'}', [r['kind'], r['service_area'], date].where((e) => e != null).join(' · '));
    case 'vehicles':
      return ('${r['make_model'] ?? 'Vehicle'} · ${r['registration'] ?? ''}', '${r['category'] ?? ''} · ${r['capacity_kg'] ?? '-'} kg · partner ${id(r['partner_id'])}');
    case 'shipments':
      return ('${r['from_zone']} → ${r['to_zone']}', '${money(r['price_farm'])} · ${r['weight_kg']} kg · $date');
    case 'orders':
      return ('Order ${id(r['id'])} · ${money(r['retail_total'])}', 'Supplier ${money(r['supplier_total'])} · commission ${money(r['commission_farm'])} · $date');
    case 'listings':
      return ('Listing ${id(r['id'])} · ${money(r['retail_price'])}', 'Merchant ${id(r['merchant_id'])} · $date');
    case 'settlements':
      return ('Order ${id(r['order_id'])} · ${money(r['retail'])}', 'Supplier ${money(r['supplier_payable'])} · FARM ${money(r['commission_farm'])} · seller ${money(r['seller_net'])}');
    case 'stores':
      return ('${r['platform']} · ${r['shop_domain']}', [if (r['last_error'] != null) 'Error: ${r['last_error']}', 'Synced ${shortDate(r['last_synced_at'])}'].join(' · '));
  }
  return ('${r['id']}', date);
}

/// Commerce and Cargo administration. Lists are read-only and come from the
/// live server (no demo data). Supplier and delivery-partner approvals use the
/// existing audited endpoints. Settlements are records only; nothing here
/// moves money.
class CommerceAdminPage extends StatefulWidget {
  const CommerceAdminPage({super.key, this.onGoBack});
  final VoidCallback? onGoBack;

  @override
  State<CommerceAdminPage> createState() => _CommerceAdminPageState();
}

class _CommerceAdminPageState extends State<CommerceAdminPage> {
  String _section = 'suppliers';
  int _page = 1;

  Future<Map<String, dynamic>> _load() async {
    final r = await ApiService.request(method: 'GET', path: commerceAdminPath(_section, _page));
    return r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : r;
  }

  Future<void> _decide(BuildContext c, Map row, String status, Future<void> Function() reload) async {
    final notes = TextEditingController();
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(status == 'approved' ? 'Approve' : status == 'rejected' ? 'Reject' : 'Ask for more information'),
        content: TextField(controller: notes, maxLines: 3, decoration: bizInput(d, 'Notes (saved in the audit log)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          ElevatedButton(style: primaryButtonStyle(d), onPressed: () => Navigator.pop(d, true), child: const Text('Submit')),
        ],
      ),
    );
    if (ok != true || !c.mounted) return;
    final base = _section == 'suppliers' ? '/admin/suppliers' : '/admin/partners';
    final done = await runBusy(
      c,
      () => ApiService.request(
        method: 'POST',
        path: '$base/${row['id']}/decision',
        body: {'status': status, if (notes.text.trim().isNotEmpty) 'notes': notes.text.trim()},
      ),
    );
    if (done != null) await reload();
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        backgroundColor: Theme.of(c).scaffoldBackgroundColor,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Theme.of(c).scaffoldBackgroundColor,
          foregroundColor: fgColor(c),
          leading: widget.onGoBack == null ? null : IconButton(icon: const Icon(Icons.arrow_back), onPressed: widget.onGoBack),
          title: Text('Commerce and Cargo', style: TextStyle(color: fgColor(c), fontWeight: FontWeight.w700)),
        ),
        body: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              for (final e in commerceAdminSections.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: _section == e.key,
                    onSelected: (_) => setState(() {
                      _section = e.key;
                      _page = 1;
                    }),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: BizAsync<Map<String, dynamic>>(
              key: ValueKey('commerce-admin-$_section-$_page'),
              load: _load,
              builder: (c, d, reload) {
                final summary = (d['summary'] as Map?)?[_section];
                final counts = summary is Map ? Map<String, dynamic>.from(summary) : <String, dynamic>{};
                final rows = ((d['rows'] as List?) ?? const []).whereType<Map>().toList();
                final total = (d['total'] as num?)?.toInt() ?? 0;
                final pages = (total / 25).ceil();
                return ListView(padding: const EdgeInsets.all(16), children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final e in counts.entries) StatusChip('${e.key.replaceAll('_', ' ')}: ${e.value}'),
                  ]),
                  if (_section == 'settlements')
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('Settlements are accounting records. They do not move wallet balances.',
                          style: TextStyle(color: mutedColor(c))),
                    ),
                  const SizedBox(height: 12),
                  if (rows.isEmpty)
                    BizMessage(icon: Icons.inbox_outlined, title: 'No records yet', message: 'New ${commerceAdminSections[_section]!.toLowerCase()} will appear here.'),
                  for (final r in rows) ...[
                    BizTile(
                      title: commerceAdminRow(_section, r).$1,
                      subtitle: commerceAdminRow(_section, r).$2,
                      trailing: r['status'] == null ? null : StatusChip('${r['status']}'.replaceAll('_', ' ')),
                    ),
                    if (commerceAdminCanDecide(_section, r))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Wrap(spacing: 8, children: [
                          OutlinedButton(onPressed: () => _decide(c, r, 'approved', reload), child: const Text('Approve')),
                          OutlinedButton(onPressed: () => _decide(c, r, 'more_information_required', reload), child: const Text('Need info')),
                          OutlinedButton(onPressed: () => _decide(c, r, 'rejected', reload), child: const Text('Reject')),
                        ]),
                      ),
                  ],
                  if (pages > 1)
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      IconButton(
                        onPressed: _page > 1 ? () => setState(() => _page -= 1) : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('Page $_page of $pages'),
                      IconButton(
                        onPressed: _page < pages ? () => setState(() => _page += 1) : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ]),
                ]);
              },
            ),
          ),
        ]),
      );
}
