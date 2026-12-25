import '../entities/play_history.dart';
import '../entities/song.dart';

enum StatsTimeframe { days7, days30, allTime }

/// Aggregated listening statistics computed from the song library & play history.
class ListeningStats {
  final List<Song> topSongs;
  final List<ArtistStat> topArtists;
  final int totalListenedMs;
  final int totalPlays;
  final int uniqueSongsCount;
  final List<int> weeklyMinutes;
  final int streak;

  /// Breakdown by time of day: [morning (5-11), afternoon (12-16), evening (17-21), night (22-4)].
  final List<int> timeOfDayPlays;

  /// Hour of day (0..23) with highest listen count, or null if no history.
  final int? peakHour;

  /// Play history filtered to the selected timeframe, sorted newest first.
  final List<PlayHistory> recentHistory;

  const ListeningStats({
    required this.topSongs,
    required this.topArtists,
    required this.totalListenedMs,
    this.totalPlays = 0,
    this.uniqueSongsCount = 0,
    required this.weeklyMinutes,
    required this.streak,
    this.timeOfDayPlays = const [0, 0, 0, 0],
    this.peakHour,
    this.recentHistory = const [],
  });
}

class ArtistStat {
  final String name;
  final int totalPlays;

  const ArtistStat({required this.name, required this.totalPlays});
}

/// Computes [ListeningStats] from [allSongs] and [playHistory] for a [StatsTimeframe].
class GetListeningStats {
  const GetListeningStats();

  ListeningStats call(
    List<Song> allSongs,
    List<PlayHistory> playHistory, {
    StatsTimeframe timeframe = StatsTimeframe.allTime,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    final filteredHistory = switch (timeframe) {
      StatsTimeframe.days7 =>
        playHistory
            .where((h) => !h.timestamp.isBefore(todayStart.subtract(const Duration(days: 6))))
            .toList(),
      StatsTimeframe.days30 =>
        playHistory
            .where((h) => !h.timestamp.isBefore(todayStart.subtract(const Duration(days: 29))))
            .toList(),
      StatsTimeframe.allTime => List<PlayHistory>.from(playHistory),
    }..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // ── Totals ───────────────────────────────────────────────────────────────
    final totalMs = filteredHistory.fold<int>(0, (sum, h) => sum + h.durationMs);
    final totalPlays = filteredHistory.length;
    final uniqueSongsCount = filteredHistory.map((h) => h.song.id).toSet().length;

    // ── Top Songs & Artists ──────────────────────────────────────────────────
    final songsById = {for (final s in allSongs) s.id: s};
    List<Song> topSongs;
    final artistMap = <String, int>{};

    if (timeframe == StatsTimeframe.allTime && filteredHistory.isEmpty) {
      topSongs = [...allSongs]
        ..removeWhere((s) => s.playCount <= 0)
        ..sort((a, b) => b.playCount.compareTo(a.playCount));
      for (final s in allSongs) {
        final artist = s.artist?.trim();
        if (artist != null && artist.isNotEmpty && s.playCount > 0) {
          artistMap[artist] = (artistMap[artist] ?? 0) + s.playCount;
        }
      }
    } else {
      final songCounts = <int, int>{};
      for (final h in filteredHistory) {
        final sid = h.song.id;
        songCounts[sid] = (songCounts[sid] ?? 0) + 1;
        final artist = (songsById[sid]?.artist ?? h.song.artist)?.trim();
        if (artist != null && artist.isNotEmpty) {
          artistMap[artist] = (artistMap[artist] ?? 0) + 1;
        }
      }
      final ranked = songCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      topSongs = [
        for (final entry in ranked)
          (songsById[entry.key] ??
                  filteredHistory.firstWhere((h) => h.song.id == entry.key).song)
              .copyWith(playCount: entry.value),
      ];
    }

    final topArtists =
        artistMap.entries.map((e) => ArtistStat(name: e.key, totalPlays: e.value)).toList()
          ..sort((a, b) => b.totalPlays.compareTo(a.totalPlays));

    // ── Weekly buckets (always last 7 days for bar chart) ────────────────────
    final buckets = List<int>.filled(7, 0);
    for (final h in playHistory) {
      final playedDate = DateTime(h.timestamp.year, h.timestamp.month, h.timestamp.day);
      final diff = todayStart.difference(playedDate).inDays;
      if (diff >= 0 && diff < 7) {
        buckets[6 - diff] += (h.durationMs / 60000).round();
      }
    }

    // ── Time-of-day & peak hour ──────────────────────────────────────────────
    final tod = List<int>.filled(4, 0);
    final hourCounts = <int, int>{};
    for (final h in filteredHistory) {
      final hour = h.timestamp.hour;
      hourCounts[hour] = (hourCounts[hour] ?? 0) + 1;
      if (hour >= 5 && hour < 12) {
        tod[0]++;
      } else if (hour >= 12 && hour < 17) {
        tod[1]++;
      } else if (hour >= 17 && hour < 22) {
        tod[2]++;
      } else {
        tod[3]++;
      }
    }
    int? peakHour;
    if (hourCounts.isNotEmpty) {
      peakHour = hourCounts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    }

    // ── Streak (computed across all history) ─────────────────────────────────
    final playedDays = playHistory
        .map((h) => '${h.timestamp.year}-${h.timestamp.month}-${h.timestamp.day}')
        .toSet();

    int streak = 0;
    var cursor = todayStart;
    if (!playedDays.contains('${cursor.year}-${cursor.month}-${cursor.day}')) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (playedDays.contains('${cursor.year}-${cursor.month}-${cursor.day}')) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    return ListeningStats(
      topSongs: topSongs.take(20).toList(),
      topArtists: topArtists.take(10).toList(),
      totalListenedMs: totalMs,
      totalPlays: totalPlays,
      uniqueSongsCount: uniqueSongsCount,
      weeklyMinutes: buckets,
      streak: streak,
      timeOfDayPlays: tod,
      peakHour: peakHour,
      recentHistory: filteredHistory.take(40).toList(),
    );
  }
}
