import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Three interactive visualizer styles driven by a single [AnimationController].
enum VisualizerStyle { waves, aura, spectrum }

class _TapRipple {
  final Offset origin;
  double progress;
  _TapRipple(this.origin, this.progress);
}

class _FloatParticle {
  double xNorm;
  double yNorm;
  double speedY;
  double size;
  double opacity;
  double phase;

  _FloatParticle(math.Random rng)
    : xNorm = rng.nextDouble(),
      yNorm = rng.nextDouble(),
      speedY = 0.004 + rng.nextDouble() * 0.009,
      size = 1.8 + rng.nextDouble() * 3.8,
      opacity = 0.25 + rng.nextDouble() * 0.55,
      phase = rng.nextDouble() * math.pi * 2;
}

class VisualizerView extends StatefulWidget {
  final bool isPlaying;
  final AnimationController controller;
  final Color accentColor;
  final VisualizerStyle style;

  const VisualizerView({
    super.key,
    required this.isPlaying,
    required this.controller,
    required this.accentColor,
    this.style = VisualizerStyle.waves,
  });

  @override
  State<VisualizerView> createState() => _VisualizerViewState();
}

class _VisualizerViewState extends State<VisualizerView> {
  final _ripples = <_TapRipple>[];
  late final List<_FloatParticle> _particles;
  final _rng = math.Random();
  double _lastValue = 0;

  @override
  void initState() {
    super.initState();
    _particles = List.generate(26, (_) => _FloatParticle(_rng));
    widget.controller.addListener(_tick);
  }

  @override
  void didUpdateWidget(covariant VisualizerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_tick);
      widget.controller.addListener(_tick);
    }
  }

  void _tick() {
    final current = widget.controller.value;
    final dt = (current - _lastValue).abs() > 0.5 ? 0.016 : (current - _lastValue).abs();
    _lastValue = current;

    for (int i = _ripples.length - 1; i >= 0; i--) {
      _ripples[i].progress += dt * 1.4 + 0.012;
      if (_ripples[i].progress >= 1.0) _ripples.removeAt(i);
    }

    final speedScale = widget.isPlaying ? 1.0 : 0.18;
    for (final p in _particles) {
      p.yNorm -= p.speedY * speedScale;
      p.phase += 0.04 * speedScale;
      p.xNorm = (p.xNorm + math.sin(p.phase) * 0.0012).clamp(0.0, 1.0);
      if (p.yNorm < 0) {
        p.yNorm = 1.0;
        p.xNorm = _rng.nextDouble();
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_tick);
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    HapticFeedback.lightImpact();
    _ripples.add(_TapRipple(details.localPosition, 0.0));
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _onTapDown,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: widget.controller,
          builder: (_, _) => CustomPaint(
            size: Size.infinite,
            painter: _StudioVisualizerPainter(
              progress: widget.controller.value,
              isPlaying: widget.isPlaying,
              color: widget.accentColor,
              style: widget.style,
              particles: _particles,
              ripples: _ripples,
            ),
          ),
        ),
      ),
    );
  }
}

class _StudioVisualizerPainter extends CustomPainter {
  final double progress;
  final bool isPlaying;
  final Color color;
  final VisualizerStyle style;
  final List<_FloatParticle> particles;
  final List<_TapRipple> ripples;

  _StudioVisualizerPainter({
    required this.progress,
    required this.isPlaying,
    required this.color,
    required this.style,
    required this.particles,
    required this.ripples,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Soft ambient particles across all modes.
    for (final p in particles) {
      canvas.drawCircle(
        Offset(p.xNorm * size.width, p.yNorm * size.height),
        p.size * (isPlaying ? 1.0 : 0.65),
        Paint()..color = color.withValues(alpha: p.opacity * 0.65),
      );
    }

    switch (style) {
      case VisualizerStyle.waves:
        _paintWaves(canvas, size);
      case VisualizerStyle.aura:
        _paintAura(canvas, size);
      case VisualizerStyle.spectrum:
        _paintSpectrum(canvas, size);
    }

    // Tap ripples
    for (final r in ripples) {
      canvas.drawCircle(
        r.origin,
        r.progress * 110,
        Paint()
          ..color = Colors.white.withValues(alpha: (1.0 - r.progress) * 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  void _paintWaves(Canvas canvas, Size size) {
    final midY = size.height * 0.56;
    const speeds = [1.0, 1.5, 0.7];
    const alphas = [0.55, 0.36, 0.22];
    const ampScale = [26.0, 18.0, 34.0];

    for (int w = 0; w < 3; w++) {
      final path = Path()..moveTo(0, size.height);
      final amp = isPlaying ? ampScale[w] : 5.0;
      for (double x = 0; x <= size.width; x += 6) {
        final angle = (x / (size.width * (0.75 + w * 0.18))) * 2 * math.pi +
            progress * 2 * math.pi * speeds[w];
        final y = midY + math.sin(angle) * amp + math.cos(angle * 0.5) * (amp * 0.3);
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: alphas[w]));
    }
  }

  void _paintAura(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = math.min(size.width, size.height) * 0.27;
    const spokeCount = 64;

    // Breathing inner halo
    canvas.drawCircle(
      center,
      baseRadius + (isPlaying ? 8 * math.sin(progress * 2 * math.pi) : 0),
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: 0.45), color.withValues(alpha: 0.0)],
        ).createShader(Rect.fromCircle(center: center, radius: baseRadius * 1.4)),
    );

    final barPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < spokeCount; i++) {
      final theta = (i / spokeCount) * 2 * math.pi;
      final wave = (math.sin(theta * 5 + progress * 2 * math.pi * 2) +
              math.cos(theta * 3 - progress * 2 * math.pi)) *
          0.5;
      final extra = isPlaying ? (10 + wave.abs() * 34) : 4.0;
      final r1 = baseRadius;
      final r2 = baseRadius + extra;
      canvas.drawLine(
        Offset(center.dx + math.cos(theta) * r1, center.dy + math.sin(theta) * r1),
        Offset(center.dx + math.cos(theta) * r2, center.dy + math.sin(theta) * r2),
        barPaint..color = Color.lerp(color, Colors.white, (wave + 1) / 2)!.withValues(alpha: 0.9),
      );
    }
  }

  void _paintSpectrum(Canvas canvas, Size size) {
    const bars = 28;
    final slot = (size.width - 40) / bars;
    final barW = (slot * 0.58).clamp(3.0, 9.0);
    final baseY = size.height * 0.72;

    for (int i = 0; i < bars; i++) {
      final norm = i / bars;
      final wave = (math.sin(norm * math.pi * 3 + progress * 2 * math.pi * 2) * 0.5 +
              math.cos(norm * math.pi * 6 - progress * 2 * math.pi * 1.5) * 0.5)
          .abs();
      final envelope = 0.35 + 0.65 * math.sin(norm * math.pi);
      final h = isPlaying ? (14 + wave * envelope * size.height * 0.42) : 8.0;
      final x = 20 + i * slot + (slot - barW) / 2;

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, baseY - h, barW, h),
        Radius.circular(barW / 2),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [color, Colors.white.withValues(alpha: 0.92)],
          ).createShader(rect.outerRect),
      );
    }
  }

  @override
  bool shouldRepaint(_StudioVisualizerPainter old) => true;
}
