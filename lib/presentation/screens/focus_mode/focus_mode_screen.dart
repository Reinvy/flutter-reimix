import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/mood_theme.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/utils/notification_service.dart';
import '../../providers/mood_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/ambient_mood_background.dart';
import '../../widgets/song_artwork.dart';
import '../now_playing/widgets/sleep_timer_dialog.dart';

enum _FocusTab { sleep, pomodoro, breathing }

enum _BreathingPattern { box, relax478 }

/// Focus & Wellness Sanctuary combining Sleep Timer, Pomodoro Focus Timer,
/// Guided Breathing exercises, and tap-to-reveal ambient playback controls.
class FocusModeScreen extends ConsumerStatefulWidget {
  const FocusModeScreen({super.key});

  @override
  ConsumerState<FocusModeScreen> createState() => _FocusModeScreenState();
}

class _FocusModeScreenState extends ConsumerState<FocusModeScreen> with TickerProviderStateMixin {
  Timer? _clockTimer;
  Timer? _pomodoroTimer;
  Timer? _breathingTimer;

  DateTime _now = DateTime.now();
  _FocusTab _tab = _FocusTab.sleep;
  bool _showControls = true;

  // Pomodoro state
  bool _pomoRunning = false;
  bool _pomoIsBreak = false;
  int _pomoSecondsLeft = 25 * 60;
  int _pomoTotalSeconds = 25 * 60;

  // Breathing state
  _BreathingPattern _breathPattern = _BreathingPattern.box;
  bool _breathRunning = false;
  int _breathPhaseIndex = 0; // 0: inhale, 1: hold, 2: exhale, 3: hold2
  int _breathSecLeft = 4;

  late final AnimationController _breathAnimCtrl;
  late final AnimationController _fadeOutCtrl;

  @override
  void initState() {
    super.initState();
    try {
      WakelockPlus.enable();
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } catch (_) {}

    _breathAnimCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 4));
    _fadeOutCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 10));

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final settings = ref.read(settingsProvider);
      setState(() {
        _pomoTotalSeconds = settings.pomodoroFocusMinutes * 60;
        _pomoSecondsLeft = _pomoTotalSeconds;
      });
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _pomodoroTimer?.cancel();
    _breathingTimer?.cancel();
    _breathAnimCtrl.dispose();
    _fadeOutCtrl.dispose();
    try {
      WakelockPlus.disable();
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {}
    super.dispose();
  }

  // ── Pomodoro Controls ──────────────────────────────────────────────────────

  void _togglePomodoro() {
    if (_pomoRunning) {
      _pomodoroTimer?.cancel();
      setState(() => _pomoRunning = false);
      return;
    }

    setState(() => _pomoRunning = true);
    _pomodoroTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_pomoSecondsLeft <= 1) {
        _onPomodoroPhaseComplete();
      } else {
        setState(() => _pomoSecondsLeft--);
      }
    });
  }

  void _onPomodoroPhaseComplete() {
    _pomodoroTimer?.cancel();
    final l10n = context.l10n;
    final settings = ref.read(settingsProvider);

    if (!_pomoIsBreak) {
      ref.read(settingsProvider.notifier).update(
        (s) => s.copyWith(pomodoroCompletedSessions: s.pomodoroCompletedSessions + 1),
      );
      NotificationService.instance.showPomodoroEvent(
        title: l10n.pomodoro,
        body: l10n.pomodoroFocusEnded,
      );
      setState(() {
        _pomoIsBreak = true;
        _pomoRunning = false;
        _pomoTotalSeconds = settings.pomodoroBreakMinutes * 60;
        _pomoSecondsLeft = _pomoTotalSeconds;
      });
    } else {
      NotificationService.instance.showPomodoroEvent(
        title: l10n.pomodoro,
        body: l10n.pomodoroBreakEnded,
      );
      setState(() {
        _pomoIsBreak = false;
        _pomoRunning = false;
        _pomoTotalSeconds = settings.pomodoroFocusMinutes * 60;
        _pomoSecondsLeft = _pomoTotalSeconds;
      });
    }
  }

  void _setPomodoroPreset(int focusMin, int breakMin) {
    _pomodoroTimer?.cancel();
    ref.read(settingsProvider.notifier).update(
      (s) => s.copyWith(pomodoroFocusMinutes: focusMin, pomodoroBreakMinutes: breakMin),
    );
    setState(() {
      _pomoRunning = false;
      _pomoIsBreak = false;
      _pomoTotalSeconds = focusMin * 60;
      _pomoSecondsLeft = _pomoTotalSeconds;
    });
  }

  // ── Guided Breathing Controls ──────────────────────────────────────────────

  List<int> get _phaseDurations =>
      _breathPattern == _BreathingPattern.box ? const [4, 4, 4, 4] : const [4, 7, 8];

  void _toggleBreathing() {
    if (_breathRunning) {
      _breathingTimer?.cancel();
      _breathAnimCtrl.stop();
      setState(() => _breathRunning = false);
      return;
    }

    setState(() {
      _breathRunning = true;
      _breathPhaseIndex = 0;
      _breathSecLeft = _phaseDurations.first;
    });
    _animateBreathPhase();

    _breathingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_breathSecLeft <= 1) {
        final next = (_breathPhaseIndex + 1) % _phaseDurations.length;
        setState(() {
          _breathPhaseIndex = next;
          _breathSecLeft = _phaseDurations[next];
        });
        _animateBreathPhase();
      } else {
        setState(() => _breathSecLeft--);
      }
    });
  }

  void _animateBreathPhase() {
    final secs = _phaseDurations[_breathPhaseIndex];
    _breathAnimCtrl.duration = Duration(seconds: secs);
    if (_breathPhaseIndex == 0) {
      _breathAnimCtrl.forward(from: 0);
    } else if (_breathPhaseIndex == 2) {
      _breathAnimCtrl.reverse(from: 1);
    }
  }

  String _breathPrompt(AppLocalizations l10n) {
    return switch (_breathPhaseIndex) {
      0 => l10n.inhale,
      2 => l10n.exhale,
      _ => l10n.holdBreath,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mood = ref.watch(moodProvider);
    final accent = MoodTheme.of(mood).accent;
    final song = ref.watch(playerProvider.select((s) => s.currentSong));
    final isPlaying = ref.watch(playerProvider.select((s) => s.isPlaying));
    final sleepLeft = ref.watch(playerProvider.select((s) => s.sleepTimeLeft));
    final sleepEnd = ref.watch(playerProvider.select((s) => s.sleepAtEndOfSong));
    final completedSessions = ref.watch(
      settingsProvider.select((s) => s.pomodoroCompletedSessions),
    );

    ref.listen<Duration?>(playerProvider.select((s) => s.sleepTimeLeft), (prev, next) {
      if (next != null && next.inSeconds <= 10 && next.inSeconds > 0) {
        if (!_fadeOutCtrl.isAnimating && _fadeOutCtrl.status == AnimationStatus.dismissed) {
          _fadeOutCtrl.forward();
        }
      } else if (next == null && !sleepEnd) {
        _fadeOutCtrl.reset();
      }
    });

    final hh = _now.hour.toString().padLeft(2, '0');
    final mm = _now.minute.toString().padLeft(2, '0');

    return Scaffold(
      backgroundColor: const Color(0xFF0A090F),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _showControls = !_showControls),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AmbientMoodBackground(
              mood: mood,
              primaryColor: accent.withValues(alpha: 0.45),
              secondaryColor: const Color(0xFF1A1629),
              child: const SizedBox.expand(),
            ),
            if (song?.albumArtPath != null && song!.albumArtPath!.isNotEmpty)
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 46, sigmaY: 46),
                child: Opacity(
                  opacity: 0.35,
                  child: SongArtwork.fromSong(song, size: 500, borderRadius: 0, accentColor: accent),
                ),
              ),
            Container(color: Colors.black.withValues(alpha: 0.56)),

            SafeArea(
              child: Column(
                children: [
                  // Top Bar
                  AnimatedOpacity(
                    opacity: _showControls ? 1.0 : 0.2,
                    duration: const Duration(milliseconds: 280),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const FaIcon(
                              FontAwesomeIcons.chevronLeft,
                              color: Colors.white70,
                              size: 17,
                            ),
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          Expanded(
                            child: Text(
                              l10n.focusMode,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.titleMedium(color: Colors.white).copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 48),
                        ],
                      ),
                    ),
                  ),

                  // 3-Mode Studio Switcher
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ModePill(
                          label: l10n.sleepTimer.split(' ').first,
                          active: _tab == _FocusTab.sleep,
                          accent: accent,
                          onTap: () => setState(() => _tab = _FocusTab.sleep),
                        ),
                        _ModePill(
                          label: l10n.pomodoro,
                          active: _tab == _FocusTab.pomodoro,
                          accent: accent,
                          onTap: () => setState(() => _tab = _FocusTab.pomodoro),
                        ),
                        _ModePill(
                          label: l10n.breathing,
                          active: _tab == _FocusTab.breathing,
                          accent: accent,
                          onTap: () => setState(() => _tab = _FocusTab.breathing),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // Minimal Digital Clock
                  Text(
                    '$hh:$mm',
                    style: AppTextStyles.numeric(
                      fontSize: 56,
                      fontWeight: FontWeight.w300,
                      color: Colors.white,
                    ).copyWith(letterSpacing: 4),
                  ),
                  const SizedBox(height: 18),

                  // Active Mode Canvas
                  switch (_tab) {
                    _FocusTab.sleep => _buildSleepPanel(
                      context,
                      l10n,
                      accent,
                      sleepLeft,
                      sleepEnd,
                    ),
                    _FocusTab.pomodoro => _buildPomodoroPanel(
                      l10n,
                      accent,
                      completedSessions,
                    ),
                    _FocusTab.breathing => _buildBreathingPanel(l10n, accent),
                  },

                  const Spacer(),

                  // Tap-to-reveal Ambient Playback Controls
                  AnimatedOpacity(
                    opacity: _showControls ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 280),
                    child: song == null
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: Text(
                              l10n.tapForControls,
                              style: const TextStyle(color: Colors.white38, fontSize: 11.5),
                            ),
                          )
                        : Container(
                            margin: const EdgeInsets.fromLTRB(
                              AppDimensions.screenPaddingH,
                              0,
                              AppDimensions.screenPaddingH,
                              18,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              children: [
                                SongArtwork.fromSong(song, size: 42, borderRadius: 10, accentColor: accent),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.titleMedium(color: Colors.white).copyWith(
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        song.artist ?? l10n.unknownArtist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const FaIcon(FontAwesomeIcons.backwardStep, color: Colors.white70, size: 15),
                                  onPressed: () => ref.read(playerProvider.notifier).skipToPrevious(),
                                ),
                                IconButton(
                                  icon: FaIcon(
                                    isPlaying ? FontAwesomeIcons.pause : FontAwesomeIcons.play,
                                    color: Colors.white,
                                    size: 17,
                                  ),
                                  onPressed: () {
                                    if (isPlaying) {
                                      ref.read(playerProvider.notifier).pause();
                                    } else {
                                      ref.read(playerProvider.notifier).resume();
                                    }
                                  },
                                ),
                                IconButton(
                                  icon: const FaIcon(FontAwesomeIcons.forwardStep, color: Colors.white70, size: 15),
                                  onPressed: () => ref.read(playerProvider.notifier).skipToNext(),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSleepPanel(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
    Duration? sleepLeft,
    bool sleepEnd,
  ) {
    final active = sleepLeft != null || sleepEnd;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (active) ...[
          SizedBox(
            width: 156,
            height: 156,
            child: CustomPaint(
              painter: _RingPainter(
                progress: sleepEnd ? 1.0 : ((sleepLeft?.inSeconds ?? 0) / 3600).clamp(0.05, 1.0),
                color: accent,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      sleepEnd ? l10n.endOfSong : formatDuration(sleepLeft ?? Duration.zero),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.numeric(fontSize: 22, color: Colors.white),
                    ),
                    Text(l10n.left, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          ),
          icon: const FaIcon(FontAwesomeIcons.stopwatch, size: 15),
          label: Text(
            active ? l10n.editTimer : l10n.sleepTimer,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          onPressed: () => showSleepTimerDialog(context, ref),
        ),
      ],
    );
  }

  Widget _buildPomodoroPanel(AppLocalizations l10n, Color accent, int completedSessions) {
    final progress = _pomoTotalSeconds > 0 ? _pomoSecondsLeft / _pomoTotalSeconds : 0.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 182,
          height: 182,
          child: CustomPaint(
            painter: _RingPainter(
              progress: progress,
              color: _pomoIsBreak ? const Color(0xFF4FC3F7) : accent,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _pomoIsBreak ? l10n.breakPhase : l10n.focusPhase,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatDuration(Duration(seconds: _pomoSecondsLeft)),
                    style: AppTextStyles.numeric(fontSize: 32, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${l10n.sessionsDone}: $completedSessions',
                    style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              selected: _pomoTotalSeconds == 25 * 60 || _pomoTotalSeconds == 5 * 60,
              showCheckmark: false,
              selectedColor: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              side: BorderSide.none,
              label: const Text('25 / 5', style: TextStyle(color: Colors.white, fontSize: 12)),
              onSelected: (_) => _setPomodoroPreset(25, 5),
            ),
            ChoiceChip(
              selected: _pomoTotalSeconds == 50 * 60 || _pomoTotalSeconds == 10 * 60,
              showCheckmark: false,
              selectedColor: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              side: BorderSide.none,
              label: const Text('50 / 10', style: TextStyle(color: Colors.white, fontSize: 12)),
              onSelected: (_) => _setPomodoroPreset(50, 10),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              ),
              icon: FaIcon(_pomoRunning ? FontAwesomeIcons.pause : FontAwesomeIcons.play, size: 13),
              label: Text(_pomoRunning ? l10n.pause : l10n.resume),
              onPressed: _togglePomodoro,
            ),
            const SizedBox(width: 10),
            IconButton.outlined(
              style: IconButton.styleFrom(side: const BorderSide(color: Colors.white30)),
              icon: const FaIcon(FontAwesomeIcons.rotateLeft, size: 14, color: Colors.white70),
              onPressed: () {
                final s = ref.read(settingsProvider);
                _setPomodoroPreset(s.pomodoroFocusMinutes, s.pomodoroBreakMinutes);
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBreathingPanel(AppLocalizations l10n, Color accent) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _breathAnimCtrl,
          builder: (_, _) {
            final scale = 0.72 + (_breathAnimCtrl.value * 0.42);
            return SizedBox(
              width: 196,
              height: 196,
              child: Center(
                child: Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          accent.withValues(alpha: 0.72),
                          accent.withValues(alpha: 0.16),
                        ],
                      ),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _breathRunning ? _breathPrompt(l10n) : l10n.breathing,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          if (_breathRunning)
                            Text(
                              '$_breathSecLeft',
                              style: AppTextStyles.numeric(fontSize: 22, color: Colors.white),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              selected: _breathPattern == _BreathingPattern.box,
              showCheckmark: false,
              selectedColor: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              side: BorderSide.none,
              label: Text(l10n.boxBreathing, style: const TextStyle(color: Colors.white, fontSize: 12)),
              onSelected: (_) {
                _breathingTimer?.cancel();
                setState(() {
                  _breathPattern = _BreathingPattern.box;
                  _breathRunning = false;
                  _breathPhaseIndex = 0;
                });
              },
            ),
            ChoiceChip(
              selected: _breathPattern == _BreathingPattern.relax478,
              showCheckmark: false,
              selectedColor: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              side: BorderSide.none,
              label: Text(l10n.relax478, style: const TextStyle(color: Colors.white, fontSize: 12)),
              onSelected: (_) {
                _breathingTimer?.cancel();
                setState(() {
                  _breathPattern = _BreathingPattern.relax478;
                  _breathRunning = false;
                  _breathPhaseIndex = 0;
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
          icon: FaIcon(_breathRunning ? FontAwesomeIcons.pause : FontAwesomeIcons.wind, size: 13),
          label: Text(_breathRunning ? l10n.pause : l10n.play),
          onPressed: _toggleBreathing,
        ),
      ],
    );
  }
}

class _ModePill extends StatelessWidget {
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  const _ModePill({
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _RingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = (size.shortestSide / 2) - 8;

    canvas.drawCircle(
      Offset(cx, cy),
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..strokeWidth = 7
        ..style = PaintingStyle.stroke,
    );

    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = color
        ..strokeWidth = 7
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color;
}
