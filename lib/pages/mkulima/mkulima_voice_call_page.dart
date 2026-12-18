import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '/backend/api_requests/mkulima_api.dart';
import '/backend/services/api_service.dart';
import '/core/glass.dart';
import 'mkulima_widgets.dart';

const _gold = Color(0xFFD4AF37);

typedef StartVoiceFn = Future<Map<String, dynamic>> Function({
  String? conversationId,
});
typedef HeartbeatVoiceFn = Future<Map<String, dynamic>> Function(
  String sessionId, {
  required int durationSeconds,
});
typedef EndVoiceFn = Future<Map<String, dynamic>> Function(
  String sessionId, {
  required int durationSeconds,
  required List<Map<String, dynamic>> transcript,
});

/// Dedicated curved-glass dark obsidian & champagne-gold Call Mkulima
/// real-time voice interface (Master Spec Section 7).
class MkulimaVoiceCallPage extends StatefulWidget {
  const MkulimaVoiceCallPage({
    super.key,
    this.conversationId,
    this.conversationTitle,
    this.startSessionFn,
    this.heartbeatFn,
    this.endSessionFn,
    this.initialLowBalanceWarning = false,
    this.initialWarningMessage,
  });

  final String? conversationId;
  final String? conversationTitle;
  final StartVoiceFn? startSessionFn;
  final HeartbeatVoiceFn? heartbeatFn;
  final EndVoiceFn? endSessionFn;
  final bool initialLowBalanceWarning;
  final String? initialWarningMessage;

  @override
  State<MkulimaVoiceCallPage> createState() => _MkulimaVoiceCallPageState();
}

class _MkulimaVoiceCallPageState extends State<MkulimaVoiceCallPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl;
  Timer? _clockTimer;
  Timer? _heartbeatTimer;

  String? _sessionId;
  String _status = 'Connecting...';
  int _elapsedSeconds = 0;
  bool _muted = false;
  bool _speakerOn = true;
  bool _showTranscript = false;
  bool _lowBalanceWarning = false;
  String? _warningMessage;
  bool _ending = false;
  String? _receiptLabel;
  final List<Map<String, dynamic>> _transcript = [];

  @override
  void initState() {
    super.initState();
    _lowBalanceWarning = widget.initialLowBalanceWarning;
    _warningMessage = widget.initialWarningMessage;
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
    _startSession();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _heartbeatTimer?.cancel();
    _waveCtrl.dispose();
    super.dispose();
  }

  Future<void> _startSession() async {
    try {
      final starter = widget.startSessionFn ??
          ({String? conversationId}) =>
              MkulimaApi.startVoiceSession(conversationId: conversationId);
      final res = await starter(conversationId: widget.conversationId);
      if (!mounted) return;
      final session = res['session'] is Map
          ? Map<String, dynamic>.from(res['session'] as Map)
          : <String, dynamic>{};
      final ctxList = res['conversation_context'] is List
          ? (res['conversation_context'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : <Map<String, dynamic>>[];

      setState(() {
        _sessionId = session['id']?.toString();
        _status = 'Connected';
        if (ctxList.isNotEmpty) {
          _transcript.addAll(
            ctxList.map((m) => {
                  'role': m['role']?.toString() ?? 'user',
                  'text': m['content']?.toString() ?? '',
                }),
          );
        }
      });

      _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _status != 'Connected') return;
        setState(() => _elapsedSeconds++);
      });

      _heartbeatTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        _sendHeartbeat();
      });
    } on ApiServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _status = e.statusCode == 402 ? 'Low Balance' : 'Unavailable';
        _lowBalanceWarning = e.statusCode == 402;
        _warningMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = 'Unavailable';
        _warningMessage = e.toString();
      });
    }
  }

  Future<void> _sendHeartbeat() async {
    final id = _sessionId;
    if (id == null || id.isEmpty || _status != 'Connected') return;
    try {
      final hb = widget.heartbeatFn ??
          (String sid, {required int durationSeconds}) =>
              MkulimaApi.voiceHeartbeat(sid, durationSeconds: durationSeconds);
      final res = await hb(id, durationSeconds: _elapsedSeconds);
      if (!mounted) return;
      setState(() {
        if (res['low_balance_warning'] == true) {
          _lowBalanceWarning = true;
          _warningMessage = res['warning_message']?.toString() ??
              'Your FARM Wallet balance is running low. Top up to continue.';
        }
        if (res['should_stop'] == true) {
          _status = 'Paused (Low Balance)';
          _clockTimer?.cancel();
          _heartbeatTimer?.cancel();
          final billing = res['billing'] is Map
              ? Map<String, dynamic>.from(res['billing'] as Map)
              : null;
          _receiptLabel = billing?['display_label']?.toString();
        }
      });
    } catch (_) {
      // Heartbeat retries on next tick
    }
  }

  Future<void> _endCall() async {
    if (_ending) return;
    setState(() => _ending = true);
    _clockTimer?.cancel();
    _heartbeatTimer?.cancel();

    final id = _sessionId;
    if (id != null && id.isNotEmpty) {
      try {
        final ender = widget.endSessionFn ??
            (String sid,
                    {required int durationSeconds,
                    required List<Map<String, dynamic>> transcript}) =>
                MkulimaApi.endVoiceSession(
                  sid,
                  durationSeconds: durationSeconds,
                  transcript: transcript,
                );
        final res = await ender(
          id,
          durationSeconds: _elapsedSeconds,
          transcript: _transcript,
        );
        if (mounted) {
          final billing = res['billing'] is Map
              ? Map<String, dynamic>.from(res['billing'] as Map)
              : null;
          setState(() {
            _status = 'Call Ended';
            _receiptLabel = billing?['display_label']?.toString();
          });
        }
      } catch (_) {
        if (mounted) setState(() => _status = 'Call Ended');
      }
    } else {
      if (mounted) setState(() => _status = 'Call Ended');
    }
    if (mounted) setState(() => _ending = false);
  }

  String _formatDuration(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isActive = _status == 'Connected';

    return Scaffold(
      backgroundColor: FarmGlass.obsidian,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0A0A0D),
              Color(0xFF14120E),
              Color(0xFF0A0A0D),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              children: [
                // Top bar
                Row(
                  children: [
                    TextButton.icon(
                      key: const Key('voice_return_to_chat'),
                      onPressed: () async {
                        if (isActive) await _endCall();
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.chat_bubble_outline_rounded,
                          size: 18, color: _gold),
                      label: const Text(
                        'Return to Text Chat',
                        style: TextStyle(
                          color: _gold,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: _gold.withValues(alpha: 0.14),
                        border:
                            Border.all(color: _gold.withValues(alpha: 0.35)),
                      ),
                      child: const Text(
                        'FΛЯM VOICE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: _gold,
                        ),
                      ),
                    ),
                  ],
                ),

                // Low-balance warning banner
                if (_lowBalanceWarning) ...[
                  const SizedBox(height: 12),
                  Container(
                    key: const Key('voice_low_balance_banner'),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: const Color(0xFFB45309).withValues(alpha: 0.25),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.6),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFFBBF24),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _warningMessage ??
                                'Low FARM Wallet balance. Top up to continue Call Mkulima.',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                // Mkulima Identity + Status + Timer
                const MkulimaLogo(size: 86),
                const SizedBox(height: 18),
                const Text(
                  'Call Mkulima',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _status,
                  key: const Key('voice_status_text'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isActive ? _gold : Colors.white70,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _formatDuration(_elapsedSeconds),
                  key: const Key('voice_duration_text'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 1.5,
                  ),
                ),
                if (_receiptLabel != null && _receiptLabel!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _receiptLabel!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: _gold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],

                const SizedBox(height: 28),

                // Animated Audio Waveform
                SizedBox(
                  height: 54,
                  child: AnimatedBuilder(
                    animation: _waveCtrl,
                    builder: (_, __) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(15, (i) {
                          final phase =
                              (_waveCtrl.value * 2 * math.pi) + (i * 0.45);
                          final activeAmp = (isActive && !_muted)
                              ? (14 + (math.sin(phase).abs() * 34))
                              : 10.0;
                          return Container(
                            width: 4.5,
                            height: activeAmp,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: (isActive && !_muted)
                                  ? _gold
                                  : Colors.white24,
                            ),
                          );
                        }),
                      );
                    },
                  ),
                ),

                // Optional Live Transcript Panel
                if (_showTranscript) ...[
                  const SizedBox(height: 18),
                  Container(
                    key: const Key('voice_transcript_panel'),
                    height: 140,
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.white.withValues(alpha: 0.06),
                      border: Border.all(
                        color: _gold.withValues(alpha: 0.25),
                      ),
                    ),
                    child: _transcript.isEmpty
                        ? const Center(
                            child: Text(
                              'Live transcript will appear here as you speak...',
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 12.5,
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: _transcript.length,
                            itemBuilder: (_, idx) {
                              final t = _transcript[idx];
                              final isUser = t['role'] == 'user';
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  "${isUser ? 'You' : 'Mkulima'}: ${t['text'] ?? ''}",
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: isUser ? Colors.white : _gold,
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],

                        ],
                      ),
                    ),
                  ),
                ),

                // Controls Bar: Mute, Speaker, Transcript, End Call
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    color: Colors.white.withValues(alpha: 0.07),
                    border: Border.all(color: _gold.withValues(alpha: 0.22)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _VoiceControlButton(
                        key: const Key('voice_mute_button'),
                        icon: _muted
                            ? Icons.mic_off_rounded
                            : Icons.mic_rounded,
                        label: _muted ? 'Unmute' : 'Mute',
                        active: _muted,
                        onTap: () => setState(() => _muted = !_muted),
                      ),
                      _VoiceControlButton(
                        key: const Key('voice_speaker_button'),
                        icon: _speakerOn
                            ? Icons.volume_up_rounded
                            : Icons.hearing_rounded,
                        label: _speakerOn ? 'Speaker' : 'Earpiece',
                        active: _speakerOn,
                        onTap: () => setState(() => _speakerOn = !_speakerOn),
                      ),
                      _VoiceControlButton(
                        key: const Key('voice_transcript_button'),
                        icon: Icons.subtitles_outlined,
                        label: 'Transcript',
                        active: _showTranscript,
                        onTap: () =>
                            setState(() => _showTranscript = !_showTranscript),
                      ),
                      _VoiceControlButton(
                        key: const Key('voice_end_button'),
                        icon: Icons.call_end_rounded,
                        label: 'End',
                        danger: true,
                        onTap: _endCall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceControlButton extends StatelessWidget {
  const _VoiceControlButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final bg = danger
        ? const Color(0xFFDC2626)
        : active
            ? _gold
            : Colors.white.withValues(alpha: 0.12);
    final fg = danger
        ? Colors.white
        : active
            ? FarmGlass.obsidian
            : Colors.white;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
            child: Icon(icon, color: fg, size: 24),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: Colors.white70,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
