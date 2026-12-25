import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/theme/mood_theme.dart';

/// Atmospheric multi-orb aurora mesh backdrop that responds smoothly to the
/// active [MoodType] or an optional custom [primaryColor] / [secondaryColor]
/// (e.g., extracted from album art on Now Playing).
class AmbientMoodBackground extends StatefulWidget {
  final MoodType mood;
  final Color? primaryColor;
  final Color? secondaryColor;
  final bool animate;
  final Widget child;

  const AmbientMoodBackground({
    super.key,
    required this.mood,
    this.primaryColor,
    this.secondaryColor,
    this.animate = true,
    required this.child,
  });

  @override
  State<AmbientMoodBackground> createState() => _AmbientMoodBackgroundState();
}

class _AmbientMoodBackgroundState extends State<AmbientMoodBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 18));
    if (widget.animate) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant AmbientMoodBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate != oldWidget.animate) {
      if (widget.animate) {
        _ctrl.repeat();
      } else {
        _ctrl.stop();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final moodColors = MoodTheme.of(widget.mood);
    final baseBg = moodColors.backgroundFor(brightness);
    final orb1 = widget.primaryColor ?? moodColors.orbPrimary;
    final orb2 = widget.secondaryColor ?? moodColors.orbSecondary;
    final isDark = brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, _) => CustomPaint(
              painter: _AuroraMeshPainter(
                baseColor: baseBg,
                orbPrimary: orb1,
                orbSecondary: orb2,
                isDark: isDark,
                phase: _ctrl.value * 2 * math.pi,
              ),
              size: Size.infinite,
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AuroraMeshPainter extends CustomPainter {
  final Color baseColor;
  final Color orbPrimary;
  final Color orbSecondary;
  final bool isDark;
  final double phase;

  const _AuroraMeshPainter({
    required this.baseColor,
    required this.orbPrimary,
    required this.orbSecondary,
    required this.isDark,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = baseColor);

    final primaryAlpha = isDark ? 0.28 : 0.24;
    final secondaryAlpha = isDark ? 0.20 : 0.18;

    final c1 = Offset(
      size.width * (0.18 + 0.08 * math.sin(phase)),
      size.height * (0.12 + 0.05 * math.cos(phase)),
    );
    final r1 = size.shortestSide * 0.95;
    canvas.drawCircle(
      c1,
      r1,
      Paint()
        ..shader = RadialGradient(
          colors: [orbPrimary.withValues(alpha: primaryAlpha), orbPrimary.withValues(alpha: 0.0)],
        ).createShader(Rect.fromCircle(center: c1, radius: r1)),
    );

    final c2 = Offset(
      size.width * (0.85 + 0.07 * math.cos(phase * 0.8)),
      size.height * (0.34 + 0.07 * math.sin(phase * 0.9)),
    );
    final r2 = size.shortestSide * 0.85;
    canvas.drawCircle(
      c2,
      r2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            orbSecondary.withValues(alpha: secondaryAlpha),
            orbSecondary.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: c2, radius: r2)),
    );

    final c3 = Offset(
      size.width * (0.50 + 0.10 * math.sin(phase * 0.6 + 1.2)),
      size.height * (0.88 + 0.04 * math.cos(phase * 0.7)),
    );
    final r3 = size.shortestSide * 0.75;
    canvas.drawCircle(
      c3,
      r3,
      Paint()
        ..shader = RadialGradient(
          colors: [
            orbPrimary.withValues(alpha: secondaryAlpha * 0.7),
            orbPrimary.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: c3, radius: r3)),
    );
  }

  @override
  bool shouldRepaint(_AuroraMeshPainter old) =>
      old.phase != phase ||
      old.baseColor != baseColor ||
      old.orbPrimary != orbPrimary ||
      old.orbSecondary != orbSecondary ||
      old.isDark != isDark;
}
