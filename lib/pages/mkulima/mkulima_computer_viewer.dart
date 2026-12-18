import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const _glassCard = Color(0xFF15171E);
const _goldAccent = Color(0xFFD4AF37);
const _goldSoft = Color(0xFFE8D5A6);

/// Mkulima Phase 5 — Remote Desktop Viewer & Workspace Surface.
/// Supports Desktop, Browser, Files, Terminal, and Code Editor quick-switch
/// tabs plus Touch, Mouse, and Keyboard controls for mobile and web.
class MkulimaComputerViewer extends StatefulWidget {
  const MkulimaComputerViewer({
    super.key,
    required this.status,
    required this.controlMode,
    this.viewerUrl,
    this.region = 'jnb',
    this.onLaunchSession,
  });

  final String status;
  final String controlMode;
  final String? viewerUrl;
  final String region;
  final VoidCallback? onLaunchSession;

  @override
  State<MkulimaComputerViewer> createState() => _MkulimaComputerViewerState();
}

class _MkulimaComputerViewerState extends State<MkulimaComputerViewer> {
  static const _tabs = <(String, IconData)>[
    ('Desktop', Icons.desktop_windows_rounded),
    ('Browser', Icons.public_rounded),
    ('Files', Icons.folder_outlined),
    ('Terminal', Icons.terminal_rounded),
    ('Code Editor', Icons.code_rounded),
  ];

  int _selectedTab = 0;
  String _inputMode = 'touch';

  Future<void> _openViewerUrl() async {
    final raw = widget.viewerUrl;
    if (raw == null || raw.isEmpty) {
      widget.onLaunchSession?.call();
      return;
    }
    final uri = Uri.tryParse(raw);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRunning = widget.status == 'running';
    final tabName = _tabs[_selectedTab].$1;

    return Container(
      decoration: BoxDecoration(
        color: _glassCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _goldAccent.withValues(alpha: isRunning ? 0.35 : 0.14),
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.monitor_rounded, color: _goldAccent, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Live Desktop Viewer',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Cloud • ${widget.region.toUpperCase()}',
                  style: const TextStyle(color: _goldSoft, fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Quick-switch workspace tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++) ...[
                  ChoiceChip(
                    avatar: Icon(
                      _tabs[i].$2,
                      size: 16,
                      color: _selectedTab == i ? Colors.black : _goldSoft,
                    ),
                    label: Text(_tabs[i].$1),
                    selected: _selectedTab == i,
                    selectedColor: _goldAccent,
                    backgroundColor: const Color(0xFF1D202B),
                    labelStyle: TextStyle(
                      color: _selectedTab == i ? Colors.black : Colors.white70,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setState(() => _selectedTab = i),
                  ),
                  if (i < _tabs.length - 1) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Remote desktop canvas / stream launcher
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
            decoration: BoxDecoration(
              color: const Color(0xFF0A0B0E),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              children: [
                Icon(
                  _tabs[_selectedTab].$2,
                  size: 40,
                  color: isRunning ? _goldAccent : Colors.white38,
                ),
                const SizedBox(height: 10),
                Text(
                  isRunning
                      ? '$tabName Workspace Ready (${widget.controlMode == 'ai_control' ? 'AI Control Active' : 'Manual Control'})'
                      : 'Virtual Computer is ${widget.status.toUpperCase()}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isRunning
                      ? (widget.viewerUrl != null
                          ? 'Secure noVNC stream ready for mobile & web.'
                          : 'Start a remote desktop session to open the live stream.')
                      : 'Start your computer to resume the Linux desktop. Your persistent files remain safely stored.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
                const SizedBox(height: 14),
                if (isRunning)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _goldAccent,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: _openViewerUrl,
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(
                      widget.viewerUrl != null
                          ? 'Open Live $tabName Stream'
                          : 'Connect Desktop Session',
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Touch / Mouse / Keyboard controls bar
          Row(
            children: [
              const Text(
                'Input:',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
              const SizedBox(width: 8),
              for (final (key, label, icon) in [
                ('touch', 'Touch', Icons.touch_app_rounded),
                ('mouse', 'Mouse', Icons.mouse_rounded),
                ('keyboard', 'Keyboard', Icons.keyboard_rounded),
              ]) ...[
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _inputMode = key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _inputMode == key
                            ? _goldAccent.withValues(alpha: 0.2)
                            : const Color(0xFF1D202B),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _inputMode == key
                              ? _goldAccent
                              : Colors.white12,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            icon,
                            size: 14,
                            color: _inputMode == key
                                ? _goldAccent
                                : Colors.white60,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            label,
                            style: TextStyle(
                              color: _inputMode == key
                                  ? _goldSoft
                                  : Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (key != 'keyboard') const SizedBox(width: 6),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
