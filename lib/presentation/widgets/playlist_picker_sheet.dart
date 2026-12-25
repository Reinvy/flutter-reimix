import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/song.dart';
import '../providers/di_providers.dart';
import '../providers/playlist_provider.dart';
import 'reimix_bottom_sheet.dart';
import 'reimix_dialog.dart';
import 'reimix_snackbar.dart';
import 'song_artwork.dart';

/// Opens a modal sheet allowing the user to add [songs] to an existing playlist
/// or create a new playlist inline.
Future<void> showPlaylistPickerSheet(
  BuildContext context, {
  required List<Song> songs,
}) {
  return showReimixBottomSheet<void>(
    context: context,
    builder: (_) => _PlaylistPickerBody(songs: songs),
  );
}

class _PlaylistPickerBody extends ConsumerWidget {
  final List<Song> songs;
  const _PlaylistPickerBody({required this.songs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final playlistsAsync = ref.watch(playlistProvider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.addToPlaylist,
                  style: AppTextStyles.titleLarge(color: colors.textPrimary),
                ),
              ),
              TextButton.icon(
                onPressed: () => _createNewPlaylist(context, ref),
                icon: FaIcon(FontAwesomeIcons.plus, size: 12, color: colors.accent),
                label: Text(
                  l10n.newPlaylist,
                  style: TextStyle(color: colors.accent, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Flexible(
          child: playlistsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(24),
              child: Text('$e', style: AppTextStyles.bodyMedium(color: colors.textSecondary)),
            ),
            data: (playlists) {
              final userPlaylists = playlists.where((p) => !p.isSmartPlaylist).toList();
              if (userPlaylists.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.noPlaylistsYet,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyMedium(color: colors.textSecondary),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => _createNewPlaylist(context, ref),
                        style: FilledButton.styleFrom(backgroundColor: colors.accent),
                        icon: const FaIcon(FontAwesomeIcons.plus, size: 12),
                        label: Text(l10n.createPlaylist),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: userPlaylists.length,
                itemBuilder: (ctx, i) {
                  final pl = userPlaylists[i];
                  final coverSong = pl.songs.isNotEmpty ? pl.songs.first : null;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.screenPaddingH,
                      vertical: 2,
                    ),
                    leading: SongArtwork(
                      artPath: pl.coverImagePath ?? coverSong?.albumArtPath,
                      mediaStoreId: coverSong?.mediaStoreId,
                      size: 46,
                      borderRadius: 12,
                      fallbackIcon: FontAwesomeIcons.listUl,
                    ),
                    title: Text(
                      pl.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium(color: colors.textPrimary),
                    ),
                    subtitle: Text(
                      l10n.songsCount(pl.songs.length),
                      style: AppTextStyles.labelSmall(color: colors.textSecondary),
                    ),
                    trailing: FaIcon(FontAwesomeIcons.circlePlus, size: 18, color: colors.accent),
                    onTap: () async {
                      await _persistAndAdd(ref, pl.id);
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      showReimixSnackBar(context, '${l10n.addedToPlaylist}: ${pl.name}');
                    },
                  );
                },
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Future<void> _persistAndAdd(WidgetRef ref, int playlistId) async {
    final songRepo = ref.read(songRepositoryProvider);
    final persisted = <Song>[];
    for (final s in songs) {
      if (s.isOnline || s.id <= 0) {
        persisted.add(await songRepo.upsertSong(s));
      } else {
        persisted.add(s);
      }
    }
    await ref.read(playlistProvider.notifier).addSongs(playlistId, persisted);
  }

  Future<void> _createNewPlaylist(BuildContext context, WidgetRef ref) async {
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
    final created = await ref.read(playlistProvider.notifier).create(name);
    await _persistAndAdd(ref, created.id);
    if (!context.mounted) return;
    Navigator.pop(context);
    showReimixSnackBar(context, '${l10n.addedToPlaylist}: ${created.name}');
  }
}
