import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/theme/app_colors.dart';
import 'voice_controller.dart';

/// Twelve bars that follow the voice: blue while listening, violet while
/// Momentum speaks, small grey dots when the microphone is off.
class VoiceWave extends StatefulWidget {
  final VoicePhase phase;
  final bool muted;
  final ValueListenable<double> level;
  const VoiceWave(
      {super.key,
      required this.phase,
      required this.level,
      this.muted = false});

  @override
  State<VoiceWave> createState() => _VoiceWaveState();
}

class _VoiceWaveState extends State<VoiceWave>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _time = ValueNotifier<double>(0);
  bool _still = false;

  bool get _active =>
      !widget.muted &&
      (widget.phase == VoicePhase.listening ||
          widget.phase == VoicePhase.thinking ||
          widget.phase == VoicePhase.speaking);

  void _tick(Duration t) => _time.value = t.inMicroseconds / 1e6;

  void _sync() {
    final run = _active && !_still;
    if (run && !_ticker.isActive) _ticker.start();
    if (!run && _ticker.isActive) _ticker.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(VoiceWave old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(116, 60),
          painter: _WavePainter(
            time: _time,
            level: widget.level,
            active: _active,
            violet: widget.phase == VoicePhase.speaking ||
                widget.phase == VoicePhase.thinking,
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  final ValueListenable<double> time;
  final ValueListenable<double> level;
  final bool active;
  final bool violet;
  _WavePainter(
      {required this.time,
      required this.level,
      required this.active,
      required this.violet})
      : super(repaint: Listenable.merge([time, level]));

  static const _blue = [14, 24, 38, 54, 34, 60, 44, 58, 30, 46, 26, 16];
  static const _violet = [10, 16, 24, 34, 44, 48, 48, 44, 34, 24, 16, 10];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = !active
          ? AppColors.textDisabled
          : violet
              ? AppColors.violet
              : AppColors.accent;
    final base = violet ? _violet : _blue;
    const w = 5.0;
    final step = (size.width - w) / (base.length - 1);
    // Gentle on its own, taller with the voice.
    final loud = 0.32 + 0.68 * level.value;
    for (var i = 0; i < base.length; i++) {
      final sway = 0.72 + 0.28 * math.sin(time.value * 7 + i * 1.7);
      final h = active ? math.max(w, base[i] * loud * sway) : w;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * step, (size.height - h) / 2, w, h),
          const Radius.circular(w / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.active != active || old.violet != violet;
}
