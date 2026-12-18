import 'package:flutter/material.dart';
import '/backend/api_requests/mkulima_api.dart';

const _obsidianBg = Color(0xFF0C0D10);
const _glassCard = Color(0xFF15171E);
const _goldAccent = Color(0xFFD4AF37);
const _goldSoft = Color(0xFFE8D5A6);

const _projectTypes = <String, String>{
  'website': 'Website',
  'pwa': 'Progressive Web App (PWA)',
  'dashboard': 'Dashboard',
  'ecommerce': 'E-commerce App',
  'booking': 'Booking System',
  'form': 'Form & Intake',
  'business_tool': 'Business Tool',
  'internal_system': 'Internal System',
  'api_app': 'API-Backed App',
};

const _defaultPlatformNotice =
    'Web preview only — not a published native mobile app. Native iOS/Android publishing requires a separate build and app-store submission workflow.';

/// Mkulima Phase 4 — App Builder Workspace screen.
class MkulimaAppBuilderPage extends StatefulWidget {
  const MkulimaAppBuilderPage({
    super.key,
    this.loadProjectsFn,
    this.createProjectFn,
    this.getProjectFn,
    this.upsertFilesFn,
    this.iterateProjectFn,
    this.getPreviewFn,
    this.testProjectFn,
    this.deployProjectFn,
    this.getHistoryFn,
    this.rollbackFn,
  });

  final Future<List<Map<String, dynamic>>> Function()? loadProjectsFn;
  final Future<Map<String, dynamic>> Function({
    required String name,
    required String projectType,
    String? description,
    String? prompt,
  })? createProjectFn;
  final Future<Map<String, dynamic>> Function(String projectId)? getProjectFn;
  final Future<Map<String, dynamic>> Function(
    String projectId,
    List<Map<String, dynamic>> files, {
    String? summary,
  })? upsertFilesFn;
  final Future<Map<String, dynamic>> Function(
    String projectId, {
    required String prompt,
  })? iterateProjectFn;
  final Future<Map<String, dynamic>> Function(String projectId)? getPreviewFn;
  final Future<Map<String, dynamic>> Function(String projectId)? testProjectFn;
  final Future<Map<String, dynamic>> Function(
    String projectId, {
    required bool confirmed,
  })? deployProjectFn;
  final Future<Map<String, dynamic>> Function(String projectId)? getHistoryFn;
  final Future<Map<String, dynamic>> Function(String projectId, int version)?
      rollbackFn;

  @override
  State<MkulimaAppBuilderPage> createState() => _MkulimaAppBuilderPageState();
}

class _MkulimaAppBuilderPageState extends State<MkulimaAppBuilderPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  List<Map<String, dynamic>> _projects = const [];
  Map<String, dynamic>? _activeProject;
  List<Map<String, dynamic>> _files = const [];
  int _selectedFileIdx = 0;
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _iterateCtrl = TextEditingController();

  Map<String, dynamic>? _preview;
  Map<String, dynamic>? _testResult;
  List<Map<String, dynamic>> _revisions = const [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _loadProjects();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _codeCtrl.dispose();
    _iterateCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProjects() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = widget.loadProjectsFn != null
          ? await widget.loadProjectsFn!()
          : ((await MkulimaApi.listProjects())['projects'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
      if (!mounted) return;
      setState(() {
        _projects = list;
        _loading = false;
      });
      if (list.isNotEmpty && _activeProject == null) {
        await _selectProject((list.first['id'] ?? '').toString());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _selectProject(String projectId) async {
    setState(() => _busy = true);
    try {
      final detail = widget.getProjectFn != null
          ? await widget.getProjectFn!(projectId)
          : await MkulimaApi.getProject(projectId);
      final preview = widget.getPreviewFn != null
          ? await widget.getPreviewFn!(projectId)
          : await MkulimaApi.getProjectPreview(projectId);
      final history = widget.getHistoryFn != null
          ? await widget.getHistoryFn!(projectId)
          : await MkulimaApi.getProjectHistory(projectId);

      final files = ((detail['files'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (!mounted) return;
      setState(() {
        _activeProject = detail['project'] as Map<String, dynamic>?;
        _files = files;
        _selectedFileIdx = 0;
        _codeCtrl.text =
            files.isNotEmpty ? (files.first['content'] ?? '').toString() : '';
        _preview = preview;
        _revisions = ((history['revisions'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _testResult = null;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load project: $e')),
      );
    }
  }

  Future<void> _openCreateProjectDialog() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final promptCtrl = TextEditingController();
    String selectedType = 'website';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: _glassCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: _goldAccent.withValues(alpha: 0.3)),
          ),
          title: const Text(
            'New App Builder Project',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const Key('create_project_name_field'),
                  controller: nameCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Project Name',
                    labelStyle: TextStyle(color: _goldSoft),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const Key('create_project_type_dropdown'),
                  initialValue: selectedType,
                  dropdownColor: _glassCard,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Project Type',
                    labelStyle: TextStyle(color: _goldSoft),
                  ),
                  items: [
                    for (final entry in _projectTypes.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setLocal(() => selectedType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Short Description (optional)',
                    labelStyle: TextStyle(color: _goldSoft),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('create_project_prompt_field'),
                  controller: promptCtrl,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'AI Scaffold Prompt (optional · Mkulima Usage Fees)',
                    labelStyle: TextStyle(color: _goldSoft),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('create_project_submit_button'),
              style: FilledButton.styleFrom(
                backgroundColor: _goldAccent,
                foregroundColor: _obsidianBg,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty) return;

    setState(() => _busy = true);
    try {
      final createCall = widget.createProjectFn ??
          ({
            required String name,
            required String projectType,
            String? description,
            String? prompt,
          }) =>
              MkulimaApi.createProject(
                name: name,
                projectType: projectType,
                description: description,
                prompt: prompt,
              );

      final res = await createCall(
        name: name,
        projectType: selectedType,
        description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
        prompt: promptCtrl.text.trim().isEmpty ? null : promptCtrl.text.trim(),
      );
      final created = res['project'] as Map<String, dynamic>?;
      if (!mounted) return;
      if (created != null) {
        final createdFiles = ((res['files'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        setState(() {
          _projects = [created, ..._projects];
          _activeProject = created;
          _files = createdFiles;
          _selectedFileIdx = 0;
          _codeCtrl.text = createdFiles.isNotEmpty
              ? (createdFiles.first['content'] ?? '').toString()
              : '';
          _preview = {
            'html': createdFiles.isNotEmpty
                ? (createdFiles.first['content'] ?? '').toString()
                : '',
            'is_native_mobile_app': false,
            'platform_notice':
                res['platform_notice']?.toString() ?? _defaultPlatformNotice,
          };
          _busy = false;
        });
      } else {
        setState(() => _busy = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Create project failed: $e')),
      );
    }
  }

  Future<void> _saveCurrentFile() async {
    final proj = _activeProject;
    if (proj == null || _files.isEmpty) return;
    final projectId = (proj['id'] ?? '').toString();
    final file = _files[_selectedFileIdx];
    final filePath = (file['file_path'] ?? '').toString();

    setState(() => _busy = true);
    try {
      final upsertCall = widget.upsertFilesFn ??
          (String id, List<Map<String, dynamic>> f, {String? summary}) =>
              MkulimaApi.upsertProjectFiles(id, f, summary: summary);
      await upsertCall(
        projectId,
        [
          {
            'file_path': filePath,
            'content': _codeCtrl.text,
            'language': file['language'],
          },
        ],
        summary: 'Edited $filePath',
      );
      if (!mounted) return;
      setState(() {
        _files[_selectedFileIdx]['content'] = _codeCtrl.text;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved $filePath')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: $e')),
      );
    }
  }

  Future<void> _runAiIteration() async {
    final proj = _activeProject;
    final prompt = _iterateCtrl.text.trim();
    if (proj == null || prompt.isEmpty) return;
    final projectId = (proj['id'] ?? '').toString();

    setState(() => _busy = true);
    try {
      final iterateCall = widget.iterateProjectFn ??
          (String id, {required String prompt}) =>
              MkulimaApi.iterateProject(id, prompt: prompt);
      final res = await iterateCall(projectId, prompt: prompt);
      final updatedFiles = ((res['files'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (!mounted) return;
      _iterateCtrl.clear();
      setState(() {
        if (res['project'] is Map<String, dynamic>) {
          _activeProject = res['project'] as Map<String, dynamic>;
        }
        if (updatedFiles.isNotEmpty) {
          _files = updatedFiles;
          _selectedFileIdx = 0;
          _codeCtrl.text = (updatedFiles.first['content'] ?? '').toString();
        }
        _busy = false;
      });
      final billing = res['billing'] as Map<String, dynamic>?;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            billing != null
                ? 'Updated project · ${billing['display_label'] ?? 'Mkulima Usage Fees'}'
                : 'Project updated.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('AI iteration failed: $e')),
      );
    }
  }

  Future<void> _runChecks() async {
    final proj = _activeProject;
    if (proj == null) return;
    final projectId = (proj['id'] ?? '').toString();
    setState(() => _busy = true);
    try {
      final testCall = widget.testProjectFn ?? MkulimaApi.testProject;
      final res = await testCall(projectId);
      if (!mounted) return;
      setState(() {
        _testResult = res;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Check failed: $e')),
      );
    }
  }

  Future<void> _confirmAndDeploy() async {
    final proj = _activeProject;
    if (proj == null) return;
    final projectId = (proj['id'] ?? '').toString();
    final name = (proj['name'] ?? 'Project').toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('deploy_confirm_dialog'),
        backgroundColor: _glassCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: _goldAccent.withValues(alpha: 0.4)),
        ),
        title: const Text(
          'Confirm Web Deployment',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Deploy "$name" as a web application? Note: Web deployments are NOT native iOS/Android app-store releases.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('deploy_confirm_submit_button'),
            style: FilledButton.styleFrom(
              backgroundColor: _goldAccent,
              foregroundColor: _obsidianBg,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm & Deploy'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final deployCall = widget.deployProjectFn ??
          (String id, {required bool confirmed}) =>
              MkulimaApi.deployProject(id, confirmed: confirmed);
      final res = await deployCall(projectId, confirmed: true);
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (res['message'] ?? 'Deployment processed.').toString(),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deploy failed: $e')),
      );
    }
  }

  Future<void> _rollbackTo(int version) async {
    final proj = _activeProject;
    if (proj == null) return;
    final projectId = (proj['id'] ?? '').toString();
    setState(() => _busy = true);
    try {
      final rbCall = widget.rollbackFn ?? MkulimaApi.rollbackProject;
      await rbCall(projectId, version);
      if (!mounted) return;
      await _selectProject(projectId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rolled back to v$version')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rollback failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final proj = _activeProject;
    return Scaffold(
      backgroundColor: _obsidianBg,
      appBar: AppBar(
        backgroundColor: _obsidianBg,
        foregroundColor: Colors.white,
        title: Text(proj != null ? (proj['name'] ?? 'App Builder').toString() : 'App Builder'),
        actions: [
          if (proj != null)
            TextButton.icon(
              key: const Key('app_builder_deploy_button'),
              onPressed: _busy ? null : _confirmAndDeploy,
              icon: const Icon(Icons.rocket_launch_outlined, color: _goldAccent),
              label: const Text('Deploy', style: TextStyle(color: _goldSoft)),
            ),
          IconButton(
            key: const Key('app_builder_new_project_button'),
            tooltip: 'New Project',
            onPressed: _busy ? null : _openCreateProjectDialog,
            icon: const Icon(Icons.add_circle_outline_rounded, color: _goldAccent),
          ),
        ],
        bottom: proj != null
            ? TabBar(
                controller: _tabs,
                indicatorColor: _goldAccent,
                labelColor: _goldSoft,
                unselectedLabelColor: Colors.white60,
                tabs: const [
                  Tab(text: 'Files'),
                  Tab(text: 'Preview'),
                  Tab(text: 'Checks'),
                  Tab(text: 'History'),
                ],
              )
            : null,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _goldAccent))
          : _error != null
              ? Center(
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                )
              : proj == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.web_outlined,
                              size: 48,
                              color: _goldAccent,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Build websites, PWAs, dashboards & tools',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: _goldAccent,
                                foregroundColor: _obsidianBg,
                              ),
                              onPressed: _openCreateProjectDialog,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Create First Project'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        if (_projects.length > 1)
                          SizedBox(
                            height: 46,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              children: [
                                for (final p in _projects)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text((p['name'] ?? '').toString()),
                                      selected: p['id'] == proj['id'],
                                      selectedColor:
                                          _goldAccent.withValues(alpha: 0.25),
                                      onSelected: (_) => _selectProject(
                                        (p['id'] ?? '').toString(),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        if (_busy)
                          const LinearProgressIndicator(color: _goldAccent),
                        Expanded(
                          child: TabBarView(
                            controller: _tabs,
                            children: [
                              _buildFilesTab(),
                              _buildPreviewTab(),
                              _buildChecksTab(),
                              _buildHistoryTab(),
                            ],
                          ),
                        ),
                      ],
                    ),
    );
  }

  Widget _buildFilesTab() {
    return Column(
      children: [
        if (_files.isNotEmpty)
          SizedBox(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              itemCount: _files.length,
              itemBuilder: (_, idx) {
                final f = _files[idx];
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text((f['file_path'] ?? '').toString()),
                    selected: idx == _selectedFileIdx,
                    selectedColor: _goldAccent.withValues(alpha: 0.25),
                    onSelected: (_) {
                      setState(() {
                        _selectedFileIdx = idx;
                        _codeCtrl.text = (f['content'] ?? '').toString();
                      });
                    },
                  ),
                );
              },
            ),
          ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _glassCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: TextField(
              key: const Key('app_builder_code_editor'),
              controller: _codeCtrl,
              maxLines: null,
              expands: true,
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'monospace',
                fontSize: 12,
              ),
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('app_builder_iterate_field'),
                  controller: _iterateCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Ask Mkulima to iterate on this app...',
                    hintStyle: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                    filled: true,
                    fillColor: _glassCard,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Save File',
                style: IconButton.styleFrom(
                  backgroundColor: _glassCard,
                  foregroundColor: _goldSoft,
                ),
                onPressed: _busy ? null : _saveCurrentFile,
                icon: const Icon(Icons.save_outlined),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                key: const Key('app_builder_iterate_submit'),
                tooltip: 'Apply AI Edit (Mkulima Usage Fees)',
                style: IconButton.styleFrom(
                  backgroundColor: _goldAccent,
                  foregroundColor: _obsidianBg,
                ),
                onPressed: _busy ? null : _runAiIteration,
                icon: const Icon(Icons.auto_awesome_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewTab() {
    final notice = (_preview?['platform_notice'] ?? _defaultPlatformNotice)
        .toString();
    final html = (_preview?['html'] ?? '').toString();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          key: const Key('web_preview_notice_banner'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _goldAccent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _goldAccent.withValues(alpha: 0.45)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded, color: _goldAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  notice,
                  style: const TextStyle(color: _goldSoft, fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _glassCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sandboxed Web Preview Bundle',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                html.isEmpty ? 'No preview HTML generated yet.' : html,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChecksTab() {
    final checks = ((_testResult?['checks'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
          key: const Key('run_structural_checks_button'),
          style: FilledButton.styleFrom(
            backgroundColor: _goldAccent,
            foregroundColor: _obsidianBg,
          ),
          onPressed: _busy ? null : _runChecks,
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Run Structural Checks'),
        ),
        const SizedBox(height: 14),
        if (_testResult != null) ...[
          Text(
            (_testResult!['summary'] ?? '').toString(),
            style: const TextStyle(
              color: _goldSoft,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          for (final c in checks)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _glassCard,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Icon(
                    c['status'] == 'pass'
                        ? Icons.check_circle_outline
                        : c['status'] == 'warn'
                            ? Icons.warning_amber_rounded
                            : Icons.error_outline,
                    color: c['status'] == 'pass'
                        ? Colors.greenAccent
                        : c['status'] == 'warn'
                            ? Colors.amber
                            : Colors.redAccent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      (c['message'] ?? '').toString(),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildHistoryTab() {
    if (_revisions.isEmpty) {
      return Center(
        child: Text(
          'No revision history yet.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final rev in _revisions)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _glassCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: _goldAccent.withValues(alpha: 0.2),
                  child: Text(
                    'v${rev['version']}',
                    style: const TextStyle(
                      color: _goldSoft,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (rev['summary'] ?? 'Revision').toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (rev['prompt'] != null)
                        Text(
                          rev['prompt'].toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _rollbackTo(
                            int.tryParse('${rev['version']}') ?? 1,
                          ),
                  child: const Text(
                    'Rollback',
                    style: TextStyle(color: _goldAccent),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
