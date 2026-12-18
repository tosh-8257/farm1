import 'dart:async';
import 'package:flutter/material.dart';
import '/backend/api_requests/mkulima_api.dart';
import '/backend/services/api_service.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';
import 'mkulima_agents_page.dart';
import 'mkulima_billing_page.dart';
import 'mkulima_phase2_widgets.dart';
import 'mkulima_phase3_widgets.dart';
import 'mkulima_voice_call_page.dart';
import 'mkulima_app_builder_page.dart';
import 'mkulima_connect_apps_page.dart';
import 'mkulima_automations_page.dart';
import 'mkulima_computer_page.dart';
import 'mkulima_workspace_page.dart';
import 'mkulima_widgets.dart';

class _ChatTurn {
  _ChatTurn({
    required this.role,
    required this.content,
    this.isStreaming = false,
    this.agentName,
    this.agentSlug,
    this.agentIcon,
    this.receipt,
    this.searchSources,
    this.searchMode,
  });

  final String role;
  String content;
  bool isStreaming;
  String? agentName;
  String? agentSlug;
  String? agentIcon;
  Map<String, dynamic>? receipt;
  List<Map<String, dynamic>>? searchSources;
  String? searchMode;
}

/// Mkulima AI Unified Chat Page (Phase 1 streaming + Phase 2 @agents & continuous chat).
class MkulimaChatPage extends StatefulWidget {
  const MkulimaChatPage({
    super.key,
    this.initialConversationId,
    this.initialAgent,
    this.loadConversations,
    this.loadConversation,
    this.renameConversation,
    this.deleteConversation,
    this.loadUsage,
    this.streamChat,
    this.loadAgents,
    this.loadTasks,
    this.orchestrateChat,
    this.cancelTask,
    this.continueTask,
  });

  final String? initialConversationId;
  final Map<String, dynamic>? initialAgent;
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
  final Future<List<Map<String, dynamic>>> Function({String? search})?
      loadAgents;
  final Future<List<Map<String, dynamic>>> Function({
    String? conversationId,
    String? status,
  })? loadTasks;
  final Future<Map<String, dynamic>> Function({
    required String message,
    String? conversationId,
    String? idempotencyKey,
    List<String>? mentionedAgentIds,
    List<String>? mentionedHandles,
    bool background,
  })? orchestrateChat;
  final Future<Map<String, dynamic>> Function(String id)? cancelTask;
  final Future<Map<String, dynamic>> Function(String id, {String? prompt})?
      continueTask;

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
  List<Map<String, dynamic>> _agents = const [];
  final List<Map<String, dynamic>> _selectedAgents = [];
  List<Map<String, dynamic>> _tasks = const [];

  String? _conversationId;
  String _title = 'Mkulima AI';
  bool _sending = false;
  bool _showMentionSelector = false;
  String _mentionQuery = '';
  double? _availableBalance;
  double? _todayUsage;
  int _reqSeq = 0;
  Timer? _taskPollTimer;

  static const _quickPrompts = [
    'Help me plan my weekly business budget',
    '@research @finance Analyse a Nairobi coffee shop business opportunity',
    'Summarize how Kenya 16% VAT works for my shop',
    'Give me 3 ways to grow customer repeat orders',
  ];

  int get _activeTaskCount => _tasks.where((t) {
        final s = t['status']?.toString();
        return s == 'queued' || s == 'running';
      }).length;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.initialConversationId;
    if (widget.initialAgent != null) {
      _selectedAgents.add(widget.initialAgent!);
    }
    _refreshMeta();
    _loadAgentsList();
    if (_conversationId != null) {
      _openConversation(_conversationId!);
    }
  }

  @override
  void dispose() {
    _taskPollTimer?.cancel();
    _promptCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAgentsList() async {
    try {
      final list = await (widget.loadAgents ?? MkulimaApi.agents)();
      if (!mounted) return;
      setState(() => _agents = list);
    } catch (_) {
      // Non-fatal: chat still works without autocomplete list
    }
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

  Future<void> _refreshTasks() async {
    if (_conversationId == null && widget.loadTasks == null) return;
    try {
      final list = await (widget.loadTasks ??
          ({String? conversationId, String? status}) => MkulimaApi.tasks(
                conversationId: conversationId,
                status: status,
              ))(
        conversationId: _conversationId,
      );
      if (!mounted) return;
      setState(() => _tasks = list);
      _syncTaskPolling();
    } catch (_) {}
  }

  void _syncTaskPolling() {
    if (_activeTaskCount > 0) {
      _taskPollTimer ??= Timer.periodic(
        const Duration(seconds: 3),
        (_) => _refreshTasks(),
      );
    } else {
      _taskPollTimer?.cancel();
      _taskPollTimer = null;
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
            rawMsgs.whereType<Map>().map((m) {
              final tool = m['tool_name']?.toString() ?? '';
              String? slug;
              if (tool.startsWith('agent:')) {
                slug = tool.substring('agent:'.length);
              }
              return _ChatTurn(
                role: m['role']?.toString() ?? 'assistant',
                content: m['content']?.toString() ?? '',
                agentSlug: slug,
                agentName: slug != null ? '@$slug' : null,
              );
            }),
          );
      });
      await _refreshTasks();
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiServiceException
                ? e.message
                : 'Could not open conversation.',
          ),
        ),
      );
    }
  }

  void _startNewChat() {
    _taskPollTimer?.cancel();
    _taskPollTimer = null;
    setState(() {
      _conversationId = null;
      _title = 'Mkulima AI';
      _messages.clear();
      _tasks = const [];
      _selectedAgents.clear();
      _showMentionSelector = false;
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiServiceException
                ? e.message
                : 'Could not rename conversation.',
          ),
        ),
      );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiServiceException
                ? e.message
                : 'Could not delete conversation.',
          ),
        ),
      );
    }
  }

  void _onPromptChanged(String value) {
    final match = RegExp(r'(?:^|\s)@([a-zA-Z0-9_-]*)$').firstMatch(value);
    if (match != null) {
      final q = match.group(1) ?? '';
      setState(() {
        _showMentionSelector = true;
        _mentionQuery = q.toLowerCase();
      });
    } else if (_showMentionSelector) {
      setState(() {
        _showMentionSelector = false;
        _mentionQuery = '';
      });
    }
  }

  void _selectMentionAgent(Map<String, dynamic> agent) {
    final id = agent['id']?.toString() ?? '';
    final curText = _promptCtrl.text;
    final stripped = curText.replaceFirst(RegExp(r'(?:^|\s)@[a-zA-Z0-9_-]*$'), ' ').trimLeft();
    _promptCtrl.text = stripped;
    _promptCtrl.selection = TextSelection.collapsed(offset: stripped.length);

    setState(() {
      if (!_selectedAgents.any((a) => a['id']?.toString() == id)) {
        _selectedAgents.add(agent);
      }
      _showMentionSelector = false;
      _mentionQuery = '';
    });
  }

  void _removeMentionAgent(String id) {
    setState(() {
      _selectedAgents.removeWhere((a) => a['id']?.toString() == id);
    });
  }

  List<Map<String, dynamic>> get _filteredMentionAgents {
    if (_mentionQuery.isEmpty) return _agents;
    return _agents.where((a) {
      final name = (a['name']?.toString() ?? '').toLowerCase();
      final slug = (a['slug']?.toString() ?? '').toLowerCase();
      final desc = (a['description']?.toString() ?? '').toLowerCase();
      return name.contains(_mentionQuery) ||
          slug.contains(_mentionQuery) ||
          desc.contains(_mentionQuery);
    }).toList();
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

  Future<void> _handleCancelTask(String taskId) async {
    try {
      final updated =
          await (widget.cancelTask ?? MkulimaApi.cancelTask)(taskId);
      if (!mounted) return;
      setState(() {
        _tasks = _tasks
            .map((t) => t['id']?.toString() == taskId ? updated : t)
            .toList();
      });
      _syncTaskPolling();
      await _refreshMeta();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiServiceException ? e.message : 'Could not cancel task.',
          ),
        ),
      );
    }
  }

  Future<void> _handleRetryTask(String taskId) async {
    try {
      final res = await (widget.continueTask ?? MkulimaApi.continueTask)(
        taskId,
      );
      if (!mounted) return;
      final task = res['task'] is Map
          ? Map<String, dynamic>.from(res['task'] as Map)
          : null;
      final resp = res['response'] is Map
          ? Map<String, dynamic>.from(res['response'] as Map)
          : null;
      setState(() {
        if (task != null) {
          _tasks = _tasks
              .map((t) => t['id']?.toString() == taskId ? task : t)
              .toList();
        }
        if (resp != null && (resp['reply']?.toString().isNotEmpty ?? false)) {
          _messages.add(
            _ChatTurn(
              role: 'assistant',
              content: resp['reply'].toString(),
              agentName: resp['agent_name']?.toString(),
              agentSlug: resp['agent_slug']?.toString(),
              agentIcon: resp['agent_icon']?.toString(),
              receipt: resp['billing'] is Map
                  ? Map<String, dynamic>.from(resp['billing'] as Map)
                  : null,
            ),
          );
        }
      });
      _syncTaskPolling();
      _scrollToBottom();
      await _refreshMeta();
    } on ApiServiceException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 402) {
        await MkulimaInsufficientBalanceDialog.show(
          context,
          message: e.message,
          isSpendingLimit: e.code == 'MKULIMA_SPENDING_LIMIT_EXCEEDED',
          onManageLimits: () => pushPage(context, const MkulimaBillingPage()),
        );
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {}
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _promptCtrl.text).trim();
    if (text.isEmpty) return;
    if (preset == null) _promptCtrl.clear();

    final taggedAgents = List<Map<String, dynamic>>.from(_selectedAgents);
    final hasInlineMention =
        RegExp(r'(?:^|\s)@[a-zA-Z][a-zA-Z0-9_-]+\b').hasMatch(text);
    final usePhase2 = taggedAgents.isNotEmpty ||
        hasInlineMention ||
        _activeTaskCount > 0 ||
        widget.orchestrateChat != null;

    if (taggedAgents.isNotEmpty) {
      setState(() {
        _selectedAgents.clear();
        _showMentionSelector = false;
      });
    } else if (_showMentionSelector) {
      setState(() => _showMentionSelector = false);
    }

    final idemKey =
        'mkui-${DateTime.now().microsecondsSinceEpoch}-${++_reqSeq}';

    final displayPrompt = taggedAgents.isNotEmpty
        ? '${taggedAgents.map((a) => '@${a['slug']}').join(' ')} $text'
        : text;
    final userTurn = _ChatTurn(role: 'user', content: displayPrompt);

    if (usePhase2 && (taggedAgents.isNotEmpty || hasInlineMention || _activeTaskCount > 0)) {
      setState(() {
        _messages.add(userTurn);
      });
      _scrollToBottom();

      try {
        final orchFn = widget.orchestrateChat ??
            ({
              required String message,
              String? conversationId,
              String? idempotencyKey,
              List<String>? mentionedAgentIds,
              List<String>? mentionedHandles,
              bool background = false,
            }) =>
                MkulimaApi.orchestrateChat(
                  message: message,
                  conversationId: conversationId,
                  idempotencyKey: idempotencyKey,
                  mentionedAgentIds: mentionedAgentIds,
                  mentionedHandles: mentionedHandles,
                  background: background,
                );

        final res = await orchFn(
          message: text,
          conversationId: _conversationId,
          idempotencyKey: idemKey,
          mentionedAgentIds:
              taggedAgents.map((a) => a['id']?.toString() ?? '').where((s) => s.isNotEmpty).toList(),
          mentionedHandles:
              taggedAgents.map((a) => a['slug']?.toString() ?? '').where((s) => s.isNotEmpty).toList(),
          background: false,
        );
        if (!mounted) return;

        final cid = res['conversation_id']?.toString();
        final newTitle = res['title']?.toString();
        final rawTasks = res['tasks'] is List ? res['tasks'] as List : [];
        final rawActive =
            res['active_tasks'] is List ? res['active_tasks'] as List : [];
        final rawResponses = res['agent_responses'] is List
            ? res['agent_responses'] as List
            : [];

        final mergedTasks = <String, Map<String, dynamic>>{
          for (final t in _tasks) t['id']?.toString() ?? '': t,
        };
        for (final t in [...rawActive, ...rawTasks]) {
          if (t is Map) {
            final map = Map<String, dynamic>.from(t);
            final id = map['id']?.toString() ?? '';
            if (id.isNotEmpty) mergedTasks[id] = map;
          }
        }

        setState(() {
          if (cid != null && cid.isNotEmpty) _conversationId = cid;
          if (newTitle != null && newTitle.isNotEmpty) _title = newTitle;
          _tasks = mergedTasks.values.toList();

          if (rawResponses.isNotEmpty) {
            for (final item in rawResponses) {
              if (item is Map) {
                final m = Map<String, dynamic>.from(item);
                final reply = m['reply']?.toString();
                if (reply != null && reply.isNotEmpty) {
                  _messages.add(
                    _ChatTurn(
                      role: 'assistant',
                      content: reply,
                      agentName: m['agent_name']?.toString(),
                      agentSlug: m['agent_slug']?.toString(),
                      agentIcon: m['agent_icon']?.toString(),
                      receipt: m['billing'] is Map
                          ? Map<String, dynamic>.from(m['billing'] as Map)
                          : null,
                    ),
                  );
                }
              }
            }
          } else {
            final reply = res['reply']?.toString() ?? '';
            if (reply.isNotEmpty) {
              _messages.add(
                _ChatTurn(
                  role: 'assistant',
                  content: reply,
                  receipt: res['billing'] is Map
                      ? Map<String, dynamic>.from(res['billing'] as Map)
                      : null,
                ),
              );
            }
          }
        });
        _syncTaskPolling();
        _scrollToBottom();
        await _refreshMeta();
        return;
      } on ApiServiceException catch (e) {
        if (!mounted) return;
        if (e.statusCode == 402) {
          await MkulimaInsufficientBalanceDialog.show(
            context,
            message: e.message,
            isSpendingLimit: e.code == 'MKULIMA_SPENDING_LIMIT_EXCEEDED',
            availableBalanceFarm:
                (e.data?['available_balance_farm'] as num?)?.toDouble(),
            requiredFarm: (e.data?['required_farm'] as num?)?.toDouble(),
            onManageLimits: () => pushPage(context, const MkulimaBillingPage()),
          );
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
        return;
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _messages.add(
            _ChatTurn(
              role: 'assistant',
              content: 'Mkulima could not complete that agent request.',
            ),
          );
        });
        return;
      }
    }

    // Standard Phase 1 SSE streaming chat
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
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


  Future<void> _promptLiveSearch() async {
    final ctrl = TextEditingController();
    var mode = 'both';
    final query = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Live Web & X Search'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  hintText: 'Ask Mkulima to research live web & X...',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: mode,
                items: const [
                  DropdownMenuItem(value: 'both', child: Text('Web + X')),
                  DropdownMenuItem(value: 'web', child: Text('Web only')),
                  DropdownMenuItem(value: 'x', child: Text('X posts only')),
                ],
                onChanged: (v) => setDlg(() => mode = v ?? 'both'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('Search'),
            ),
          ],
        ),
      ),
    );
    if (query == null || query.isEmpty || !mounted) return;
    setState(() {
      _messages.add(_ChatTurn(role: 'user', content: query));
    });
    try {
      final res = await MkulimaApi.search(
        query: query,
        mode: mode,
        conversationId: _conversationId,
      );
      if (!mounted) return;
      final rawSources = res['sources'] is List
          ? (res['sources'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _messages.add(
          _ChatTurn(
            role: 'assistant',
            content: res['answer']?.toString() ?? '',
            receipt: res['billing'] is Map
                ? Map<String, dynamic>.from(res['billing'] as Map)
                : null,
            searchSources: rawSources,
            searchMode: res['mode']?.toString() ?? mode,
          ),
        );
      });
      await _refreshMeta();
    } on ApiServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = FarmGlass.isDark(context);
    final visibleTasks = _tasks.where((t) {
      final s = t['status']?.toString();
      return s == 'queued' || s == 'running' || s == 'failed';
    }).toList();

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
                  Icons.hub_outlined,
                  color: Color(0xFFD4AF37),
                ),
                title: Text(
                  'Mkulima Agents',
                  style: TextStyle(color: fgColor(context)),
                ),
                subtitle: Text(
                  '15 built-in & custom agents',
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  pushPage(context, const MkulimaAgentsPage());
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.receipt_long_outlined,
                  color: Color(0xFFD4AF37),
                ),
                title: Text(
                  'Mkulima Workspace',
                  style: TextStyle(color: fgColor(context)),
                ),
                subtitle: Text(
                  'Documents, images & videos',
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  pushPage(
                    context,
                    MkulimaWorkspacePage(conversationId: _conversationId),
                  );
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.web_outlined,
                  color: Color(0xFFD4AF37),
                ),
                title: Text(
                  'App Builder',
                  style: TextStyle(color: fgColor(context)),
                ),
                subtitle: Text(
                  'Websites, PWAs, dashboards & tools',
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  pushPage(context, const MkulimaAppBuilderPage());
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.extension_outlined,
                  color: Color(0xFFD4AF37),
                ),
                title: Text(
                  'Connect Apps',
                  style: TextStyle(color: fgColor(context)),
                ),
                subtitle: Text(
                  'External services, Custom API & MCP',
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  pushPage(context, const MkulimaConnectAppsPage());
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.computer_rounded,
                  color: Color(0xFFD4AF37),
                ),
                title: Text(
                  'Virtual Computer',
                  style: TextStyle(color: fgColor(context)),
                ),
                subtitle: Text(
                  'Persistent Vultr Linux desktop & files',
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  pushPage(context, const MkulimaComputerPage());
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.schedule_rounded,
                  color: Color(0xFFD4AF37),
                ),
                title: Text(
                  'Automations',
                  style: TextStyle(color: fgColor(context)),
                ),
                subtitle: Text(
                  'Scheduled & event-triggered tasks',
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  pushPage(context, const MkulimaAutomationsPage());
                },
              ),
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
                        tooltip: 'Live Web & X Search',
                        icon: const Icon(
                          Icons.travel_explore_rounded,
                          size: 20,
                          color: Color(0xFFD4AF37),
                        ),
                        onPressed: _promptLiveSearch,
                      ),
                      IconButton(
                        tooltip: 'Workspace',
                        icon: const Icon(
                          Icons.folder_copy_outlined,
                          size: 20,
                          color: Color(0xFFD4AF37),
                        ),
                        onPressed: () => pushPage(
                          context,
                          MkulimaWorkspacePage(conversationId: _conversationId),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Mkulima Agents',
                        icon: const Icon(
                          Icons.hub_outlined,
                          size: 20,
                          color: Color(0xFFD4AF37),
                        ),
                        onPressed: () =>
                            pushPage(context, const MkulimaAgentsPage()),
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
                          if (turn.role != 'user' &&
                              turn.searchSources != null &&
                              turn.searchSources!.isNotEmpty) {
                            return MkulimaSearchResultsCard(
                              answer: turn.content,
                              sources: turn.searchSources!,
                              mode: turn.searchMode ?? 'web',
                              receiptLabel:
                                  receipt?['display_label']?.toString(),
                              onTapReceipt: receipt == null
                                  ? null
                                  : () => MkulimaUsageReceipt.showSheet(
                                        ctx,
                                        receipt,
                                      ),
                            );
                          }
                          if (turn.role != 'user' &&
                              turn.agentSlug != null &&
                              turn.agentSlug!.isNotEmpty) {
                            return MkulimaAgentResponse(
                              agentName: turn.agentName ?? turn.agentSlug!,
                              agentSlug: turn.agentSlug!,
                              agentIcon: turn.agentIcon,
                              content: turn.content,
                              receiptLabel:
                                  receipt?['display_label']?.toString(),
                              onTapReceipt: receipt == null
                                  ? null
                                  : () => MkulimaUsageReceipt.showSheet(
                                        ctx,
                                        receipt,
                                      ),
                            );
                          }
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

              // Live task progress cards (active & failed tasks with Cancel / Retry)
              if (visibleTasks.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final t in visibleTasks.take(3))
                        MkulimaTaskProgress(
                          task: t,
                          onCancel: () =>
                              _handleCancelTask(t['id']?.toString() ?? ''),
                          onRetry: () =>
                              _handleRetryTask(t['id']?.toString() ?? ''),
                        ),
                    ],
                  ),
                ),

              // @Mention autocomplete overlay
              if (_showMentionSelector)
                MkulimaMentionSelector(
                  agents: _filteredMentionAgents,
                  selectedIds: _selectedAgents
                      .map((a) => a['id']?.toString() ?? '')
                      .toSet(),
                  onSelect: _selectMentionAgent,
                  onDismiss: () => setState(() => _showMentionSelector = false),
                ),

              // Always-unlocked curved-glass prompt composer + prominent Call Mkulima button
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: MkulimaPromptComposer(
                      controller: _promptCtrl,
                      onSend: _send,
                      isSending: _sending,
                      selectedAgents: _selectedAgents,
                      onRemoveAgent: _removeMentionAgent,
                      onChanged: _onPromptChanged,
                      activeTaskCount: _activeTaskCount,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 0, 12, 14),
                    child: MkulimaCallButton(
                      onPressed: () => pushPage(
                        context,
                        MkulimaVoiceCallPage(
                          conversationId: _conversationId,
                          conversationTitle: _title,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
