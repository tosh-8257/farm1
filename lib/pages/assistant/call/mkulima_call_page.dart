import 'dart:async';
import 'package:farm/core/glass.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';

import '/pages/business/ops/ops_ui.dart';
import 'call_engine.dart';
import 'call_platform.dart';

/// What the chat gets back when a call ends, so the conversation continues there.
class MkulimaCallSummary {
  const MkulimaCallSummary({this.conversationId, this.lines = const [], this.actions = const []});
  final String? conversationId;
  final List<CallLine> lines;
  final List<Map<String, dynamic>> actions;
}

typedef CallActionBuilder = Widget Function(BuildContext context, Map<String, dynamic> action);

/// Builds the call engine for the current server: the one-trip call endpoint
/// and natural voice when the server has calls on, otherwise the existing
/// speech-to-text + chat endpoints and the phone's voice.
CallEngine buildMkulimaCall({
  required bool serverCall,
  required bool callModeSupported,
  String? conversationId,
  FlutterTts? tts,
}) {
  final device = DeviceCallVoice(tts: tts);
  return CallEngine(
    mic: RecordCallMic(),
    brain: serverCall ? const ServerCallBrain() : ChatCallBrain(callMode: callModeSupported),
    voice: serverCall ? ServerCallVoice(fallback: device) : device,
    conversationId: conversationId,
  );
}

Future<MkulimaCallSummary?> openMkulimaCall(
  BuildContext context, {
  required CallEngine Function() engine,
  required CallActionBuilder actionBuilder,
}) => Navigator.of(context).push<MkulimaCallSummary>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => MkulimaCallPage(engine: engine, actionBuilder: actionBuilder),
  ),
);

class MkulimaCallPage extends StatefulWidget {
  const MkulimaCallPage({super.key, required this.engine, required this.actionBuilder, this.autoStart = true});
  final CallEngine Function() engine;
  final CallActionBuilder actionBuilder;
  final bool autoStart;
  @override
  State<MkulimaCallPage> createState() => _MkulimaCallPageState();
}

class _MkulimaCallPageState extends State<MkulimaCallPage> with WidgetsBindingObserver {
  late final CallEngine _call;
  final _scroll = ScrollController();
  Timer? _tick;
  bool _closing = false;
  int _lineCount = 0;

  @override
  void initState() {
    super.initState();
    _call = widget.engine();
    _call.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_call.ended) setState(() {});
    });
    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_call.start());
      });
    }
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    if (_call.lines.length != _lineCount) {
      _lineCount = _call.lines.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      unawaited(_call.hold());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_call.resume());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _call.removeListener(_changed);
    _call.dispose();
    _scroll.dispose();
    super.dispose();
  }

  MkulimaCallSummary get _summary => MkulimaCallSummary(
    conversationId: _call.conversationId,
    lines: List.unmodifiable(_call.lines),
    actions: List.unmodifiable(_call.actions),
  );

  Future<void> _hangUp() async {
    if (_closing) return;
    _closing = true;
    await _call.end();
    if (mounted) Navigator.of(context).pop(_summary);
  }

  String get _status {
    if (_call.muted && !_call.ended && _call.phase != CallPhase.onHold) {
      return _call.phase == CallPhase.speaking ? 'Muted · Mkulima is speaking' : 'Muted';
    }
    switch (_call.phase) {
      case CallPhase.connecting:
        return 'Calling Mkulima…';
      case CallPhase.listening:
        return 'Listening…';
      case CallPhase.hearing:
        return 'Hearing you…';
      case CallPhase.thinking:
        return 'Mkulima is thinking…';
      case CallPhase.speaking:
        return 'Mkulima is speaking · talk to interrupt';
      case CallPhase.reconnecting:
        return 'Reconnecting…';
      case CallPhase.onHold:
        return 'On hold';
      case CallPhase.ended:
        return 'Call ended';
    }
  }

  String get _timer {
    final d = _call.elapsed;
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  Widget _avatar(BuildContext c) {
    final active = _call.phase == CallPhase.speaking || _call.phase == CallPhase.hearing;
    final pulse = _call.phase == CallPhase.hearing ? _call.level : (_call.phase == CallPhase.speaking ? 0.5 : 0.0);
    return SizedBox(
      width: 150,
      height: 150,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 104 + 44 * pulse,
            height: 104 + 44 * pulse,
            decoration: glassify(context, BoxDecoration(
              shape: BoxShape.circle,
              color: active ? goldOn(c).withValues(alpha: 0.18) : Colors.transparent,
            )),
          ),
          Container(
            width: 104,
            height: 104,
            decoration: glassify(context, BoxDecoration(
              shape: BoxShape.circle,
              color: cardColor(c),
              border: Border.all(color: borderColor(c), width: 2),
            )),
            child: Icon(Icons.smart_toy_outlined, size: 52, color: fgColor(c)),
          ),
        ],
      ),
    );
  }

  Widget _captions(BuildContext c) {
    final lines = _call.lines;
    if (lines.isEmpty && _call.actions.isEmpty) {
      return Center(
        child: Text(
          'Speak naturally in Swahili, English, Sheng or your language.',
          textAlign: TextAlign.center,
          style: TextStyle(color: mutedColor(c)),
        ),
      );
    }
    return ListView(
      key: const ValueKey('mkulima-call-captions'),
      controller: _scroll,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      children: [
        for (var i = 0; i < lines.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              crossAxisAlignment: lines[i].fromUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Text(
                  lines[i].fromUser ? 'You' : 'Mkulima',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: mutedColor(c)),
                ),
                const SizedBox(height: 2),
                Text(
                  lines[i].text,
                  textAlign: lines[i].fromUser ? TextAlign.right : TextAlign.left,
                  style: TextStyle(
                    color: i == lines.length - 1 ? fgColor(c) : mutedColor(c),
                    fontSize: i == lines.length - 1 ? 17 : 15,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        for (final a in _call.actions)
          Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: widget.actionBuilder(c, a)),
      ],
    );
  }

  Widget _round(
    BuildContext c, {
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool on = false,
    Color? color,
  }) {
    final bg = color ?? (on ? fgColor(c) : cardColor(c));
    final fg = color != null ? Colors.white : (on ? Theme.of(c).scaffoldBackgroundColor : fgColor(c));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: label,
          child: Material(
            color: bg,
            shape: CircleBorder(side: color != null ? BorderSide.none : BorderSide(color: borderColor(c))),
            child: InkWell(
              key: key,
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 68, height: 68, child: Icon(icon, color: fg, size: 30)),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: TextStyle(fontSize: 12, color: mutedColor(c))),
      ],
    );
  }

  Widget _ended(BuildContext c) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_call.endReason != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _call.endReason!,
              textAlign: TextAlign.center,
              style: TextStyle(color: fgColor(c)),
            ),
          ),
        Row(
          children: [
            if (_call.permissionDenied && !kIsWeb) ...[
              Expanded(
                child: OutlinedButton(
                  style: secondaryButtonStyle(c),
                  onPressed: () => openAppSettings(),
                  child: const Text('Open settings'),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: ElevatedButton(
                key: const ValueKey('mkulima-call-back'),
                style: primaryButtonStyle(c),
                onPressed: () => Navigator.of(c).pop(_summary),
                child: const Text('Back to chat'),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext c) {
    final ended = _call.ended;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_call.ended) {
          Navigator.of(c).pop(_summary);
        } else {
          unawaited(_hangUp());
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(c).scaffoldBackgroundColor,
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 24),
              Text(
                'Mkulima',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: fgColor(c)),
              ),
              const SizedBox(height: 4),
              Text(
                ended ? 'Call ended · $_timer' : (_call.startedAt == null ? _status : '$_timer · $_status'),
                key: const ValueKey('mkulima-call-status'),
                textAlign: TextAlign.center,
                style: TextStyle(color: mutedColor(c)),
              ),
              const SizedBox(height: 16),
              _avatar(c),
              const SizedBox(height: 8),
              Expanded(child: _captions(c)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Payments always wait for your PIN or fingerprint on this screen.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: mutedColor(c)),
                ),
              ),
              const SizedBox(height: 12),
              if (ended)
                _ended(c)
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _round(
                        c,
                        key: const ValueKey('mkulima-call-mute'),
                        icon: _call.muted ? Icons.mic_off : Icons.mic_none,
                        label: _call.muted ? 'Unmute' : 'Mute',
                        on: _call.muted,
                        onTap: () => unawaited(_call.toggleMute()),
                      ),
                      _round(
                        c,
                        key: const ValueKey('mkulima-call-end'),
                        icon: Icons.call_end,
                        label: 'End',
                        color: Colors.red.shade600,
                        onTap: () => unawaited(_hangUp()),
                      ),
                      if (_call.voice.canSwitchSpeaker)
                        _round(
                          c,
                          key: const ValueKey('mkulima-call-speaker'),
                          icon: _call.speaker ? Icons.volume_up : Icons.phone_in_talk,
                          label: _call.speaker ? 'Speaker' : 'Phone',
                          on: _call.speaker,
                          onTap: () => unawaited(_call.toggleSpeaker()),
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
