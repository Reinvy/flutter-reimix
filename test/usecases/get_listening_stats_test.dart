import 'package:flutter_test/flutter_test.dart';

import 'package:reimix/domain/entities/play_history.dart';
import 'package:reimix/domain/usecases/get_listening_stats.dart';

import '../helpers/test_fixtures.dart';

void main() {
  const useCase = GetListeningStats();

  final now = DateTime(2026, 5, 15, 14, 0);
  final sA = fakeSong(id: 1, title: 'Alpha', artist: 'Artist A', playCount: 10);
  final sB = fakeSong(id: 2, title: 'Beta', artist: 'Artist B', playCount: 4);
  final sC = fakeSong(id: 3, title: 'Gamma', artist: 'Artist A', playCount: 1);

  final history = [
    // Today (morning 9:00)
    PlayHistory(id: 1, song: sA, timestamp: DateTime(2026, 5, 15, 9, 0), durationMs: 180000),
    // Today (morning 9:30) -> peakHour = 9
    PlayHistory(id: 2, song: sA, timestamp: DateTime(2026, 5, 15, 9, 30), durationMs: 180000),
    // Yesterday (afternoon 15:00)
    PlayHistory(id: 3, song: sB, timestamp: DateTime(2026, 5, 14, 15, 0), durationMs: 240000),
    // 2 days ago (evening 19:00)
    PlayHistory(id: 4, song: sC, timestamp: DateTime(2026, 5, 13, 19, 0), durationMs: 120000),
    // 10 days ago (night 23:00) -> excluded from 7d, included in 30d
    PlayHistory(id: 5, song: sB, timestamp: DateTime(2026, 5, 5, 23, 0), durationMs: 300000),
    // 45 days ago -> excluded from 7d & 30d, included in allTime
    PlayHistory(id: 6, song: sB, timestamp: DateTime(2026, 3, 31, 22, 0), durationMs: 360000),
  ];

  group('GetListeningStats', () {
    test('days7 filters history to last 7 days and computes streak & peakHour', () {
      final stats = useCase([sA, sB, sC], history, timeframe: StatsTimeframe.days7, nowOverride: now);

      expect(stats.totalPlays, 4);
      expect(stats.uniqueSongsCount, 3);
      expect(stats.totalListenedMs, 720000);
      expect(stats.streak, 3); // May 15, 14, 13
      expect(stats.peakHour, 9);
      expect(stats.timeOfDayPlays, [2, 1, 1, 0]);
      expect(stats.topSongs.first.id, 1);
      expect(stats.topSongs.first.playCount, 2);
      expect(stats.topArtists.first.name, 'Artist A');
      expect(stats.topArtists.first.totalPlays, 3);
      expect(stats.weeklyMinutes.last, 6); // 360s = 6 min today
      expect(stats.recentHistory.first.id, 2); // newest first
    });

    test('days30 includes 10-day-old entry but excludes 45-day-old entry', () {
      final stats = useCase([sA, sB, sC], history, timeframe: StatsTimeframe.days30, nowOverride: now);

      expect(stats.totalPlays, 5);
      expect(stats.totalListenedMs, 1020000);
      expect(stats.timeOfDayPlays, [2, 1, 1, 1]);
    });

    test('allTime includes every history entry', () {
      final stats = useCase([sA, sB, sC], history, timeframe: StatsTimeframe.allTime, nowOverride: now);

      expect(stats.totalPlays, 6);
      expect(stats.totalListenedMs, 1380000);
      expect(stats.topSongs.first.id, 2); // 3 plays in full history
      expect(stats.topSongs.first.playCount, 3);
    });

    test('allTime falls back to song.playCount when history is empty', () {
      final stats = useCase([sA, sB, sC], const [], timeframe: StatsTimeframe.allTime, nowOverride: now);

      expect(stats.totalPlays, 0);
      expect(stats.streak, 0);
      expect(stats.peakHour, isNull);
      expect(stats.topSongs.map((s) => s.id), [1, 2, 3]);
      expect(stats.topArtists.first.name, 'Artist A');
      expect(stats.topArtists.first.totalPlays, 11);
    });
  });
}
