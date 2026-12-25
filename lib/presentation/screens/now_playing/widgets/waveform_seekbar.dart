import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/duration_formatter.dart';

/// Interactive stylized Waveform Seekbar with deterministic per-song profile,
/// floating drag timestamp bubble, and A-B loop segment markers.
class WaveformSeekbar extends StatefulWidget {
  final int songSeed;
  final Duration position;
  final Duration duration;
  final Duration? loopPointA;
  final Duration? loopPointB;
  final Color activeColor;
  final ValueChanged<Duration> onSeek;

  const WaveformSeekbar({
    super.key,
    required this.songSeed,
    required this.position,
    required this.duration,
    this.loopPointA,
    this.loopPointB,
    required this.activeColor,
    required this.onSeek,
  });

  @override
  State<WaveformSeekbar> createState() => _WaveformSeekbarState();
}

class _WaveformSeekbarState extends State<WaveformSeekbar> {
  double? _dragFraction;
  late List<double> _bars;

  @override
  void initState() {
    super.initState();
    _bars = _generateProfile(widget.songSeed);
  }

  @override
  void didUpdateWidget(covariant WaveformSeekbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.songSeed != widget.songSeed) {
      _bars = _generateProfile(widget.songSeed);
    }
  }

  List<double> _generateProfile(int seed) {
    final rng = math.Random(seed);
    return List.generate(46, (i) {
      final envelope = 0.45 + 0.55 * math.sin((i / 45) * math.pi);
      final noise = 0.25 + rng.nextDouble() * 0.75;
      return (envelope * noise).clamp(0.18, 1.0);
    });
  }

  void _updateDrag(double localX, double width) {
    if (width <= 0) return;
    setState(() {
      _dragFraction = (localX / width).clamp(0.0, 1.0);
    });
  }

  void _commitDrag() {
    final f = _dragFraction;
    setState(() => _dragFraction = null);
    if (f != null && widget.duration.inMilliseconds > 0) {
      widget.onSeek(Duration(milliseconds: (f * widget.duration.inMilliseconds).round()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalMs = widget.duration.inMilliseconds;
    final currentFraction =
        _dragFraction ?? (totalMs > 0 ? (widget.position.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0);
    final displayDuration = _dragFraction != null
        ? Duration(milliseconds: (_dragFraction! * totalMs).round())
        : widget.position;

    final aFrac = (widget.loopPointA != null && totalMs > 0)
        ? (widget.loopPointA!.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : null;
    final bFrac = (widget.loopPointB != null && totalMs > 0)
        ? (widget.loopPointB!.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_dragFraction != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: widget.activeColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                formatDuration(displayDuration),
                style: AppTextStyles.numeric(fontSize: 11, color: Colors.white),
              ),
            ),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                final f = (d.localPosition.dx / width).clamp(0.0, 1.0);
                if (totalMs > 0) {
                  widget.onSeek(Duration(milliseconds: (f * totalMs).round()));
                }
              },
              onHorizontalDragStart: (d) => _updateDrag(d.localPosition.dx, width),
              onHorizontalDragUpdate: (d) => _updateDrag(d.localPosition.dx, width),
              onHorizontalDragEnd: (_) => _commitDrag(),
              onHorizontalDragCancel: () => setState(() => _dragFraction = null),
              child: SizedBox(
                height: 44,
                width: width,
                child: CustomPaint(
                  painter: _WaveformPainter(
                    bars: _bars,
                    progress: currentFraction,
                    activeColor: widget.activeColor,
                    loopA: aFrac,
                    loopB: bFrac,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatDuration(displayDuration),
              style: AppTextStyles.numeric(fontSize: 11.5, color: Colors.white70),
            ),
            Text(
              formatDuration(widget.duration),
              style: AppTextStyles.numeric(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
      ],
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final List<double> bars;
  final double progress;
  final Color activeColor;
  final double? loopA;
  final double? loopB;

  const _WaveformPainter({
    required this.bars,
    required this.progress,
    required this.activeColor,
    this.loopA,
    this.loopB,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final count = bars.length;
    final slot = size.width / count;
    final barWidth = (slot * 0.56).clamp(2.0, 5.0);

    // Highlight A-B loop segment
    if (loopA != null && loopB != null && loopB! > loopA!) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(loopA! * size.width, 2, loopB! * size.width, size.height - 2),
          const Radius.circular(6),
        ),
        Paint()..color = activeColor.withValues(alpha: 0.22),
      );
    }

    for (int i = 0; i < count; i++) {
      final frac = i / count;
      final h = bars[i] * (size.height - 10);
      final x = i * slot + (slot - barWidth) / 2;
      final isPlayed = frac <= progress;
      final paint = Paint()
        ..color = isPlayed ? Colors.white : Colors.white.withValues(alpha: 0.28)
        ..style = PaintingStyle.fill;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, midY - h / 2, barWidth, h),
          Radius.circular(barWidth / 2),
        ),
        paint,
      );
    }

    // Playhead indicator
    final headX = (progress * size.width).clamp(2.0, size.width - 2.0);
    canvas.drawLine(
      Offset(headX, 2),
      Offset(headX, size.height - 2),
      Paint()
        ..color = activeColor
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // A / B pins
    if (loopA != null) {
      canvas.drawCircle(
        Offset(loopA! * size.width, 4),
        4,
        Paint()..color = activeColor,
      );
    }
    if (loopB != null) {
      canvas.drawCircle(
        Offset(loopB! * size.width, 4),
        4,
        Paint()..color = Colors.amberAccent,
      );
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.progress != progress ||
      old.bars != bars ||
      old.activeColor != activeColor ||
      old.loopA != loopA ||
      old.loopB != loopB;
}
