import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:farm/core/glass.dart';

import '/backend/services/api_service.dart';

const _black = Colors.black;
const _grey = Color(0xFF6B6B6B);

/// Milestone keys from the backend, in display order, with plain labels.
const referralMilestones = <String, String>{
  'personal': 'Friend joins and verifies ID',
  'merchant': 'Friend becomes an approved merchant',
  'business': 'Friend registers an approved business',
};

String referralMilestoneLabel(String key) {
  if (key.startsWith('t2_')) {
    final base = referralMilestones[key.substring(3)];
    return base == null
        ? 'From your network'
        : 'Your network: ${base.replaceFirst('Friend', "A friend's referral")}';
  }
  return referralMilestones[key] ?? key.replaceAll('_', ' ');
}

/// True for secondary (tier-2) rewards earned through your referrals.
bool isSecondaryReward(Map<String, dynamic> r) =>
    (r['tier'] as num?)?.toInt() == 2 ||
    (r['milestone']?.toString() ?? '').startsWith('t2_');

/// Totals by tier: (direct, secondary).
(double, double) referralTierTotals(List<Map<String, dynamic>> rewards) {
  double d = 0;
  double s = 0;
  for (final r in rewards) {
    final a = (r['amount'] as num?)?.toDouble() ?? 0;
    if (isSecondaryReward(r)) {
      s += a;
    } else {
      d += a;
    }
  }
  return (d, s);
}

String referralStatusLabel(String status) {
  switch (status) {
    case 'paid':
      return 'Paid';
    case 'paying':
      return 'Sending';
    case 'accrued':
      return 'Earned';
    default:
      return status;
  }
}

/// Totals for the header: (earned not yet paid, paid).
(double, double) referralTotals(List<Map<String, dynamic>> rewards) {
  double pending = 0;
  double paid = 0;
  for (final r in rewards) {
    final a = (r['amount'] as num?)?.toDouble() ?? 0;
    if (r['status'] == 'paid') {
      paid += a;
    } else {
      pending += a;
    }
  }
  return (pending, paid);
}

String _fam(num v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// Settings › Referral rewards: your code, what each friend milestone pays in
/// FAM, and rewards earned and paid.
class ReferralRewardsPage extends StatefulWidget {
  const ReferralRewardsPage({super.key});

  @override
  State<ReferralRewardsPage> createState() => _ReferralRewardsPageState();
}

class _ReferralRewardsPageState extends State<ReferralRewardsPage> {
  bool _loading = true;
  String? _error;
  bool _enabled = false;
  String? _code;
  Map<String, dynamic> _amounts = {};
  bool _tier2On = false;
  num _tier2Pct = 10;
  List<Map<String, dynamic>> _rewards = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiService.getReferralRewards(),
        ApiService.getProfile().catchError((_) => <String, dynamic>{}),
      ]);
      final r = results[0];
      final body = r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : r;
      final profile = results[1]['data'];
      if (!mounted) return;
      setState(() {
        _enabled = body['enabled'] == true;
        _amounts = body['amounts'] is Map
            ? Map<String, dynamic>.from(body['amounts'] as Map)
            : {};
        _rewards = ((body['rewards'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        final t2 = body['tier2'];
        _tier2On = t2 is Map && t2['enabled'] == true;
        _tier2Pct = t2 is Map ? ((t2['pct'] as num?) ?? 10) : 10;
        _code = profile is Map ? profile['referral_code']?.toString() : null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is ApiServiceException
            ? e.message
            : 'Could not load your referral rewards.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = themedInk(context, _black);
    final muted = themedMutedInk(context, _grey);
    return Scaffold(
      backgroundColor: themedPageColor(context, Colors.white),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: ink,
        title: Text('Referral rewards', style: TextStyle(color: ink)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ListView(children: [
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!, style: TextStyle(color: muted)),
                    ),
                  ])
                : _content(ink, muted),
      ),
    );
  }

  Widget _content(Color ink, Color muted) {
    final (pending, paid) = referralTotals(_rewards);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Invite friends, earn FAM',
                  style: TextStyle(
                      color: ink, fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                'Share your code. When a friend reaches each step, you earn FAM (FARM Coin) in your FΛЯM wallet.',
                style: TextStyle(color: muted),
              ),
              if (_code != null && _code!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: Text(_code!,
                        key: const Key('referral-code'),
                        style: TextStyle(
                            color: ink,
                            fontSize: 22,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w700)),
                  ),
                  IconButton(
                    tooltip: 'Copy code',
                    color: ink,
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: _code!));
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Code copied')),
                      );
                    },
                  ),
                ]),
              ],
              if (!_enabled) ...[
                const SizedBox(height: 10),
                Text('Rewards are starting soon.',
                    style: TextStyle(color: muted, fontSize: 12)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _stat('Earned', '${_fam(pending)} FAM', ink, muted)),
          const SizedBox(width: 12),
          Expanded(child: _stat('Paid', '${_fam(paid)} FAM', ink, muted)),
        ]),
        const SizedBox(height: 16),
        Text('What you earn',
            style: TextStyle(color: ink, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        GlassCard(
          child: Column(
            children: referralMilestones.entries.map((m) {
              final a = (_amounts[m.key] as num?) ?? 0;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Expanded(child: Text(m.value, style: TextStyle(color: ink))),
                  Text('${_fam(a)} FAM',
                      style:
                          TextStyle(color: ink, fontWeight: FontWeight.w600)),
                ]),
              );
            }).toList(),
          ),
        ),
        if (_tier2On) ...[
          const SizedBox(height: 12),
          GlassCard(
            key: const Key('tier2-card'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Earn from your network',
                    style: TextStyle(color: ink, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  'When someone you invited invites others and earns a reward, you get ${_fam(_tier2Pct)}% of it in FAM.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                      child: Text('Direct',
                          style: TextStyle(color: muted, fontSize: 12))),
                  Text('${_fam(referralTierTotals(_rewards).$1)} FAM',
                      style: TextStyle(color: ink)),
                ]),
                Row(children: [
                  Expanded(
                      child: Text('From your network',
                          style: TextStyle(color: muted, fontSize: 12))),
                  Text('${_fam(referralTierTotals(_rewards).$2)} FAM',
                      style: TextStyle(color: ink)),
                ]),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text('Your rewards',
            style: TextStyle(color: ink, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        if (_rewards.isEmpty)
          Text('No rewards yet. Share your code to get started.',
              style: TextStyle(color: muted))
        else
          ..._rewards.map((r) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  child: Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              referralMilestoneLabel(
                                  r['milestone']?.toString() ?? ''),
                              style: TextStyle(color: ink)),
                          Text(
                              referralStatusLabel(
                                  r['status']?.toString() ?? ''),
                              style: TextStyle(color: muted, fontSize: 12)),
                        ],
                      ),
                    ),
                    Text('+${_fam((r['amount'] as num?) ?? 0)} FAM',
                        style: TextStyle(
                            color: ink, fontWeight: FontWeight.w600)),
                  ]),
                ),
              )),
        const SizedBox(height: 8),
        Text(
          'FAM is separate from your FARM balance. Your wallet is set up to receive FAM automatically.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
      ],
    );
  }

  Widget _stat(String label, String value, Color ink, Color muted) => GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 4),
            Text(value,
                style: TextStyle(
                    color: ink, fontSize: 18, fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
