import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/utils/duration_formatter.dart';
import '../../../../domain/entities/song.dart';
import '../../../providers/player_provider.dart';
import '../../../widgets/marquee_text.dart';
import '../../../widgets/mood_tag_sheet.dart';
import '../../../widgets/reimix_bottom_sheet.dart';
import '../../../widgets/reimix_snackbar.dart';
import 'queue_sheet.dart';
import 'sleep_timer_dialog.dart';
import 'waveform_seekbar.dart';

/// Studio controls panel for [NowPlayingScreen] with Marquee title,
/// bitrate/source badge, Mood Tag quick button, WaveformSeekbar + A-B loop,
/// clear Repeat One badge, Speed/Pitch popover, Sleep Timer, Queue badge, and Share.
class NowPlayingControls extends ConsumerStatefulWidget {
  final Song song;
  final Color accentColor;

  const NowPlayingControls({
    super.key,
    required this.song,
    required this.accentColor,
  });

  @override
  ConsumerState<NowPlayingControls> createState() => _NowPlayingControlsState();
}

class _NowPlayingControlsState extends ConsumerState<NowPlayingControls>
    with SingleTickerProviderStateMixin {
  late final AnimationController _heartCtrl;

  @override
  void initState() {
    super.initState();
    _heartCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 360));
  }

  @override
  void dispose() {
    _heartCtrl.dispose();
    super.dispose();
  }

  String _sourceBadge(AppLocalizations l10n, Song song, int? bitrate) {
    if (!song.isOnline) return l10n.localAudio;
    if (bitrate == -1) return l10n.cached;
    if (bitrate != null && bitrate > 0) return '${(bitrate / 1000).round()} kbps';
    return l10n.streaming;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(playerProvider);
    final notifier = ref.read(playerProvider.notifier);
    final song = widget.song;
    final accent = widget.accentColor;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.34),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14), width: 0.9),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Title, Artist, Source Pill, Mood Tag & Favorite
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MarqueeText(
                        song.title,
                        style: AppTextStyles.titleLarge(color: Colors.white).copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 19,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              song.artist ?? l10n.unknownArtist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodyMedium(color: Colors.white70),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _sourceBadge(l10n, song, state.currentBitrate),
                              style: AppTextStyles.numeric(fontSize: 9.5, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.moodTags,
                  icon: FaIcon(
                    FontAwesomeIcons.tags,
                    size: 16,
                    color: song.moodTags.isNotEmpty ? accent : Colors.white70,
                  ),
                  onPressed: () => showMoodTagSheet(context, songs: [song]),
                ),
                AnimatedBuilder(
                  animation: _heartCtrl,
                  builder: (_, child) => Transform.scale(
                    scale: 1.0 + _heartCtrl.value * 0.28,
                    child: child,
                  ),
                  child: IconButton(
                    icon: FaIcon(
                      song.isFavorite ? FontAwesomeIcons.solidHeart : FontAwesomeIcons.heart,
                      color: song.isFavorite ? accent : Colors.white70,
                      size: 20,
                    ),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      _heartCtrl.forward(from: 0).then((_) {
                        if (mounted) _heartCtrl.reverse();
                      });
                      notifier.toggleFavorite(song);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Interactive Waveform Seekbar + A-B Markers
            WaveformSeekbar(
              songSeed: song.id ^ song.title.hashCode,
              position: state.position,
              duration: state.effectiveDuration,
              loopPointA: state.loopPointA,
              loopPointB: state.loopPointB,
              activeColor: accent,
              onSeek: notifier.seek,
            ),
            const SizedBox(height: 10),

            // Transport Controls
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  tooltip: l10n.shuffle,
                  icon: FaIcon(
                    FontAwesomeIcons.shuffle,
                    size: 17,
                    color: state.shuffleMode == ShuffleMode.on ? accent : Colors.white70,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    notifier.toggleShuffle();
                  },
                ),
                IconButton(
                  icon: const FaIcon(FontAwesomeIcons.backwardStep, size: 22, color: Colors.white),
                  onPressed: notifier.skipToPrevious,
                ),
                Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 6,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      if (state.isPlaying) {
                        notifier.pause();
                      } else {
                        notifier.resume();
                      }
                    },
                    child: SizedBox(
                      width: 62,
                      height: 62,
                      child: state.isLoading
                          ? Padding(
                              padding: const EdgeInsets.all(18),
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
                            )
                          : Center(
                              child: FaIcon(
                                state.isPlaying ? FontAwesomeIcons.pause : FontAwesomeIcons.play,
                                color: accent,
                                size: 23,
                              ),
                            ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const FaIcon(FontAwesomeIcons.forwardStep, size: 22, color: Colors.white),
                  onPressed: notifier.skipToNext,
                ),
                IconButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    notifier.cycleRepeatMode();
                  },
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      FaIcon(
                        FontAwesomeIcons.repeat,
                        size: 17,
                        color: state.repeatMode != RepeatMode.off ? accent : Colors.white70,
                      ),
                      if (state.repeatMode == RepeatMode.one)
                        Positioned(
                          right: -6,
                          top: -6,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                            child: const Center(
                              child: Text(
                                '1',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Bottom Utility Dock
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _DockButton(
                  icon: FontAwesomeIcons.arrowsLeftRightToLine,
                  label: state.hasAbLoop
                      ? 'A-B'
                      : (state.loopPointA != null ? 'A→?' : 'A-B'),
                  active: state.loopPointA != null,
                  accent: accent,
                  onTap: () {
                    if (state.loopPointA == null) {
                      notifier.setLoopPointA();
                      showReimixSnackBar(context, '${l10n.setPointA}: ${formatDuration(state.position)}');
                    } else if (state.loopPointB == null) {
                      notifier.setLoopPointB();
                      if (state.position > state.loopPointA!) {
                        showReimixSnackBar(
                          context,
                          '${l10n.setPointB}: ${formatDuration(state.position)}',
                        );
                      }
                    } else {
                      notifier.clearAbLoop();
                      showReimixSnackBar(context, l10n.clearLoop);
                    }
                  },
                ),
                _DockButton(
                  icon: FontAwesomeIcons.gaugeHigh,
                  label: '${state.speed.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '')}x',
                  active: state.speed != 1.0 || state.pitch != 1.0,
                  accent: accent,
                  onTap: () => _showSpeedPitchSheet(context),
                ),
                _DockButton(
                  icon: FontAwesomeIcons.stopwatch,
                  label: state.sleepTimeLeft != null
                      ? formatDuration(state.sleepTimeLeft!)
                      : (state.sleepAtEndOfSong ? 'End' : l10n.sleepTimer.split(' ').first),
                  active: state.sleepTimeLeft != null || state.sleepAtEndOfSong,
                  accent: accent,
                  onTap: () => showSleepTimerDialog(context, ref),
                ),
                _DockButton(
                  icon: FontAwesomeIcons.listUl,
                  label: '${state.queue.length}',
                  active: false,
                  accent: accent,
                  onTap: () => showQueueSheet(context),
                ),
                _DockButton(
                  icon: FontAwesomeIcons.shareNodes,
                  label: l10n.share,
                  active: false,
                  accent: accent,
                  onTap: () async {
                    try {
                      final text = song.isOnline
                          ? '${song.title} — https://youtu.be/${song.youtubeVideoId}'
                          : '${song.title}${song.artist != null ? ' — ${song.artist}' : ''}';
                      await SharePlus.instance.share(ShareParams(text: text));
                    } catch (_) {}
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showSpeedPitchSheet(BuildContext context) {
    showReimixBottomSheet<void>(
      context: context,
      builder: (_) => Consumer(
        builder: (ctx, sheetRef, _) {
          final l10n = ctx.l10n;
          final speed = sheetRef.watch(playerProvider.select((s) => s.speed));
          final pitch = sheetRef.watch(playerProvider.select((s) => s.pitch));
          final notifier = sheetRef.read(playerProvider.notifier);

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${l10n.speed}: ${speed.toStringAsFixed(2)}x', style: AppTextStyles.titleMedium()),
                    TextButton(
                      onPressed: () {
                        notifier.setSpeed(1.0);
                        notifier.setPitch(1.0);
                      },
                      child: Text(l10n.reset),
                    ),
                  ],
                ),
                Slider(
                  value: speed,
                  min: 0.5,
                  max: 2.0,
                  divisions: 15,
                  onChanged: notifier.setSpeed,
                ),
                const SizedBox(height: 8),
                Text('${l10n.pitch}: ${pitch.toStringAsFixed(2)}x', style: AppTextStyles.titleMedium()),
                Slider(
                  value: pitch,
                  min: 0.5,
                  max: 2.0,
                  divisions: 15,
                  onChanged: notifier.setPitch,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  final FaIconData icon;
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  const _DockButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = active ? accent : Colors.white70;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(icon, size: 15, color: fg),
            const SizedBox(height: 3),
            Text(
              label,
              style: AppTextStyles.numeric(fontSize: 9.5, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}
