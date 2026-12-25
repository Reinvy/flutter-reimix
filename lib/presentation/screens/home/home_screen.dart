import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/mood_theme.dart';
import '../../../domain/entities/playlist.dart';
import '../../../domain/entities/song.dart';
import '../../providers/library_provider.dart';
import '../../providers/mood_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/playlist_provider.dart';
import '../../widgets/ambient_mood_background.dart';
import '../../widgets/glassmorphic_card.dart';
import '../../widgets/marquee_text.dart';
import '../../widgets/reimix_dialog.dart';
import '../../widgets/reimix_section_header.dart';
import '../../widgets/song_artwork.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greeting(AppLocalizations l10n) {
    final hour = DateTime.now().hour;
    if (hour < 12) return l10n.goodMorning;
    if (hour < 17) return l10n.goodAfternoon;
    return l10n.goodEvening;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final selectedMood = ref.watch(moodProvider);
    final moodColors = MoodTheme.of(selectedMood);

    return Scaffold(
      body: AmbientMoodBackground(
        mood: selectedMood,
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // ── Editorial Header ──────────────────────────────────────────
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.screenPaddingH,
                  AppDimensions.sp16,
                  AppDimensions.screenPaddingH,
                  AppDimensions.sp12,
                ),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _greeting(l10n),
                              style: AppTextStyles.headlineLarge(color: colors.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: moodColors.accent,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: moodColors.accent.withValues(alpha: 0.7),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    '${l10n.moodName(selectedMood)} • ${l10n.homeSubtitle}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.bodyMedium(color: colors.textSecondary),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _HeaderActionIcon(
                        tooltip: l10n.stats,
                        icon: FontAwesomeIcons.chartSimple,
                        onTap: () => context.push(AppRoutes.stats),
                      ),
                      const SizedBox(width: 8),
                      _HeaderActionIcon(
                        tooltip: l10n.focusMode,
                        icon: FontAwesomeIcons.spa,
                        onTap: () => context.push(AppRoutes.focusMode),
                      ),
                      const SizedBox(width: 8),
                      _HeaderActionIcon(
                        tooltip: l10n.settings,
                        icon: FontAwesomeIcons.gear,
                        onTap: () => context.push(AppRoutes.settings),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Live Now Playing Spotlight ────────────────────────────────
              const SliverToBoxAdapter(child: _SpotlightCard()),

              // ── Mood Studio Strip ─────────────────────────────────────────
              SliverToBoxAdapter(
                child: ReimixSectionHeader(title: l10n.chooseYourMood),
              ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(bottom: AppDimensions.sp16),
                  child: _MoodPillStrip(),
                ),
              ),

              // ── 2-Column Bento Quick Actions ──────────────────────────────
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
                sliver: SliverToBoxAdapter(child: _BentoQuickActions(mood: selectedMood)),
              ),

              // ── Jump Back In (Recently Played Square Cards) ───────────────
              SliverToBoxAdapter(
                child: ReimixSectionHeader(
                  title: l10n.jumpBackIn,
                  actionLabel: l10n.seeAll,
                  onAction: () => context.go('/playlists/smart/recently_played'),
                ),
              ),
              const SliverToBoxAdapter(child: _JumpBackInRow()),

              // ── Quick Picks (2-Column Compact Track Cards) ────────────────
              SliverToBoxAdapter(
                child: ReimixSectionHeader(
                  title: l10n.yourFavorites,
                  actionLabel: l10n.seeAll,
                  onAction: () => context.go('/playlists/smart/favorites'),
                ),
              ),
              const SliverToBoxAdapter(child: _FavoritesQuickPicks()),

              // ── Smart & User Playlists ────────────────────────────────────
              SliverToBoxAdapter(
                child: ReimixSectionHeader(
                  title: l10n.yourPlaylists,
                  actionLabel: l10n.seeAll,
                  onAction: () => context.go(AppRoutes.playlists),
                ),
              ),
              const SliverToBoxAdapter(child: _HomePlaylistsRow()),

              // ── Added This Week ───────────────────────────────────────────
              const SliverToBoxAdapter(child: _AddedThisWeekSection()),

              // ── Rediscover (Never Played) ─────────────────────────────────
              const SliverToBoxAdapter(child: _RediscoverSection()),

              const SliverToBoxAdapter(child: SizedBox(height: 190)),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderActionIcon extends StatelessWidget {
  final String tooltip;
  final FaIconData icon;
  final VoidCallback onTap;

  const _HeaderActionIcon({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = ReimixThemeColors.of(context);
    return Tooltip(
      message: tooltip,
      child: GlassmorphicCard(
        width: 40,
        height: 40,
        borderRadius: 14,
        enableBlur: false,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Center(child: FaIcon(icon, size: 15, color: colors.textPrimary)),
        ),
      ),
    );
  }
}

// ── Spotlight Card (granular select) ─────────────────────────────────────────

class _SpotlightCard extends ConsumerWidget {
  const _SpotlightCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(playerProvider.select((s) => s.currentSong));
    if (song == null) return const SizedBox.shrink();

    final isPlaying = ref.watch(playerProvider.select((s) => s.isPlaying));
    final colors = ReimixThemeColors.of(context);
    final l10n = context.l10n;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.screenPaddingH,
        AppDimensions.sp4,
        AppDimensions.screenPaddingH,
        AppDimensions.sp8,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: colors.cardShadow, blurRadius: 22, offset: const Offset(0, 8)),
          ],
        ),
        child: GlassmorphicCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(14),
          child: InkWell(
            onTap: () => context.push(AppRoutes.nowPlaying),
            borderRadius: BorderRadius.circular(20),
            child: Row(
              children: [
                SongArtwork.fromSong(song, size: 70, borderRadius: 18, accentColor: colors.accent),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.nowPlayingBadge,
                          style: AppTextStyles.labelSmall(color: colors.accent).copyWith(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      MarqueeText(
                        song.title,
                        style: AppTextStyles.titleMedium(color: colors.textPrimary).copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        song.artist ?? l10n.unknownArtist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: colors.accent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      if (isPlaying) {
                        ref.read(playerProvider.notifier).pause();
                      } else {
                        ref.read(playerProvider.notifier).resume();
                      }
                    },
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: FaIcon(
                          isPlaying ? FontAwesomeIcons.pause : FontAwesomeIcons.play,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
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

// ── Mood Pill Strip ──────────────────────────────────────────────────────────

class _MoodPillStrip extends ConsumerWidget {
  const _MoodPillStrip();

  static const _moodIcons = {
    MoodType.calm: FontAwesomeIcons.mugHot,
    MoodType.sad: FontAwesomeIcons.cloudRain,
    MoodType.energetic: FontAwesomeIcons.bolt,
    MoodType.night: FontAwesomeIcons.moon,
    MoodType.focus: FontAwesomeIcons.brain,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final selected = ref.watch(moodProvider);
    final colors = ReimixThemeColors.of(context);

    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
        itemCount: MoodType.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final mood = MoodType.values[i];
          final moodColors = MoodTheme.of(mood);
          final isSelected = selected == mood;

          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              ref.read(moodProvider.notifier).setMood(mood);
            },
            child: AnimatedScale(
              duration: const Duration(milliseconds: 200),
              scale: isSelected ? 1.04 : 1.0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                width: 122,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  gradient: isSelected ? moodColors.primaryGradient : null,
                  color: isSelected ? null : colors.glassFill,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: isSelected ? Colors.transparent : colors.glassBorder,
                    width: 1,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: moodColors.accent.withValues(alpha: 0.36),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ]
                      : [],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.24)
                            : moodColors.accent.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: FaIcon(
                          _moodIcons[mood],
                          size: 15,
                          color: isSelected ? Colors.white : moodColors.accent,
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.moodName(mood),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.titleMedium(
                            color: isSelected ? Colors.white : colors.textPrimary,
                          ).copyWith(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        Text(
                          l10n.moodSubtitle(mood),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelSmall(
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.85)
                                : colors.textSecondary,
                          ).copyWith(fontSize: 10.5),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── 2-Column Bento Quick Actions ─────────────────────────────────────────────

class _BentoQuickActions extends ConsumerWidget {
  final MoodType mood;
  const _BentoQuickActions({required this.mood});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final moodColors = MoodTheme.of(mood);
    final colors = ReimixThemeColors.of(context);
    final tagged = ref.watch(moodSongsProvider(mood)).value ?? const <Song>[];
    final allSongs = ref.watch(libraryProvider).value ?? const <Song>[];
    final mixPool = tagged.isNotEmpty ? tagged : allSongs;

    return Row(
      children: [
        Expanded(
          child: _BentoCard(
            title: l10n.moodMixTitle(mood),
            subtitle: l10n.songsCount(mixPool.length),
            icon: FontAwesomeIcons.wandMagicSparkles,
            gradient: moodColors.primaryGradient,
            onTap: () {
              if (mixPool.isEmpty) return;
              final shuffled = List<Song>.from(mixPool)..shuffle();
              ref.read(playerProvider.notifier).play(shuffled.first, queue: shuffled, index: 0);
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _BentoCard(
            title: l10n.quickShuffle,
            subtitle: l10n.quickShuffleSub,
            icon: FontAwesomeIcons.shuffle,
            fillColor: colors.glassFill,
            borderColor: colors.glassBorder,
            textColor: colors.textPrimary,
            subtextColor: colors.textSecondary,
            iconColor: colors.accent,
            onTap: () {
              if (allSongs.isEmpty) return;
              final shuffled = List<Song>.from(allSongs)..shuffle();
              ref.read(playerProvider.notifier).play(shuffled.first, queue: shuffled, index: 0);
            },
          ),
        ),
      ],
    );
  }
}

class _BentoCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final FaIconData icon;
  final Gradient? gradient;
  final Color? fillColor;
  final Color? borderColor;
  final Color textColor;
  final Color subtextColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _BentoCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.gradient,
    this.fillColor,
    this.borderColor,
    this.textColor = Colors.white,
    this.subtextColor = Colors.white70,
    this.iconColor = Colors.white,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 82,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: gradient,
            color: fillColor,
            borderRadius: BorderRadius.circular(20),
            border: borderColor != null ? Border.all(color: borderColor!, width: 1) : null,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: gradient != null
                      ? Colors.white.withValues(alpha: 0.22)
                      : iconColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Center(child: FaIcon(icon, size: 16, color: iconColor)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium(color: textColor).copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSmall(color: subtextColor).copyWith(fontSize: 11),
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

// ── Jump Back In (Square Art Cards) ──────────────────────────────────────────

class _JumpBackInRow extends ConsumerWidget {
  const _JumpBackInRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final recentAsync = ref.watch(recentlyPlayedProvider);

    return recentAsync.when(
      loading: () => const _SquareRowSkeleton(),
      error: (_, _) => const SizedBox.shrink(),
      data: (songs) {
        if (songs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
            child: Text(
              l10n.noSongsPlayedYet,
              style: AppTextStyles.bodyMedium(color: colors.textSecondary),
            ),
          );
        }
        return _SquareSongsCarousel(songs: songs);
      },
    );
  }
}

class _FavoritesQuickPicks extends ConsumerWidget {
  const _FavoritesQuickPicks();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final favAsync = ref.watch(favoritesProvider);

    return favAsync.when(
      loading: () => const SizedBox(height: 68),
      error: (_, _) => const SizedBox.shrink(),
      data: (songs) {
        if (songs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
            child: Text(
              l10n.noFavorites,
              style: AppTextStyles.bodyMedium(color: colors.textSecondary),
            ),
          );
        }
        return _CompactTrackGridCarousel(songs: songs);
      },
    );
  }
}

class _AddedThisWeekSection extends ConsumerWidget {
  const _AddedThisWeekSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(addedThisWeekProvider).value ?? const <Song>[];
    if (songs.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReimixSectionHeader(
          title: context.l10n.addedThisWeek,
          actionLabel: context.l10n.seeAll,
          onAction: () => context.go('/playlists/smart/added_this_week'),
        ),
        _SquareSongsCarousel(songs: songs.take(12).toList()),
      ],
    );
  }
}

class _RediscoverSection extends ConsumerWidget {
  const _RediscoverSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(neverPlayedProvider).value ?? const <Song>[];
    if (songs.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReimixSectionHeader(
          title: context.l10n.rediscover,
          actionLabel: context.l10n.seeAll,
          onAction: () => context.go('/playlists/smart/never_played'),
        ),
        _CompactTrackGridCarousel(songs: songs.take(12).toList()),
      ],
    );
  }
}

class _SquareSongsCarousel extends ConsumerWidget {
  final List<Song> songs;
  const _SquareSongsCarousel({required this.songs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ReimixThemeColors.of(context);
    final l10n = context.l10n;
    final currentSongId = ref.watch(playerProvider.select((s) => s.currentSong?.id));

    return SizedBox(
      height: 178,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
        itemCount: songs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final song = songs[i];
          final playing = currentSongId == song.id;
          return SizedBox(
            width: 132,
            child: GestureDetector(
              onTap: () => ref.read(playerProvider.notifier).play(song, queue: songs, index: i),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SongArtwork.fromSong(
                    song,
                    size: 132,
                    borderRadius: 18,
                    isPlaying: playing,
                    accentColor: colors.accent,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleMedium(
                      color: playing ? colors.accent : colors.textPrimary,
                    ).copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    song.artist ?? l10n.unknownArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSmall(color: colors.textSecondary).copyWith(
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CompactTrackGridCarousel extends ConsumerWidget {
  final List<Song> songs;
  const _CompactTrackGridCarousel({required this.songs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ReimixThemeColors.of(context);
    final l10n = context.l10n;
    final currentSongId = ref.watch(playerProvider.select((s) => s.currentSong?.id));

    return SizedBox(
      height: 146,
      child: GridView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.28,
        ),
        itemCount: songs.length,
        itemBuilder: (context, i) {
          final song = songs[i];
          final playing = currentSongId == song.id;
          return GlassmorphicCard(
            borderRadius: 14,
            enableBlur: false,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: InkWell(
              onTap: () => ref.read(playerProvider.notifier).play(song, queue: songs, index: i),
              borderRadius: BorderRadius.circular(12),
              child: Row(
                children: [
                  SongArtwork.fromSong(
                    song,
                    size: 50,
                    borderRadius: 10,
                    isPlaying: playing,
                    accentColor: colors.accent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.titleMedium(
                            color: playing ? colors.accent : colors.textPrimary,
                          ).copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          song.artist ?? l10n.unknownArtist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelSmall(color: colors.textSecondary).copyWith(
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HomePlaylistsRow extends ConsumerWidget {
  const _HomePlaylistsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final userPlaylists = (ref.watch(playlistProvider).value ?? const <Playlist>[])
        .where((p) => !p.isSmartPlaylist)
        .toList();
    final recentCount = ref.watch(recentlyPlayedProvider).value?.length ?? 0;
    final favCount = ref.watch(allFavoritesProvider).value?.length ?? 0;
    final mostCount = ref.watch(mostPlayedProvider).value?.length ?? 0;

    final smartCards = [
      (
        title: l10n.recentlyPlayed,
        count: recentCount,
        icon: FontAwesomeIcons.clockRotateLeft,
        colors: const [Color(0xFF00B4DB), Color(0xFF0083B0)],
        route: '/playlists/smart/recently_played',
      ),
      (
        title: l10n.mostPlayed,
        count: mostCount,
        icon: FontAwesomeIcons.chartLine,
        colors: const [Color(0xFF7F00FF), Color(0xFFE100FF)],
        route: '/playlists/smart/most_played',
      ),
      (
        title: l10n.yourFavorites,
        count: favCount,
        icon: FontAwesomeIcons.solidHeart,
        colors: const [Color(0xFFFF416C), Color(0xFFFF4B2B)],
        route: '/playlists/smart/favorites',
      ),
    ];

    final totalCount = 1 + smartCards.length + userPlaylists.length;

    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
        itemCount: totalCount,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          if (i == 0) {
            return GestureDetector(
              onTap: () => _showQuickCreatePlaylist(context, ref),
              child: Container(
                width: 98,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.accent.withValues(alpha: 0.35), width: 1),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FaIcon(FontAwesomeIcons.plus, color: colors.accent, size: 22),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        l10n.newPlaylist,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: AppTextStyles.labelSmall(color: colors.accent).copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          if (i <= smartCards.length) {
            final card = smartCards[i - 1];
            return GestureDetector(
              onTap: () => context.go(card.route),
              child: Container(
                width: 140,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: card.colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        FaIcon(card.icon, color: Colors.white, size: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${card.count}',
                            style: AppTextStyles.numeric(fontSize: 10, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      card.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium(color: Colors.white).copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final pl = userPlaylists[i - 1 - smartCards.length];
          return GestureDetector(
            onTap: () => context.go('/playlists/detail/${pl.id}'),
            child: GlassmorphicCard(
              width: 136,
              borderRadius: 20,
              enableBlur: false,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SongArtwork(
                        artPath: pl.coverImagePath ?? pl.songs.firstOrNull?.albumArtPath,
                        mediaStoreId: pl.songs.firstOrNull?.mediaStoreId,
                        size: 36,
                        borderRadius: 10,
                        fallbackIcon: FontAwesomeIcons.listUl,
                      ),
                      Text(
                        '${pl.songs.length}',
                        style: AppTextStyles.numeric(fontSize: 11, color: colors.textSecondary),
                      ),
                    ],
                  ),
                  Text(
                    pl.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleMedium(color: colors.textPrimary).copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showQuickCreatePlaylist(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.createPlaylist,
        icon: FontAwesomeIcons.folderPlus,
        body: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(
            hintText: l10n.playlistNameHint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(l10n.create),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty) return;
    await ref.read(playlistProvider.notifier).create(name);
  }
}

class _SquareRowSkeleton extends StatelessWidget {
  const _SquareRowSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = ReimixThemeColors.of(context);
    return SizedBox(
      height: 156,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
        itemCount: 3,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, _) => Container(
          width: 132,
          decoration: BoxDecoration(
            color: colors.shimmerBase,
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }
}
