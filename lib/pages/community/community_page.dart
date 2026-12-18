import 'package:flutter/material.dart';

import '/backend/services/api_service.dart';
import '/pages/business/ops/ops_ui.dart';
import 'community_campaigns_marketplace.dart';
import 'community_group_chat_page.dart';
import 'fam_conversion_pages.dart';

const communityTabs = ['Me', 'Members', 'Group Chat', 'Leaderboard', 'Earn'];
const leaderboardPeriods = <String, String>{'7d': '7 days', '30d': '30 days', 'all': 'All time'};

List<Map<String, dynamic>> _rows(dynamic v) =>
    ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

/// Plain status: pending records are never shown as on-chain transfers.
String communityRewardStatus(String s) => switch (s) {
      'pending' => 'Waiting for review',
      'approved' => 'Approved (not yet sent on-chain)',
      'paid' => 'Sent to your wallet',
      'rejected' => 'Not approved',
      'disputed' => 'Under review again',
      _ => s,
    };

String famText(dynamic v) =>
    (v is num ? (v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2)) : (v ?? 0).toString()) + ' FAM';

/// FΛЯM COMMUNITY: open to Personal, Merchant and Business users. Rewards
/// shown here are records kept apart from the spendable balance.
class CommunityPage extends StatefulWidget {
  const CommunityPage({super.key});

  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> {
  int _tab = 0;
  String _period = '30d';
  String _q = '';
  int _v = 0;

  Future<Map<String, dynamic>> _load() async {
    Future<dynamic> g(String p) async => (await ApiService.request(method: 'GET', path: p))['data'];
    switch (_tab) {
      case 0:
        final r = await Future.wait([
          g('/community/me'),
          g('/community/allocation'),
          g('/community/me/rewards'),
          g('/community/fam/rewards').catchError((_) => null),
        ]);
        return {'me': r[0], 'alloc': r[1], 'rewards': r[2], 'fam': r[3]};
      case 1:
        final qs = _q.isEmpty ? '' : '?q=' + Uri.encodeQueryComponent(_q);
        return {'members': await g('/community/members' + qs)};
      case 3:
        return {'board': await g('/community/leaderboard?period=' + _period)};
      default:
        final r = await Future.wait([g('/community/activities'), g('/community/campaigns')]);
        return {'activities': r[0], 'campaigns': r[1]};
    }
  }

  Future<void> _post(String path, [Map<String, dynamic> body = const {}, String ok = 'Done']) async {
    try {
      await ApiService.request(method: 'POST', path: path, body: body);
      if (mounted) {
        bizSnack(context, ok);
        setState(() => _v++);
      }
    } catch (e) {
      if (mounted) bizSnack(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'FΛЯM Community',
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(children: [
            for (var i = 0; i < communityTabs.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  key: Key('community-tab-' + i.toString()),
                  label: Text(communityTabs[i]),
                  selected: _tab == i,
                  onSelected: (_) => setState(() => _tab = i),
                ),
              ),
          ]),
        ),
        Expanded(
          child: _tab == 2
              ? const CommunityGroupChatView()
              : BizAsync<Map<String, dynamic>>(
                  key: ValueKey('community-' + _tab.toString() + '-' + _period + '-' + _q + '-' + _v.toString()),
                  load: _load,
                  builder: (c, d, reload) => switch (_tab) {
                    0 => _me(d),
                    1 => _members(d),
                    3 => _board(d),
                    _ => _earn(d),
                  },
                ),
        ),
      ]),
    );
  }

  Widget _me(Map<String, dynamic> d) {
    final me = d['me'] is Map ? Map<String, dynamic>.from(d['me'] as Map) : <String, dynamic>{};
    final rw = me['rewards'] is Map ? Map<String, dynamic>.from(me['rewards'] as Map) : <String, dynamic>{};
    final fam = d['fam'] is Map ? Map<String, dynamic>.from(d['fam'] as Map) : <String, dynamic>{};
    final alloc = d['alloc'] is Map ? Map<String, dynamic>.from(d['alloc'] as Map) : <String, dynamic>{};
    final muted = TextStyle(color: mutedColor(context));
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (me['member'] != true) ...[
        const BizMessage(
          icon: Icons.groups_rounded,
          title: 'Join the FΛЯM Community',
          message: 'Take part in campaigns, chat with members, climb the leaderboard and earn FAM rewards.',
        ),
        const SizedBox(height: 8),
        FilledButton(
          key: const Key('community-join'),
          onPressed: () => _post('/community/join', const {}, 'Welcome to the Community'),
          child: const Text('Join'),
        ),
      ] else
        BizCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your community rewards', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
            const SizedBox(height: 8),
            KeyValue('Earned (approved)', famText(fam['earned_approved_fam'] ?? rw['approved'])),
            KeyValue('Waiting for review', famText(fam['waiting_for_review_fam'] ?? rw['pending'])),
            KeyValue('FAM rewards credited', famText(fam['fam_rewards_credited'] ?? rw['paid'])),
            KeyValue('FAM converted to FARM Coin', famText(fam['fam_converted_to_farm_coin'] ?? 0)),
            KeyValue('People referred', (fam['people_referred'] ?? me['referrals'] ?? 0).toString()),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.swap_horiz_rounded),
                label: const Text('Sell / Convert FAM to FARM Coin'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const FAMConversionPage(),
                )),
              ),
            ),
            const SizedBox(height: 6),
            Text((me['note'] ?? 'Rewards are kept apart from your spendable balance.').toString(), style: muted),
          ]),
        ),
      if (me['member'] == true) ...[
        const SizedBox(height: 12),
        Text('Reward history', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
        if (_rows(d['rewards']).isEmpty) Text('No rewards yet.', style: muted),
        for (final r in _rows(d['rewards']))
          BizTile(
            title: (r['activity_code'] ?? '').toString().replaceAll('_', ' '),
            subtitle: communityRewardStatus((r['status'] ?? '').toString()) + ' · ' + (r['created_at'] ?? '').toString().split('T').first,
            trailing: r['status'] == 'rejected'
                ? TextButton(
                    onPressed: () => _post('/community/rewards/' + (r['id'] ?? '').toString() + '/dispute', const {}, 'Sent back for review'),
                    child: const Text('Dispute'),
                  )
                : Text(famText(r['amount_fam'])),
          ),
      ],
      const SizedBox(height: 12),
      BizCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Community FAM allocation', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
          const SizedBox(height: 8),
          KeyValue('Total', famText(alloc['total'] ?? alloc['total_fam'])),
          KeyValue('Reserved', famText(alloc['reserved'] ?? alloc['reserved_fam'] ?? 0)),
          KeyValue('Distributed / credited', famText(alloc['distributed'] ?? alloc['distributed_fam'] ?? alloc['committed'] ?? 0)),
          KeyValue('Remaining', famText(alloc['remaining'] ?? alloc['remaining_fam'])),
        ]),
      ),
    ]);
  }

  Widget _members(Map<String, dynamic> d) {
    final rows = _rows(d['members']);
    return ListView(padding: const EdgeInsets.all(16), children: [
      TextField(
        decoration: bizInput(context, 'Search members'),
        onSubmitted: (v) => setState(() => _q = v.trim()),
      ),
      const SizedBox(height: 8),
      if (rows.isEmpty) const BizMessage(icon: Icons.people_outline, title: 'No members found', message: 'Try another name.'),
      for (final m in rows)
        BizTile(
          leading: Icons.person_rounded,
          title: (m['display_name'] ?? '@' + (m['username'] ?? '').toString()).toString(),
          subtitle: '@' + (m['username'] ?? '').toString(),
          trailing: Text(famText(m['earned'])),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => CommunityProfilePage(username: (m['username'] ?? '').toString()))),
        ),
    ]);
  }

  Widget _board(Map<String, dynamic> d) {
    final rows = _rows(d['board']);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Wrap(spacing: 8, children: [
        for (final e in leaderboardPeriods.entries)
          ChoiceChip(label: Text(e.value), selected: _period == e.key, onSelected: (_) => setState(() => _period = e.key)),
      ]),
      const SizedBox(height: 8),
      if (rows.isEmpty) const BizMessage(icon: Icons.emoji_events_outlined, title: 'No rankings yet', message: 'Earn rewards to appear here.'),
      for (final r in rows)
        BizTile(
          leading: Icons.emoji_events_rounded,
          title: '#' + (r['rank'] ?? '').toString() + '  ' + (r['display_name'] ?? '@' + (r['username'] ?? '').toString()).toString(),
          subtitle: (r['actions'] ?? 0).toString() + ' rewarded actions',
          trailing: Text(famText(r['earned'])),
        ),
    ]);
  }

  Widget _earn(Map<String, dynamic> d) {
    final acts = _rows(d['activities']);
    final camps = _rows(d['campaigns']);
    final muted = TextStyle(color: mutedColor(context));
    return ListView(padding: const EdgeInsets.all(16), children: [
      const CampaignMarketplaceView(),
      const SizedBox(height: 16),
      Text('Community Campaigns', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
      if (camps.isEmpty) Text('No live community campaigns right now.', style: muted),
      for (final c in camps)
        BizTile(
          leading: Icons.campaign_rounded,
          title: (c['title'] ?? '').toString(),
          subtitle: (c['description'] ?? '').toString() + ' · ends ' + (c['ends_at'] ?? '').toString().split('T').first,
          trailing: Text(famText(c['reward_pool_fam'])),
        ),
      const SizedBox(height: 12),
      Text('Ways to earn', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
      if (acts.isEmpty) Text('Earning activities will show here.', style: muted),
      for (final a in acts)
        BizTile(
          leading: Icons.star_rounded,
          title: (a['name'] ?? '').toString(),
          subtitle: (a['description'] ?? '').toString() + ' · up to ' + (a['daily_cap'] ?? 1).toString() + ' a day',
          trailing: a['claimable'] == true
              ? TextButton(
                  onPressed: () => _post('/community/activities/' + (a['code'] ?? '').toString() + '/claim', const {}, 'Sent for review'),
                  child: Text('Claim ' + famText(a['reward_fam'])),
                )
              : Text(famText(a['reward_fam'])),
        ),
    ]);
  }
}

class CommunityProfilePage extends StatelessWidget {
  const CommunityProfilePage({super.key, required this.username});
  final String username;

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: '@' + username,
      body: BizAsync<Map<String, dynamic>>(
        load: () async {
          final r = await ApiService.request(method: 'GET', path: '/community/members/' + Uri.encodeComponent(username));
          return r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : r;
        },
        builder: (c, p, reload) => ListView(padding: const EdgeInsets.all(16), children: [
          BizCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((p['display_name'] ?? '@' + username).toString(),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fgColor(context))),
              if (p['bio'] != null) Text(p['bio'].toString(), style: TextStyle(color: mutedColor(context))),
              const SizedBox(height: 8),
              KeyValue('Member since', (p['joined_at'] ?? '').toString().split('T').first),
              KeyValue('People referred', (p['referrals'] ?? 0).toString()),
              KeyValue('Community rewards', famText(p['earned'])),
            ]),
          ),
          const SizedBox(height: 12),
          Text('Recent activity', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
          for (final a in _rows(p['activity']))
            BizTile(
              title: (a['activity_code'] ?? '').toString().replaceAll('_', ' '),
              subtitle: (a['created_at'] ?? '').toString().split('T').first,
              trailing: Text(famText(a['amount_fam'])),
            ),
        ]),
      ),
    );
  }
}