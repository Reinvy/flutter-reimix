import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../providers/player_provider.dart';
import 'glassmorphic_card.dart';
import 'marquee_text.dart';
import 'song_artwork.dart';

/// Morphing floating MiniPlayer above the bottom nav bar.
///
/// Uses granular Riverpod `select()` so playback position updates only rebuild
/// the thin glowing progress track at the bottom.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(playerProvider.select((s) => s.currentSong));
    if (song == null) return const SizedBox.shrink();

    final isPlaying = ref.watch(playerProvider.select((s) => s.isPlaying));
    final isLoading = ref.watch(playerProvider.select((s) => s.isLoading));
    final colors = ReimixThemeColors.of(context);
    final l10n = context.l10n;

    return RepaintBoundary(
      child: GestureDetector(
        onTap: () => context.push(AppRoutes.nowPlaying),
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v < -300) {
            ref.read(playerProvider.notifier).skipToNext();
          } else if (v > 300) {
            ref.read(playerProvider.notifier).skipToPrevious();
          }
        },
        child: Container(
          height: 68,
          margin: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: colors.cardShadow,
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: GlassmorphicCard(
            borderRadius: 22,
            blurSigma: 16,
            padding: EdgeInsets.zero,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      SongArtwork.fromSong(
                        song,
                        size: 46,
                        borderRadius: 13,
                        accentColor: colors.accent,
                        heroTag: 'now_playing_art',
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            MarqueeText(
                              song.title,
                              style: AppTextStyles.titleMedium(color: colors.textPrimary).copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              song.artist ?? l10n.unknownArtist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSmall(color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (isLoading)
                        SizedBox(
                          width: 38,
                          height: 38,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.accent,
                            ),
                          ),
                        )
                      else
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: colors.accent,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: FaIcon(
                              isPlaying ? FontAwesomeIcons.pause : FontAwesomeIcons.play,
                              size: 14,
                              color: Colors.white,
                            ),
                            onPressed: () {
                              if (isPlaying) {
                                ref.read(playerProvider.notifier).pause();
                              } else {
                                ref.read(playerProvider.notifier).resume();
                              }
                            },
                          ),
                        ),
                      IconButton(
                        icon: FaIcon(
                          FontAwesomeIcons.forwardStep,
                          size: 15,
                          color: colors.textPrimary,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        onPressed: () => ref.read(playerProvider.notifier).skipToNext(),
                      ),
                      IconButton(
                        icon: FaIcon(
                          FontAwesomeIcons.xmark,
                          size: 13,
                          color: colors.textSecondary,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        onPressed: () => ref.read(playerProvider.notifier).stop(),
                      ),
                    ],
                  ),
                ),
                // Thin glowing progress track
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 0,
                  child: _MiniProgressBar(totalMs: song.durationMs),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniProgressBar extends ConsumerWidget {
  final int totalMs;
  const _MiniProgressBar({required this.totalMs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(playerProvider.select((s) => s.position));
    final colors = ReimixThemeColors.of(context);
    final progress = totalMs > 0 ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0;

    return Container(
      height: 2.8,
      decoration: BoxDecoration(
        color: colors.divider.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(2),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: progress,
        child: Container(
          decoration: BoxDecoration(
            color: colors.accent,
            borderRadius: BorderRadius.circular(2),
            boxShadow: [
              BoxShadow(
                color: colors.accent.withValues(alpha: 0.6),
                blurRadius: 6,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
