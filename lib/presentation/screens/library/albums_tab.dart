import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../providers/library_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/album_card.dart';
import '../../widgets/reimix_empty_state.dart';

class AlbumsTab extends ConsumerWidget {
  final String filterQuery;
  const AlbumsTab({super.key, this.filterQuery = ''});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final asyncAlbums = ref.watch(albumsProvider);
    final librarySongs = ref.watch(libraryProvider).value ?? const [];
    final hasSong = ref.watch(playerProvider.select((s) => s.currentSong != null));

    return asyncAlbums.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e', style: AppTextStyles.bodyMedium())),
      data: (albums) {
        final q = filterQuery;
        final filtered = q.isEmpty
            ? albums
            : albums
                  .where(
                    (a) =>
                        a.name.toLowerCase().contains(q) ||
                        (a.artist?.toLowerCase().contains(q) ?? false),
                  )
                  .toList();

        if (filtered.isEmpty) {
          return ReimixEmptyState(
            icon: FontAwesomeIcons.compactDisc,
            title: l10n.noMusicFound,
          );
        }

        return GridView.builder(
          padding: EdgeInsets.only(
            left: AppDimensions.screenPaddingH,
            right: AppDimensions.screenPaddingH,
            top: 8,
            bottom: hasSong ? 186 : 112,
          ),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.78,
          ),
          itemCount: filtered.length,
          itemBuilder: (context, i) {
            final album = filtered[i];
            final albumSongs = librarySongs
                .where(
                  (s) =>
                      !s.isOnline &&
                      ((s.album?.trim().isNotEmpty ?? false) ? s.album!.trim() : 'Unknown Album') ==
                          album.name,
                )
                .toList();
            return AlbumCard(
              album: album,
              mediaStoreId: albumSongs.firstOrNull?.mediaStoreId,
              onTap: () {
                final encoded = Uri.encodeQueryComponent(album.name);
                context.push('/library/detail/album?name=$encoded');
              },
              onQuickPlay: albumSongs.isEmpty
                  ? null
                  : () => ref.read(playerProvider.notifier).play(
                      albumSongs.first,
                      queue: albumSongs,
                      index: 0,
                    ),
            );
          },
        );
      },
    );
  }
}
