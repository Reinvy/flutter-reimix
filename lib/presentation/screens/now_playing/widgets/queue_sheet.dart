import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/entities/song.dart';
import '../../../providers/di_providers.dart';
import '../../../providers/player_provider.dart';
import '../../../providers/playlist_provider.dart';
import '../../../widgets/reimix_bottom_sheet.dart';
import '../../../widgets/reimix_dialog.dart';
import '../../../widgets/reimix_empty_state.dart';
import '../../../widgets/reimix_snackbar.dart';
import '../../../widgets/song_artwork.dart';

/// Live reactive Queue Sheet with drag-to-reorder, swipe-to-remove,
/// tap-to-jump, Clear Queue, and Save Queue as Playlist.
Future<void> showQueueSheet(BuildContext context) {
  return showReimixBottomSheet<void>(
    context: context,
    builder: (_) => const _QueueSheetBody(),
  );
}

class _QueueSheetBody extends ConsumerWidget {
  const _QueueSheetBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final queue = ref.watch(playerProvider.select((s) => s.queue));
    final currentSongId = ref.watch(playerProvider.select((s) => s.currentSong?.id));

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.screenPaddingH,
              vertical: 6,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.queue,
                        style: AppTextStyles.titleLarge(color: colors.textPrimary),
                      ),
                      Text(
                        l10n.songsCount(queue.length),
                        style: AppTextStyles.labelSmall(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (queue.isNotEmpty) ...[
                  IconButton(
                    tooltip: l10n.saveQueueAsPlaylist,
                    icon: FaIcon(FontAwesomeIcons.folderPlus, size: 15, color: colors.accent),
                    onPressed: () => _saveAsPlaylist(context, ref, queue),
                  ),
                  IconButton(
                    tooltip: l10n.clearQueue,
                    icon: const FaIcon(FontAwesomeIcons.trashCan, size: 15, color: Colors.redAccent),
                    onPressed: () {
                      ref.read(playerProvider.notifier).clearQueue();
                      Navigator.pop(context);
                    },
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: queue.isEmpty
                ? ReimixEmptyState(icon: FontAwesomeIcons.listUl, title: l10n.queueEmpty)
                : ReorderableListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: queue.length,
                    onReorder: (oldIndex, newIndex) {
                      if (newIndex > oldIndex) newIndex -= 1;
                      ref.read(playerProvider.notifier).reorderQueue(oldIndex, newIndex);
                    },
                    itemBuilder: (context, i) {
                      final song = queue[i];
                      final isPlaying = currentSongId == song.id;
                      return Dismissible(
                        key: ValueKey('q_${song.filePath}_$i'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          color: Colors.redAccent.withValues(alpha: 0.25),
                          child: const FaIcon(
                            FontAwesomeIcons.trashCan,
                            color: Colors.redAccent,
                            size: 16,
                          ),
                        ),
                        onDismissed: (_) {
                          ref.read(playerProvider.notifier).removeFromQueue(i);
                          showReimixSnackBar(context, l10n.removedFromQueue);
                        },
                        child: ListTile(
                          leading: SongArtwork.fromSong(
                            song,
                            size: 46,
                            borderRadius: 11,
                            isPlaying: isPlaying,
                            accentColor: colors.accent,
                          ),
                          title: Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.titleMedium(
                              color: isPlaying ? colors.accent : colors.textPrimary,
                            ).copyWith(fontWeight: isPlaying ? FontWeight.w800 : FontWeight.w600),
                          ),
                          subtitle: Text(
                            song.artist ?? l10n.unknownArtist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelSmall(color: colors.textSecondary),
                          ),
                          trailing: ReorderableDragStartListener(
                            index: i,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: FaIcon(
                                FontAwesomeIcons.gripLines,
                                size: 14,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                          onTap: () => ref.read(playerProvider.notifier).jumpToQueueIndex(i),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveAsPlaylist(BuildContext context, WidgetRef ref, List<Song> queue) async {
    final l10n = context.l10n;
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.saveQueueAsPlaylist,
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
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty) return;

    final songRepo = ref.read(songRepositoryProvider);
    final persisted = <Song>[];
    for (final s in queue) {
      persisted.add((s.isOnline || s.id <= 0) ? await songRepo.upsertSong(s) : s);
    }
    final created = await ref.read(playlistProvider.notifier).create(name);
    await ref.read(playlistProvider.notifier).addSongs(created.id, persisted);
    if (!context.mounted) return;
    showReimixSnackBar(context, '${l10n.addedToPlaylist}: ${created.name}');
  }
}
