import 'dart:io';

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
import '../../widgets/glassmorphic_card.dart';
import '../../widgets/reimix_empty_state.dart';

class FoldersTab extends ConsumerWidget {
  final String filterQuery;
  const FoldersTab({super.key, this.filterQuery = ''});

  Map<String, List<Song>> _groupByFolder(List<Song> songs) {
    final map = <String, List<Song>>{};
    for (final song in songs) {
      if (song.isOnline) continue; // Exclude virtual YouTube streams.
      final folder = File(song.filePath).parent.path;
      (map[folder] ??= []).add(song);
    }
    return map;
  }

  String _folderName(String path) => path.split(Platform.pathSeparator).last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final asyncSongs = ref.watch(libraryProvider);
    final hasSong = ref.watch(playerProvider.select((s) => s.currentSong != null));

    return asyncSongs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e', style: AppTextStyles.bodyMedium())),
      data: (songs) {
        final q = filterQuery;
        final folders = _groupByFolder(songs).entries.where((entry) {
          if (q.isEmpty) return true;
          return _folderName(entry.key).toLowerCase().contains(q) ||
              entry.key.toLowerCase().contains(q);
        }).toList()
          ..sort((a, b) => _folderName(a.key).compareTo(_folderName(b.key)));

        if (folders.isEmpty) {
          return ReimixEmptyState(icon: FontAwesomeIcons.folderOpen, title: l10n.noMusicFound);
        }

        return ListView.builder(
          padding: EdgeInsets.only(top: 6, bottom: hasSong ? 186 : 112),
          itemCount: folders.length,
          itemBuilder: (context, i) {
            final entry = folders[i];
            final name = _folderName(entry.key);
            final folderSongs = entry.value;

            return Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.screenPaddingH,
                vertical: 5,
              ),
              child: GlassmorphicCard(
                borderRadius: 16,
                enableBlur: false,
                child: ListTile(
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: FaIcon(FontAwesomeIcons.folder, color: colors.accent, size: 17),
                    ),
                  ),
                  title: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleMedium(color: colors.textPrimary).copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    l10n.songsCount(folderSongs.length),
                    style: AppTextStyles.labelSmall(color: colors.textSecondary),
                  ),
                  trailing: IconButton(
                    tooltip: l10n.playAll,
                    icon: FaIcon(FontAwesomeIcons.circlePlay, color: colors.accent, size: 20),
                    onPressed: () => ref.read(playerProvider.notifier).play(
                      folderSongs.first,
                      queue: folderSongs,
                      index: 0,
                    ),
                  ),
                  onTap: () {
                    final encoded = Uri.encodeQueryComponent(entry.key);
                    context.push('/library/detail/folder?name=$encoded');
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}
