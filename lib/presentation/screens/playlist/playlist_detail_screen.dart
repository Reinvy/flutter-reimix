import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/mood_theme.dart';
import '../../../domain/entities/playlist.dart';
import '../../../domain/entities/song.dart';
import '../../providers/di_providers.dart';
import '../../providers/library_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/playlist_provider.dart';
import '../../widgets/reimix_bottom_sheet.dart';
import '../../widgets/reimix_dialog.dart';
import '../../widgets/reimix_empty_state.dart';
import '../../widgets/reimix_snackbar.dart';
import '../../widgets/song_artwork.dart';
import '../../widgets/song_list_tile.dart';

/// Detail view for user-created playlists (editable, reorderable, multi-add,
/// rename, edit cover, M3U export) and smart mixes.
class PlaylistDetailScreen extends ConsumerWidget {
  final int? playlistId;
  final String? smartType;

  const PlaylistDetailScreen({super.key, this.playlistId, this.smartType})
    : assert(playlistId != null || smartType != null, 'Provide playlistId or smartType');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (smartType != null) {
      return _SmartPlaylistView(smartType: smartType!);
    }
    return _UserPlaylistView(playlistId: playlistId!);
  }
}

class _SmartPlaylistView extends ConsumerStatefulWidget {
  final String smartType;
  const _SmartPlaylistView({required this.smartType});

  @override
  ConsumerState<_SmartPlaylistView> createState() => _SmartPlaylistViewState();
}

class _SmartPlaylistViewState extends ConsumerState<_SmartPlaylistView> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final currentSongId = ref.watch(playerProvider.select((s) => s.currentSong?.id));

    String title;
    FaIconData icon;
    AsyncValue<List<Song>> songsAsync;

    if (widget.smartType.startsWith('mood_')) {
      final moodName = widget.smartType.replaceFirst('mood_', '');
      final mood = MoodType.values.firstWhere((m) => m.name == moodName, orElse: () => MoodType.calm);
      title = l10n.moodMixTitle(mood);
      icon = FontAwesomeIcons.wandMagicSparkles;
      songsAsync = ref.watch(moodSongsProvider(mood));
    } else {
      switch (widget.smartType) {
        case 'recently_played':
          title = l10n.recentlyPlayed;
          icon = FontAwesomeIcons.clockRotateLeft;
          songsAsync = ref.watch(recentlyPlayedProvider);
        case 'most_played':
          title = l10n.mostPlayed;
          icon = FontAwesomeIcons.chartLine;
          songsAsync = ref.watch(mostPlayedProvider);
        case 'favorites':
          title = l10n.yourFavorites;
          icon = FontAwesomeIcons.solidHeart;
          songsAsync = ref.watch(allFavoritesProvider);
        case 'added_this_week':
          title = l10n.addedThisWeek;
          icon = FontAwesomeIcons.calendarWeek;
          songsAsync = ref.watch(addedThisWeekProvider);
        case 'never_played':
          title = l10n.neverPlayed;
          icon = FontAwesomeIcons.compass;
          songsAsync = ref.watch(neverPlayedProvider);
        default:
          title = l10n.playlists;
          icon = FontAwesomeIcons.listUl;
          songsAsync = const AsyncData([]);
      }
    }

    return Scaffold(
      body: songsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ReimixEmptyState(icon: FontAwesomeIcons.circleExclamation, title: '$e'),
        data: (songs) {
          final visible = _query.isEmpty
              ? songs
              : songs
                    .where(
                      (s) =>
                          s.title.toLowerCase().contains(_query) ||
                          (s.artist?.toLowerCase().contains(_query) ?? false),
                    )
                    .toList();

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 200,
                pinned: true,
                flexibleSpace: FlexibleSpaceBar(
                  title: Text(title, style: AppTextStyles.titleLarge(color: Colors.white)),
                  background: _HeaderBanner(songs: songs, icon: icon),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimensions.screenPaddingH,
                    12,
                    AppDimensions.screenPaddingH,
                    6,
                  ),
                  child: Column(
                    children: [
                      _ActionButtons(songs: songs),
                      const SizedBox(height: 10),
                      TextField(
                        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: l10n.filterHint,
                          prefixIcon: const Icon(Icons.search, size: 18),
                          filled: true,
                          fillColor: colors.glassFill,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (visible.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ReimixEmptyState(icon: icon, title: l10n.noMusicFound),
                )
              else
                SliverList.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, i) {
                    final song = visible[i];
                    return SongListTile(
                      song: song,
                      isPlaying: currentSongId == song.id,
                      onTap: () => ref.read(playerProvider.notifier).play(
                        song,
                        queue: songs,
                        index: songs.indexOf(song).clamp(0, songs.length - 1),
                      ),
                    );
                  },
                ),
              SliverToBoxAdapter(child: SizedBox(height: currentSongId != null ? 186 : 112)),
            ],
          );
        },
      ),
    );
  }
}

class _UserPlaylistView extends ConsumerWidget {
  final int playlistId;
  const _UserPlaylistView({required this.playlistId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistProvider);
    final l10n = context.l10n;

    return Scaffold(
      body: playlistsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ReimixEmptyState(icon: FontAwesomeIcons.circleExclamation, title: '$e'),
        data: (playlists) {
          final pl = playlists.where((p) => p.id == playlistId).firstOrNull;
          if (pl == null) {
            return ReimixEmptyState(icon: FontAwesomeIcons.listUl, title: l10n.playlistNotFound);
          }
          return _EditablePlaylistBody(playlist: pl);
        },
      ),
    );
  }
}

class _EditablePlaylistBody extends ConsumerStatefulWidget {
  final Playlist playlist;
  const _EditablePlaylistBody({required this.playlist});

  @override
  ConsumerState<_EditablePlaylistBody> createState() => _EditablePlaylistBodyState();
}

class _EditablePlaylistBodyState extends ConsumerState<_EditablePlaylistBody> {
  late List<Song> _songs;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _songs = List<Song>.from(widget.playlist.songs);
  }

  @override
  void didUpdateWidget(covariant _EditablePlaylistBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playlist != widget.playlist) {
      _songs = List<Song>.from(widget.playlist.songs);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final currentSongId = ref.watch(playerProvider.select((s) => s.currentSong?.id));
    final visible = _query.isEmpty
        ? _songs
        : _songs
              .where(
                (s) =>
                    s.title.toLowerCase().contains(_query) ||
                    (s.artist?.toLowerCase().contains(_query) ?? false),
              )
              .toList();

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 220,
          pinned: true,
          actions: [
            IconButton(
              tooltip: l10n.addSongs,
              icon: const FaIcon(FontAwesomeIcons.circlePlus, size: 17, color: Colors.white),
              onPressed: () => _showMultiAddSheet(context),
            ),
            PopupMenuButton<String>(
              icon: const FaIcon(FontAwesomeIcons.ellipsisVertical, size: 16, color: Colors.white),
              onSelected: (value) async {
                switch (value) {
                  case 'rename':
                    await _renamePlaylist(context);
                  case 'cover':
                    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
                    if (picked != null) {
                      await ref
                          .read(playlistProvider.notifier)
                          .updateCover(widget.playlist.id, picked.path);
                    }
                  case 'export':
                    final m3u = ref.read(backupRepositoryProvider).exportPlaylistM3u(widget.playlist);
                    await SharePlus.instance.share(
                      ShareParams(text: m3u, subject: '${widget.playlist.name}.m3u'),
                    );
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'rename', child: Text(l10n.rename)),
                PopupMenuItem(value: 'cover', child: Text(l10n.editCover)),
                PopupMenuItem(value: 'export', child: Text(l10n.exportM3u)),
              ],
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            title: Text(
              widget.playlist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleLarge(color: Colors.white),
            ),
            background: _HeaderBanner(
              songs: _songs,
              coverPath: widget.playlist.coverImagePath,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.screenPaddingH,
              12,
              AppDimensions.screenPaddingH,
              6,
            ),
            child: Column(
              children: [
                _ActionButtons(songs: _songs),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: l10n.filterHint,
                    prefixIcon: const Icon(Icons.search, size: 18),
                    filled: true,
                    fillColor: colors.glassFill,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (visible.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: ReimixEmptyState(
              icon: FontAwesomeIcons.music,
              title: l10n.emptyPlaylistSongs,
              actionLabel: l10n.addSongs,
              actionIcon: FontAwesomeIcons.plus,
              onAction: () => _showMultiAddSheet(context),
            ),
          )
        else
          SliverToBoxAdapter(
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visible.length,
              onReorderItem: (oldIndex, newIndex) {
                if (_query.isNotEmpty) return;
                setState(() {
                  final moved = _songs.removeAt(oldIndex);
                  _songs.insert(newIndex, moved);
                });
                ref
                    .read(playlistProvider.notifier)
                    .reorder(widget.playlist.id, _songs.map((s) => s.id).toList());
              },
              itemBuilder: (context, i) {
                final song = visible[i];
                final fullIndex = _songs.indexOf(song).clamp(0, _songs.length - 1);
                return Dismissible(
                  key: ValueKey('pl_${widget.playlist.id}_${song.id}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: Colors.redAccent.withValues(alpha: 0.25),
                    child: const FaIcon(FontAwesomeIcons.trashCan, color: Colors.redAccent, size: 16),
                  ),
                  onDismissed: (_) {
                    setState(() => _songs.removeWhere((s) => s.id == song.id));
                    ref.read(playlistProvider.notifier).removeSong(widget.playlist.id, song.id);
                  },
                  child: SongListTile(
                    key: ValueKey('pl_tile_${song.id}'),
                    song: song,
                    isPlaying: currentSongId == song.id,
                    onTap: () => ref.read(playerProvider.notifier).play(
                      song,
                      queue: _songs,
                      index: fullIndex,
                    ),
                    onRemoveFromPlaylist: () {
                      setState(() => _songs.removeWhere((s) => s.id == song.id));
                      ref.read(playlistProvider.notifier).removeSong(widget.playlist.id, song.id);
                    },
                  ),
                );
              },
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: currentSongId != null ? 186 : 112)),
      ],
    );
  }

  Future<void> _renamePlaylist(BuildContext context) async {
    final l10n = context.l10n;
    final ctrl = TextEditingController(text: widget.playlist.name);
    final nextName = await showDialog<String>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.rename,
        icon: FontAwesomeIcons.penToSquare,
        body: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: Text(l10n.save)),
        ],
      ),
    );
    ctrl.dispose();
    if (nextName == null || nextName.isEmpty) return;
    await ref.read(playlistProvider.notifier).rename(widget.playlist.id, nextName);
  }

  Future<void> _showMultiAddSheet(BuildContext context) async {
    final allSongs = await ref.read(libraryProvider.future);
    final existingIds = _songs.map((s) => s.id).toSet();
    final candidates = allSongs.where((s) => !existingIds.contains(s.id)).toList();
    if (!context.mounted) return;

    final chosen = <int>{};
    await showReimixBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final l10n = ctx.l10n;
          final colors = ReimixThemeColors.of(ctx);
          return SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${l10n.addSongs} (${chosen.length})',
                          style: AppTextStyles.titleLarge(color: colors.textPrimary),
                        ),
                      ),
                      FilledButton(
                        onPressed: chosen.isEmpty
                            ? null
                            : () async {
                                final toAdd = candidates.where((s) => chosen.contains(s.id)).toList();
                                await ref
                                    .read(playlistProvider.notifier)
                                    .addSongs(widget.playlist.id, toAdd);
                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                                showReimixSnackBar(context, l10n.addedToPlaylist);
                              },
                        style: FilledButton.styleFrom(backgroundColor: colors.accent),
                        child: Text(l10n.add),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: candidates.isEmpty
                      ? ReimixEmptyState(icon: FontAwesomeIcons.music, title: l10n.noMusicFound)
                      : ListView.builder(
                          itemCount: candidates.length,
                          itemBuilder: (_, i) {
                            final s = candidates[i];
                            final selected = chosen.contains(s.id);
                            return SongListTile(
                              song: s,
                              isCompact: true,
                              isSelectable: true,
                              isSelected: selected,
                              onTap: () => setSheetState(() {
                                if (selected) {
                                  chosen.remove(s.id);
                                } else {
                                  chosen.add(s.id);
                                }
                              }),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ActionButtons extends ConsumerWidget {
  final List<Song> songs;
  const _ActionButtons({required this.songs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: songs.isEmpty
                ? null
                : () => ref.read(playerProvider.notifier).play(songs.first, queue: songs, index: 0),
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const FaIcon(FontAwesomeIcons.play, size: 12),
            label: Text(l10n.playAll, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: songs.isEmpty
                ? null
                : () {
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const FaIcon(FontAwesomeIcons.shuffle, size: 12),
            label: Text(l10n.shuffle, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
      ],
    );
  }
}

class _HeaderBanner extends StatelessWidget {
  final List<Song> songs;
  final String? coverPath;
  final FaIconData? icon;

  const _HeaderBanner({required this.songs, this.coverPath, this.icon});

  @override
  Widget build(BuildContext context) {
    final colors = ReimixThemeColors.of(context);
    Widget bg;
    if (coverPath != null && coverPath!.isNotEmpty) {
      bg = SongArtwork(artPath: coverPath, borderRadius: 0, accentColor: colors.accent);
    } else if (songs.length >= 4) {
      bg = GridView.count(
        crossAxisCount: 2,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        children: songs
            .take(4)
            .map((s) => SongArtwork.fromSong(s, borderRadius: 0, accentColor: colors.accent))
            .toList(),
      );
    } else {
      bg = Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors.accent, colors.secondaryAccent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: FaIcon(
            icon ?? FontAwesomeIcons.listUl,
            size: 56,
            color: Colors.white.withValues(alpha: 0.8),
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        bg,
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.25),
                Colors.black.withValues(alpha: 0.65),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
