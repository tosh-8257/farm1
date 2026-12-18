import 'package:flutter/material.dart';
import '/backend/api_requests/mkulima_api.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';
import '/pages/depositpage/depositpage_widget.dart';

/// Phase 6: Mkulima Automations — scheduled, event-triggered, webhook, and
/// manual workflows with strict prepaid FARM Wallet gating and customer-facing
/// "Mkulima Usage Fees" run history.
class MkulimaAutomationsPage extends StatefulWidget {
  const MkulimaAutomationsPage({
    super.key,
    this.listAutomationsFn,
    this.createAutomationFn,
    this.pauseAutomationFn,
    this.resumeAutomationFn,
    this.runAutomationFn,
    this.deleteAutomationFn,
    this.listRunsFn,
    this.listAgentsFn,
    this.onTopUpTap,
  });

  final Future<Map<String, dynamic>> Function()? listAutomationsFn;
  final Future<Map<String, dynamic>> Function({
    required String name,
    required String prompt,
    String triggerType,
    String? cronExpression,
    String? eventType,
    String? agentId,
  })? createAutomationFn;
  final Future<Map<String, dynamic>> Function(String id)? pauseAutomationFn;
  final Future<Map<String, dynamic>> Function(String id)? resumeAutomationFn;
  final Future<Map<String, dynamic>> Function(String id)? runAutomationFn;
  final Future<Map<String, dynamic>> Function(String id)? deleteAutomationFn;
  final Future<Map<String, dynamic>> Function(String id)? listRunsFn;
  final Future<Map<String, dynamic>> Function()? listAgentsFn;
  final VoidCallback? onTopUpTap;

  @override
  State<MkulimaAutomationsPage> createState() => _MkulimaAutomationsPageState();
}

class _MkulimaAutomationsPageState extends State<MkulimaAutomationsPage> {
  static const _gold = Color(0xFFD4AF37);
  static const _obsidian = Color(0xFF0E1015);

  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _automations = [];
  List<Map<String, dynamic>> _agents = [];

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
      final res = widget.listAutomationsFn != null
          ? await widget.listAutomationsFn!()
          : await MkulimaApi.listAutomations();
      final raw = (res['automations'] as List?) ?? const [];
      List<Map<String, dynamic>> agents = _agents;
      if (agents.isEmpty) {
        try {
          final aRaw = widget.listAgentsFn != null
              ? ((await widget.listAgentsFn!())['agents'] as List?) ?? const []
              : await MkulimaApi.agents();
          agents = aRaw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        } catch (_) {
          // Optional agent picker
        }
      }
      if (!mounted) return;
      setState(() {
        _automations = raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _agents = agents;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _openTopUp() {
    if (widget.onTopUpTap != null) {
      widget.onTopUpTap!();
      return;
    }
    pushPage(context, const DepositpageWidget());
  }

  Future<void> _togglePause(Map<String, dynamic> auto) async {
    final id = '${auto['id']}';
    final status = '${auto['status'] ?? ''}';
    setState(() => _busy = true);
    try {
      final updated = status == 'active'
          ? (widget.pauseAutomationFn != null
              ? await widget.pauseAutomationFn!(id)
              : await MkulimaApi.pauseAutomation(id))
          : (widget.resumeAutomationFn != null
              ? await widget.resumeAutomationFn!(id)
              : await MkulimaApi.resumeAutomation(id));
      if (!mounted) return;
      _replaceLocal(id, updated);
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runNow(Map<String, dynamic> auto) async {
    final id = '${auto['id']}';
    setState(() => _busy = true);
    try {
      final res = widget.runAutomationFn != null
          ? await widget.runAutomationFn!(id)
          : await MkulimaApi.runAutomation(id);
      if (!mounted) return;
      final updatedAuto = res['automation'];
      if (updatedAuto is Map) {
        _replaceLocal(id, Map<String, dynamic>.from(updatedAuto));
      }
      final run = res['run'];
      if (run is Map) {
        final rStatus = '${run['status'] ?? ''}';
        if (rStatus == 'skipped_insufficient_funds') {
          _toast('Paused — Top up FARM Wallet to run this automation.');
        } else if (rStatus == 'completed') {
          final label = '${run['billing_display_label'] ?? 'Mkulima Usage Fees'}';
          _toast('Automation completed · $label');
        } else {
          _toast('Run finished with status: $rStatus');
        }
      }
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAutomation(Map<String, dynamic> auto) async {
    final id = '${auto['id']}';
    setState(() => _busy = true);
    try {
      if (widget.deleteAutomationFn != null) {
        await widget.deleteAutomationFn!(id);
      } else {
        await MkulimaApi.deleteAutomation(id);
      }
      if (!mounted) return;
      setState(() {
        _automations.removeWhere((a) => '${a['id']}' == id);
      });
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _replaceLocal(String id, Map<String, dynamic> updated) {
    setState(() {
      final idx = _automations.indexWhere((a) => '${a['id']}' == id);
      if (idx >= 0) {
        _automations[idx] = updated;
      }
    });
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _openCreateSheet() async {
    final nameCtrl = TextEditingController();
    final promptCtrl = TextEditingController();
    final eventCtrl = TextEditingController();
    String triggerType = 'schedule';
    String cronPreset = 'daily';
    String? selectedAgentId;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _obsidian,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Create Automation',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Every billable run is prepaid from your FARM Wallet (Mkulima Usage Fees).',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Automation name',
                    hintText: 'e.g. Daily Market Brief',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: triggerType,
                  decoration: const InputDecoration(labelText: 'Trigger type'),
                  dropdownColor: const Color(0xFF171A22),
                  items: const [
                    DropdownMenuItem(value: 'schedule', child: Text('Schedule')),
                    DropdownMenuItem(value: 'event', child: Text('Event')),
                    DropdownMenuItem(value: 'webhook', child: Text('Webhook')),
                    DropdownMenuItem(value: 'manual', child: Text('Manual')),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheetState(() => triggerType = v);
                  },
                ),
                const SizedBox(height: 12),
                if (triggerType == 'schedule')
                  DropdownButtonFormField<String>(
                    initialValue: cronPreset,
                    decoration: const InputDecoration(labelText: 'Schedule'),
                    dropdownColor: const Color(0xFF171A22),
                    items: const [
                      DropdownMenuItem(value: 'every_15m', child: Text('Every 15 minutes')),
                      DropdownMenuItem(value: 'hourly', child: Text('Hourly')),
                      DropdownMenuItem(value: 'daily', child: Text('Daily')),
                      DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                    ],
                    onChanged: (v) {
                      if (v != null) setSheetState(() => cronPreset = v);
                    },
                  ),
                if (triggerType == 'event')
                  TextField(
                    controller: eventCtrl,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Event type',
                      hintText: 'e.g. deposit_received',
                    ),
                  ),
                if (_agents.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: selectedAgentId,
                    decoration: const InputDecoration(labelText: 'Agent (optional)'),
                    dropdownColor: const Color(0xFF171A22),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('Default Mkulima AI')),
                      for (final a in _agents)
                        DropdownMenuItem<String?>(value: '${a['id']}', child: Text('${a['name'] ?? 'Agent'}')),
                    ],
                    onChanged: (v) => setSheetState(() => selectedAgentId = v),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: promptCtrl,
                  minLines: 3,
                  maxLines: 5,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Task prompt',
                    hintText: 'What should Mkulima do when this runs?',
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _gold,
                      foregroundColor: _obsidian,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      final prompt = promptCtrl.text.trim();
                      if (name.isEmpty || prompt.isEmpty) {
                        _toast('Name and prompt are required');
                        return;
                      }
                      Navigator.of(ctx).pop();
                      setState(() => _busy = true);
                      try {
                        final created = widget.createAutomationFn != null
                            ? await widget.createAutomationFn!(
                                name: name,
                                prompt: prompt,
                                triggerType: triggerType,
                                cronExpression: triggerType == 'schedule' ? cronPreset : null,
                                eventType: triggerType == 'event' ? eventCtrl.text.trim() : null,
                                agentId: selectedAgentId,
                              )
                            : await MkulimaApi.createAutomation(
                                name: name,
                                prompt: prompt,
                                triggerType: triggerType,
                                cronExpression: triggerType == 'schedule' ? cronPreset : null,
                                eventType: triggerType == 'event' ? eventCtrl.text.trim() : null,
                                agentId: selectedAgentId,
                              );
                        if (!mounted) return;
                        setState(() {
                          _automations.insert(0, created);
                        });
                      } catch (e) {
                        _toast(e.toString().replaceFirst('Exception: ', ''));
                      } finally {
                        if (mounted) setState(() => _busy = false);
                      }
                    },
                    child: const Text('Save Automation', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openRunHistory(Map<String, dynamic> auto) async {
    final id = '${auto['id']}';
    final name = '${auto['name'] ?? 'Automation'}';
    List<Map<String, dynamic>> runs = [];
    String? loadErr;
    try {
      final res = widget.listRunsFn != null
          ? await widget.listRunsFn!(id)
          : await MkulimaApi.listAutomationRuns(id);
      final raw = (res['runs'] as List?) ?? const [];
      runs = raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (e) {
      loadErr = e.toString().replaceFirst('Exception: ', '');
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _obsidian,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Run History · $name',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              const SizedBox(height: 12),
              if (loadErr != null)
                Text(loadErr, style: const TextStyle(color: Colors.redAccent))
              else if (runs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No runs yet. Tap Run Now to execute with your FARM Wallet.',
                    style: TextStyle(color: Colors.white70),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: runs.length,
                    separatorBuilder: (_, __) => const Divider(color: Colors.white12),
                    itemBuilder: (_, i) {
                      final r = runs[i];
                      final st = '${r['status'] ?? ''}';
                      final billingLabel = '${r['billing_display_label'] ?? 'Mkulima Usage Fees'}';
                      final summary = '${r['output_summary'] ?? r['error_message'] ?? ''}';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                billingLabel,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ),
                            _statusPill(st),
                          ],
                        ),
                        subtitle: summary.isNotEmpty
                            ? Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  summary,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              )
                            : null,
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusPill(String status) {
    Color bg;
    Color fg;
    String label;
    switch (status) {
      case 'active':
      case 'completed':
        bg = const Color(0xFF1B3B2B);
        fg = const Color(0xFF6EE7B7);
        label = status == 'active' ? 'Active' : 'Completed';
        break;
      case 'paused_low_balance':
      case 'skipped_insufficient_funds':
        bg = const Color(0xFF451A1A);
        fg = const Color(0xFFFCA5A5);
        label = status == 'paused_low_balance' ? 'Paused — Top up FARM Wallet' : 'Skipped · Low Balance';
        break;
      case 'failed':
        bg = const Color(0xFF451A1A);
        fg = const Color(0xFFFCA5A5);
        label = 'Failed';
        break;
      default:
        bg = const Color(0xFF2B261A);
        fg = _gold;
        label = status == 'paused' ? 'Paused' : status;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  Widget _triggerBadge(Map<String, dynamic> auto) {
    final type = '${auto['trigger_type'] ?? 'schedule'}';
    final detail = type == 'schedule'
        ? '${auto['cron_expression'] ?? 'daily'}'
        : type == 'event'
            ? '${auto['event_type'] ?? 'event'}'
            : type;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
      child: Text('${type.toUpperCase()} · $detail', style: const TextStyle(color: _gold, fontSize: 10, fontWeight: FontWeight.w600)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasLowBalance = _automations.any((a) => '${a['status']}' == 'paused_low_balance');

    return Scaffold(
      backgroundColor: _obsidian,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Mkulima Automations'),
        actions: [
          IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _busy ? null : _load),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _gold,
        foregroundColor: _obsidian,
        onPressed: _busy ? null : _openCreateSheet,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Automation', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Container(
        decoration: FarmGlass.background(context, _obsidian),
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: _gold))
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, style: const TextStyle(color: Colors.redAccent), textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          ElevatedButton(onPressed: _load, child: const Text('Retry')),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      children: [
                        if (hasLowBalance)
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF3A1D1D),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.45)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.account_balance_wallet_outlined, color: Color(0xFFFCA5A5)),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Text(
                                    'One or more automations are paused due to low FARM Wallet balance.',
                                    style: TextStyle(color: Colors.white, fontSize: 12),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  style: TextButton.styleFrom(backgroundColor: _gold, foregroundColor: _obsidian),
                                  onPressed: _openTopUp,
                                  child: const Text('Top up FARM Wallet', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                                ),
                              ],
                            ),
                          ),
                        if (_automations.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: FarmGlass.panel(context, fallback: const Color(0xFF171A22), r: 20),
                            child: const Column(
                              children: [
                                Icon(Icons.schedule_rounded, size: 40, color: _gold),
                                SizedBox(height: 12),
                                Text('No automations yet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                                SizedBox(height: 6),
                                Text(
                                  'Create scheduled or event-triggered tasks. Every run is prepaid via your FARM Wallet (Mkulima Usage Fees).',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                        for (final auto in _automations)
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(16),
                            decoration: FarmGlass.panel(context, fallback: const Color(0xFF171A22), r: 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${auto['name'] ?? 'Untitled'}',
                                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _statusPill('${auto['status'] ?? 'active'}'),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _triggerBadge(auto),
                                const SizedBox(height: 10),
                                Text(
                                  '${auto['prompt'] ?? ''}',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: _busy ? null : () => _runNow(auto),
                                      icon: const Icon(Icons.play_arrow_rounded, size: 16, color: _gold),
                                      label: const Text('Run Now'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: _busy ? null : () => _togglePause(auto),
                                      icon: Icon('${auto['status']}' == 'active' ? Icons.pause_rounded : Icons.play_circle_outline_rounded, size: 16),
                                      label: Text('${auto['status']}' == 'active' ? 'Pause' : 'Resume'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _openRunHistory(auto),
                                      icon: const Icon(Icons.history_rounded, size: 16),
                                      label: const Text('History'),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete',
                                      onPressed: _busy ? null : () => _deleteAutomation(auto),
                                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
      ),
    );
  }
}
