import 'package:flutter/material.dart';
import '/backend/api_requests/community_campaigns_api.dart';
import '/pages/business/ops/ops_ui.dart';

const _kGold = Color(0xFFD4AF37);
const _kQuickEmojis = ['👍', '🔥', '🌾', '👏', '❤️'];
const _kReportCategories = <String, String>{
  'spam': 'Spam',
  'harassment': 'Harassment',
  'scam': 'Scam / Fraud',
  'impersonation': 'Impersonation',
  'inappropriate_content': 'Inappropriate content',
  'other': 'Other',
};

class CommunityOnlineCount extends StatelessWidget {
  const CommunityOnlineCount({super.key, required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2A1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.circle, size: 8, color: Colors.greenAccent),
        const SizedBox(width: 6),
        Text(count.toString() + ' online', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
      ]),
    );
  }
}

class CommunityPinnedNotice extends StatelessWidget {
  const CommunityPinnedNotice({super.key, required this.notice, this.onViewRules});
  final String notice;
  final VoidCallback? onViewRules;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _kGold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kGold.withValues(alpha: 0.4)),
      ),
      child: Row(children: [
        const Icon(Icons.push_pin_rounded, size: 18, color: _kGold),
        const SizedBox(width: 8),
        Expanded(child: Text(notice, style: TextStyle(fontSize: 12, color: fgColor(context)))),
        if (onViewRules != null)
          TextButton(onPressed: onViewRules, child: const Text('Rules', style: TextStyle(color: _kGold))),
      ]),
    );
  }
}

class CommunityGroupChatView extends StatefulWidget {
  const CommunityGroupChatView({super.key, this.initialInfo, this.initialMessages});
  final Map<String, dynamic>? initialInfo;
  final List<Map<String, dynamic>>? initialMessages;

  @override
  State<CommunityGroupChatView> createState() => _CommunityGroupChatViewState();
}

class _CommunityGroupChatViewState extends State<CommunityGroupChatView> {
  final _composer = TextEditingController();
  final _scroll = ScrollController();
  bool _loading = true;
  bool _sending = false;
  bool _muted = false;
  String? _error;
  String? _replyToId;
  String? _replyPreview;
  int _onlineCount = 0;
  String _groupName = 'FARM Community';
  String _pinnedNotice = 'Welcome to FARM Community! Be respectful and never share passwords, OTPs, or private keys.';
  String _rulesText = '1. Be respectful.\n2. No spam or scams.\n3. Never impersonate FARM staff.';
  List<Map<String, dynamic>> _messages = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialInfo != null || widget.initialMessages != null) {
      _applyInitial();
    } else {
      _load();
    }
  }

  void _applyInitial() {
    final info = widget.initialInfo ?? const <String, dynamic>{};
    final grp = info['group'] is Map ? Map<String, dynamic>.from(info['group'] as Map) : const <String, dynamic>{};
    _groupName = (grp['name'] ?? 'FARM Community').toString();
    _pinnedNotice = (grp['pinned_notice'] ?? _pinnedNotice).toString();
    _rulesText = (grp['rules_text'] ?? _rulesText).toString();
    _onlineCount = (info['online_count'] is num) ? (info['online_count'] as num).toInt() : 0;
    _messages = List<Map<String, dynamic>>.from(widget.initialMessages ?? const []);
    _loading = false;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait([
        CommunityCampaignsApi.getChatInfo(),
        CommunityCampaignsApi.listMessages(limit: 50),
      ]);
      final info = res[0]['data'] is Map ? Map<String, dynamic>.from(res[0]['data'] as Map) : <String, dynamic>{};
      final msgData = res[1]['data'] is Map ? Map<String, dynamic>.from(res[1]['data'] as Map) : <String, dynamic>{};
      final grp = info['group'] is Map ? Map<String, dynamic>.from(info['group'] as Map) : <String, dynamic>{};
      final prefs = info['preferences'] is Map ? Map<String, dynamic>.from(info['preferences'] as Map) : <String, dynamic>{};
      final list = ((msgData['messages'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        _groupName = (grp['name'] ?? 'FARM Community').toString();
        _pinnedNotice = (grp['pinned_notice'] ?? _pinnedNotice).toString();
        _rulesText = (grp['rules_text'] ?? _rulesText).toString();
        _onlineCount = (msgData['online_count'] is num) ? (msgData['online_count'] as num).toInt() : 0;
        _muted = prefs['mute_group_chat'] == true;
        _messages = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty || _sending) return;
    final idemKey = 'chat-' + DateTime.now().microsecondsSinceEpoch.toString();
    setState(() => _sending = true);
    try {
      final res = await CommunityCampaignsApi.sendMessage(
        body: text,
        replyToId: _replyToId,
        idempotencyKey: idemKey,
      );
      final sent = res['data'] is Map ? Map<String, dynamic>.from(res['data'] as Map) : null;
      if (!mounted) return;
      _composer.clear();
      setState(() {
        _replyToId = null;
        _replyPreview = null;
        _sending = false;
        if (sent != null) _messages.add(sent);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      bizSnack(context, 'Send failed: ' + e.toString());
    }
  }

  Future<void> _toggleMute() async {
    final next = !_muted;
    setState(() => _muted = next);
    try {
      await CommunityCampaignsApi.updatePreferences({'mute_group_chat': next});
      if (mounted) bizSnack(context, next ? 'Group chat notifications muted' : 'Group chat notifications unmuted');
    } catch (e) {
      if (mounted) bizSnack(context, e.toString());
    }
  }

  void _showRules() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('FARM Community Rules'),
        content: Text(_rulesText),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close'))],
      ),
    );
  }

  void _openReportSheet(String messageId) {
    String category = 'spam';
    final reasonCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Report message', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final entry in _kReportCategories.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: category == entry.key,
                  onSelected: (_) => setModal(() => category = entry.key),
                ),
            ]),
            const SizedBox(height: 10),
            TextField(controller: reasonCtrl, decoration: bizInput(ctx, 'Describe why you are reporting this')),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  if (reasonCtrl.text.trim().isEmpty) return;
                  Navigator.of(ctx).pop();
                  try {
                    await CommunityCampaignsApi.reportMessage(messageId, category: category, reason: reasonCtrl.text.trim());
                    if (mounted) bizSnack(context, 'Report submitted to moderators');
                  } catch (e) {
                    if (mounted) bizSnack(context, e.toString());
                  }
                },
                child: const Text('Submit report'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          Expanded(
            child: Text(_groupName, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fgColor(context))),
          ),
          CommunityOnlineCount(count: _onlineCount),
          IconButton(
            tooltip: 'Official FARM Announcements',
            icon: const Icon(Icons.campaign_rounded, color: _kGold),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const CommunityAnnouncementsPage(),
            )),
          ),
          IconButton(
            tooltip: _muted ? 'Unmute chat' : 'Mute chat',
            icon: Icon(_muted ? Icons.notifications_off_rounded : Icons.notifications_active_outlined),
            onPressed: _toggleMute,
          ),
        ]),
      ),
      CommunityPinnedNotice(notice: _pinnedNotice, onViewRules: _showRules),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, style: TextStyle(color: mutedColor(context))),
                    const SizedBox(height: 8),
                    OutlinedButton(onPressed: _load, child: const Text('Retry')),
                  ]))
                : _messages.isEmpty
                    ? const Center(child: BizMessage(icon: Icons.chat_bubble_outline_rounded, title: 'No messages yet', message: 'Start the conversation with fellow FARM members.'))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.all(16),
                          itemCount: _messages.length,
                          itemBuilder: (ctx, i) => _bubble(ctx, _messages[i]),
                        ),
                      ),
      ),
      if (_replyPreview != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          color: _kGold.withValues(alpha: 0.12),
          child: Row(children: [
            Expanded(child: Text('Replying to: ' + _replyPreview!, maxLines: 1, overflow: TextOverflow.ellipsis)),
            IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() { _replyToId = null; _replyPreview = null; })),
          ]),
        ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: Row(children: [
            Expanded(
              child: TextField(
                key: const Key('community-chat-composer'),
                controller: _composer,
                decoration: bizInput(context, 'Message FARM Community...'),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: const Key('community-chat-send'),
              onPressed: _sending ? null : _send,
              child: _sending ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded, size: 18),
            ),
          ]),
        ),
      ),
    ]);
  }

  Widget _bubble(BuildContext context, Map<String, dynamic> m) {
    final sender = m['sender'] is Map ? Map<String, dynamic>.from(m['sender'] as Map) : const <String, dynamic>{};
    final displayName = (sender['display_name'] ?? '@member').toString();
    final roleBadge = sender['role_badge']?.toString();
    final body = (m['body'] ?? '').toString();
    final id = (m['id'] ?? '').toString();
    final reactions = m['reactions'] is Map ? Map<String, dynamic>.from(m['reactions'] as Map) : const <String, dynamic>{};
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: BizCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Row(children: [
                Text(displayName, style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
                if (roleBadge != null && roleBadge.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  StatusChip(roleBadge, filled: true),
                ],
              ]),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'reply') {
                  setState(() {
                    _replyToId = id;
                    _replyPreview = body;
                  });
                } else if (v == 'report') {
                  _openReportSheet(id);
                } else if (v == 'retract') {
                  try {
                    await CommunityCampaignsApi.retractMessage(id);
                    _load();
                  } catch (e) {
                    if (mounted) bizSnack(context, e.toString());
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'reply', child: Text('Reply')),
                PopupMenuItem(value: 'retract', child: Text('Retract own message')),
                PopupMenuItem(value: 'report', child: Text('Report message')),
              ],
            ),
          ]),
          const SizedBox(height: 4),
          Text(body, style: TextStyle(color: fgColor(context))),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final emoji in _kQuickEmojis)
              InkWell(
                onTap: () async {
                  try {
                    await CommunityCampaignsApi.toggleReaction(id, emoji);
                    _load();
                  } catch (_) {}
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    reactions[emoji] is Map
                        ? emoji + ' ' + ((reactions[emoji] as Map)['count'] ?? 0).toString()
                        : emoji,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}

class CommunityAnnouncementsPage extends StatelessWidget {
  const CommunityAnnouncementsPage({super.key, this.initialAnnouncements});
  final List<Map<String, dynamic>>? initialAnnouncements;

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'FARM Announcements',
      body: initialAnnouncements != null
          ? _list(context, initialAnnouncements!)
          : BizAsync<Map<String, dynamic>>(
              load: () async {
                final r = await CommunityCampaignsApi.listAnnouncements();
                return r['data'] is Map ? Map<String, dynamic>.from(r['data'] as Map) : <String, dynamic>{};
              },
              builder: (ctx, d, _) {
                final rows = ((d['announcements'] as List?) ?? const [])
                    .whereType<Map>()
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList();
                return _list(ctx, rows);
              },
            ),
    );
  }

  Widget _list(BuildContext context, List<Map<String, dynamic>> rows) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      const CommunityPinnedNotice(notice: 'Official FARM Announcements — read-only channel published exclusively by authorised FARM administrators.'),
      const SizedBox(height: 12),
      if (rows.isEmpty)
        const BizMessage(icon: Icons.campaign_outlined, title: 'No announcements yet', message: 'Official FARM updates will appear here.'),
      for (final a in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: BizCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const StatusChip('Official FARM', filled: true),
                if (a['pinned'] == true) ...[const SizedBox(width: 6), const StatusChip('Pinned')],
              ]),
              const SizedBox(height: 8),
              Text((a['title'] ?? '').toString(), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fgColor(context))),
              const SizedBox(height: 4),
              Text((a['body'] ?? '').toString(), style: TextStyle(color: mutedColor(context))),
            ]),
          ),
        ),
    ]);
  }
}