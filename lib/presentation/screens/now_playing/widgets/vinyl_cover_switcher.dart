import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../domain/entities/song.dart';
import '../../../widgets/song_artwork.dart';

/// Smoothly switches between a floating rounded Cover Art card and a spinning
/// Vinyl Record Disc with grooves, center artwork label, and animated tonearm.
class VinylCoverSwitcher extends StatefulWidget {
  final Song song;
  final bool isPlaying;
  final bool vinylMode;
  final Color accentColor;
  final VoidCallback onToggleMode;

  const VinylCoverSwitcher({
    super.key,
    required this.song,
    required this.isPlaying,
    required this.vinylMode,
    required this.accentColor,
    required this.onToggleMode,
  });

  @override
  State<VinylCoverSwitcher> createState() => _VinylCoverSwitcherState();
}

class _VinylCoverSwitcherState extends State<VinylCoverSwitcher> with TickerProviderStateMixin {
  late final AnimationController _spinCtrl;
  late final AnimationController _breatheCtrl;
  late final Animation<double> _breatheScale;

  @override
  void initState() {
    super.initState();
    _spinCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 12));
    _breatheCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 3));
    _breatheScale = Tween<double>(begin: 0.96, end: 1.02).animate(
      CurvedAnimation(parent: _breatheCtrl, curve: Curves.easeInOut),
    );
    _syncAnimations();
  }

  @override
  void didUpdateWidget(covariant VinylCoverSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying || oldWidget.vinylMode != widget.vinylMode) {
      _syncAnimations();
    }
  }

  void _syncAnimations() {
    if (widget.isPlaying) {
      if (widget.vinylMode) {
        _spinCtrl.repeat();
        _breatheCtrl.stop();
      } else {
        _spinCtrl.stop();
        _breatheCtrl.repeat(reverse: true);
      }
    } else {
      _spinCtrl.stop();
      _breatheCtrl.animateTo(0.5, duration: const Duration(milliseconds: 350));
    }
  }

  @override
  void dispose() {
    _spinCtrl.dispose();
    _breatheCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const size = AppDimensions.albumArtNowPlayingSize;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: widget.onToggleMode,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(scale: Tween<double>(begin: 0.88, end: 1.0).animate(anim), child: child),
            ),
            child: widget.vinylMode
                ? SizedBox(
                    key: ValueKey('vinyl_${widget.song.id}'),
                    width: size,
                    height: size,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Outer glow
                        Container(
                          width: size * 0.92,
                          height: size * 0.92,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: widget.accentColor.withValues(alpha: 0.42),
                                blurRadius: 42,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                        ),
                        // Spinning record disc
                        RotationTransition(
                          turns: _spinCtrl,
                          child: CustomPaint(
                            size: const Size(size * 0.92, size * 0.92),
                            painter: _VinylDiscPainter(accentColor: widget.accentColor),
                            child: Center(
                              child: Container(
                                width: size * 0.36,
                                height: size * 0.36,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.25),
                                    width: 2,
                                  ),
                                ),
                                child: SongArtwork.fromSong(
                                  widget.song,
                                  size: size * 0.36,
                                  isCircular: true,
                                  accentColor: widget.accentColor,
                                  heroTag: 'now_playing_art',
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Spindle hole
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: const Color(0xFF141114),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white30, width: 1.5),
                          ),
                        ),
                        // Animated tonearm
                        Positioned(
                          top: 4,
                          right: 12,
                          child: AnimatedRotation(
                            turns: widget.isPlaying ? 0.04 : -0.05,
                            alignment: Alignment.topRight,
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.easeOutCubic,
                            child: CustomPaint(
                              size: const Size(64, 110),
                              painter: _TonearmPainter(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : ScaleTransition(
                    key: ValueKey('cover_${widget.song.id}'),
                    scale: _breatheScale,
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: widget.accentColor.withValues(alpha: 0.45),
                            blurRadius: 40,
                            spreadRadius: 2,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: SongArtwork.fromSong(
                        widget.song,
                        size: size,
                        borderRadius: 28,
                        accentColor: widget.accentColor,
                        heroTag: 'now_playing_art',
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: widget.onToggleMode,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FaIcon(
                  widget.vinylMode ? FontAwesomeIcons.recordVinyl : FontAwesomeIcons.image,
                  size: 11,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
                const SizedBox(width: 6),
                Text(
                  widget.vinylMode ? l10n.vinylMode : l10n.coverTab,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _VinylDiscPainter extends CustomPainter {
  final Color accentColor;
  const _VinylDiscPainter({required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF1F1D22), Color(0xFF0A090C), Color(0xFF18161C)],
          stops: [0.35, 0.72, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // Subtle specular sheen sweep
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.85),
      -math.pi * 0.35,
      math.pi * 0.4,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22,
    );

    // Concentric grooves
    final groovePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (double r = radius * 0.42; r < radius * 0.95; r += 6.5) {
      canvas.drawCircle(center, r, groovePaint);
    }

    // Rim highlight
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..color = accentColor.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_VinylDiscPainter old) => old.accentColor != accentColor;
}

class _TonearmPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width - 10, 10);
    canvas.drawCircle(pivot, 10, Paint()..color = const Color(0xFFD6D0DA));
    canvas.drawCircle(pivot, 5, Paint()..color = const Color(0xFF423D47));

    final armPaint = Paint()
      ..color = const Color(0xFFE6E1EB)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(pivot.dx, pivot.dy)
      ..lineTo(size.width - 18, size.height * 0.62)
      ..lineTo(14, size.height - 10);
    canvas.drawPath(path, armPaint);

    // Cartridge head
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(12, size.height - 8), width: 12, height: 18),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF2B2730),
    );
  }

  @override
  bool shouldRepaint(_TonearmPainter old) => false;
}
