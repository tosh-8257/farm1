import 'dart:convert';
import 'package:flutter/material.dart';
import '/backend/api_requests/mkulima_api.dart';
import '/backend/services/api_service.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';
import 'mkulima_phase3_widgets.dart';

const _gold = Color(0xFFD4AF37);

typedef LoadFilesFn = Future<List<Map<String, dynamic>>> Function();
typedef LoadGenerationsFn = Future<List<Map<String, dynamic>>> Function();

/// Curved-glass Mkulima Workspace for uploaded documents and generated
/// images & videos (Master Spec Sections 9 & 12).
class MkulimaWorkspacePage extends StatefulWidget {
  const MkulimaWorkspacePage({
    super.key,
    this.conversationId,
    this.loadFilesFn,
    this.loadGenerationsFn,
  });

  final String? conversationId;
  final LoadFilesFn? loadFilesFn;
  final LoadGenerationsFn? loadGenerationsFn;

  @override
  State<MkulimaWorkspacePage> createState() => _MkulimaWorkspacePageState();
}

class _MkulimaWorkspacePageState extends State<MkulimaWorkspacePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _loading = true;
  List<Map<String, dynamic>> _files = [];
  List<Map<String, dynamic>> _generations = [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        (widget.loadFilesFn ?? () => MkulimaApi.files())(),
        (widget.loadGenerationsFn ?? () => MkulimaApi.generations())(),
      ]);
      if (!mounted) return;
      setState(() {
        _files = results[0];
        _generations = results[1];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _promptGenerate(String mediaType) async {
    final ctrl = TextEditingController();
    final prompt = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(mediaType == 'image' ? 'Generate Image' : 'Generate Video'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: mediaType == 'image'
                ? 'Describe the image you want Mkulima to create...'
                : 'Describe the video scene you want Mkulima to create...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Generate'),
          ),
        ],
      ),
    );
    if (prompt == null || prompt.isEmpty || !mounted) return;
    try {
      if (mediaType == 'image') {
        await MkulimaApi.generateImage(
          prompt: prompt,
          conversationId: widget.conversationId,
        );
      } else {
        await MkulimaApi.generateVideo(
          prompt: prompt,
          conversationId: widget.conversationId,
        );
      }
      await _load();
    } on ApiServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _promptUploadTextDoc() async {
    final nameCtrl = TextEditingController(text: 'notes.txt');
    final bodyCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Upload Document'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration:
                  const InputDecoration(labelText: 'Filename (.txt or .csv)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bodyCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Document content',
                hintText: 'Paste text or CSV data...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Upload'),
          ),
        ],
      ),
    );
    if (ok != true || bodyCtrl.text.trim().isEmpty || !mounted) return;
    final filename = nameCtrl.text.trim().isEmpty
        ? 'notes.txt'
        : nameCtrl.text.trim();
    final mime = filename.toLowerCase().endsWith('.csv')
        ? 'text/csv'
        : 'text/plain';
    try {
      await MkulimaApi.uploadFileBase64(
        filename: filename,
        mimeType: mime,
        contentBase64: base64Encode(utf8.encode(bodyCtrl.text)),
        conversationId: widget.conversationId,
      );
      await _load();
    } on ApiServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _analyzeDoc(Map<String, dynamic> file) async {
    final id = file['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      final res = await MkulimaApi.analyzeFiles(
        fileIds: [id],
        mode: 'summarize',
        conversationId: widget.conversationId,
      );
      if (!mounted) return;
      showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Summary: ${file['filename'] ?? 'Document'}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: fgColor(ctx),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                res['analysis']?.toString() ?? '',
                style: TextStyle(fontSize: 14, color: fgColor(ctx)),
              ),
            ],
          ),
        ),
      );
    } on ApiServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _deleteDoc(String id) async {
    try {
      await MkulimaApi.deleteFile(id);
      await _load();
    } on ApiServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _refreshVideo(String id) async {
    try {
      await MkulimaApi.generation(id);
      await _load();
    } catch (_) {
      // Ignore transient poll error
    }
  }

  @override
  Widget build(BuildContext context) {
    final images =
        _generations.where((g) => g['media_type'] == 'image').toList();
    final videos =
        _generations.where((g) => g['media_type'] == 'video').toList();

    return Scaffold(
      backgroundColor:
          FarmGlass.isDark(context) ? FarmGlass.obsidian : const Color(0xFFF6F6F4),
      appBar: AppBar(
        title: const Text('Mkulima Workspace'),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: _gold,
          labelColor: _gold,
          tabs: const [
            Tab(text: 'Documents'),
            Tab(text: 'Images'),
            Tab(text: 'Videos'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded, color: _gold),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabs,
              children: [
                // Documents tab
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ElevatedButton.icon(
                      key: const Key('workspace_upload_doc_button'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _gold,
                        foregroundColor: FarmGlass.obsidian,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: _promptUploadTextDoc,
                      icon: const Icon(Icons.upload_file_rounded),
                      label: const Text('Upload Document'),
                    ),
                    const SizedBox(height: 14),
                    if (_files.isEmpty)
                      const BizMessage(
                        icon: Icons.folder_open_outlined,
                        title: 'No documents yet',
                        message:
                            'Upload PDF, DOCX, XLSX, CSV, TXT, or images for Mkulima Document Intelligence.',
                      )
                    else
                      for (final f in _files)
                        MkulimaDocumentPreview(
                          file: f,
                          onSummarize: () => _analyzeDoc(f),
                          onDelete: () => _deleteDoc(f['id']?.toString() ?? ''),
                        ),
                  ],
                ),

                // Images tab
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ElevatedButton.icon(
                      key: const Key('workspace_generate_image_button'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _gold,
                        foregroundColor: FarmGlass.obsidian,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: () => _promptGenerate('image'),
                      icon: const Icon(Icons.auto_awesome_outlined),
                      label: const Text('Generate Image'),
                    ),
                    const SizedBox(height: 14),
                    if (images.isEmpty)
                      const BizMessage(
                        icon: Icons.image_outlined,
                        title: 'No generated images yet',
                        message:
                            'Create images with Mkulima Image Agent and preview them here.',
                      )
                    else
                      for (final g in images) MkulimaImagePreview(generation: g),
                  ],
                ),

                // Videos tab
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ElevatedButton.icon(
                      key: const Key('workspace_generate_video_button'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _gold,
                        foregroundColor: FarmGlass.obsidian,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: () => _promptGenerate('video'),
                      icon: const Icon(Icons.movie_creation_outlined),
                      label: const Text('Generate Video'),
                    ),
                    const SizedBox(height: 14),
                    if (videos.isEmpty)
                      const BizMessage(
                        icon: Icons.videocam_outlined,
                        title: 'No generated videos yet',
                        message:
                            'Start a video generation job and track its status here.',
                      )
                    else
                      for (final g in videos)
                        MkulimaVideoPreview(
                          generation: g,
                          onRefreshStatus: () =>
                              _refreshVideo(g['id']?.toString() ?? ''),
                        ),
                  ],
                ),
              ],
            ),
    );
  }
}
