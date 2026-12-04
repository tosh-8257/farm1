import 'package:flutter/material.dart';
import '/backend/api_requests/business_ops_api.dart';
import '/backend/services/api_service.dart';
import '/pages/business/ops/ops_ui.dart';
import '/pages/business/ops/project_logic.dart';
import '/pages/investments/investment_pages.dart' show openDoc, MilestoneList;

/// Gap fix: admin review/monitoring for projects & listings, tokenization, and agent / x402 payments.
Future<Map<String, dynamic>> _post(String path, [Map<String, dynamic>? body]) async {
  final r = await ApiService.request(method: 'POST', path: path, body: body);
  return r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : r;
}

class _AdminFrame extends StatelessWidget {
  const _AdminFrame({required this.title, this.onGoBack, required this.filters, required this.filter, required this.onFilter, required this.child});
  final String title;
  final VoidCallback? onGoBack;
  final Map<String, String> filters;
  final String filter;
  final ValueChanged<String> onFilter;
  final Widget child;
  @override
  Widget build(BuildContext c) => Scaffold(
        backgroundColor: Theme.of(c).scaffoldBackgroundColor,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Theme.of(c).scaffoldBackgroundColor,
          foregroundColor: fgColor(c),
          leading: onGoBack == null ? null : IconButton(icon: const Icon(Icons.arrow_back), onPressed: onGoBack),
          title: Text(title, style: TextStyle(color: fgColor(c), fontWeight: FontWeight.w700)),
        ),
        body: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              for (final e in filters.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(e.value), selected: filter == e.key, onSelected: (_) => onFilter(e.key)),
                ),
            ]),
          ),
          Expanded(child: child),
        ]),
      );
}

Future<String?> _notes(BuildContext c, String title, {bool required = false}) async {
  final t = TextEditingController();
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(controller: t, maxLines: 3, decoration: bizInput(d, required ? 'Notes (required, audited)' : 'Notes (optional)')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
        ElevatedButton(style: primaryButtonStyle(d), onPressed: () => Navigator.pop(d, true), child: const Text('Submit')),
      ],
    ),
  );
  final v = t.text.trim();
  t.dispose();
  if (ok != true) return null;
  if (required && v.isEmpty) {
    if (c.mounted) bizSnack(c, 'Notes are required');
    return null;
  }
  return v;
}

// ---------------- Projects & listings ----------------
/// Runs one review action (asks for a reason where needed; confirms money moves).
Future<bool> _adminProjectAction(BuildContext c, Map p, String action) async {
  final name = '${p['project_name'] ?? 'project'}';
  if (action == 'close' || action == 'cancel' || action == 'list') {
    final ok = await confirmAction(c,
        title: '${adminProjectActionLabels[action]}: $name?',
        message: action == 'close'
            ? 'Closing takes the consolidation fund (15% of what was raised) once and holds it for this project. Investors keep their tokens.'
            : action == 'cancel'
                ? 'Cancelling refunds every investor their share of funds still held plus what is left of this project\'s consolidation reserve. The 3% investment fee is not refunded. Owed tokens are cancelled and delivered tokens are clawed back.'
                : 'Listing opens the project to investors. If the business asked for tokenize-as-you-invest, the token is created on Algorand now; if that fails the listing does not happen.',
        confirm: adminProjectActionLabels[action]!);
    if (!ok || !c.mounted) return false;
  }
  final notes = await _notes(c, '${adminProjectActionLabels[action]}: $name', required: adminActionNeedsReason(action));
  if (notes == null || !c.mounted) return false;
  final r = await runBusy(c, () => _post('/admin/projects/${p['id']}/review', {'action': action, if (notes.isNotEmpty) 'notes': notes}),
      success: 'Done');
  return r != null;
}

class ProjectsReviewPage extends StatefulWidget {
  const ProjectsReviewPage({super.key, this.onGoBack});
  final VoidCallback? onGoBack;
  @override
  State<ProjectsReviewPage> createState() => _ProjectsReviewPageState();
}

class _ProjectsReviewPageState extends State<ProjectsReviewPage> {
  String _f = 'submitted';
  int _gen = 0;
  Future<void> _act(BuildContext c, Map p, String action) async {
    if (await _adminProjectAction(c, p, action) && mounted) setState(() => _gen++);
  }

  @override
  Widget build(BuildContext c) => _AdminFrame(
        title: 'Projects & listings',
        onGoBack: widget.onGoBack,
        filters: const {
          'submitted': 'Submitted',
          'more_info_required': 'Info requested',
          'approved': 'Approved',
          'listed': 'Listed',
          'funded': 'Funded',
          'closed': 'Closed',
          'rejected': 'Rejected',
          'cancelled': 'Cancelled',
        },
        filter: _f,
        onFilter: (v) => setState(() => _f = v),
        child: BizAsync<List<Map<String, dynamic>>>(
          key: ValueKey('$_f$_gen'),
          load: () async => BusinessOpsApi.list(await ApiService.request(method: 'GET', path: '/admin/projects?status=$_f&limit=50')),
          isEmpty: (l) => l.isEmpty,
          emptyIcon: Icons.agriculture_outlined,
          emptyTitle: 'Nothing here',
          emptyMessage: 'Projects in this state appear here.',
          builder: (c, list, _) => ListView(padding: const EdgeInsets.all(16), children: [
            for (final p in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BizCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${p['project_name'] ?? 'Project'}', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(c)))),
                      StatusChip(projectLifecycleLabel('${p['status']}'), filled: p['status'] == 'listed' || p['status'] == 'approved'),
                    ]),
                    const SizedBox(height: 6),
                    KeyValue('Business', '${(p['business'] as Map?)?['trading_name'] ?? (p['business'] as Map?)?['legal_name'] ?? '-'}'),
                    KeyValue('Business status', '${(p['business'] as Map?)?['status'] ?? '-'}'),
                    KeyValue('Target', '${money(p['target_amount'])}'),
                    KeyValue('Raised', '${money(p['raised_amount'])}'),
                    KeyValue('Sector', '${p['sector'] ?? '-'}'),
                    if (p['token'] is Map)
                      KeyValue('Token', '${(p['token'] as Map)['status']} · ${(p['token'] as Map)['network'] ?? '-'}'
                          '${(p['token'] as Map)['mode'] == 'on_invest' ? ' · created at listing' : ''}'),
                    if (p['review_notes'] != null) KeyValue(p['status'] == 'rejected' ? 'Rejection reason' : 'Review notes', '${p['review_notes']}'),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      OutlinedButton.icon(
                        style: secondaryButtonStyle(c),
                        onPressed: () async {
                          await Navigator.of(c).push(MaterialPageRoute(builder: (_) => AdminProjectDetailPage(id: '${p['id']}')));
                          if (mounted) setState(() => _gen++);
                        },
                        icon: const Icon(Icons.open_in_new, size: 16),
                        label: const Text('Open & review'),
                      ),
                      for (final a in adminProjectActions['${p['status']}'] ?? const <String>[])
                        a == 'approve'
                            ? ElevatedButton(style: primaryButtonStyle(c), onPressed: () => _act(c, p, a), child: Text(adminProjectActionLabels[a]!))
                            : OutlinedButton(style: secondaryButtonStyle(c), onPressed: () => _act(c, p, a), child: Text(adminProjectActionLabels[a]!)),
                    ]),
                  ]),
                ),
              ),
          ]),
        ),
      );
}

/// One project for review: application, documents, milestones (release /
/// return), consolidation reserve and the audit trail.
class AdminProjectDetailPage extends StatefulWidget {
  const AdminProjectDetailPage({super.key, required this.id});
  final String id;
  @override
  State<AdminProjectDetailPage> createState() => _AdminProjectDetailPageState();
}

class _AdminProjectDetailPageState extends State<AdminProjectDetailPage> {
  int _gen = 0;
  void _refresh() => setState(() => _gen++);

  Future<void> _milestone(BuildContext c, Map m, bool release) async {
    final title = release ? 'Release milestone ${m['position']}' : 'Return milestone ${m['position']}';
    if (release &&
        !await confirmAction(c,
            title: '$title?',
            message: 'Pays ${money(m['amount'])} from this project\'s held funds to the business wallet.',
            confirm: 'Release')) {
      return;
    }
    if (!c.mounted) return;
    final n = await _notes(c, title, required: !release);
    if (n == null || !c.mounted) return;
    final r = await runBusy(
        c,
        () => _post('/admin/projects/${widget.id}/milestones/${m['id']}/${release ? 'release' : 'return'}',
            {if (n.isNotEmpty) 'notes': n}),
        success: release ? 'Released' : 'Returned to the business');
    if (r != null && mounted) _refresh();
  }

  Future<void> _reserve(BuildContext c, Map p, bool refund) async {
    final left = money(consolidationReserveLeft(p));
    if (!await confirmAction(c,
        title: refund ? 'Refund reserve to investors?' : 'Release reserve to FARM?',
        message: refund
            ? 'The project made a loss. $left is paid back to its investors pro rata to what each invested. This happens once.'
            : 'The project completed and every milestone was released. $left moves to FARM revenue. This happens once.',
        confirm: refund ? 'Refund investors' : 'Release to FARM')) {
      return;
    }
    if (!c.mounted) return;
    final n = await _notes(c, refund ? 'Describe the loss' : 'Confirm completion', required: true);
    if (n == null || !c.mounted) return;
    final r = await runBusy(
        c, () => _post('/admin/projects/${widget.id}/${refund ? 'consolidation-refund' : 'consolidation-release'}', {'notes': n}),
        success: 'Done');
    if (r != null && mounted) _refresh();
  }

  Widget _text(BuildContext c, String label, dynamic v) {
    final t = '${v ?? ''}'.trim();
    if (t.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(c))),
        const SizedBox(height: 4),
        Text(t, style: TextStyle(color: fgColor(c))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => BizScaffold(
        title: 'Project review',
        body: BizAsync<Map<String, dynamic>>(
          key: ValueKey(_gen),
          load: () async => BusinessOpsApi.data(await ApiService.request(method: 'GET', path: '/admin/projects/${widget.id}')),
          builder: (c, p, _) {
            final status = '${p['status']}';
            final docs = ((p['documents'] as List?) ?? const []).whereType<Map>().toList();
            final reviews = ((p['reviews'] as List?) ?? const []).whereType<Map>().toList();
            final business = p['business'] is Map ? p['business'] as Map : const {};
            final releasable = ['funded', 'closed'].contains(status);
            return ListView(padding: const EdgeInsets.all(16), children: [
              BizCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                        child: Text('${p['project_name']}',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fgColor(c)))),
                    StatusChip(projectLifecycleLabel(status), filled: true),
                  ]),
                  const SizedBox(height: 8),
                  KeyValue('Business', '${business['trading_name'] ?? business['legal_name'] ?? '-'} (${business['status'] ?? '-'})'),
                  KeyValue('Sector', '${p['sector'] ?? '-'}'),
                  KeyValue('Location', '${p['location'] ?? '-'}'),
                  KeyValue('Target', money(p['target_amount'])),
                  KeyValue('Raised', money(p['raised_amount'])),
                  KeyValue('Released to business', money(p['released_amount'])),
                  KeyValue('Minimum', money(p['minimum_investment'])),
                  if (p['maximum_investment'] != null) KeyValue('Maximum', money(p['maximum_investment'])),
                  if ('${p['consolidation_fee_at'] ?? ''}'.isNotEmpty) ...[
                    KeyValue('Consolidation fund (taken)', money(p['consolidation_fee'])),
                    KeyValue('Reserve left', money(consolidationReserveLeft(p))),
                  ],
                ]),
              ),
              _text(c, 'Summary', p['summary']),
              _text(c, 'Description', p['description']),
              _text(c, 'Use of funds', p['use_of_funds']),
              _text(c, 'Key risks', p['risk_factors']),
              _text(c, 'Team', p['team']),
              const SizedBox(height: 16),
              Text('Documents', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(c))),
              const SizedBox(height: 6),
              if (docs.isEmpty) Text('No documents.', style: TextStyle(color: mutedColor(c))),
              for (final d in docs)
                BizTile(
                  leading: Icons.description_outlined,
                  title: '${d['title']}',
                  subtitle: '${d['kind']} · ${d['visibility']}',
                  onTap: () => openDoc(c, '${d['url']}'),
                ),
              MilestoneList(p, trailing: (m) {
                if (!releasable || m['status'] != 'requested') return null;
                return Row(mainAxisSize: MainAxisSize.min, children: [
                  TextButton(onPressed: () => _milestone(c, m, false), child: Text('Return', style: TextStyle(color: mutedColor(c)))),
                  TextButton(onPressed: () => _milestone(c, m, true), child: Text('Release', style: TextStyle(color: fgColor(c)))),
                ]);
              }),
              for (final m in ((p['milestones'] as List?) ?? const []).whereType<Map>())
                if (m['status'] == 'requested' && '${m['evidence'] ?? ''}'.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('Evidence for ${m['position']}: ${m['evidence']}${m['evidence_url'] != null ? ' (${m['evidence_url']})' : ''}',
                        style: TextStyle(fontSize: 12, color: mutedColor(c))),
                  ),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final a in adminProjectActions[status] ?? const <String>[])
                  a == 'approve'
                      ? ElevatedButton(
                          style: primaryButtonStyle(c),
                          onPressed: () async {
                            if (await _adminProjectAction(c, p, a) && mounted) _refresh();
                          },
                          child: Text(adminProjectActionLabels[a]!))
                      : OutlinedButton(
                          style: secondaryButtonStyle(c),
                          onPressed: () async {
                            if (await _adminProjectAction(c, p, a) && mounted) _refresh();
                          },
                          child: Text(adminProjectActionLabels[a]!)),
                if (adminCanSettleReserve(p)) ...[
                  OutlinedButton(
                      style: secondaryButtonStyle(c),
                      onPressed: () => _reserve(c, p, true),
                      child: const Text('Loss: refund reserve')),
                  OutlinedButton(
                      style: secondaryButtonStyle(c),
                      onPressed: () => _reserve(c, p, false),
                      child: const Text('Completed: release reserve')),
                ],
              ]),
              if (reviews.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Audit trail', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(c))),
                const SizedBox(height: 6),
                for (final r in reviews)
                  BizTile(
                    title: '${r['action']} → ${projectLifecycleLabel('${r['to_status']}')}',
                    subtitle: '${shortDate(r['created_at'])}${r['notes'] != null ? ' · ${r['notes']}' : ''}',
                  ),
              ],
              const SizedBox(height: 24),
            ]);
          },
        ),
      );
}

// ---------------- Tokenization ----------------
class TokenizationReviewPage extends StatefulWidget {
  const TokenizationReviewPage({super.key, this.onGoBack});
  final VoidCallback? onGoBack;
  @override
  State<TokenizationReviewPage> createState() => _TokenizationReviewPageState();
}

/// Admin filters on the Tokenization page. `income` and `buybacks` are the
/// token-holder payout and sell-back queues.
const tokenizationAdminFilters = {
  'requested': 'Requested',
  'failed': 'Failed',
  'created': 'Minted',
  'rejected': 'Rejected',
  '': 'All',
  'income': 'Holder income',
  'buybacks': 'Sell-backs',
};

class _TokenizationReviewPageState extends State<TokenizationReviewPage> {
  String _f = 'requested';
  int _gen = 0;

  String get _path {
    if (_f == 'income') return '/admin/token-distributions?status=requested';
    if (_f == 'buybacks') return '/admin/token-buybacks?status=requested';
    return '/admin/tokenization${_f.isEmpty ? '' : '?status=$_f'}';
  }

  Future<void> _reject(BuildContext c, String path, String what) async {
    final n = await _notes(c, 'Reject $what', required: true);
    if (n == null || !c.mounted) return;
    final r = await runBusy(c, () => _post(path, {'notes': n}), success: 'Rejected');
    if (r != null && mounted) setState(() => _gen++);
  }

  Future<void> _approve(BuildContext c, String path, String title, String message, String confirm) async {
    if (!await confirmAction(c, title: title, message: message, confirm: confirm)) return;
    if (!c.mounted) return;
    final r = await runBusy(c, () => _post(path), success: 'Done');
    if (r != null && mounted) setState(() => _gen++);
  }

  Widget _buttons(BuildContext c, {required VoidCallback onReject, required VoidCallback onApprove, required String approve}) =>
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Expanded(child: OutlinedButton(style: secondaryButtonStyle(c), onPressed: onReject, child: const Text('Reject'))),
          const SizedBox(width: 8),
          Expanded(child: ElevatedButton(style: primaryButtonStyle(c), onPressed: onApprove, child: Text(approve))),
        ]),
      );

  Widget _token(BuildContext c, Map t) {
    final st = '${t['status']}';
    final project = t['project'] is Map ? t['project'] as Map : const {};
    return BizCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text('${project['project_name'] ?? t['asset_name'] ?? 'Token'}',
                  style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(c)))),
          StatusChip(st == 'created' ? 'Minted' : st, filled: st == 'created'),
        ]),
        const SizedBox(height: 6),
        KeyValue('Asset', '${t['asset_name'] ?? '-'} (${t['unit_name'] ?? '-'})'),
        KeyValue('Mode', t['mode'] == 'on_invest' ? 'Tokenize as they invest (minted at listing)' : 'After funding'),
        if (project['status'] != null) KeyValue('Project status', projectLifecycleLabel('${project['status']}')),
        KeyValue('Units', '${t['total_units'] ?? '-'}'),
        KeyValue('Unit price', money(t['unit_price'])),
        KeyValue('Network', '${t['network'] ?? '-'}'),
        if (t['asset_id'] != null) KeyValue('Asset id', '${t['asset_id']}'),
        if (t['error'] != null) KeyValue('Error', '${t['error']}'),
        if (t['notes'] != null) KeyValue('Notes', '${t['notes']}'),
        if (st == 'requested' || st == 'failed')
          _buttons(c,
              approve: st == 'failed' ? 'Retry mint' : 'Approve & mint',
              onReject: () => _reject(c, '/admin/tokenization/${t['id']}/reject', 'tokenization'),
              onApprove: () => _approve(
                  c,
                  '/admin/tokenization/${t['id']}/approve',
                  st == 'failed' ? 'Retry mint?' : 'Approve and mint?',
                  t['mode'] == 'on_invest'
                      ? 'The project must be approved first. This creates the token on ${t['network'] ?? 'the configured network'} now (otherwise it is created when you list the project). It cannot be undone.'
                      : 'This creates the project token on ${t['network'] ?? 'the configured network'} and allocates it to current investors. It cannot be undone.',
                  st == 'failed' ? 'Retry' : 'Approve & mint')),
      ]),
    );
  }

  Widget _income(BuildContext c, Map d) => BizCard(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${money(d['amount'])} · ${d['kind'] == 'rental' ? 'Rental' : 'Profit'}',
              style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(c))),
          const SizedBox(height: 6),
          KeyValue('Project', '${d['project_id']}'),
          if (d['fee'] != null) KeyValue('Fee', money(d['fee'])),
          if (d['description'] != null) KeyValue('Note', '${d['description']}'),
          KeyValue('Requested', shortDate(d['created_at'])),
          _buttons(c,
              approve: 'Approve & pay',
              onReject: () => _reject(c, '/admin/token-distributions/${d['id']}/reject', 'payout'),
              onApprove: () => _approve(c, '/admin/token-distributions/${d['id']}/approve', 'Pay token holders?',
                  'Debits the business and pays every current holder pro rata in FARM.', 'Approve & pay')),
        ]),
      );

  Widget _buyback(BuildContext c, Map b) => BizCard(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${b['units']} units · ${money(b['amount'])}', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(c))),
          const SizedBox(height: 6),
          KeyValue('Project', '${b['project_id']}'),
          KeyValue('Requested', shortDate(b['created_at'])),
          _buttons(c,
              approve: 'Approve',
              onReject: () => _reject(c, '/admin/token-buybacks/${b['id']}/reject', 'sell-back'),
              onApprove: () => _approve(c, '/admin/token-buybacks/${b['id']}/approve', 'Approve sell-back?',
                  'Pays the investor from this project\'s consolidation reserve and returns the tokens to the issuer.', 'Approve')),
        ]),
      );

  @override
  Widget build(BuildContext c) => _AdminFrame(
        title: 'Tokenization',
        onGoBack: widget.onGoBack,
        filters: tokenizationAdminFilters,
        filter: _f,
        onFilter: (v) => setState(() => _f = v),
        child: BizAsync<List<Map<String, dynamic>>>(
          key: ValueKey('$_f$_gen'),
          load: () async => BusinessOpsApi.list(await ApiService.request(method: 'GET', path: _path)),
          isEmpty: (l) => l.isEmpty,
          emptyIcon: Icons.token_outlined,
          emptyTitle: 'Nothing here',
          emptyMessage: _f == 'income'
              ? 'Holder income requests appear here.'
              : _f == 'buybacks'
                  ? 'Token sell-back requests appear here.'
                  : 'Tokenization requests appear here.',
          builder: (c, list, _) => ListView(padding: const EdgeInsets.all(16), children: [
            for (final t in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _f == 'income'
                    ? _income(c, t)
                    : _f == 'buybacks'
                        ? _buyback(c, t)
                        : _token(c, t),
              ),
          ]),
        ),
      );
}

// ---------------- Payments monitor (read-only) ----------------
class PaymentsMonitorPage extends StatefulWidget {
  const PaymentsMonitorPage({super.key, this.onGoBack});
  final VoidCallback? onGoBack;
  @override
  State<PaymentsMonitorPage> createState() => _PaymentsMonitorPageState();
}

class _PaymentsMonitorPageState extends State<PaymentsMonitorPage> {
  String _f = 'intents';
  @override
  Widget build(BuildContext c) => _AdminFrame(
        title: 'Payments monitor',
        onGoBack: widget.onGoBack,
        filters: const {'intents': 'Payment requests', 'agent_requests': 'Agent payments', 'x402': 'x402'},
        filter: _f,
        onFilter: (v) => setState(() => _f = v),
        child: BizAsync<Map<String, dynamic>>(
          key: ValueKey(_f),
          load: () async {
            final r = await ApiService.request(method: 'GET', path: '/admin/payments-monitor?kind=$_f');
            return r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : r;
          },
          builder: (c, d, reload) {
            final counts = Map<String, dynamic>.from((d['counts'] as Map?)?[_f] as Map? ?? {});
            final rows = ((d[_f] as List?) ?? const []).whereType<Map>().toList();
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final e in counts.entries) StatusChip('${e.key}: ${e.value}'),
                  if (counts.isEmpty) Text('No records yet.', style: TextStyle(color: mutedColor(c))),
                ]),
                const SizedBox(height: 12),
                for (final p in rows)
                  BizTile(
                    leading: Icons.payments_outlined,
                    title: _f == 'x402' ? '${p['amount']} ${p['asset']}' : '${money(p['amount'])}',
                    subtitle: [
                      shortDate(p['created_at']),
                      'business ${'${p['business_id'] ?? '-'}'.split('-').first}',
                      if (p['transaction'] != null) 'tx ${'${p['transaction']}'.substring(0, 8)}…',
                      if (p['failure_reason'] != null) '${p['failure_reason']}',
                      if (p['error'] != null) '${p['error']}',
                    ].join(' · '),
                    trailing: StatusChip('${p['status']}'),
                  ),
              ]),
            );
          },
        ),
      );
}
