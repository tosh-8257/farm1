import 'package:flutter/material.dart';
import '/backend/api_requests/mkulima_api.dart';
import '/backend/services/api_service.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';
import 'mkulima_billing_page.dart';
import 'mkulima_chat_page.dart';
import 'mkulima_phase2_widgets.dart';
import 'mkulima_widgets.dart';

/// Curved-glass dark obsidian & gold page listing all 15 built-in agents + user custom agents.
class MkulimaAgentsPage extends StatefulWidget {
  const MkulimaAgentsPage({
    super.key,
    this.loadAgents,
    this.deleteAgent,
    this.onChatWithAgent,
  });

  final Future<List<Map<String, dynamic>>> Function({String? search})?
      loadAgents;
  final Future<void> Function(String id)? deleteAgent;
  final ValueChanged<Map<String, dynamic>>? onChatWithAgent;

  @override
  State<MkulimaAgentsPage> createState() => _MkulimaAgentsPageState();
}

class _MkulimaAgentsPageState extends State<MkulimaAgentsPage> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _agents = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await (widget.loadAgents ?? MkulimaApi.agents)(
        search: _searchCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _agents = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error =
            e is ApiServiceException ? e.message : 'Could not load agents.';
        _loading = false;
      });
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? existing]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MkulimaAgentEditorPage(existingAgent: existing),
      ),
    );
    if (changed == true && mounted) {
      await _load();
    }
  }

  Future<void> _deleteCustom(Map<String, dynamic> agent) async {
    final id = agent['id']?.toString();
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete custom agent?'),
        content: Text(
          'Delete ${agent['name'] ?? 'this agent'} (@${agent['slug'] ?? ''})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await (widget.deleteAgent ?? MkulimaApi.deleteAgent)(id);
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiServiceException ? e.message : 'Could not delete agent.',
          ),
        ),
      );
    }
  }

  void _chatWith(Map<String, dynamic> agent) {
    if (widget.onChatWithAgent != null) {
      widget.onChatWithAgent!(agent);
      return;
    }
    pushPage(context, MkulimaChatPage(initialAgent: agent));
  }

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFD4AF37);
    final isDark = FarmGlass.isDark(context);
    final customAgents =
        _agents.where((a) => a['is_built_in'] != true).toList();
    final builtInAgents =
        _agents.where((a) => a['is_built_in'] == true).toList();

    return Scaffold(
      backgroundColor: isDark ? FarmGlass.obsidian : const Color(0xFFF6F6F4),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Mkulima Agents',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: fgColor(context),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => _openEditor(),
            icon: const Icon(Icons.add_rounded, color: gold, size: 18),
            label: const Text(
              'New Agent',
              style: TextStyle(color: gold, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: Container(
        decoration: FarmGlass.background(context, const Color(0xFFF6F6F4)),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: FarmGlass.panel(
                  context,
                  fallback: isDark ? FarmGlass.obsidianRaised : Colors.white,
                  r: 20,
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _load(),
                  style: TextStyle(color: fgColor(context)),
                  decoration: InputDecoration(
                    hintText: 'Search 15 built-in & custom agents...',
                    hintStyle: TextStyle(color: mutedColor(context)),
                    border: InputBorder.none,
                    icon: const Icon(Icons.search_rounded, color: gold),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              _load();
                            },
                          )
                        : null,
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: gold),
                    )
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!,
                                  style: TextStyle(color: fgColor(context))),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: _load,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            children: [
                              if (customAgents.isNotEmpty) ...[
                                _sectionHeader(
                                    context, 'Your Custom Agents'),
                                for (final a in customAgents)
                                  _agentCard(context, a, isCustom: true),
                                const SizedBox(height: 12),
                              ],
                              _sectionHeader(
                                context,
                                'Built-In Mkulima Agents (${builtInAgents.length})',
                              ),
                              for (final a in builtInAgents)
                                _agentCard(context, a, isCustom: false),
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFFD4AF37),
            letterSpacing: 0.5,
          ),
        ),
      );

  Widget _agentCard(
    BuildContext context,
    Map<String, dynamic> agent, {
    required bool isCustom,
  }) {
    const gold = Color(0xFFD4AF37);
    final isDark = FarmGlass.isDark(context);
    final name = agent['name']?.toString() ?? 'Agent';
    final slug = agent['slug']?.toString() ?? '';
    final desc = agent['description']?.toString() ?? '';
    final available = agent['is_available'] != false;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: FarmGlass.panel(
        context,
        fallback: isDark ? FarmGlass.obsidianRaised : Colors.white,
        r: 22,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  mkulimaAgentIcon(agent['icon']?.toString()),
                  color: gold,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: fgColor(context),
                      ),
                    ),
                    Text(
                      '@$slug',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: gold,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (available ? const Color(0xFF22C55E) : Colors.grey)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  available ? 'Available' : 'Paused',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: available ? const Color(0xFF22C55E) : Colors.grey,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            desc,
            style: TextStyle(fontSize: 13, color: mutedColor(context)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: available ? () => _chatWith(agent) : null,
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15),
                label: Text('Chat with @$slug'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: gold,
                  foregroundColor: FarmGlass.obsidian,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const Spacer(),
              if (isCustom) ...[
                IconButton(
                  tooltip: 'Edit agent',
                  icon: Icon(Icons.edit_outlined,
                      size: 19, color: fgColor(context)),
                  onPressed: () => _openEditor(agent),
                ),
                IconButton(
                  tooltip: 'Delete agent',
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 19, color: Color(0xFFEF4444)),
                  onPressed: () => _deleteCustom(agent),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Curved-glass custom agent creator, editor, and tester.
class MkulimaAgentEditorPage extends StatefulWidget {
  const MkulimaAgentEditorPage({
    super.key,
    this.existingAgent,
    this.createAgent,
    this.updateAgent,
    this.testAgent,
  });

  final Map<String, dynamic>? existingAgent;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic> body)?
      createAgent;
  final Future<Map<String, dynamic>> Function(
    String id,
    Map<String, dynamic> body,
  )? updateAgent;
  final Future<Map<String, dynamic>> Function(
    String id, {
    required String prompt,
    String? idempotencyKey,
  })? testAgent;

  @override
  State<MkulimaAgentEditorPage> createState() => _MkulimaAgentEditorPageState();
}

class _MkulimaAgentEditorPageState extends State<MkulimaAgentEditorPage> {
  final _nameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _instCtrl = TextEditingController();
  final _testPromptCtrl = TextEditingController();

  final Set<String> _selectedTools = {};
  bool _available = true;
  bool _saving = false;
  bool _testing = false;
  String? _savedId;
  String? _testReply;
  String? _testReceiptLabel;

  static const _permittedTools = [
    'web_research',
    'synthesis',
    'strategy',
    'financial_modeling',
    'budgeting',
    'copywriting',
    'code_generation',
    'doc_summary',
    'itinerary_planning',
    'support_reply',
    'workflow_design',
  ];

  @override
  void initState() {
    super.initState();
    final a = widget.existingAgent;
    if (a != null) {
      _savedId = a['id']?.toString();
      _nameCtrl.text = a['name']?.toString() ?? '';
      _slugCtrl.text = a['slug']?.toString() ?? '';
      _descCtrl.text = a['description']?.toString() ?? '';
      _instCtrl.text = a['system_instructions']?.toString() ?? '';
      _available = a['is_available'] != false;
      if (a['supported_tools'] is List) {
        for (final t in a['supported_tools'] as List) {
          _selectedTools.add(t.toString());
        }
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _slugCtrl.dispose();
    _descCtrl.dispose();
    _instCtrl.dispose();
    _testPromptCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    final inst = _instCtrl.text.trim();
    if (name.length < 2 || desc.length < 3 || inst.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a name (2+ chars), description (3+ chars), and instructions (10+ chars).',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{
        'name': name,
        if (_slugCtrl.text.trim().isNotEmpty) 'slug': _slugCtrl.text.trim(),
        'description': desc,
        'system_instructions': inst,
        'supported_tools': _selectedTools.toList(),
        'is_available': _available,
      };
      final saved = _savedId == null
          ? await (widget.createAgent ?? MkulimaApi.createAgent)(body)
          : await (widget.updateAgent ?? MkulimaApi.updateAgent)(
              _savedId!,
              body,
            );
      if (!mounted) return;
      setState(() {
        _savedId = saved['id']?.toString() ?? _savedId;
        _slugCtrl.text = saved['slug']?.toString() ?? _slugCtrl.text;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Custom agent saved.')),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiServiceException ? e.message : 'Could not save agent.',
          ),
        ),
      );
    }
  }

  Future<void> _runTest() async {
    final prompt = _testPromptCtrl.text.trim();
    if (_savedId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Save your custom agent first to test it.')),
      );
      return;
    }
    if (prompt.isEmpty) return;
    setState(() {
      _testing = true;
      _testReply = null;
      _testReceiptLabel = null;
    });
    try {
      final res = await (widget.testAgent ?? MkulimaApi.testAgent)(
        _savedId!,
        prompt: prompt,
      );
      if (!mounted) return;
      final billing = res['billing'] is Map
          ? Map<String, dynamic>.from(res['billing'] as Map)
          : null;
      setState(() {
        _testReply = res['reply']?.toString() ?? '';
        _testReceiptLabel = billing?['display_label']?.toString();
        _testing = false;
      });
    } on ApiServiceException catch (e) {
      if (!mounted) return;
      setState(() => _testing = false);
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
    } catch (_) {
      if (!mounted) return;
      setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFD4AF37);
    final isDark = FarmGlass.isDark(context);

    return Scaffold(
      backgroundColor: isDark ? FarmGlass.obsidian : const Color(0xFFF6F6F4),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          _savedId == null ? 'Create Custom Agent' : 'Edit Custom Agent',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: fgColor(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: gold,
                    ),
                  )
                : const Text(
                    'Save',
                    style: TextStyle(
                      color: gold,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
        ],
      ),
      body: Container(
        decoration: FarmGlass.background(context, const Color(0xFFF6F6F4)),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _fieldCard(
              context,
              label: 'Agent Name',
              controller: _nameCtrl,
              hint: 'e.g. Agri Pricing Bot',
            ),
            const SizedBox(height: 12),
            _fieldCard(
              context,
              label: 'Mention Handle (@handle)',
              controller: _slugCtrl,
              hint: 'e.g. agri-pricing',
            ),
            const SizedBox(height: 12),
            _fieldCard(
              context,
              label: 'Short Description',
              controller: _descCtrl,
              hint: 'What does this agent specialize in?',
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            _fieldCard(
              context,
              label: 'System Instructions',
              controller: _instCtrl,
              hint: 'Define tone, domain rules, and output structure...',
              maxLines: 4,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: FarmGlass.panel(
                context,
                fallback: isDark ? FarmGlass.obsidianRaised : Colors.white,
                r: 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Permitted Tools (Backend-Enforced)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: gold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tool in _permittedTools)
                        FilterChip(
                          label: Text(tool),
                          selected: _selectedTools.contains(tool),
                          selectedColor: gold.withValues(alpha: 0.25),
                          checkmarkColor: gold,
                          onSelected: (v) {
                            setState(() {
                              if (v) {
                                _selectedTools.add(tool);
                              } else {
                                _selectedTools.remove(tool);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Available for @mentions',
                      style: TextStyle(color: fgColor(context), fontSize: 14),
                    ),
                    value: _available,
                    activeTrackColor: gold.withValues(alpha: 0.5),
                    onChanged: (v) => setState(() => _available = v),
                  ),
                ],
              ),
            ),
            if (_savedId != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: FarmGlass.panel(
                  context,
                  fallback: isDark ? FarmGlass.obsidianRaised : Colors.white,
                  r: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Test Agent (Prepaid Mkulima Usage Fees)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: gold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _testPromptCtrl,
                      style: TextStyle(color: fgColor(context)),
                      decoration: InputDecoration(
                        hintText: 'Enter a test prompt...',
                        hintStyle: TextStyle(color: mutedColor(context)),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: _testing ? null : _runTest,
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(_testing ? 'Testing...' : 'Run Test'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: FarmGlass.obsidian,
                      ),
                    ),
                    if (_testReply != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _testReply!,
                        style: TextStyle(color: fgColor(context), fontSize: 13.5),
                      ),
                      if (_testReceiptLabel != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _testReceiptLabel!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: gold,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _fieldCard(
    BuildContext context, {
    required String label,
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
  }) {
    final isDark = FarmGlass.isDark(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: FarmGlass.panel(
        context,
        fallback: isDark ? FarmGlass.obsidianRaised : Colors.white,
        r: 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFFD4AF37),
            ),
          ),
          TextField(
            controller: controller,
            maxLines: maxLines,
            style: TextStyle(color: fgColor(context), fontSize: 14.5),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: mutedColor(context)),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }
}
