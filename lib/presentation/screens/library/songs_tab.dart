import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/song.dart';
import '../../providers/library_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/glassmorphic_card.dart';
import '../../widgets/mood_tag_sheet.dart';
import '../../widgets/playlist_picker_sheet.dart';
import '../../widgets/reimix_dialog.dart';
import '../../widgets/reimix_empty_state.dart';
import '../../widgets/reimix_snackbar.dart';
import '../../widgets/song_list_tile.dart';

enum _SortMode { title, artist, album, dateAdded, duration }

class SongsTab extends ConsumerStatefulWidget {
  final String filterQuery;
  const SongsTab({super.key, this.filterQuery = ''});

  @override
  ConsumerState<SongsTab> createState() => _SongsTabState();
}

class _SongsTabState extends ConsumerState<SongsTab> {
  _SortMode _sort = _SortMode.title;
  bool _ascending = true;
  bool _compact = false;
  bool _multiSelect = false;
  final Set<int> _selectedIds = {};

  List<Song> _filteredSorted(List<Song> songs) {
    final q = widget.filterQuery;
    final list = q.isEmpty
        ? List<Song>.from(songs)
        : songs
              .where(
                (s) =>
                    s.title.toLowerCase().contains(q) ||
                    (s.artist?.toLowerCase().contains(q) ?? false) ||
                    (s.album?.toLowerCase().contains(q) ?? false),
              )
              .toList();

    int cmp(Song a, Song b) => switch (_sort) {
      _SortMode.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      _SortMode.artist => (a.artist ?? '').toLowerCase().compareTo((b.artist ?? '').toLowerCase()),
      _SortMode.album => (a.album ?? '').toLowerCase().compareTo((b.album ?? '').toLowerCase()),
      _SortMode.dateAdded => a.dateAdded.compareTo(b.dateAdded),
      _SortMode.duration => a.durationMs.compareTo(b.durationMs),
    };

    list.sort((a, b) => _ascending ? cmp(a, b) : cmp(b, a));
    return list;
  }

  void _toggleSelection(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _multiSelect = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final asyncSongs = ref.watch(libraryProvider);
    final currentSongId = ref.watch(playerProvider.select((s) => s.currentSong?.id));

    ref.listen<int>(scanCompleteCountProvider, (prev, next) {
      if (next > (prev ?? 0)) {
        showReimixSnackBar(context, l10n.libraryScanned);
      }
    });

    return asyncSongs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ReimixEmptyState(
        icon: FontAwesomeIcons.circleExclamation,
        title: '$e',
        actionLabel: l10n.retry,
        onAction: () => ref.read(libraryProvider.notifier).scan(),
      ),
      data: (songs) {
        if (songs.isEmpty) {
          return ReimixEmptyState(
            icon: FontAwesomeIcons.music,
            title: l10n.noMusicFound,
            actionLabel: l10n.scanNow,
            onAction: () => ref.read(libraryProvider.notifier).scan(),
          );
        }

        final visible = _filteredSorted(songs);
        final selectedSongs = visible.where((s) => _selectedIds.contains(s.id)).toList();

        return Stack(
          children: [
            Column(
              children: [
                // ── Action / Sort Toolbar ─────────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.screenPaddingH,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Text(
                        l10n.songsCount(visible.length),
                        style: AppTextStyles.labelSmall(color: colors.textSecondary),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () => _showSortDialog(context, colors),
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Row(
                            children: [
                              FaIcon(FontAwesomeIcons.sort, size: 12, color: colors.accent),
                              const SizedBox(width: 5),
                              Text(
                                l10n.sort,
                                style: AppTextStyles.labelSmall(color: colors.accent).copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: _ascending ? l10n.ascending : l10n.descending,
                        icon: FaIcon(
                          _ascending
                              ? FontAwesomeIcons.arrowUpShortWide
                              : FontAwesomeIcons.arrowDownWideShort,
                          size: 14,
                          color: colors.accent,
                        ),
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: () => setState(() => _ascending = !_ascending),
                      ),
                      IconButton(
                        tooltip: _compact ? 'Standard' : 'Compact',
                        icon: FaIcon(
                          _compact ? FontAwesomeIcons.bars : FontAwesomeIcons.gripLines,
                          size: 14,
                          color: colors.textSecondary,
                        ),
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: () => setState(() => _compact = !_compact),
                      ),
                      IconButton(
                        tooltip: l10n.multiSelect,
                        icon: FaIcon(
                          _multiSelect ? FontAwesomeIcons.solidSquareCheck : FontAwesomeIcons.squareCheck,
                          size: 14,
                          color: _multiSelect ? colors.accent : colors.textSecondary,
                        ),
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: () => setState(() {
                          _multiSelect = !_multiSelect;
                          if (!_multiSelect) _selectedIds.clear();
                        }),
                      ),
                    ],
                  ),
                ),

                // ── Song List ─────────────────────────────────────────────
                Expanded(
                  child: RefreshIndicator(
                    color: colors.accent,
                    onRefresh: () => ref.read(libraryProvider.notifier).scan(),
                    child: ListView.builder(
                      padding: EdgeInsets.only(
                        bottom: currentSongId != null ? 186 : 112,
                      ),
                      itemCount: visible.length + 1,
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          return _QuickPlayRow(songs: visible);
                        }
                        final idx = i - 1;
                        final song = visible[idx];
                        return SongListTile(
                          song: song,
                          isPlaying: currentSongId == song.id,
                          isCompact: _compact,
                          isSelectable: _multiSelect,
                          isSelected: _selectedIds.contains(song.id),
                          onTap: () {
                            if (_multiSelect) {
                              _toggleSelection(song.id);
                            } else {
                              ref
                                  .read(playerProvider.notifier)
                                  .play(song, queue: visible, index: idx);
                            }
                          },
                          onLongPress: _multiSelect
                              ? () => _toggleSelection(song.id)
                              : () {
                                  setState(() {
                                    _multiSelect = true;
                                    _selectedIds.add(song.id);
                                  });
                                },
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),

            // ── Floating Multi-Select Batch Action Bar ───────────────────
            if (_multiSelect && _selectedIds.isNotEmpty)
              Positioned(
                left: 16,
                right: 16,
                bottom: currentSongId != null ? 176 : 96,
                child: GlassmorphicCard(
                  borderRadius: 20,
                  blurSigma: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Text(
                        '${_selectedIds.length} ${l10n.selected}',
                        style: AppTextStyles.labelSmall(color: colors.accent).copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: l10n.addToQueue,
                        icon: FaIcon(FontAwesomeIcons.listUl, size: 15, color: colors.textPrimary),
                        onPressed: () async {
                          await ref.read(playerProvider.notifier).addAllToQueue(selectedSongs);
                          if (!context.mounted) return;
                          showReimixSnackBar(context, l10n.addedToQueue);
                          setState(() {
                            _multiSelect = false;
                            _selectedIds.clear();
                          });
                        },
                      ),
                      IconButton(
                        tooltip: l10n.addToPlaylist,
                        icon: FaIcon(
                          FontAwesomeIcons.circlePlus,
                          size: 16,
                          color: colors.textPrimary,
                        ),
                        onPressed: () async {
                          await showPlaylistPickerSheet(context, songs: selectedSongs);
                          if (!mounted) return;
                          setState(() {
                            _multiSelect = false;
                            _selectedIds.clear();
                          });
                        },
                      ),
                      IconButton(
                        tooltip: l10n.moodTags,
                        icon: FaIcon(FontAwesomeIcons.tags, size: 15, color: colors.textPrimary),
                        onPressed: () async {
                          await showMoodTagSheet(context, songs: selectedSongs);
                          if (!mounted) return;
                          setState(() {
                            _multiSelect = false;
                            _selectedIds.clear();
                          });
                        },
                      ),
                      IconButton(
                        tooltip: l10n.cancel,
                        icon: FaIcon(FontAwesomeIcons.xmark, size: 15, color: colors.textSecondary),
                        onPressed: () => setState(() {
                          _multiSelect = false;
                          _selectedIds.clear();
                        }),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  void _showSortDialog(BuildContext context, ReimixThemeColors colors) {
    final l10n = context.l10n;
    final options = [
      (_SortMode.title, l10n.sortTitle, FontAwesomeIcons.arrowDownAZ),
      (_SortMode.artist, l10n.sortArtist, FontAwesomeIcons.user),
      (_SortMode.album, l10n.sortAlbum, FontAwesomeIcons.compactDisc),
      (_SortMode.dateAdded, l10n.sortDateAdded, FontAwesomeIcons.calendar),
      (_SortMode.duration, l10n.sortDuration, FontAwesomeIcons.clock),
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.sortBy,
        icon: FontAwesomeIcons.sort,
        accentColor: colors.accent,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: options.map((opt) {
            final (mode, label, icon) = opt;
            final isSelected = _sort == mode;
            return ReimixDialogMenuItem(
              icon: icon,
              label: label,
              iconColor: isSelected ? colors.accent : colors.textSecondary,
              textColor: isSelected ? colors.textPrimary : colors.textSecondary,
              trailing: isSelected
                  ? FaIcon(FontAwesomeIcons.check, size: 13, color: colors.accent)
                  : null,
              onTap: () {
                setState(() => _sort = mode);
                Navigator.pop(ctx);
              },
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _QuickPlayRow extends ConsumerWidget {
  final List<Song> songs;
  const _QuickPlayRow({required this.songs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.screenPaddingH,
        4,
        AppDimensions.screenPaddingH,
        10,
      ),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: songs.isEmpty
                  ? null
                  : () => ref.read(playerProvider.notifier).play(
                      songs.first,
                      queue: songs,
                      index: 0,
                    ),
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 11),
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
                padding: const EdgeInsets.symmetric(vertical: 11),
              ),
              icon: const FaIcon(FontAwesomeIcons.shuffle, size: 12),
              label: Text(l10n.shuffle, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }
}
