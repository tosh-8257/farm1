import 'dart:async';
import 'package:flutter/material.dart';
import '/backend/api_requests/mkulima_api.dart';
import '/backend/services/api_service.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';
import 'mkulima_billing_page.dart';
import 'mkulima_widgets.dart';

class _ChatTurn {
  _ChatTurn({
    required this.role,
    required this.content,
    this.isStreaming = false,
    });

  final String role;
  String content;
  bool isStreaming;
  Map<String, dynamic>? receipt;
}

/// Phase 1 Mkulima AI Home & Unified Chat Page (curved-glass obsidian & gold).
class MkulimaChatPage extends StatefulWidget {
  const MkulimaChatPage({
    super.key,
    this.initialConversationId,
    this.loadConversations,
    this.loadConversation,
    this.renameConversation,
    this.deleteConversation,
    this.loadUsage,
    this.streamChat,
  });

  final String? initialConversationId;
  final Future<List<Map<String, dynamic>>> Function()? loadConversations;
  final Future<Map<String, dynamic>> Function(String id)? loadConversation;
  final Future<Map<String, dynamic>> Function(String id, String title)?
      renameConversation;
  final Future<void> Function(String id)? deleteConversation;
  final Future<Map<String, dynamic>> Function()? loadUsage;
  final Stream<MkulimaStreamEvent> Function({
    required String message,
    String? conversationId,
    String? idempotencyKey,
    String? language,
  })? streamChat;

  @override
  State<MkulimaChatPage> createState() => _MkulimaChatPageState();
}

/// Spec Section 22 alias for MkulimaHomePage.
typedef MkulimaHomePage = MkulimaChatPage;

class _MkulimaChatPageState extends State<MkulimaChatPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _promptCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  final List<_ChatTurn> _messages = [];
  List<Map<String, dynamic>> _conversations = const [];
  String? _conversationId;
  String _title = 'Mkulima AI';
  bool _sending = false;
  double? _availableBalance;
  double? _todayUsage;
  int _reqSeq = 0;

  static const _quickPrompts = [
    'Help me plan my weekly business budget',
    'Draft a professional supplier follow-up message',
    'Summarize how Kenya 16% VAT works for my shop',
    'Give me 3 ways to grow customer repeat orders',
  ];

  @override
  void initState() {
    super.initState();
    _conversationId = widget.initialConversationId;
    _refreshMeta();
    if (_conversationId != null) {
      _openConversation(_conversationId!);
    }
  }

  @override
  void dispose() {
    _promptCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshMeta() async {
    try {
      final results = await Future.wait<dynamic>([
        (widget.loadUsage ?? MkulimaApi.billingUsage)(),
        (widget.loadConversations ?? MkulimaApi.conversations)(),
      ]);
      if (!mounted) return;
      final usage = results[0] as Map<String, dynamic>;
      final convs = results[1] as List<Map<String, dynamic>>;
      setState(() {
        _availableBalance =
            (usage['available_balance_farm'] as num?)?.toDouble();
        _todayUsage = (usage['today_usage_fees_farm'] as num?)?.toDouble();
        _conversations = convs;
      });
    } catch (_) {
      // Keep UI usable even if initial meta refresh fails transiently.
    }
  }

  Future<void> _openConversation(String id) async {
    try {
      final data =
          await (widget.loadConversation ?? MkulimaApi.conversation)(id);
      if (!mounted) return;
      final rawMsgs = data['messages'] is List ? data['messages'] as List : [];
      setState(() {
        _conversationId = id;
        _title = data['title']?.toString() ?? 'Mkulima AI';
        _messages
          ..clear()
          ..addAll(
            rawMsgs.whereType<Map>().map(
                  (m) => _ChatTurn(
                    role: m['role']?.toString() ?? 'assistant',
                    content: m['content']?.toString() ?? '',
                  ),
                ),
          );
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        e is ApiServiceException ? e.message : 'Could not open conversation.',
      )));
    }
  }

  void _startNewChat() {
    setState(() {
      _conversationId = null;
      _title = 'Mkulima AI';
      _messages.clear();
    });
  }

  Future<void> _renameConv(Map<String, dynamic> conv) async {
    final id = conv['id']?.toString();
    if (id == null) return;
    final ctrl = TextEditingController(text: conv['title']?.toString() ?? '');
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename conversation'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 120,
          decoration: const InputDecoration(hintText: 'Conversation title'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newTitle == null || newTitle.isEmpty) return;
    try {
      await (widget.renameConversation ?? MkulimaApi.renameConversation)(
        id,
        newTitle,
      );
      if (!mounted) return;
      if (_conversationId == id) setState(() => _title = newTitle);
      await _refreshMeta();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        e is ApiServiceException ? e.message : 'Could not rename conversation.',
      )));
    }
  }

  Future<void> _deleteConv(String id) async {
    try {
      await (widget.deleteConversation ?? MkulimaApi.deleteConversation)(id);
      if (!mounted) return;
      if (_conversationId == id) _startNewChat();
      await _refreshMeta();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        e is ApiServiceException ? e.message : 'Could not delete conversation.',
      )));
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _promptCtrl.text).trim();
    if (text.isEmpty) return;
    if (preset == null) _promptCtrl.clear();

    final idemKey =
        'mkui-${DateTime.now().microsecondsSinceEpoch}-${++_reqSeq}';
    final userTurn = _ChatTurn(role: 'user', content: text);
    final assistantTurn =
        _ChatTurn(role: 'assistant', content: '', isStreaming: true);

    setState(() {
      _sending = true;
      _messages.add(userTurn);
      _messages.add(assistantTurn);
    });
    _scrollToBottom();

    try {
      final streamFn = widget.streamChat ?? MkulimaApi.streamChat;
      await for (final ev in streamFn(
        message: text,
        conversationId: _conversationId,
        idempotencyKey: idemKey,
      )) {
        if (!mounted) break;
        if (ev.type == 'meta' && ev.data != null) {
          final cid = ev.data!['conversation_id']?.toString();
          final t = ev.data!['title']?.toString();
          if (cid != null && cid.isNotEmpty) _conversationId = cid;
          if (t != null && t.isNotEmpty) setState(() => _title = t);
        } else if (ev.type == 'delta' && ev.content != null) {
          setState(() {
            assistantTurn.content += ev.content!;
          });
          _scrollToBottom();
        } else if (ev.type == 'done' && ev.data != null) {
          final cid = ev.data!['conversation_id']?.toString();
          final reply = ev.data!['reply']?.toString();
          final billing = ev.data!['billing'];
          setState(() {
            if (cid != null && cid.isNotEmpty) _conversationId = cid;
            if (reply != null &&
                reply.isNotEmpty &&
                assistantTurn.content.isEmpty) {
              assistantTurn.content = reply;
            }
            assistantTurn.isStreaming = false;
            if (billing is Map) {
              assistantTurn.receipt = Map<String, dynamic>.from(billing);
            }
          });
        } else if (ev.type == 'error') {
          setState(() {
            assistantTurn.isStreaming = false;
            if (assistantTurn.content.isEmpty) {
              assistantTurn.content =
                  ev.content ?? 'Mkulima could not complete that request.';
            }
          });
        }
      }
      if (mounted && assistantTurn.isStreaming) {
        setState(() => assistantTurn.isStreaming = false);
      }
      await _refreshMeta();
    } on ApiServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _messages.remove(assistantTurn);
      });
      if (e.statusCode == 402) {
        final isLimit = e.code == 'MKULIMA_SPENDING_LIMIT_EXCEEDED';
        await MkulimaInsufficientBalanceDialog.show(
          context,
          message: e.message,
          isSpendingLimit: isLimit,
          availableBalanceFarm:
              (e.data?['available_balance_farm'] as num?)?.toDouble(),
          requiredFarm: (e.data?['required_farm'] as num?)?.toDouble(),
          onManageLimits: () => pushPage(context, const MkulimaBillingPage()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        assistantTurn.isStreaming = false;
        if (assistantTurn.content.isEmpty) {
          assistantTurn.content = 'Mkulima is temporarily unavailable.';
        }
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = FarmGlass.isDark(context);
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: isDark ? FarmGlass.obsidian : const Color(0xFFF6F6F4),
      drawer: Drawer(
        backgroundColor: isDark ? FarmGlass.obsidianRaised : Colors.white,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
                child: Row(
                  children: [
                    const MkulimaLogo(size: 30),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Conversations',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: fgColor(context),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'New chat',
                      icon: const Icon(
                        Icons.add_comment_outlined,
                        color: Color(0xFFD4AF37),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        _startNewChat();
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _conversations.isEmpty
                    ? Center(
                        child: Text(
                          'No conversations yet',
                          style: TextStyle(color: mutedColor(context)),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _conversations.length,
                        itemBuilder: (ctx, idx) {
                          final conv = _conversations[idx];
                          final id = conv['id']?.toString() ?? '';
                          final selected = id == _conversationId;
                          return ListTile(
                            selected: selected,
                            leading: Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 18,
                              color: selected
                                  ? const Color(0xFFD4AF37)
                                  : mutedColor(ctx),
                            ),
                            title: Text(
                              conv['title']?.toString() ?? 'Untitled chat',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: fgColor(ctx),
                              ),
                            ),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              _openConversation(id);
                            },
                            trailing: PopupMenuButton<String>(
                              icon: Icon(
                                Icons.more_vert,
                                size: 18,
                                color: mutedColor(ctx),
                              ),
                              onSelected: (v) {
                                if (v == 'rename') _renameConv(conv);
                                if (v == 'delete') _deleteConv(id);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Text('Rename'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.receipt_long_outlined,
                  color: Color(0xFFD4AF37),
                ),
                title: Text(
                  'Mkulima Usage Fees',
                  style: TextStyle(color: fgColor(context)),
                ),
                subtitle: Text(
                  'Receipts & spending limits',
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  pushPage(context, const MkulimaBillingPage());
                },
              ),
            ],
          ),
        ),
      ),
      body: Container(
        decoration: FarmGlass.background(
          context,
          const Color(0xFFF6F6F4),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Curved-glass MkulimaHeader
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: FarmGlass.panel(
                    context,
                    fallback: Colors.white,
                    r: 22,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Conversations',
                        icon: Icon(Icons.menu_rounded, color: fgColor(context)),
                        onPressed: () =>
                            _scaffoldKey.currentState?.openDrawer(),
                      ),
                      const MkulimaLogo(size: 28),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: fgColor(context),
                          ),
                        ),
                      ),
                      MkulimaUsageIndicator(
                        availableBalanceFarm: _availableBalance,
                        todayUsageFarm: _todayUsage,
                        onTap: () =>
                            pushPage(context, const MkulimaBillingPage()),
                      ),
                      IconButton(
                        tooltip: 'New chat',
                        icon: const Icon(
                          Icons.edit_square,
                          size: 20,
                          color: Color(0xFFD4AF37),
                        ),
                        onPressed: _startNewChat,
                      ),
                    ],
                  ),
                ),
              ),

              // Chat body or Home welcome view
              Expanded(
                child: _messages.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
                        children: [
                          const Center(child: MkulimaLogo(size: 62)),
                          const SizedBox(height: 18),
                          Text(
                            'What are we building today?',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: fgColor(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Ask anything. Tag an agent. Get things done.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: mutedColor(context),
                            ),
                          ),
                          const SizedBox(height: 24),
                          for (final prompt in _quickPrompts)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () => _send(prompt),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                  decoration: FarmGlass.panel(
                                    context,
                                    fallback: Colors.white,
                                    r: 20,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.auto_awesome_outlined,
                                        size: 18,
                                        color: Color(0xFFD4AF37),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          prompt,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            color: fgColor(context),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        itemCount: _messages.length,
                        itemBuilder: (ctx, idx) {
                          final turn = _messages[idx];
                          final receipt = turn.receipt;
                          return MkulimaMessageBubble(
                            role: turn.role,
                            content: turn.content,
                            isStreaming: turn.isStreaming,
                            receiptLabel: receipt?['display_label']?.toString(),
                            onTapReceipt: receipt == null
                                ? null
                                : () =>
                                    MkulimaUsageReceipt.showSheet(ctx, receipt),
                          );
                        },
                      ),
              ),

              // Always-responsive curved-glass prompt composer
              MkulimaPromptComposer(
                controller: _promptCtrl,
                onSend: _send,
                isSending: _sending,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
