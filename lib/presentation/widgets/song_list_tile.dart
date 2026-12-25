import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/mood_theme.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/song.dart';
import '../providers/player_provider.dart';
import 'mood_tag_sheet.dart';
import 'playlist_picker_sheet.dart';
import 'reimix_bottom_sheet.dart';
import 'reimix_dialog.dart';
import 'reimix_snackbar.dart';
import 'song_artwork.dart';
import 'song_info_sheet.dart';

/// Opens the contextual action bottom sheet for [song].
void showSongContextSheet(
  BuildContext context, {
  required Song song,
  VoidCallback? onRemoveFromPlaylist,
}) {
  showReimixBottomSheet<void>(
    context: context,
    builder: (_) => _SongContextSheet(
      song: song,
      parentContext: context,
      onRemoveFromPlaylist: onRemoveFromPlaylist,
    ),
  );
}

/// Polished song list tile with artwork, mood tag dots, compact mode,
/// multi-select batch mode, and a fully functional context menu.
class SongListTile extends ConsumerWidget {
  final Song song;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onRemoveFromPlaylist;
  final bool isPlaying;
  final bool isCompact;
  final bool isSelectable;
  final bool isSelected;
  final Widget? trailing;

  const SongListTile({
    super.key,
    required this.song,
    this.onTap,
    this.onLongPress,
    this.onRemoveFromPlaylist,
    this.isPlaying = false,
    this.isCompact = false,
    this.isSelectable = false,
    this.isSelected = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final artSize = isCompact ? 42.0 : AppDimensions.albumArtListSize;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress ?? () => _showContextSheet(context, ref),
      borderRadius: BorderRadius.circular(AppDimensions.sp12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.screenPaddingH,
          vertical: isCompact ? 6 : 8,
        ),
        color: isSelected
            ? colors.accent.withValues(alpha: 0.14)
            : (isPlaying ? colors.accent.withValues(alpha: 0.08) : Colors.transparent),
        child: Row(
          children: [
            if (isSelectable) ...[
              Container(
                width: 24,
                height: 24,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? colors.accent : Colors.transparent,
                  border: Border.all(
                    color: isSelected ? colors.accent : colors.textSecondary.withValues(alpha: 0.5),
                    width: 1.8,
                  ),
                ),
                child: isSelected
                    ? const Center(
                        child: FaIcon(FontAwesomeIcons.check, size: 11, color: Colors.white),
                      )
                    : null,
              ),
            ],
            SongArtwork.fromSong(
              song,
              size: artSize,
              borderRadius: isCompact ? 10 : AppDimensions.radiusAlbumArtList,
              isPlaying: isPlaying,
              accentColor: colors.accent,
            ),
            const SizedBox(width: AppDimensions.sp12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleMedium(
                      color: isPlaying ? colors.accent : colors.textPrimary,
                    ).copyWith(fontWeight: isPlaying ? FontWeight.w800 : FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (song.isOnline) ...[
                        FaIcon(FontAwesomeIcons.earthAmericas, size: 10, color: colors.accent),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          song.artist ?? l10n.unknownArtist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall(color: colors.textSecondary),
                        ),
                      ),
                      if (song.moodTags.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        ...song.moodTags.take(3).map(
                          (m) => Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(right: 3),
                            decoration: BoxDecoration(
                              color: MoodTheme.of(m).accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppDimensions.sp8),
            Text(
              formatDuration(Duration(milliseconds: song.durationMs)),
              style: AppTextStyles.numeric(fontSize: 11.5, color: colors.textSecondary),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 4),
              trailing!,
            ] else if (!isSelectable) ...[
              const SizedBox(width: 2),
              IconButton(
                icon: FaIcon(
                  FontAwesomeIcons.ellipsisVertical,
                  size: 15,
                  color: colors.textSecondary,
                ),
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => _showContextSheet(context, ref),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showContextSheet(BuildContext context, WidgetRef ref) {
    showSongContextSheet(
      context,
      song: song,
      onRemoveFromPlaylist: onRemoveFromPlaylist,
    );
  }
}

class _SongContextSheet extends ConsumerWidget {
  final Song song;
  final BuildContext parentContext;
  final VoidCallback? onRemoveFromPlaylist;

  const _SongContextSheet({
    required this.song,
    required this.parentContext,
    this.onRemoveFromPlaylist,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.screenPaddingH,
        AppDimensions.sp8,
        AppDimensions.screenPaddingH,
        AppDimensions.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              SongArtwork.fromSong(song, size: 52, borderRadius: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium(color: colors.textPrimary).copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      song.artist ?? l10n.unknownArtist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: FaIcon(
                  song.isFavorite ? FontAwesomeIcons.solidHeart : FontAwesomeIcons.heart,
                  color: song.isFavorite ? colors.accent : colors.textSecondary,
                  size: 18,
                ),
                onPressed: () async {
                  Navigator.pop(context);
                  await ref.read(playerProvider.notifier).toggleFavorite(song);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 8),
          ReimixDialogMenuItem(
            icon: FontAwesomeIcons.circlePlay,
            label: l10n.play,
            onTap: () {
              Navigator.pop(context);
              ref.read(playerProvider.notifier).play(song);
            },
          ),
          ReimixDialogMenuItem(
            icon: FontAwesomeIcons.forwardStep,
            label: l10n.playNext,
            onTap: () async {
              Navigator.pop(context);
              await ref.read(playerProvider.notifier).playNext(song);
              if (parentContext.mounted) {
                showReimixSnackBar(parentContext, parentContext.l10n.addedToPlayNext);
              }
            },
          ),
          ReimixDialogMenuItem(
            icon: FontAwesomeIcons.listUl,
            label: l10n.addToQueue,
            onTap: () async {
              Navigator.pop(context);
              await ref.read(playerProvider.notifier).addToQueue(song);
              if (parentContext.mounted) {
                showReimixSnackBar(parentContext, parentContext.l10n.addedToQueue);
              }
            },
          ),
          ReimixDialogMenuItem(
            icon: FontAwesomeIcons.circlePlus,
            label: l10n.addToPlaylist,
            onTap: () {
              Navigator.pop(context);
              showPlaylistPickerSheet(parentContext, songs: [song]);
            },
          ),
          ReimixDialogMenuItem(
            icon: song.isFavorite ? FontAwesomeIcons.solidHeart : FontAwesomeIcons.heart,
            label: song.isFavorite ? l10n.removeFromFavorites : l10n.addToFavorites,
            onTap: () async {
              Navigator.pop(context);
              await ref.read(playerProvider.notifier).toggleFavorite(song);
            },
          ),
          ReimixDialogMenuItem(
            icon: FontAwesomeIcons.tags,
            label: l10n.moodTags,
            onTap: () {
              Navigator.pop(context);
              showMoodTagSheet(parentContext, songs: [song]);
            },
          ),
          ReimixDialogMenuItem(
            icon: FontAwesomeIcons.circleInfo,
            label: '${l10n.songInfo} / ${l10n.editTags}',
            onTap: () {
              Navigator.pop(context);
              showSongInfoSheet(parentContext, song: song);
            },
          ),
          if (!song.isOnline && song.album != null && song.album!.isNotEmpty)
            ReimixDialogMenuItem(
              icon: FontAwesomeIcons.compactDisc,
              label: l10n.goToAlbum,
              onTap: () {
                Navigator.pop(context);
                final router = GoRouter.maybeOf(parentContext);
                if (router != null) {
                  final encoded = Uri.encodeQueryComponent(song.album!);
                  router.push('/library/detail/album?name=$encoded');
                }
              },
            ),
          if (!song.isOnline && song.artist != null && song.artist!.isNotEmpty)
            ReimixDialogMenuItem(
              icon: FontAwesomeIcons.user,
              label: l10n.goToArtist,
              onTap: () {
                Navigator.pop(context);
                final router = GoRouter.maybeOf(parentContext);
                if (router != null) {
                  final encoded = Uri.encodeQueryComponent(song.artist!);
                  router.push('/library/detail/artist?name=$encoded');
                }
              },
            ),
          ReimixDialogMenuItem(
            icon: FontAwesomeIcons.shareNodes,
            label: l10n.share,
            onTap: () async {
              Navigator.pop(context);
              await _shareSong(parentContext, song);
            },
          ),
          if (onRemoveFromPlaylist != null)
            ReimixDialogMenuItem(
              icon: FontAwesomeIcons.circleMinus,
              label: l10n.removeFromPlaylist,
              iconColor: Colors.redAccent,
              textColor: Colors.redAccent,
              onTap: () {
                Navigator.pop(context);
                onRemoveFromPlaylist!.call();
              },
            ),
        ],
      ),
    );
  }

  Future<void> _shareSong(BuildContext context, Song s) async {
    try {
      if (s.isOnline) {
        final vid = s.youtubeVideoId ?? '';
        await SharePlus.instance.share(
          ShareParams(
            text: '${s.title}${s.artist != null ? ' — ${s.artist}' : ''}\nhttps://youtu.be/$vid',
          ),
        );
        return;
      }
      final file = File(s.filePath);
      if (await file.exists()) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            text: '${s.title}${s.artist != null ? ' — ${s.artist}' : ''}',
          ),
        );
      } else {
        await SharePlus.instance.share(
          ShareParams(text: '${s.title}${s.artist != null ? ' — ${s.artist}' : ''}'),
        );
      }
    } catch (_) {
      if (context.mounted) {
        showReimixSnackBar(context, s.title);
      }
    }
  }
}
