import 'package:flutter/material.dart';
import '/backend/api_requests/mkulima_api.dart';
import 'mkulima_billing_page.dart';
import 'mkulima_computer_viewer.dart';

const _obsidianBg = Color(0xFF0C0D10);
const _glassCard = Color(0xFF15171E);
const _goldAccent = Color(0xFFD4AF37);
const _goldSoft = Color(0xFFE8D5A6);
const _dangerRed = Color(0xFFE53935);

/// Mkulima Phase 5 — Persistent Virtual Computer Screen (Vultr API v2).
/// Accessible from both FARM mobile and web with prepaid FARM Wallet billing
/// (Mkulima Usage Fees), AI Control <-> Manual Takeover, Emergency Stop,
/// and persistent file storage preserved across logout & low-balance suspension.
class MkulimaComputerPage extends StatefulWidget {
  const MkulimaComputerPage({
    super.key,
    this.listComputersFn,
    this.provisionComputerFn,
    this.startComputerFn,
    this.stopComputerFn,
    this.restartComputerFn,
    this.emergencyStopFn,
    this.createSessionFn,
    this.setControlModeFn,
    this.listFilesFn,
    this.upsertFileFn,
    this.deleteFileFn,
    this.onTopUpTap,
  });

  final Future<Map<String, dynamic>> Function()? listComputersFn;
  final Future<Map<String, dynamic>> Function({String? name, String? region})?
      provisionComputerFn;
  final Future<Map<String, dynamic>> Function(String computerId)?
      startComputerFn;
  final Future<Map<String, dynamic>> Function(String computerId)?
      stopComputerFn;
  final Future<Map<String, dynamic>> Function(String computerId)?
      restartComputerFn;
  final Future<Map<String, dynamic>> Function(String computerId)?
      emergencyStopFn;
  final Future<Map<String, dynamic>> Function(
    String computerId, {
    String controlMode,
  })? createSessionFn;
  final Future<Map<String, dynamic>> Function(
    String computerId, {
    required String controlMode,
  })? setControlModeFn;
  final Future<Map<String, dynamic>> Function(String computerId)? listFilesFn;
  final Future<Map<String, dynamic>> Function(
    String computerId, {
    required String filePath,
    String? contentText,
  })? upsertFileFn;
  final Future<Map<String, dynamic>> Function(
    String computerId,
    String fileId,
  )? deleteFileFn;
  final VoidCallback? onTopUpTap;

  @override
  State<MkulimaComputerPage> createState() => _MkulimaComputerPageState();
}

class _MkulimaComputerPageState extends State<MkulimaComputerPage> {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _computer;
  Map<String, dynamic>? _session;
  List<Map<String, dynamic>> _files = [];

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
      final res = await (widget.listComputersFn?.call() ??
          MkulimaApi.listComputers());
      final list = (res['computers'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final comp = list.isNotEmpty ? list.first : null;
      List<Map<String, dynamic>> files = [];
      if (comp != null && comp['id'] != null) {
        final fRes = await (widget.listFilesFn?.call(comp['id'].toString()) ??
            MkulimaApi.listComputerFiles(comp['id'].toString()));
        files = (fRes['files'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      if (!mounted) return;
      setState(() {
        _computer = comp;
        _files = files;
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

  Future<void> _runAction(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _provision() => _runAction(() async {
        final res = await (widget.provisionComputerFn?.call(
              name: 'Mkulima Linux Desktop',
              region: 'jnb',
            ) ??
            MkulimaApi.provisionComputer(
              name: 'Mkulima Linux Desktop',
              region: 'jnb',
            ));
        if (!mounted) return;
        setState(() {
          if (res['computer'] is Map) {
            _computer = Map<String, dynamic>.from(res['computer'] as Map);
          }
          if (res['session'] is Map) {
            _session = Map<String, dynamic>.from(res['session'] as Map);
          }
        });
      });

  Future<void> _start() async {
    final id = _computer?['id']?.toString();
    if (id == null) return;
    await _runAction(() async {
      final res = await (widget.startComputerFn?.call(id) ??
          MkulimaApi.startComputer(id));
      if (!mounted) return;
      setState(() {
        if (res['computer'] is Map) {
          _computer = Map<String, dynamic>.from(res['computer'] as Map);
        }
        if (res['session'] is Map) {
          _session = Map<String, dynamic>.from(res['session'] as Map);
        }
      });
    });
  }

  Future<void> _stop() async {
    final id = _computer?['id']?.toString();
    if (id == null) return;
    await _runAction(() async {
      final res = await (widget.stopComputerFn?.call(id) ??
          MkulimaApi.stopComputer(id));
      if (!mounted) return;
      setState(() {
        if (res['computer'] is Map) {
          _computer = Map<String, dynamic>.from(res['computer'] as Map);
        }
        _session = null;
      });
    });
  }

  Future<void> _restart() async {
    final id = _computer?['id']?.toString();
    if (id == null) return;
    await _runAction(() async {
      final res = await (widget.restartComputerFn?.call(id) ??
          MkulimaApi.restartComputer(id));
      if (!mounted) return;
      setState(() {
        if (res['computer'] is Map) {
          _computer = Map<String, dynamic>.from(res['computer'] as Map);
        }
      });
    });
  }

  Future<void> _emergencyStop() async {
    final id = _computer?['id']?.toString();
    if (id == null) return;
    await _runAction(() async {
      final res = await (widget.emergencyStopFn?.call(id) ??
          MkulimaApi.emergencyStopComputer(id));
      if (!mounted) return;
      setState(() {
        if (res['computer'] is Map) {
          _computer = Map<String, dynamic>.from(res['computer'] as Map);
        }
        _session = null;
      });
    });
  }

  Future<void> _openSession() async {
    final id = _computer?['id']?.toString();
    if (id == null) return;
    final mode = _computer?['control_mode']?.toString() == 'ai_control'
        ? 'ai_control'
        : 'manual';
    await _runAction(() async {
      final res = await (widget.createSessionFn?.call(id, controlMode: mode) ??
          MkulimaApi.createComputerSession(id, controlMode: mode));
      if (!mounted) return;
      setState(() {
        if (res['session'] is Map) {
          _session = Map<String, dynamic>.from(res['session'] as Map);
        }
      });
    });
  }

  Future<void> _setControlMode(String mode) async {
    final id = _computer?['id']?.toString();
    if (id == null) return;
    await _runAction(() async {
      final res = await (widget.setControlModeFn?.call(
            id,
            controlMode: mode,
          ) ??
          MkulimaApi.setComputerControlMode(id, controlMode: mode));
      if (!mounted) return;
      setState(() {
        if (res['computer'] is Map) {
          _computer = Map<String, dynamic>.from(res['computer'] as Map);
        } else if (_computer != null) {
          _computer = {..._computer!, 'control_mode': mode};
        }
      });
    });
  }

  Future<void> _addFileDialog() async {
    final id = _computer?['id']?.toString();
    if (id == null) return;
    final pathCtrl = TextEditingController(
      text: '/home/mkulima/workspace/notes.txt',
    );
    final contentCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _glassCard,
        title: const Text(
          'Save Persistent File',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: pathCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'File Path',
                labelStyle: TextStyle(color: _goldSoft),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: contentCtrl,
              maxLines: 4,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Content',
                labelStyle: TextStyle(color: _goldSoft),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _goldAccent,
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true && pathCtrl.text.trim().isNotEmpty) {
      await _runAction(() async {
        final res = await (widget.upsertFileFn?.call(
              id,
              filePath: pathCtrl.text.trim(),
              contentText: contentCtrl.text,
            ) ??
            MkulimaApi.upsertComputerFile(
              id,
              filePath: pathCtrl.text.trim(),
              contentText: contentCtrl.text,
            ));
        if (res['file'] is Map && mounted) {
          final file = Map<String, dynamic>.from(res['file'] as Map);
          setState(() {
            _files = [
              ..._files.where((f) => f['id'] != file['id']),
              file,
            ];
          });
        }
      });
    }
  }

  Future<void> _deleteFile(String fileId) async {
    final id = _computer?['id']?.toString();
    if (id == null) return;
    await _runAction(() async {
      await (widget.deleteFileFn?.call(id, fileId) ??
          MkulimaApi.deleteComputerFile(id, fileId));
      if (!mounted) return;
      setState(() {
        _files = _files.where((f) => f['id']?.toString() != fileId).toList();
      });
    });
  }

  void _handleTopUp() {
    if (widget.onTopUpTap != null) {
      widget.onTopUpTap!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const MkulimaBillingPage()),
    );
  }

  (String, Color) _statusBadge(String status) {
    switch (status) {
      case 'running':
        return ('Running', const Color(0xFF2ECC71));
      case 'suspended':
        return ('Suspended — Files Preserved', const Color(0xFFF39C12));
      case 'provisioning':
        return ('Provisioning', _goldAccent);
      default:
        return ('Stopped', Colors.white54);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _obsidianBg,
      appBar: AppBar(
        backgroundColor: _obsidianBg,
        foregroundColor: Colors.white,
        title: const Text('Virtual Computer'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: _goldAccent),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _dangerRed.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _dangerRed.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_computer == null)
                  _buildProvisionCard()
                else ...[
                  _buildStatusCard(_computer!),
                  const SizedBox(height: 14),
                  if (_computer!['status'] == 'suspended') ...[
                    _buildSuspendedBanner(),
                    const SizedBox(height: 14),
                  ],
                  _buildControlModeCard(_computer!),
                  const SizedBox(height: 14),
                  MkulimaComputerViewer(
                    status: _computer!['status']?.toString() ?? 'stopped',
                    controlMode:
                        _computer!['control_mode']?.toString() ?? 'manual',
                    viewerUrl: _session?['viewer_url']?.toString(),
                    region: _computer!['region']?.toString() ?? 'jnb',
                    onLaunchSession: _openSession,
                  ),
                  const SizedBox(height: 14),
                  _buildFilesCard(),
                ],
              ],
            ),
    );
  }

  Widget _buildProvisionCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _glassCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _goldAccent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.computer_rounded, color: _goldAccent, size: 28),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Mkulima Persistent Linux Desktop',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Isolated Vultr Linux VM (Johannesburg jnb default) with Browser, Terminal, Code Editor, and Persistent Block Storage that survives logout and suspension. Billed strictly as Mkulima Usage Fees via your FARM Wallet.',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.45),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _goldAccent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _busy ? null : _provision,
              icon: const Icon(Icons.rocket_launch_rounded),
              label: const Text('Provision Vultr Linux Desktop'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(Map<String, dynamic> c) {
    final status = c['status']?.toString() ?? 'stopped';
    final (badgeText, badgeColor) = _statusBadge(status);
    final cpu = (c['cpu_cores'] as num?)?.toInt() ?? 2;
    final ramMb = (c['ram_mb'] as num?)?.toInt() ?? 4096;
    final storageLimitGb = (c['storage_limit_gb'] as num?)?.toInt() ?? 20;
    final storageUsedMb = (c['storage_used_mb'] as num?)?.toInt() ?? 0;
    final storageRatio = storageLimitGb > 0
        ? (storageUsedMb / (storageLimitGb * 1024)).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _glassCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _goldAccent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c['name']?.toString() ?? 'Mkulima Linux Desktop',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // CPU / RAM / Persistent Storage meters
          _meterRow('CPU', '$cpu vCPU', status == 'running' ? 0.35 : 0.0),
          const SizedBox(height: 8),
          _meterRow(
            'RAM',
            '${(ramMb / 1024).toStringAsFixed(0)} GB',
            status == 'running' ? 0.42 : 0.0,
          ),
          const SizedBox(height: 8),
          _meterRow(
            'Persistent Storage',
            '$storageUsedMb MB / $storageLimitGb GB',
            storageRatio,
          ),
          const SizedBox(height: 16),
          // Lifecycle controls
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _goldAccent,
                  foregroundColor: Colors.black,
                ),
                onPressed: _busy || status == 'running' ? null : _start,
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Start'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white24),
                ),
                onPressed: _busy || status != 'running' ? null : _stop,
                icon: const Icon(Icons.stop_rounded, size: 18),
                label: const Text('Stop'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _goldSoft,
                  side: BorderSide(color: _goldAccent.withValues(alpha: 0.4)),
                ),
                onPressed: _busy || status != 'running' ? null : _restart,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Restart'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _dangerRed,
                  foregroundColor: Colors.white,
                ),
                onPressed: _busy ? null : _emergencyStop,
                icon: const Icon(Icons.gpp_bad_rounded, size: 18),
                label: const Text('Emergency Stop'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _meterRow(String label, String value, double progress) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
            Text(value,
                style: const TextStyle(
                    color: _goldSoft,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: Colors.white12,
            valueColor: const AlwaysStoppedAnimation<Color>(_goldAccent),
          ),
        ),
      ],
    );
  }

  Widget _buildSuspendedBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF39C12).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFF39C12).withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.pause_circle_filled_rounded,
                  color: Color(0xFFF39C12)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Computer Suspended — Low FARM Balance',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Compute was safely paused to protect your balance. All persistent files and workspace data remain preserved.',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _goldAccent,
              foregroundColor: Colors.black,
            ),
            onPressed: _handleTopUp,
            icon: const Icon(Icons.account_balance_wallet_rounded, size: 18),
            label: const Text('Top up FARM Wallet'),
          ),
        ],
      ),
    );
  }

  Widget _buildControlModeCard(Map<String, dynamic> c) {
    final mode = c['control_mode']?.toString() ?? 'manual';
    final isAi = mode == 'ai_control';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _glassCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Control Mode',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('Manual Takeover'),
                  selected: !isAi,
                  selectedColor: _goldAccent,
                  backgroundColor: const Color(0xFF1D202B),
                  labelStyle: TextStyle(
                    color: !isAi ? Colors.black : Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: _busy ? null : (_) => _setControlMode('manual'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceChip(
                  label: const Text('AI Control'),
                  selected: isAi,
                  selectedColor: _goldAccent,
                  backgroundColor: const Color(0xFF1D202B),
                  labelStyle: TextStyle(
                    color: isAi ? Colors.black : Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected:
                      _busy ? null : (_) => _setControlMode('ai_control'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilesCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _glassCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.folder_special_rounded,
                  color: _goldAccent, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Persistent Files (Preserved on Suspend)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Add File',
                onPressed: _busy ? null : _addFileDialog,
                icon: const Icon(Icons.add_circle_outline_rounded,
                    color: _goldAccent),
              ),
            ],
          ),
          if (_files.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No files saved yet. Files stored here persist across logout, stop, and suspension.',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
            )
          else
            for (final f in _files)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.insert_drive_file_outlined,
                    color: _goldSoft, size: 20),
                title: Text(
                  f['file_path']?.toString() ?? '',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                subtitle: Text(
                  '${f['size_bytes'] ?? 0} bytes • Preserved',
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Colors.white54, size: 18),
                  onPressed: _busy || f['id'] == null
                      ? null
                      : () => _deleteFile(f['id'].toString()),
                ),
              ),
        ],
      ),
    );
  }
}
