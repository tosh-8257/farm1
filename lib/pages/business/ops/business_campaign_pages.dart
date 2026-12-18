import 'package:flutter/material.dart';
import '/backend/api_requests/community_campaigns_api.dart';
import '/pages/business/ops/ops_ui.dart';

/// Computes exact required FAM reward budget (rewardPerParticipant * maxParticipants).
double computeCampaignBudgetFam(double rewardPerParticipant, int maxParticipants) {
  if (rewardPerParticipant <= 0 || maxParticipants <= 0) return 0;
  return double.parse((rewardPerParticipant * maxParticipants).toStringAsFixed(6));
}

class BusinessCampaignDashboardPage extends StatefulWidget {
  const BusinessCampaignDashboardPage({super.key, this.initialData});
  final Map<String, dynamic>? initialData;

  @override
  State<BusinessCampaignDashboardPage> createState() => _BusinessCampaignDashboardPageState();
}

class _BusinessCampaignDashboardPageState extends State<BusinessCampaignDashboardPage> {
  String _statusFilter = 'all';
  int _v = 0;

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Campaign Manager',
      actions: [
        IconButton(
          tooltip: 'Create campaign',
          icon: const Icon(Icons.add_circle_outline_rounded),
          onPressed: () async {
            final created = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
              builder: (_) => const BusinessCampaignCreatePage(),
            ));
            if (created == true && mounted) setState(() => _v++);
          },
        ),
      ],
      body: widget.initialData != null
          ? _body(context, widget.initialData!)
          : BizAsync<Map<String, dynamic>>(
              key: ValueKey('biz-camp-' + _v.toString()),
              load: () async {
                final r = await CommunityCampaignsApi.businessDashboard();
                return r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : <String, dynamic>{};
              },
              builder: (ctx, d, _) => _body(ctx, d),
            ),
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic> d) {
    final summary = d['summary'] is Map ? Map<String, dynamic>.from(d['summary'] as Map) : const <String, dynamic>{};
    final all = ((d['campaigns'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final filtered = _statusFilter == 'all' ? all : all.where((c) => c['status'] == _statusFilter).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      BizCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Marketing Campaign Budget & Activity', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
          const SizedBox(height: 8),
          KeyValue('Total budget', (summary['total_budget_fam'] ?? 0).toString() + ' FAM'),
          KeyValue('Reserved FAM', (summary['reserved_fam'] ?? 0).toString() + ' FAM'),
          KeyValue('Rewards paid', (summary['paid_fam'] ?? 0).toString() + ' FAM'),
          KeyValue('Remaining budget', (summary['remaining_budget_fam'] ?? 0).toString() + ' FAM'),
          KeyValue('Participants', (summary['total_participants'] ?? 0).toString()),
          KeyValue('Submissions awaiting review', (summary['submissions_awaiting_review'] ?? 0).toString()),
        ]),
      ),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final st in const ['all', 'draft', 'pending_funding', 'pending_admin_approval', 'active', 'paused_by_business', 'completed', 'rejected', 'expired'])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(st.replaceAll('_', ' ')),
                selected: _statusFilter == st,
                onSelected: (_) => setState(() => _statusFilter = st),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      if (filtered.isEmpty)
        const BizMessage(icon: Icons.campaign_outlined, title: 'No campaigns in this state', message: 'Tap + to create a verified Business campaign.'),
      for (final c in filtered)
        BizTile(
          leading: Icons.campaign_rounded,
          title: (c['title'] ?? '').toString(),
          subtitle: (c['status'] ?? '').toString().replaceAll('_', ' ') + ' · Budget: ' + (c['total_budget_fam'] ?? 0).toString() + ' FAM',
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => BusinessCampaignDetailPage(campaign: c),
            ));
            if (mounted) setState(() => _v++);
          },
        ),
    ]);
  }
}

class BusinessCampaignCreatePage extends StatefulWidget {
  const BusinessCampaignCreatePage({super.key});

  @override
  State<BusinessCampaignCreatePage> createState() => _BusinessCampaignCreatePageState();
}

class _BusinessCampaignCreatePageState extends State<BusinessCampaignCreatePage> {
  final _title = TextEditingController();
  final _summary = TextEditingController();
  final _description = TextEditingController();
  final _objective = TextEditingController();
  final _evidence = TextEditingController();
  final _terms = TextEditingController(text: 'One reward per verified participant. Fraudulent submissions are disqualified.');
  final _reward = TextEditingController(text: '50');
  final _maxPart = TextEditingController(text: '100');
  String _category = 'product_promotion';
  bool _saving = false;

  double get _computedBudget => computeCampaignBudgetFam(
        double.tryParse(_reward.text.trim()) ?? 0,
        int.tryParse(_maxPart.text.trim()) ?? 0,
      );

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final now = DateTime.now().toUtc();
      await CommunityCampaignsApi.createBusinessCampaign({
        'category_code': _category,
        'title': _title.text.trim(),
        'summary': _summary.text.trim(),
        'description': _description.text.trim(),
        'objective': _objective.text.trim(),
        'evidence_required': _evidence.text.trim(),
        'terms_text': _terms.text.trim(),
        'reward_per_participant_fam': double.tryParse(_reward.text.trim()) ?? 0,
        'max_participants': int.tryParse(_maxPart.text.trim()) ?? 0,
        'starts_at': now.toIso8601String(),
        'ends_at': now.add(const Duration(days: 14)).toIso8601String(),
      });
      if (mounted) {
        bizSnack(context, 'Campaign draft created');
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        bizSnack(context, e.toString());
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    _description.dispose();
    _objective.dispose();
    _evidence.dispose();
    _terms.dispose();
    _reward.dispose();
    _maxPart.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Create Business Campaign',
      body: ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: bizInput(context, 'Category'),
          items: const [
            DropdownMenuItem(value: 'product_promotion', child: Text('Product Promotion')),
            DropdownMenuItem(value: 'app_awareness_testing', child: Text('App Awareness & Testing')),
            DropdownMenuItem(value: 'customer_acquisition', child: Text('Customer Acquisition')),
            DropdownMenuItem(value: 'referrals', child: Text('Referrals')),
            DropdownMenuItem(value: 'surveys_feedback', child: Text('Surveys & Feedback')),
            DropdownMenuItem(value: 'education_awareness', child: Text('Education & Awareness')),
            DropdownMenuItem(value: 'content_creation', child: Text('Content Creation')),
            DropdownMenuItem(value: 'event_promotion', child: Text('Event Promotion')),
          ],
          onChanged: (v) => setState(() => _category = v ?? 'product_promotion'),
        ),
        const SizedBox(height: 10),
        TextField(controller: _title, decoration: bizInput(context, 'Campaign title')),
        const SizedBox(height: 10),
        TextField(controller: _summary, decoration: bizInput(context, 'Short summary')),
        const SizedBox(height: 10),
        TextField(controller: _description, maxLines: 3, decoration: bizInput(context, 'Full description')),
        const SizedBox(height: 10),
        TextField(controller: _objective, decoration: bizInput(context, 'Campaign objective')),
        const SizedBox(height: 10),
        TextField(controller: _evidence, decoration: bizInput(context, 'Proof / evidence required')),
        const SizedBox(height: 10),
        TextField(controller: _terms, maxLines: 2, decoration: bizInput(context, 'Campaign terms')),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: TextField(
              key: const Key('biz-camp-reward'),
              controller: _reward,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: bizInput(context, 'Reward per participant (FAM)'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: const Key('biz-camp-max'),
              controller: _maxPart,
              keyboardType: TextInputType.number,
              decoration: bizInput(context, 'Max participants'),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        BizCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            KeyValue('Required FAM reward budget', _computedBudget.toString() + ' FAM'),
            const KeyValue('Platform fee (transparent)', '0 FAM'),
          ]),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving draft...' : 'Save Campaign Draft'),
        ),
      ]),
    );
  }
}

class BusinessCampaignDetailPage extends StatefulWidget {
  const BusinessCampaignDetailPage({super.key, required this.campaign});
  final Map<String, dynamic> campaign;

  @override
  State<BusinessCampaignDetailPage> createState() => _BusinessCampaignDetailPageState();
}

class _BusinessCampaignDetailPageState extends State<BusinessCampaignDetailPage> {
  bool _busy = false;

  Future<void> _action(Future<dynamic> Function() fn, String ok) async {
    setState(() => _busy = true);
    try {
      await fn();
      if (mounted) {
        bizSnack(context, ok);
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        bizSnack(context, e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.campaign;
    final id = (c['id'] ?? '').toString();
    final status = (c['status'] ?? 'draft').toString();
    return BizScaffold(
      title: (c['title'] ?? 'Campaign').toString(),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        BizCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            StatusChip(status.replaceAll('_', ' '), filled: true),
            const SizedBox(height: 10),
            KeyValue('Reward per participant', (c['reward_per_participant_fam'] ?? 0).toString() + ' FAM'),
            KeyValue('Max participants', (c['max_participants'] ?? 0).toString()),
            KeyValue('Total budget', (c['total_budget_fam'] ?? 0).toString() + ' FAM'),
            KeyValue('Reserved FAM', (c['reserved_fam'] ?? 0).toString() + ' FAM'),
            KeyValue('Rewards paid', (c['paid_fam'] ?? 0).toString() + ' FAM'),
            KeyValue('Released unused FAM', (c['released_fam'] ?? 0).toString() + ' FAM'),
          ]),
        ),
        const SizedBox(height: 12),
        if (status == 'draft' || status == 'pending_funding') ...[
          FilledButton(
            onPressed: _busy ? null : () => _action(() => CommunityCampaignsApi.fundBusinessCampaign(id, 'fund-' + id), 'Budget funded & reserved; sent for admin approval'),
            child: const Text('Fund & Reserve FAM Budget'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : () => _action(() => CommunityCampaignsApi.submitBusinessCampaignForReview(id), 'Submitted for review'),
            child: const Text('Submit for Review'),
          ),
        ],
        if (status == 'active') ...[
          FilledButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => BusinessCampaignSubmissionsPage(campaignId: id),
            )),
            child: const Text('Review Participant Submissions'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : () => _action(() => CommunityCampaignsApi.pauseBusinessCampaign(id), 'Campaign paused'),
            child: const Text('Pause Campaign'),
          ),
        ],
        if (status != 'cancelled' && status != 'completed' && status != 'expired') ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : () => _action(() => CommunityCampaignsApi.cancelBusinessCampaign(id), 'Campaign cancelled & unearned FAM released'),
            child: const Text('Cancel Campaign & Release Unearned FAM', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ]),
    );
  }
}

class BusinessCampaignSubmissionsPage extends StatefulWidget {
  const BusinessCampaignSubmissionsPage({super.key, required this.campaignId});
  final String campaignId;

  @override
  State<BusinessCampaignSubmissionsPage> createState() => _BusinessCampaignSubmissionsPageState();
}

class _BusinessCampaignSubmissionsPageState extends State<BusinessCampaignSubmissionsPage> {
  int _v = 0;

  Future<void> _review(String subId, String decision, {String? reason}) async {
    try {
      await CommunityCampaignsApi.reviewBusinessSubmission(widget.campaignId, subId, decision: decision, reason: reason);
      if (mounted) {
        bizSnack(context, 'Submission updated: ' + decision);
        setState(() => _v++);
      }
    } catch (e) {
      if (mounted) bizSnack(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Campaign Submissions',
      body: BizAsync<List<Map<String, dynamic>>>(
        key: ValueKey('subs-' + widget.campaignId + '-' + _v.toString()),
        load: () async {
          final r = await CommunityCampaignsApi.listBusinessSubmissions(widget.campaignId);
          return ((r['data'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        },
        builder: (ctx, rows, _) => ListView(padding: const EdgeInsets.all(16), children: [
          if (rows.isEmpty)
            const BizMessage(icon: Icons.inbox_outlined, title: 'No submissions yet', message: 'Participant proof submissions will appear here for review.'),
          for (final s in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: BizCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    StatusChip((s['status'] ?? '').toString().replaceAll('_', ' '), filled: true),
                    if (s['flagged_suspicious'] == true) ...[const SizedBox(width: 6), const StatusChip('Flagged')],
                  ]),
                  const SizedBox(height: 6),
                  Text((s['proof_summary'] ?? s['notes'] ?? 'No summary').toString(), style: TextStyle(color: fgColor(ctx))),
                  if (s['status'] == 'submitted' || s['status'] == 'under_review') ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, children: [
                      FilledButton(
                        onPressed: () => _review((s['id'] ?? '').toString(), 'approved'),
                        child: const Text('Approve & Credit FAM'),
                      ),
                      OutlinedButton(
                        onPressed: () => _review((s['id'] ?? '').toString(), 'changes_requested', reason: 'Please provide clearer proof.'),
                        child: const Text('Request Changes'),
                      ),
                      TextButton(
                        onPressed: () => _review((s['id'] ?? '').toString(), 'rejected', reason: 'Submission did not meet campaign requirements.'),
                        child: const Text('Reject', style: TextStyle(color: Colors.redAccent)),
                      ),
                    ]),
                  ],
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}