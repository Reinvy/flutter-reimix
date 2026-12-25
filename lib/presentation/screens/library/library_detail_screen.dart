import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/song.dart';
import '../../providers/library_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/playlist_picker_sheet.dart';
import '../../widgets/reimix_empty_state.dart';
import '../../widgets/reimix_snackbar.dart';
import '../../widgets/song_artwork.dart';
import '../../widgets/song_list_tile.dart';

/// Reactive detail screen for an album, artist, or folder derived live from [libraryProvider].
class LibraryDetailScreen extends ConsumerWidget {
  final String title;
  final String type; // 'album' | 'artist' | 'folder'
  final String? subtitle;

  const LibraryDetailScreen({
    super.key,
    required this.title,
    required this.type,
    this.subtitle,
  });

  List<Song> _resolveSongs(List<Song> allSongs) {
    return switch (type) {
      'album' => allSongs
          .where(
            (s) =>
                !s.isOnline &&
                ((s.album?.trim().isNotEmpty ?? false) ? s.album!.trim() : 'Unknown Album') ==
                    title,
          )
          .toList(),
      'artist' => allSongs
          .where(
            (s) =>
                !s.isOnline &&
                ((s.artist?.trim().isNotEmpty ?? false) ? s.artist!.trim() : 'Unknown Artist') ==
                    title,
          )
          .toList(),
      'folder' => allSongs
          .where((s) => !s.isOnline && File(s.filePath).parent.path == title)
          .toList(),
      _ => const <Song>[],
    };
  }

  String get _displayTitle =>
      type == 'folder' ? title.split(Platform.pathSeparator).last : title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = Theme.of(context).scaffoldBackgroundColor;
    final allSongs = ref.watch(libraryProvider).value ?? const <Song>[];
    final songs = _resolveSongs(allSongs);
    final currentSongId = ref.watch(playerProvider.select((s) => s.currentSong?.id));
    final firstSong = songs.firstOrNull;
    final fallbackIcon = switch (type) {
      'album' => FontAwesomeIcons.compactDisc,
      'artist' => FontAwesomeIcons.user,
      'folder' => FontAwesomeIcons.folderOpen,
      _ => FontAwesomeIcons.music,
    };

    return Scaffold(
      backgroundColor: bgColor,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            backgroundColor: bgColor,
            leading: IconButton(
              icon: FaIcon(FontAwesomeIcons.chevronLeft, size: 17, color: colors.textPrimary),
              onPressed: () => context.pop(),
            ),
            actions: [
              if (songs.isNotEmpty)
                IconButton(
                  tooltip: l10n.addToPlaylist,
                  icon: FaIcon(FontAwesomeIcons.circlePlus, size: 17, color: colors.textPrimary),
                  onPressed: () => showPlaylistPickerSheet(context, songs: songs),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                _displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.titleMedium(color: colors.textPrimary).copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (firstSong != null)
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: SongArtwork.fromSong(
                        firstSong,
                        size: 300,
                        borderRadius: 0,
                        accentColor: colors.accent,
                      ),
                    ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          bgColor.withValues(alpha: isDark ? 0.45 : 0.35),
                          bgColor.withValues(alpha: 0.88),
                          bgColor,
                        ],
                        stops: const [0.0, 0.72, 1.0],
                      ),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 16),
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(type == 'artist' ? 70 : 22),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: SongArtwork(
                            artPath: firstSong?.albumArtPath,
                            mediaStoreId: firstSong?.mediaStoreId,
                            size: 132,
                            borderRadius: 22,
                            isCircular: type == 'artist',
                            fallbackIcon: fallbackIcon,
                            accentColor: colors.accent,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          subtitle ?? l10n.songsCount(songs.length),
                          style: AppTextStyles.bodySmall(color: colors.textSecondary).copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (songs.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.screenPaddingH,
                  12,
                  AppDimensions.screenPaddingH,
                  10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => ref.read(playerProvider.notifier).play(
                          songs.first,
                          queue: songs,
                          index: 0,
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        icon: const FaIcon(FontAwesomeIcons.play, size: 12),
                        label: Text(l10n.playAll, style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final shuffled = List<Song>.from(songs)..shuffle();
                          ref.read(playerProvider.notifier).play(
                            shuffled.first,
                            queue: shuffled,
                            index: 0,
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.accent,
                          side: BorderSide(color: colors.accent.withValues(alpha: 0.5)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        icon: const FaIcon(FontAwesomeIcons.shuffle, size: 12),
                        label: Text(l10n.shuffle, style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: l10n.addToQueue,
                      style: IconButton.styleFrom(
                        side: BorderSide(color: colors.glassBorder),
                      ),
                      icon: FaIcon(FontAwesomeIcons.listUl, size: 14, color: colors.textPrimary),
                      onPressed: () async {
                        await ref.read(playerProvider.notifier).addAllToQueue(songs);
                        if (!context.mounted) return;
                        showReimixSnackBar(context, l10n.addedToQueue);
                      },
                    ),
                  ],
                ),
              ),
            ),

          if (songs.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: ReimixEmptyState(icon: fallbackIcon, title: l10n.noMusicFound),
            )
          else
            SliverList.builder(
              itemCount: songs.length,
              itemBuilder: (context, i) {
                final song = songs[i];
                return SongListTile(
                  song: song,
                  isPlaying: currentSongId == song.id,
                  onTap: () => ref.read(playerProvider.notifier).play(
                    song,
                    queue: songs,
                    index: i,
                  ),
                );
              },
            ),

          SliverToBoxAdapter(child: SizedBox(height: currentSongId != null ? 186 : 112)),
        ],
      ),
    );
  }
}
