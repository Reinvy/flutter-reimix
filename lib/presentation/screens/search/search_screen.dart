import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/mood_theme.dart';
import '../../providers/mood_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/search_provider.dart';
import '../../widgets/ambient_mood_background.dart';
import '../../widgets/glassmorphic_card.dart';
import '../../widgets/reimix_empty_state.dart';
import '../../widgets/reimix_section_header.dart';
import '../../widgets/song_artwork.dart';
import '../../widgets/song_list_tile.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final mood = ref.watch(moodProvider);
    final searchState = ref.watch(searchProvider);
    final resultsAsync = ref.watch(searchResultsProvider);
    final hasSong = ref.watch(playerProvider.select((s) => s.currentSong != null));
    final currentSongId = ref.watch(playerProvider.select((s) => s.currentSong?.id));
    final query = searchState.rawQuery.trim();

    return Scaffold(
      body: AmbientMoodBackground(
        mood: mood,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Search Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.screenPaddingH,
                  AppDimensions.sp16,
                  AppDimensions.screenPaddingH,
                  AppDimensions.sp8,
                ),
                child: GlassmorphicCard(
                  borderRadius: 18,
                  enableBlur: false,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: TextField(
                    controller: _ctrl,
                    style: AppTextStyles.bodyMedium(color: colors.textPrimary),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      hintText: l10n.searchHint,
                      hintStyle: AppTextStyles.bodyMedium(color: colors.textSecondary),
                      icon: FaIcon(
                        FontAwesomeIcons.magnifyingGlass,
                        size: 15,
                        color: colors.textSecondary,
                      ),
                      suffixIcon: query.isNotEmpty
                          ? IconButton(
                              icon: FaIcon(
                                FontAwesomeIcons.xmark,
                                size: 15,
                                color: colors.textSecondary,
                              ),
                              onPressed: () {
                                _ctrl.clear();
                                ref.read(searchProvider.notifier).setQuery('');
                              },
                            )
                          : null,
                    ),
                    textInputAction: TextInputAction.search,
                    onChanged: (q) => ref.read(searchProvider.notifier).setQuery(q),
                    onSubmitted: (q) => ref.read(searchProvider.notifier).commitSearch(q),
                  ),
                ),
              ),

              // Category Filter Chips
              if (query.isNotEmpty)
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
                    children: [
                      _CategoryChip(SearchCategory.all, l10n.allCategory),
                      _CategoryChip(SearchCategory.songs, l10n.songs),
                      _CategoryChip(SearchCategory.albums, l10n.albums),
                      _CategoryChip(SearchCategory.artists, l10n.artists),
                      _CategoryChip(SearchCategory.playlists, l10n.playlists),
                      _CategoryChip(SearchCategory.moods, l10n.moodTags),
                    ],
                  ),
                ),

              // Body
              Expanded(
                child: query.isEmpty
                    ? _RecentSearchesView(
                        recents: searchState.recentSearches,
                        onSelect: (q) {
                          _ctrl.text = q;
                          ref.read(searchProvider.notifier).selectRecent(q);
                        },
                        onRemove: (q) => ref.read(searchProvider.notifier).removeRecent(q),
                        onClearAll: () => ref.read(searchProvider.notifier).clearRecents(),
                      )
                    : resultsAsync.when(
                        loading: () => const Center(child: CircularProgressIndicator()),
                        error: (e, _) => ReimixEmptyState(icon: FontAwesomeIcons.circleExclamation, title: '$e'),
                        data: (results) {
                          if (results.isEmpty) {
                            return ReimixEmptyState(
                              icon: FontAwesomeIcons.magnifyingGlass,
                              title: l10n.noResultsFor(query),
                              subtitle: l10n.tryDifferentKeyword,
                            );
                          }
                          final cat = searchState.category;
                          return ListView(
                            padding: EdgeInsets.only(bottom: hasSong ? 186 : 112),
                            children: [
                              if ((cat == SearchCategory.all || cat == SearchCategory.moods) &&
                                  results.moods.isNotEmpty) ...[
                                ReimixSectionHeader(title: l10n.moodTags),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppDimensions.screenPaddingH,
                                  ),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: results.moods.map((m) {
                                      return ActionChip(
                                        backgroundColor: MoodTheme.of(m).accent.withValues(alpha: 0.16),
                                        label: Text(
                                          l10n.moodMixTitle(m),
                                          style: TextStyle(
                                            color: MoodTheme.of(m).accent,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        onPressed: () {
                                          ref.read(moodProvider.notifier).setMood(m);
                                          context.go('/playlists/smart/mood_${m.name}');
                                        },
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ],
                              if ((cat == SearchCategory.all || cat == SearchCategory.songs) &&
                                  results.songs.isNotEmpty) ...[
                                ReimixSectionHeader(title: '${l10n.songs} (${results.songs.length})'),
                                ...List.generate(results.songs.length, (i) {
                                  final s = results.songs[i];
                                  return SongListTile(
                                    song: s,
                                    isPlaying: currentSongId == s.id,
                                    onTap: () {
                                      ref.read(searchProvider.notifier).commitSearch(query);
                                      ref.read(playerProvider.notifier).play(
                                        s,
                                        queue: results.songs,
                                        index: i,
                                      );
                                    },
                                  );
                                }),
                              ],
                              if ((cat == SearchCategory.all || cat == SearchCategory.albums) &&
                                  results.albums.isNotEmpty) ...[
                                ReimixSectionHeader(title: '${l10n.albums} (${results.albums.length})'),
                                ...results.albums.map(
                                  (a) => ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: AppDimensions.screenPaddingH,
                                    ),
                                    leading: SongArtwork(
                                      artPath: a.artPath,
                                      size: 46,
                                      borderRadius: 12,
                                      fallbackIcon: FontAwesomeIcons.compactDisc,
                                    ),
                                    title: Text(a.name, style: AppTextStyles.titleMedium(color: colors.textPrimary)),
                                    subtitle: Text(
                                      '${a.artist ?? l10n.unknownArtist} • ${l10n.songsCount(a.songCount)}',
                                      style: AppTextStyles.labelSmall(color: colors.textSecondary),
                                    ),
                                    trailing: FaIcon(FontAwesomeIcons.chevronRight, size: 12, color: colors.textSecondary),
                                    onTap: () {
                                      ref.read(searchProvider.notifier).commitSearch(query);
                                      final encoded = Uri.encodeQueryComponent(a.name);
                                      context.push('/library/detail/album?name=$encoded');
                                    },
                                  ),
                                ),
                              ],
                              if ((cat == SearchCategory.all || cat == SearchCategory.artists) &&
                                  results.artists.isNotEmpty) ...[
                                ReimixSectionHeader(title: '${l10n.artists} (${results.artists.length})'),
                                ...results.artists.map(
                                  (a) => ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: AppDimensions.screenPaddingH,
                                    ),
                                    leading: CircleAvatar(
                                      backgroundColor: colors.accent.withValues(alpha: 0.16),
                                      child: Text(
                                        a.name.isNotEmpty ? a.name[0].toUpperCase() : '?',
                                        style: TextStyle(color: colors.accent, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    title: Text(a.name, style: AppTextStyles.titleMedium(color: colors.textPrimary)),
                                    subtitle: Text(
                                      l10n.songsCount(a.songCount),
                                      style: AppTextStyles.labelSmall(color: colors.textSecondary),
                                    ),
                                    trailing: FaIcon(FontAwesomeIcons.chevronRight, size: 12, color: colors.textSecondary),
                                    onTap: () {
                                      ref.read(searchProvider.notifier).commitSearch(query);
                                      final encoded = Uri.encodeQueryComponent(a.name);
                                      context.push('/library/detail/artist?name=$encoded');
                                    },
                                  ),
                                ),
                              ],
                              if ((cat == SearchCategory.all || cat == SearchCategory.playlists) &&
                                  results.playlists.isNotEmpty) ...[
                                ReimixSectionHeader(
                                  title: '${l10n.playlists} (${results.playlists.length})',
                                ),
                                ...results.playlists.map(
                                  (p) => ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: AppDimensions.screenPaddingH,
                                    ),
                                    leading: SongArtwork(
                                      artPath: p.coverImagePath ?? p.songs.firstOrNull?.albumArtPath,
                                      size: 46,
                                      borderRadius: 12,
                                      fallbackIcon: FontAwesomeIcons.listUl,
                                    ),
                                    title: Text(p.name, style: AppTextStyles.titleMedium(color: colors.textPrimary)),
                                    subtitle: Text(
                                      l10n.songsCount(p.songs.length),
                                      style: AppTextStyles.labelSmall(color: colors.textSecondary),
                                    ),
                                    trailing: FaIcon(FontAwesomeIcons.chevronRight, size: 12, color: colors.textSecondary),
                                    onTap: () {
                                      ref.read(searchProvider.notifier).commitSearch(query);
                                      context.go('/playlists/detail/${p.id}');
                                    },
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends ConsumerWidget {
  final SearchCategory category;
  final String label;
  const _CategoryChip(this.category, this.label);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(searchProvider.select((s) => s.category == category));
    final colors = ReimixThemeColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: active,
        showCheckmark: false,
        selectedColor: colors.accent,
        backgroundColor: colors.glassFill,
        side: BorderSide(color: active ? colors.accent : colors.glassBorder),
        label: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : colors.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        onSelected: (_) => ref.read(searchProvider.notifier).setCategory(category),
      ),
    );
  }
}

class _RecentSearchesView extends StatelessWidget {
  final List<String> recents;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onRemove;
  final VoidCallback onClearAll;

  const _RecentSearchesView({
    required this.recents,
    required this.onSelect,
    required this.onRemove,
    required this.onClearAll,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);

    if (recents.isEmpty) {
      return ReimixEmptyState(
        icon: FontAwesomeIcons.magnifyingGlass,
        title: l10n.searchMusicPrompt,
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.recentSearches,
                style: AppTextStyles.labelMedium(color: colors.textSecondary),
              ),
            ),
            TextButton(onPressed: onClearAll, child: Text(l10n.clearAll)),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: recents
              .map(
                (q) => InputChip(
                  label: Text(q),
                  onPressed: () => onSelect(q),
                  onDeleted: () => onRemove(q),
                  deleteIcon: const FaIcon(FontAwesomeIcons.xmark, size: 11),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
