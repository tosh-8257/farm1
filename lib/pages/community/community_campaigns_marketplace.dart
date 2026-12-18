import 'package:flutter/material.dart';
import '/backend/api_requests/community_campaigns_api.dart';
import '/pages/business/ops/ops_ui.dart';

const _kGold = Color(0xFFD4AF37);

class CampaignRewardLabel extends StatelessWidget {
  const CampaignRewardLabel({super.key, required this.rewardFam});
  final num rewardFam;

  @override
  Widget build(BuildContext context) {
    final label = (rewardFam == rewardFam.roundToDouble() ? rewardFam.toInt().toString() : rewardFam.toStringAsFixed(2)) + ' FAM';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _kGold.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kGold.withValues(alpha: 0.5)),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _kGold)),
    );
  }
}

class CampaignCard extends StatelessWidget {
  const CampaignCard({super.key, required this.campaign, this.onTap});
  final Map<String, dynamic> campaign;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final reward = (campaign['reward_per_participant_fam'] is num) ? campaign['reward_per_participant_fam'] as num : 0;
    final slots = (campaign['available_slots'] is num) ? (campaign['available_slots'] as num).toInt() : 0;
    final bizName = (campaign['business_name'] ?? 'Verified Business').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: BizCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Row(children: [
                  const Icon(Icons.verified_rounded, size: 16, color: _kGold),
                  const SizedBox(width: 4),
                  Expanded(child: Text(bizName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: mutedColor(context)))),
                ]),
              ),
              CampaignRewardLabel(rewardFam: reward),
            ]),
            const SizedBox(height: 6),
            Text((campaign['title'] ?? '').toString(), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fgColor(context))),
            const SizedBox(height: 4),
            Text((campaign['summary'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: mutedColor(context))),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [
              StatusChip((campaign['category_code'] ?? '').toString().replaceAll('_', ' ')),
              StatusChip(slots.toString() + ' slots left'),
              if (campaign['is_sponsored'] == true) const StatusChip('Sponsored', filled: true),
            ]),
          ]),
        ),
      ),
    );
  }
}

class CampaignMarketplaceView extends StatefulWidget {
  const CampaignMarketplaceView({super.key, this.initialCampaigns});
  final List<Map<String, dynamic>>? initialCampaigns;

  @override
  State<CampaignMarketplaceView> createState() => _CampaignMarketplaceViewState();
}

class _CampaignMarketplaceViewState extends State<CampaignMarketplaceView> {
  String _q = '';
  String _sort = 'newest';
  bool _loading = true;
  List<Map<String, dynamic>> _campaigns = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialCampaigns != null) {
      _campaigns = widget.initialCampaigns!;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await CommunityCampaignsApi.listMarketplaceCampaigns(q: _q, sort: _sort);
      final rows = ((res['data'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      if (!mounted) return;
      setState(() {
        _campaigns = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Business Campaign Marketplace', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fgColor(context))),
      const SizedBox(height: 8),
      TextField(
        key: const Key('marketplace-search'),
        decoration: bizInput(context, 'Search active business campaigns'),
        onSubmitted: (v) {
          _q = v.trim();
          _load();
        },
      ),
      const SizedBox(height: 8),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final entry in const {'newest': 'Newest', 'reward_desc': 'Highest FAM', 'ending_soon': 'Ending soon'}.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(entry.value),
                selected: _sort == entry.key,
                onSelected: (_) {
                  _sort = entry.key;
                  _load();
                },
              ),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      if (_loading)
        const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
      else if (_campaigns.isEmpty)
        const BizMessage(icon: Icons.campaign_outlined, title: 'No active business campaigns yet', message: 'Check back soon for verified business campaigns.')
      else
        for (final c in _campaigns)
          CampaignCard(
            campaign: c,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => CampaignDetailPage(campaignId: (c['id'] ?? '').toString(), initialCampaign: c),
            )),
          ),
    ]);
  }
}

class CampaignDetailPage extends StatefulWidget {
  const CampaignDetailPage({super.key, required this.campaignId, this.initialCampaign});
  final String campaignId;
  final Map<String, dynamic>? initialCampaign;

  @override
  State<CampaignDetailPage> createState() => _CampaignDetailPageState();
}

class _CampaignDetailPageState extends State<CampaignDetailPage> {
  final _proofCtrl = TextEditingController();
  final _linkCtrl = TextEditingController();
  int _v = 0;

  @override
  void dispose() {
    _proofCtrl.dispose();
    _linkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Campaign Details',
      body: BizAsync<Map<String, dynamic>>(
        key: ValueKey('camp-' + widget.campaignId + '-' + _v.toString()),
        load: () async {
          final r = await CommunityCampaignsApi.getCampaignDetail(widget.campaignId);
          return r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : (widget.initialCampaign ?? <String, dynamic>{});
        },
        builder: (ctx, c, _) {
          final instructions = ((c['instructions_json'] as List?) ?? const []).map((e) => e.toString()).toList();
          final joined = c['my_participation'] != null;
          final sub = c['my_submission'] is Map ? Map<String, dynamic>.from(c['my_submission'] as Map) : null;
          final reward = (c['reward_per_participant_fam'] is num) ? c['reward_per_participant_fam'] as num : 0;
          return ListView(padding: const EdgeInsets.all(16), children: [
            BizCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.verified_rounded, size: 18, color: _kGold),
                  const SizedBox(width: 6),
                  Expanded(child: Text((c['business_name'] ?? 'Verified Business').toString(), style: TextStyle(color: mutedColor(ctx)))),
                  CampaignRewardLabel(rewardFam: reward),
                ]),
                const SizedBox(height: 8),
                Text((c['title'] ?? '').toString(), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fgColor(ctx))),
                const SizedBox(height: 6),
                Text((c['description'] ?? c['summary'] ?? '').toString(), style: TextStyle(color: fgColor(ctx))),
                const SizedBox(height: 10),
                KeyValue('Available slots', (c['available_slots'] ?? 0).toString()),
                KeyValue('Evidence required', (c['evidence_required'] ?? '').toString()),
              ]),
            ),
            if (instructions.isNotEmpty) ...[
              const SizedBox(height: 12),
              BizCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Instructions', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(ctx))),
                  const SizedBox(height: 6),
                  for (var i = 0; i < instructions.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text((i + 1).toString() + '. ' + instructions[i], style: TextStyle(color: fgColor(ctx))),
                    ),
                ]),
              ),
            ],
            const SizedBox(height: 12),
            BizCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Terms & Privacy', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(ctx))),
                const SizedBox(height: 6),
                Text((c['terms_text'] ?? '').toString(), style: TextStyle(fontSize: 12, color: mutedColor(ctx))),
              ]),
            ),
            const SizedBox(height: 14),
            if (!joined)
              FilledButton(
                onPressed: c['joinable'] == true
                    ? () async {
                        try {
                          await CommunityCampaignsApi.participate(widget.campaignId);
                          if (mounted) {
                            bizSnack(context, 'Joined campaign');
                            setState(() => _v++);
                          }
                        } catch (e) {
                          if (mounted) bizSnack(context, e.toString());
                        }
                      }
                    : null,
                child: const Text('Participate in Campaign'),
              )
            else if (sub == null || sub['status'] == 'changes_requested') ...[
              Text('Submit Proof', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(ctx))),
              const SizedBox(height: 8),
              TextField(controller: _proofCtrl, decoration: bizInput(ctx, 'Describe your completed task')),
              const SizedBox(height: 8),
              TextField(controller: _linkCtrl, decoration: bizInput(ctx, 'Optional HTTPS proof link')),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () async {
                  try {
                    await CommunityCampaignsApi.submitProof(widget.campaignId, {
                      'proof_summary': _proofCtrl.text.trim(),
                      'idempotency_key': 'sub-' + DateTime.now().microsecondsSinceEpoch.toString(),
                      if (_linkCtrl.text.trim().isNotEmpty)
                        'evidence': [
                          {'evidence_type': 'link', 'url': _linkCtrl.text.trim()}
                        ],
                    });
                    if (mounted) {
                      bizSnack(context, 'Proof submitted for review');
                      setState(() => _v++);
                    }
                  } catch (e) {
                    if (mounted) bizSnack(context, e.toString());
                  }
                },
                child: const Text('Submit Proof'),
              ),
            ] else
              BizCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Submission Status', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(ctx))),
                  const SizedBox(height: 6),
                  StatusChip((sub['status'] ?? '').toString().replaceAll('_', ' '), filled: true),
                  if (sub['review_note'] != null) ...[
                    const SizedBox(height: 6),
                    Text(sub['review_note'].toString(), style: TextStyle(color: mutedColor(ctx))),
                  ],
                ]),
              ),
          ]);
        },
      ),
    );
  }
}