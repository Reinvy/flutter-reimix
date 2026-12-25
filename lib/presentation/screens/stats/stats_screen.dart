import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/play_history.dart';
import '../../../domain/usecases/get_listening_stats.dart';
import '../../providers/mood_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/stats_provider.dart';
import '../../widgets/ambient_mood_background.dart';
import '../../widgets/glassmorphic_card.dart';
import '../../widgets/reimix_empty_state.dart';
import '../../widgets/reimix_section_header.dart';
import '../../widgets/song_artwork.dart';

/// Listening Insights / Wrapped Dashboard with timeframe filtering,
/// 2x2 Bento metrics, interactive 7-day chart, Time-of-Day rhythm breakdown,
/// playable Top Songs, tappable Top Artists, and grouped History Timeline.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final mood = ref.watch(moodProvider);
    final timeframe = ref.watch(statsTimeframeProvider);
    final statsAsync = ref.watch(statsProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: FaIcon(FontAwesomeIcons.chevronLeft, size: 17, color: colors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(l10n.stats, style: AppTextStyles.headlineMedium(color: colors.textPrimary)),
      ),
      body: AmbientMoodBackground(
        mood: mood,
        child: SafeArea(
          child: statsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ReimixEmptyState(icon: FontAwesomeIcons.circleExclamation, title: '$e'),
            data: (stats) => _StatsDashboard(
              stats: stats,
              timeframe: timeframe,
              onTimeframeChanged: (tf) => ref.read(statsTimeframeProvider.notifier).setTimeframe(tf),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatsDashboard extends ConsumerStatefulWidget {
  final ListeningStats stats;
  final StatsTimeframe timeframe;
  final ValueChanged<StatsTimeframe> onTimeframeChanged;

  const _StatsDashboard({
    required this.stats,
    required this.timeframe,
    required this.onTimeframeChanged,
  });

  @override
  ConsumerState<_StatsDashboard> createState() => _StatsDashboardState();
}

class _StatsDashboardState extends ConsumerState<_StatsDashboard> {
  int? _selectedBarIndex;
  bool _showAllSongs = false;

  String _formatTotal(int ms) {
    final hours = ms ~/ 3600000;
    final minutes = (ms % 3600000) ~/ 60000;
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }

  String _formatHour(int? hour) {
    if (hour == null) return '—';
    return '${hour.toString().padLeft(2, '0')}:00';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final s = widget.stats;
    final topMax = s.topSongs.isNotEmpty ? math.max(1, s.topSongs.first.playCount) : 1;
    final visibleSongs = _showAllSongs ? s.topSongs.length : math.min(5, s.topSongs.length);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // Timeframe Filter Chips
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.screenPaddingH,
              8,
              AppDimensions.screenPaddingH,
              14,
            ),
            child: Wrap(
              spacing: 8,
              children: [
                _TimeframeChip(
                  label: l10n.timeframe7d,
                  selected: widget.timeframe == StatsTimeframe.days7,
                  onTap: () => widget.onTimeframeChanged(StatsTimeframe.days7),
                ),
                _TimeframeChip(
                  label: l10n.timeframe30d,
                  selected: widget.timeframe == StatsTimeframe.days30,
                  onTap: () => widget.onTimeframeChanged(StatsTimeframe.days30),
                ),
                _TimeframeChip(
                  label: l10n.timeframeAll,
                  selected: widget.timeframe == StatsTimeframe.allTime,
                  onTap: () => widget.onTimeframeChanged(StatsTimeframe.allTime),
                ),
              ],
            ),
          ),
        ),

        // 2x2 Bento Metrics Grid
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
          sliver: SliverGrid.count(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.5,
            children: [
              _MetricCard(
                label: l10n.totalTime,
                value: _formatTotal(s.totalListenedMs),
                icon: FontAwesomeIcons.headphones,
                accent: colors.accent,
              ),
              _MetricCard(
                label: l10n.streak,
                value: l10n.daysCount(s.streak),
                icon: FontAwesomeIcons.fire,
                accent: Colors.orangeAccent,
              ),
              _MetricCard(
                label: l10n.totalPlays,
                value: '${s.totalPlays}',
                icon: FontAwesomeIcons.circlePlay,
                accent: const Color(0xFF4FC3F7),
              ),
              _MetricCard(
                label: l10n.peakHour,
                value: _formatHour(s.peakHour),
                icon: FontAwesomeIcons.clock,
                accent: const Color(0xFF9C84F5),
              ),
            ],
          ),
        ),

        if (s.totalPlays == 0 && s.topSongs.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: ReimixEmptyState(
              icon: FontAwesomeIcons.chartSimple,
              title: l10n.noStatsYet,
            ),
          )
        else ...[
          // Interactive 7-Day Bar Chart
          SliverToBoxAdapter(child: ReimixSectionHeader(title: l10n.last7Days)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
              child: GlassmorphicCard(
                borderRadius: 22,
                enableBlur: false,
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (_selectedBarIndex != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '${s.weeklyMinutes[_selectedBarIndex!]} ${l10n.minutes}',
                          style: AppTextStyles.numeric(fontSize: 13, color: colors.accent),
                        ),
                      ),
                    _InteractiveBarChart(
                      buckets: s.weeklyMinutes,
                      selectedIndex: _selectedBarIndex,
                      accent: colors.accent,
                      onSelect: (idx) => setState(() => _selectedBarIndex = idx),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Time-of-Day Rhythm Breakdown
          SliverToBoxAdapter(child: ReimixSectionHeader(title: l10n.timeOfDay)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
              child: _TimeOfDayCard(counts: s.timeOfDayPlays),
            ),
          ),

          // Top Songs
          if (s.topSongs.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: ReimixSectionHeader(
                title: l10n.topSongs,
                actionLabel: s.topSongs.length > 5
                    ? (_showAllSongs ? l10n.showLess : l10n.seeAll)
                    : null,
                onAction: s.topSongs.length > 5
                    ? () => setState(() => _showAllSongs = !_showAllSongs)
                    : null,
              ),
            ),
            SliverList.builder(
              itemCount: visibleSongs,
              itemBuilder: (context, i) {
                final song = s.topSongs[i];
                final frac = song.playCount / topMax;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.screenPaddingH,
                    vertical: 2,
                  ),
                  leading: Stack(
                    children: [
                      SongArtwork.fromSong(song, size: 46, borderRadius: 12),
                      Positioned(
                        left: 0,
                        top: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: colors.accent,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(10),
                              bottomRight: Radius.circular(8),
                            ),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: AppTextStyles.numeric(fontSize: 9.5, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                  title: Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleMedium(color: colors.textPrimary),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.artist ?? l10n.unknownArtist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelSmall(color: colors.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: frac.clamp(0.05, 1.0),
                          minHeight: 4,
                          backgroundColor: colors.divider,
                          color: colors.accent,
                        ),
                      ),
                    ],
                  ),
                  trailing: Text(
                    l10n.playsCount(song.playCount),
                    style: AppTextStyles.numeric(fontSize: 11, color: colors.textSecondary),
                  ),
                  onTap: () => ref.read(playerProvider.notifier).play(
                    song,
                    queue: s.topSongs,
                    index: i,
                  ),
                );
              },
            ),
          ],

          // Top Artists
          if (s.topArtists.isNotEmpty) ...[
            SliverToBoxAdapter(child: ReimixSectionHeader(title: l10n.topArtists)),
            SliverList.builder(
              itemCount: math.min(6, s.topArtists.length),
              itemBuilder: (context, i) {
                final artist = s.topArtists[i];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.screenPaddingH,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: colors.accent.withValues(alpha: 0.16),
                    child: Text(
                      artist.name.isNotEmpty ? artist.name[0].toUpperCase() : '?',
                      style: TextStyle(color: colors.accent, fontWeight: FontWeight.w800),
                    ),
                  ),
                  title: Text(
                    artist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleMedium(color: colors.textPrimary),
                  ),
                  trailing: Text(
                    l10n.playsCount(artist.totalPlays),
                    style: AppTextStyles.numeric(fontSize: 11, color: colors.textSecondary),
                  ),
                  onTap: () {
                    final encoded = Uri.encodeQueryComponent(artist.name);
                    context.push('/library/detail/artist?name=$encoded');
                  },
                );
              },
            ),
          ],

          // Recent Listening History Timeline
          if (s.recentHistory.isNotEmpty) ...[
            SliverToBoxAdapter(child: ReimixSectionHeader(title: l10n.recentHistory)),
            SliverToBoxAdapter(
              child: _GroupedHistorySection(history: s.recentHistory.take(15).toList()),
            ),
          ],
        ],

        const SliverToBoxAdapter(child: SizedBox(height: 60)),
      ],
    );
  }
}

class _TimeframeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TimeframeChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = ReimixThemeColors.of(context);
    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      selectedColor: colors.accent,
      backgroundColor: colors.glassFill,
      side: BorderSide(color: selected ? colors.accent : colors.glassBorder),
      label: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.white : colors.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final FaIconData icon;
  final Color accent;

  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final colors = ReimixThemeColors.of(context);
    return GlassmorphicCard(
      borderRadius: 20,
      enableBlur: false,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(child: FaIcon(icon, size: 14, color: accent)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.numeric(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              Text(label, style: AppTextStyles.labelSmall(color: colors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _InteractiveBarChart extends StatelessWidget {
  final List<int> buckets;
  final int? selectedIndex;
  final Color accent;
  final ValueChanged<int> onSelect;

  const _InteractiveBarChart({
    required this.buckets,
    required this.selectedIndex,
    required this.accent,
    required this.onSelect,
  });

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final colors = ReimixThemeColors.of(context);
    final maxVal = buckets.isEmpty ? 1 : math.max(1, buckets.reduce(math.max));
    final now = DateTime.now();

    return SizedBox(
      height: 140,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(buckets.length, (i) {
          final value = buckets[i];
          final frac = (value / maxVal).clamp(0.06, 1.0);
          final isToday = i == buckets.length - 1;
          final isSelected = selectedIndex == i;
          final day = now.subtract(Duration(days: buckets.length - 1 - i));
          final dayLabel = _days[(day.weekday - 1) % 7];

          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(i),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        width: 22,
                        height: 98 * frac,
                        decoration: BoxDecoration(
                          color: isSelected || isToday
                              ? accent
                              : (value > 0
                                    ? accent.withValues(alpha: 0.45)
                                    : colors.divider.withValues(alpha: 0.5)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    dayLabel,
                    style: AppTextStyles.labelSmall(
                      color: isToday || isSelected ? accent : colors.textSecondary,
                    ).copyWith(fontSize: 10.5),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _TimeOfDayCard extends StatelessWidget {
  final List<int> counts;
  const _TimeOfDayCard({required this.counts});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final total = math.max(1, counts.fold<int>(0, (sum, c) => sum + c));
    final segments = [
      (l10n.morning, counts[0], const Color(0xFFFFB74D)),
      (l10n.afternoon, counts[1], const Color(0xFF4FC3F7)),
      (l10n.evening, counts[2], const Color(0xFFFF7AA2)),
      (l10n.night, counts[3], const Color(0xFF9C84F5)),
    ];

    return GlassmorphicCard(
      borderRadius: 20,
      enableBlur: false,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: segments.map((seg) {
          final (label, count, color) = seg;
          final pct = count / total;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 78,
                  child: Text(label, style: AppTextStyles.labelSmall(color: colors.textPrimary)),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 8,
                      backgroundColor: colors.divider,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 34,
                  child: Text(
                    '${(pct * 100).round()}%',
                    textAlign: TextAlign.right,
                    style: AppTextStyles.numeric(fontSize: 11, color: colors.textSecondary),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _GroupedHistorySection extends StatelessWidget {
  final List<PlayHistory> history;
  const _GroupedHistorySection({required this.history});

  String _groupLabel(AppLocalizations l10n, DateTime ts) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(ts.year, ts.month, ts.day);
    final diff = today.difference(date).inDays;
    if (diff == 0) return l10n.today;
    if (diff == 1) return l10n.yesterday;
    return l10n.earlier;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final grouped = <String, List<PlayHistory>>{};
    for (final h in history) {
      final key = _groupLabel(l10n, h.timestamp);
      (grouped[key] ??= []).add(h);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: grouped.entries.map((entry) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 4),
                child: Text(
                  entry.key,
                  style: AppTextStyles.labelSmall(color: colors.accent).copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ...entry.value.map(
                (h) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: SongArtwork.fromSong(h.song, size: 38, borderRadius: 10),
                  title: Text(
                    h.song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMedium(color: colors.textPrimary).copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    h.song.artist ?? l10n.unknownArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSmall(color: colors.textSecondary),
                  ),
                  trailing: Text(
                    '${h.timestamp.hour.toString().padLeft(2, '0')}:${h.timestamp.minute.toString().padLeft(2, '0')}',
                    style: AppTextStyles.numeric(fontSize: 10.5, color: colors.textSecondary),
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}
