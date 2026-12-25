import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/mood_theme.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../domain/entities/song.dart';
import '../../providers/mood_provider.dart';
import '../../providers/online_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/ambient_mood_background.dart';
import '../../widgets/glassmorphic_card.dart';
import '../../widgets/playlist_picker_sheet.dart';
import '../../widgets/reimix_bottom_sheet.dart';
import '../../widgets/reimix_empty_state.dart';
import '../../widgets/reimix_section_header.dart';
import '../../widgets/reimix_snackbar.dart';
import '../../widgets/song_artwork.dart';
import '../../widgets/song_list_tile.dart';

class OnlineMusicScreen extends ConsumerStatefulWidget {
  const OnlineMusicScreen({super.key});

  @override
  ConsumerState<OnlineMusicScreen> createState() => _OnlineMusicScreenState();
}

class _OnlineMusicScreenState extends ConsumerState<OnlineMusicScreen> {
  late final TextEditingController _ctrl;
  late final FocusNode _focus;
  Timer? _suggestDebounce;
  int _selectedTab = 0; // 0: Songs, 1: Playlists
  String _submittedQuery = '';

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController();
    _focus = FocusNode()..addListener(() => setState(() {}));

    // Lazy-load trending only when the user visits the Online tab.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final trending = ref.read(youtubeTrendingProvider);
      if (trending.value == null || trending.value!.isEmpty) {
        ref.read(youtubeTrendingProvider.notifier).fetchTrending();
      }
    });
  }

  @override
  void dispose() {
    _suggestDebounce?.cancel();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onQueryChanged(String val) {
    _suggestDebounce?.cancel();
    if (val.trim().isEmpty) {
      _submittedQuery = '';
      setState(() {});
      ref.read(onlineSuggestProvider.notifier).clear();
      ref.read(youtubeSearchProvider.notifier).search('');
      ref.read(youtubePlaylistSearchProvider.notifier).clear();
      return;
    }
    setState(() {});
    _suggestDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      ref.read(onlineSuggestProvider.notifier).fetchSuggestions(val);
    });
  }

  void _triggerSearch(String query) {
    final clean = query.trim();
    if (clean.isEmpty) return;
    _suggestDebounce?.cancel();
    _ctrl.text = clean;
    _submittedQuery = clean;
    _focus.unfocus();
    setState(() {});
    ref.read(onlineSuggestProvider.notifier).clear();
    ref.read(youtubeSearchProvider.notifier).search(clean);
    ref.read(youtubePlaylistSearchProvider.notifier).search(clean);
    ref.read(onlineRecentsProvider.notifier).add(clean);
  }

  void _clearSearch() {
    _suggestDebounce?.cancel();
    _ctrl.clear();
    _submittedQuery = '';
    setState(() {});
    ref.read(youtubeSearchProvider.notifier).search('');
    ref.read(youtubePlaylistSearchProvider.notifier).clear();
    ref.read(onlineSuggestProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final activeMood = ref.watch(moodProvider);
    final tasks = ref.watch(downloadTasksProvider);
    final badgeCount = tasks.values
        .where(
          (t) =>
              t.status == DownloadTaskStatus.downloading ||
              t.status == DownloadTaskStatus.queued ||
              t.status == DownloadTaskStatus.failed,
        )
        .length;
    final hasFailed = tasks.values.any((t) => t.status == DownloadTaskStatus.failed);

    final query = _ctrl.text.trim();
    final recents = ref.watch(onlineRecentsProvider).value ?? [];
    final ytSuggestions = ref.watch(onlineSuggestProvider).value ?? [];

    final filteredRecents = recents
        .where((q) => q.toLowerCase().contains(query.toLowerCase()))
        .take(3)
        .toList();
    final combinedSuggestions = <String>[...filteredRecents];
    for (final s in ytSuggestions) {
      if (combinedSuggestions.length >= 10) break;
      if (!combinedSuggestions.any((x) => x.toLowerCase() == s.toLowerCase())) {
        combinedSuggestions.add(s);
      }
    }

    return Scaffold(
      body: AmbientMoodBackground(
        mood: activeMood,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // ── Header with Download Manager button ────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.screenPaddingH,
                  AppDimensions.sp16,
                  AppDimensions.screenPaddingH,
                  AppDimensions.sp8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.navOnline,
                            style: AppTextStyles.headlineMedium(color: colors.textPrimary)
                                .copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            l10n.onlineEmptyHint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall(color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppDimensions.sp12),
                    _DownloadManagerButton(
                      count: badgeCount,
                      hasFailed: hasFailed,
                      onTap: () => _showDownloadManagerSheet(context),
                    ),
                  ],
                ),
              ),

              // ── Search bar ──────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.screenPaddingH,
                  AppDimensions.sp8,
                  AppDimensions.screenPaddingH,
                  AppDimensions.sp12,
                ),
                child: GlassmorphicCard(
                  borderRadius: 18,
                  enableBlur: false,
                  padding: EdgeInsets.zero,
                  child: TextField(
                    controller: _ctrl,
                    focusNode: _focus,
                    style: AppTextStyles.bodyMedium(color: colors.textPrimary),
                    decoration: InputDecoration(
                      hintText: l10n.onlineSearchHint,
                      hintStyle: AppTextStyles.bodyMedium(color: colors.textSecondary),
                      prefixIcon: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: FaIcon(
                          FontAwesomeIcons.earthAmericas,
                          size: 16,
                          color: colors.accent,
                        ),
                      ),
                      suffixIcon: _ctrl.text.isNotEmpty
                          ? IconButton(
                              tooltip: l10n.clear,
                              icon: FaIcon(
                                FontAwesomeIcons.xmark,
                                size: 15,
                                color: colors.textSecondary,
                              ),
                              onPressed: _clearSearch,
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.sp16,
                        vertical: AppDimensions.sp12,
                      ),
                    ),
                    onChanged: _onQueryChanged,
                    onSubmitted: _triggerSearch,
                    textInputAction: TextInputAction.search,
                  ),
                ),
              ),

              // ── Main Content ───────────────────────────────────────────────
              Expanded(
                child: _focus.hasFocus && query.isNotEmpty
                    ? _buildSuggestionsList(combinedSuggestions, filteredRecents, colors)
                    : (_submittedQuery.isEmpty
                        ? _buildExploreView(recents, colors)
                        : _buildSearchResultsView(_submittedQuery, colors)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExploreView(List<String> recents, ReimixThemeColors colors) {
    final l10n = context.l10n;
    final trendingAsync = ref.watch(youtubeTrendingProvider);

    final radioCards = [
      (
        l10n.moodName(MoodType.calm),
        'Calm lofi study music',
        FontAwesomeIcons.mugHot,
        MoodTheme.of(MoodType.calm),
      ),
      (
        l10n.moodName(MoodType.sad),
        'Sad cinematic piano background',
        FontAwesomeIcons.cloudRain,
        MoodTheme.of(MoodType.sad),
      ),
      (
        l10n.moodName(MoodType.energetic),
        'Upbeat electronic workout music',
        FontAwesomeIcons.bolt,
        MoodTheme.of(MoodType.energetic),
      ),
      (
        l10n.moodName(MoodType.night),
        'Late night synthwave beats',
        FontAwesomeIcons.moon,
        MoodTheme.of(MoodType.night),
      ),
      (
        l10n.moodName(MoodType.focus),
        'Deep focus ambient instrumental',
        FontAwesomeIcons.brain,
        MoodTheme.of(MoodType.focus),
      ),
    ];

    final genrePills = const [
      ('Lo-Fi', 'lofi hip hop chill beats'),
      ('Acoustic', 'acoustic indie chill covers'),
      ('City Pop', 'japanese city pop classics'),
      ('Jazz Cafe', 'jazz cafe coffee shop music'),
      ('Piano', 'relaxing solo piano music'),
      ('Synthwave', 'retro synthwave chillwave'),
    ];

    return RefreshIndicator(
      color: colors.accent,
      onRefresh: () => ref.read(youtubeTrendingProvider.notifier).fetchTrending(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.only(bottom: 180),
        children: [
          ReimixSectionHeader(
            title: l10n.exploreMoodsOnline,
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.screenPaddingH,
              AppDimensions.sp8,
              AppDimensions.screenPaddingH,
              AppDimensions.sp12,
            ),
          ),
          SizedBox(
            height: 112,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
              itemCount: radioCards.length,
              itemBuilder: (_, idx) {
                final (label, query, icon, moodTheme) = radioCards[idx];
                return Padding(
                  padding: EdgeInsets.only(right: idx == radioCards.length - 1 ? 0 : 12),
                  child: _MoodRadioCard(
                    label: label,
                    icon: icon,
                    gradientColors: [moodTheme.orbPrimary, moodTheme.accent],
                    onTap: () => _triggerSearch(query),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppDimensions.sp12),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
              itemCount: genrePills.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final (label, q) = genrePills[idx];
                return ActionChip(
                  avatar: FaIcon(FontAwesomeIcons.radio, size: 12, color: colors.accent),
                  label: Text(
                    label,
                    style: AppTextStyles.labelSmall(color: colors.textPrimary)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                  backgroundColor: colors.glassFill,
                  side: BorderSide(color: colors.glassBorder),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  onPressed: () => _triggerSearch(q),
                );
              },
            ),
          ),
          const SizedBox(height: AppDimensions.sp12),
          ReimixSectionHeader(
            title: l10n.trendingMusic,
            actionLabel: l10n.retry,
            onAction: () => ref.read(youtubeTrendingProvider.notifier).fetchTrending(),
          ),
          _buildTrendingSection(trendingAsync, colors),
          if (recents.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.sp12),
            ReimixSectionHeader(
              title: l10n.recentSearches,
              actionLabel: l10n.clear,
              onAction: () => ref.read(onlineRecentsProvider.notifier).clear(),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
              child: Wrap(
                spacing: AppDimensions.sp8,
                runSpacing: AppDimensions.sp8,
                children: recents
                    .map(
                      (q) => InputChip(
                        label: Text(q),
                        backgroundColor: colors.glassFill,
                        side: BorderSide(color: colors.glassBorder),
                        onPressed: () => _triggerSearch(q),
                        onDeleted: () => ref.read(onlineRecentsProvider.notifier).remove(q),
                        deleteIcon: FaIcon(
                          FontAwesomeIcons.xmark,
                          size: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTrendingSection(AsyncValue<List<Song>> trendingAsync, ReimixThemeColors colors) {
    final l10n = context.l10n;
    return trendingAsync.when(
      loading: () => const SizedBox(
        height: 204,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
        child: GlassmorphicCard(
          enableBlur: false,
          borderRadius: 20,
          padding: const EdgeInsets.all(AppDimensions.sp20),
          child: Row(
            children: [
              FaIcon(FontAwesomeIcons.wifi, size: 22, color: colors.accent),
              const SizedBox(width: AppDimensions.sp12),
              Expanded(
                child: Text(
                  l10n.onlineLoadError,
                  style: AppTextStyles.bodySmall(color: colors.textSecondary),
                ),
              ),
              const SizedBox(width: AppDimensions.sp8),
              FilledButton(
                onPressed: () => ref.read(youtubeTrendingProvider.notifier).fetchTrending(),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
      ),
      data: (songs) {
        if (songs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
            child: GlassmorphicCard(
              enableBlur: false,
              borderRadius: 20,
              padding: const EdgeInsets.all(AppDimensions.sp20),
              child: Row(
                children: [
                  FaIcon(FontAwesomeIcons.earthAmericas, size: 20, color: colors.accent),
                  const SizedBox(width: AppDimensions.sp12),
                  Expanded(
                    child: Text(
                      l10n.onlineEmptyHint,
                      style: AppTextStyles.bodySmall(color: colors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return SizedBox(
          height: 214,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
            itemCount: songs.length,
            itemBuilder: (_, idx) {
              final song = songs[idx];
              return Padding(
                padding: EdgeInsets.only(right: idx == songs.length - 1 ? 0 : 12),
                child: _TrendingCard(
                  song: song,
                  colors: colors,
                  onTap: () => ref
                      .read(playerProvider.notifier)
                      .play(song, queue: songs, index: idx),
                  onDownload: () => _handleDownloadTap(song),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildSearchResultsView(String query, ReimixThemeColors colors) {
    final l10n = context.l10n;
    final searchAsync = ref.watch(youtubeSearchProvider);
    final playlistAsync = ref.watch(youtubePlaylistSearchProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.screenPaddingH,
            vertical: 6,
          ),
          child: Row(
            children: [
              _SegmentChip(
                label: l10n.songs,
                isSelected: _selectedTab == 0,
                colors: colors,
                onTap: () => setState(() => _selectedTab = 0),
              ),
              const SizedBox(width: 8),
              _SegmentChip(
                label: l10n.playlists,
                isSelected: _selectedTab == 1,
                colors: colors,
                onTap: () => setState(() => _selectedTab = 1),
              ),
            ],
          ),
        ),
        Expanded(
          child: _selectedTab == 0
              ? searchAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, _) => ReimixEmptyState(
                    icon: FontAwesomeIcons.wifi,
                    title: l10n.onlineLoadError,
                    actionLabel: l10n.retry,
                    onAction: () => _triggerSearch(query),
                  ),
                  data: (results) {
                    if (results.isEmpty) {
                      return ReimixEmptyState(
                        icon: FontAwesomeIcons.faceFrown,
                        title: l10n.noResultsFor(query),
                        subtitle: l10n.tryDifferentKeyword,
                      );
                    }
                    return _buildResultsList(results, colors);
                  },
                )
              : playlistAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, _) => ReimixEmptyState(
                    icon: FontAwesomeIcons.wifi,
                    title: l10n.onlineLoadError,
                    actionLabel: l10n.retry,
                    onAction: () => _triggerSearch(query),
                  ),
                  data: (playlists) {
                    if (playlists.isEmpty) {
                      return ReimixEmptyState(
                        icon: FontAwesomeIcons.list,
                        title: l10n.noResultsFor(query),
                        subtitle: l10n.tryDifferentKeyword,
                      );
                    }
                    return _buildPlaylistResultsList(playlists, colors);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildResultsList(List<Song> songs, ReimixThemeColors colors) {
    final currentPath = ref.watch(playerProvider.select((s) => s.currentSong?.filePath));

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.screenPaddingH,
        AppDimensions.sp8,
        AppDimensions.screenPaddingH,
        180,
      ),
      itemCount: songs.length,
      itemBuilder: (_, idx) {
        final song = songs[idx];
        final isPlaying = currentPath == song.filePath;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassmorphicCard(
            enableBlur: false,
            borderRadius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: SongListTile(
              song: song,
              isPlaying: isPlaying,
              onTap: () => ref
                  .read(playerProvider.notifier)
                  .play(song, queue: songs, index: idx),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _OnlineDownloadAction(
                    song: song,
                    colors: colors,
                    onDownload: () => _handleDownloadTap(song),
                  ),
                  IconButton(
                    tooltip: context.l10n.moreOptions,
                    icon: FaIcon(
                      FontAwesomeIcons.ellipsisVertical,
                      size: 14,
                      color: colors.textSecondary,
                    ),
                    padding: const EdgeInsets.all(6),
                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                    onPressed: () => showSongContextSheet(context, song: song),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlaylistResultsList(List<OnlinePlaylist> playlists, ReimixThemeColors colors) {
    final l10n = context.l10n;
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.screenPaddingH,
        AppDimensions.sp8,
        AppDimensions.screenPaddingH,
        180,
      ),
      itemCount: playlists.length,
      itemBuilder: (_, idx) {
        final p = playlists[idx];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassmorphicCard(
            enableBlur: false,
            borderRadius: 16,
            padding: EdgeInsets.zero,
            child: ListTile(
              onTap: () => _showPlaylistSheet(p),
              leading: SongArtwork(
                artPath: p.thumbnailUrl,
                size: 52,
                borderRadius: 12,
                fallbackIcon: FontAwesomeIcons.list,
              ),
              title: Text(
                p.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.titleMedium(color: colors.textPrimary)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                l10n.songsCount(p.videoCount),
                style: AppTextStyles.bodySmall(color: colors.textSecondary),
              ),
              trailing: FaIcon(
                FontAwesomeIcons.chevronRight,
                size: 13,
                color: colors.textSecondary,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSuggestionsList(
    List<String> suggestions,
    List<String> filteredRecents,
    ReimixThemeColors colors,
  ) {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 180),
      itemCount: suggestions.length,
      itemBuilder: (_, idx) {
        final suggestion = suggestions[idx];
        final isRecent = filteredRecents.contains(suggestion);
        return ListTile(
          onTap: () => _triggerSearch(suggestion),
          leading: FaIcon(
            isRecent ? FontAwesomeIcons.clockRotateLeft : FontAwesomeIcons.magnifyingGlass,
            size: 14,
            color: isRecent ? colors.accent : colors.textSecondary,
          ),
          title: Text(
            suggestion,
            style: AppTextStyles.bodyMedium(color: colors.textPrimary).copyWith(
              fontWeight: isRecent ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          trailing: FaIcon(
            FontAwesomeIcons.chevronRight,
            size: 12,
            color: colors.textSecondary,
          ),
        );
      },
    );
  }

  Future<void> _handleDownloadTap(Song song) async {
    final l10n = context.l10n;
    final added = await ref.read(downloadQueueProvider.notifier).download(song);
    if (!mounted) return;
    showReimixSnackBar(
      context,
      added ? l10n.downloadQueued : l10n.alreadyDownloadedOrQueued,
    );
  }

  void _showPlaylistSheet(OnlinePlaylist playlist) {
    showReimixBottomSheet<void>(
      context: context,
      builder: (_) => _OnlinePlaylistDetailSheet(playlist: playlist),
    );
  }

  void _showDownloadManagerSheet(BuildContext context) {
    showReimixBottomSheet<void>(
      context: context,
      builder: (_) => const _DownloadManagerSheet(),
    );
  }
}

// ── Supporting Widgets ───────────────────────────────────────────────────────

class _DownloadManagerButton extends StatelessWidget {
  final int count;
  final bool hasFailed;
  final VoidCallback onTap;

  const _DownloadManagerButton({
    required this.count,
    required this.hasFailed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final badgeColor = hasFailed ? Theme.of(context).colorScheme.error : colors.accent;

    return Tooltip(
      message: l10n.downloadManager,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colors.glassFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.glassBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FaIcon(FontAwesomeIcons.download, size: 15, color: colors.accent),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: AppTextStyles.numeric(fontSize: 11, color: Colors.white),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MoodRadioCard extends StatelessWidget {
  final String label;
  final FaIconData icon;
  final List<Color> gradientColors;
  final VoidCallback onTap;

  const _MoodRadioCard({
    required this.label,
    required this.icon,
    required this.gradientColors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 116,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: gradientColors.last.withValues(alpha: 0.25),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Positioned(
                right: -10,
                bottom: -10,
                child: FaIcon(
                  icon,
                  size: 54,
                  color: Colors.white.withValues(alpha: 0.22),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppDimensions.sp12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        shape: BoxShape.circle,
                      ),
                      child: FaIcon(icon, size: 14, color: Colors.white),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium(color: Colors.white)
                          .copyWith(fontWeight: FontWeight.w800),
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

class _TrendingCard extends ConsumerWidget {
  final Song song;
  final ReimixThemeColors colors;
  final VoidCallback onTap;
  final VoidCallback onDownload;

  const _TrendingCard({
    required this.song,
    required this.colors,
    required this.onTap,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final videoId = song.filePath.replaceFirst('youtube://', '');
    final task = ref.watch(downloadTasksProvider.select((map) => map[videoId]));
    final isLive = song.durationMs <= 0;

    final Widget downloadIcon = switch (task?.status) {
      DownloadTaskStatus.downloading => const SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
      ),
      DownloadTaskStatus.queued => const FaIcon(
        FontAwesomeIcons.clock,
        size: 12,
        color: Colors.white,
      ),
      DownloadTaskStatus.completed => const FaIcon(
        FontAwesomeIcons.check,
        size: 12,
        color: Colors.white,
      ),
      DownloadTaskStatus.failed => const FaIcon(
        FontAwesomeIcons.rotateRight,
        size: 12,
        color: Colors.white,
      ),
      null => const FaIcon(
        FontAwesomeIcons.download,
        size: 12,
        color: Colors.white,
      ),
    };

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 164,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                SongArtwork.fromSong(
                  song,
                  width: 164,
                  height: 138,
                  borderRadius: 18,
                ),
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isLive
                          ? Theme.of(context).colorScheme.error.withValues(alpha: 0.85)
                          : Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isLive
                          ? l10n.liveBadge
                          : formatDuration(Duration(milliseconds: song.durationMs)),
                      style: AppTextStyles.numeric(fontSize: 11, color: Colors.white),
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () {
                          if (task?.status == DownloadTaskStatus.downloading ||
                              task?.status == DownloadTaskStatus.queued) {
                            ref.read(downloadQueueProvider.notifier).cancel(videoId);
                          } else if (task?.status == DownloadTaskStatus.failed) {
                            ref.read(downloadQueueProvider.notifier).retry(videoId);
                          } else {
                            onDownload();
                          }
                        },
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          child: Center(child: downloadIcon),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: colors.accent,
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: FaIcon(
                            FontAwesomeIcons.play,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleMedium(color: colors.textPrimary)
                  .copyWith(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 2),
            Text(
              song.artist ?? l10n.unknownArtist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall(color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final ReimixThemeColors colors;
  final VoidCallback onTap;

  const _SegmentChip({
    required this.label,
    required this.isSelected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? colors.accent : colors.glassFill,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? colors.accent : colors.glassBorder,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelMedium(
            color: isSelected ? Colors.white : colors.textPrimary,
          ).copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _OnlineDownloadAction extends ConsumerWidget {
  final Song song;
  final ReimixThemeColors colors;
  final VoidCallback onDownload;

  const _OnlineDownloadAction({
    required this.song,
    required this.colors,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final videoId = song.filePath.replaceFirst('youtube://', '');
    final task = ref.watch(downloadTasksProvider.select((map) => map[videoId]));

    if (task == null) {
      return IconButton(
        tooltip: l10n.downloadManager,
        icon: FaIcon(FontAwesomeIcons.circleDown, size: 18, color: colors.accent),
        onPressed: onDownload,
      );
    }

    return switch (task.status) {
      DownloadTaskStatus.queued => IconButton(
          tooltip: l10n.cancel,
          icon: FaIcon(FontAwesomeIcons.clock, size: 16, color: colors.accent),
          onPressed: () => ref.read(downloadQueueProvider.notifier).cancel(videoId),
        ),
      DownloadTaskStatus.downloading => GestureDetector(
          onTap: () => ref.read(downloadQueueProvider.notifier).cancel(videoId),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: task.progress > 0 ? task.progress : null,
                  strokeWidth: 2.5,
                  color: colors.accent,
                ),
                Text(
                  '${(task.progress.clamp(0.0, 1.0) * 100).round()}',
                  style: AppTextStyles.numeric(fontSize: 10, color: colors.accent),
                ),
              ],
            ),
          ),
        ),
      DownloadTaskStatus.completed => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: FaIcon(FontAwesomeIcons.circleCheck, size: 18, color: colors.accent),
        ),
      DownloadTaskStatus.failed => IconButton(
          tooltip: l10n.retry,
          icon: FaIcon(
            FontAwesomeIcons.rotateRight,
            size: 16,
            color: Theme.of(context).colorScheme.error,
          ),
          onPressed: () => ref.read(downloadQueueProvider.notifier).retry(videoId),
        ),
    };
  }
}

class _OnlinePlaylistDetailSheet extends ConsumerWidget {
  final OnlinePlaylist playlist;

  const _OnlinePlaylistDetailSheet({required this.playlist});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final videosAsync = ref.watch(playlistVideosProvider(playlist.id));
    final currentPath = ref.watch(playerProvider.select((s) => s.currentSong?.filePath));
    final loadedSongs = videosAsync.value;
    final count = loadedSongs?.length ?? playlist.videoCount;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.screenPaddingH,
              AppDimensions.sp8,
              AppDimensions.screenPaddingH,
              AppDimensions.sp12,
            ),
            child: Row(
              children: [
                SongArtwork(
                  artPath: playlist.thumbnailUrl,
                  size: 56,
                  borderRadius: 14,
                  fallbackIcon: FontAwesomeIcons.list,
                ),
                const SizedBox(width: AppDimensions.sp12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        playlist.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleMedium(color: colors.textPrimary)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.songsCount(count),
                        style: AppTextStyles.bodySmall(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: loadedSongs == null || loadedSongs.isEmpty
                        ? null
                        : () {
                            ref
                                .read(playerProvider.notifier)
                                .play(loadedSongs.first, queue: loadedSongs, index: 0);
                            Navigator.pop(context);
                          },
                    icon: const FaIcon(FontAwesomeIcons.play, size: 12),
                    label: Text(l10n.playPlaylistQueue),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(width: AppDimensions.sp8),
                OutlinedButton.icon(
                  onPressed: loadedSongs == null || loadedSongs.isEmpty
                      ? null
                      : () => showPlaylistPickerSheet(context, songs: loadedSongs),
                  icon: const FaIcon(FontAwesomeIcons.folderPlus, size: 12),
                  label: Text(l10n.saveQueueAsPlaylist),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.accent,
                    side: BorderSide(color: colors.accent.withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.sp12),
          const Divider(height: 1),
          Expanded(
            child: videosAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => ReimixEmptyState(
                icon: FontAwesomeIcons.wifi,
                title: l10n.onlineLoadError,
                actionLabel: l10n.retry,
                onAction: () => ref.invalidate(playlistVideosProvider(playlist.id)),
              ),
              data: (songs) {
                if (songs.isEmpty) {
                  return ReimixEmptyState(
                    icon: FontAwesomeIcons.music,
                    title: l10n.noMusicFound,
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.sp12,
                    vertical: AppDimensions.sp8,
                  ),
                  itemCount: songs.length,
                  itemBuilder: (_, idx) {
                    final song = songs[idx];
                    final isPlaying = currentPath == song.filePath;
                    return SongListTile(
                      song: song,
                      isPlaying: isPlaying,
                      isCompact: true,
                      onTap: () {
                        ref
                            .read(playerProvider.notifier)
                            .play(song, queue: songs, index: idx);
                        Navigator.pop(context);
                      },
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _OnlineDownloadAction(
                            song: song,
                            colors: colors,
                            onDownload: () async {
                              final added = await ref
                                  .read(downloadQueueProvider.notifier)
                                  .download(song);
                              if (!context.mounted) return;
                              showReimixSnackBar(
                                context,
                                added ? l10n.downloadQueued : l10n.alreadyDownloadedOrQueued,
                              );
                            },
                          ),
                          IconButton(
                            tooltip: l10n.moreOptions,
                            icon: FaIcon(
                              FontAwesomeIcons.ellipsisVertical,
                              size: 13,
                              color: colors.textSecondary,
                            ),
                            padding: const EdgeInsets.all(6),
                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                            onPressed: () => showSongContextSheet(context, song: song),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DownloadManagerSheet extends ConsumerWidget {
  const _DownloadManagerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final tasks = ref.watch(downloadTasksProvider).values.toList();
    final hasCompleted = tasks.any((t) => t.status == DownloadTaskStatus.completed);

    tasks.sort((a, b) {
      const order = {
        DownloadTaskStatus.downloading: 0,
        DownloadTaskStatus.queued: 1,
        DownloadTaskStatus.failed: 2,
        DownloadTaskStatus.completed: 3,
      };
      return (order[a.status] ?? 4).compareTo(order[b.status] ?? 4);
    });

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.65,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.screenPaddingH,
              AppDimensions.sp8,
              AppDimensions.screenPaddingH,
              AppDimensions.sp8,
            ),
            child: Row(
              children: [
                FaIcon(FontAwesomeIcons.download, size: 18, color: colors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.downloadManager,
                    style: AppTextStyles.titleLarge(color: colors.textPrimary)
                        .copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                if (hasCompleted)
                  TextButton(
                    onPressed: () => ref.read(downloadQueueProvider.notifier).clearCompleted(),
                    child: Text(l10n.clear, style: TextStyle(color: colors.accent)),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: tasks.isEmpty
                ? ReimixEmptyState(
                    icon: FontAwesomeIcons.cloudArrowDown,
                    title: l10n.noActiveDownloads,
                    subtitle: l10n.onlineEmptyHint,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppDimensions.screenPaddingH),
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final task = tasks[idx];
                      return _DownloadTaskCard(task: task, colors: colors);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DownloadTaskCard extends ConsumerWidget {
  final DownloadTaskInfo task;
  final ReimixThemeColors colors;

  const _DownloadTaskCard({required this.task, required this.colors});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notifier = ref.read(downloadQueueProvider.notifier);
    final errorColor = Theme.of(context).colorScheme.error;

    final statusText = switch (task.status) {
      DownloadTaskStatus.downloading =>
        '${(task.progress.clamp(0.0, 1.0) * 100).round()}% · ${task.speedLabel} · ETA ${task.etaLabel}',
      DownloadTaskStatus.queued => l10n.queued,
      DownloadTaskStatus.completed => l10n.downloaded,
      DownloadTaskStatus.failed => task.errorMessage ?? l10n.downloadFailed,
    };

    return GlassmorphicCard(
      enableBlur: false,
      borderRadius: 16,
      padding: const EdgeInsets.all(AppDimensions.sp12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SongArtwork.fromSong(task.song, size: 46, borderRadius: 10),
              const SizedBox(width: AppDimensions.sp12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium(color: colors.textPrimary)
                          .copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      statusText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall(
                        color: task.status == DownloadTaskStatus.failed
                            ? errorColor
                            : colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (task.status == DownloadTaskStatus.failed)
                IconButton(
                  tooltip: l10n.retry,
                  icon: FaIcon(FontAwesomeIcons.rotateRight, size: 15, color: colors.accent),
                  onPressed: () => notifier.retry(task.videoId),
                ),
              IconButton(
                tooltip: l10n.remove,
                icon: FaIcon(FontAwesomeIcons.xmark, size: 15, color: colors.textSecondary),
                onPressed: () => notifier.dismissTask(task.videoId),
              ),
            ],
          ),
          if (task.status == DownloadTaskStatus.downloading ||
              task.status == DownloadTaskStatus.queued) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: task.status == DownloadTaskStatus.queued
                    ? null
                    : task.progress.clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: colors.accent.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
