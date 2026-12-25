import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reimix/core/l10n/app_localizations.dart';
import 'package:reimix/core/theme/app_theme.dart';
import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/domain/entities/play_history.dart';
import 'package:reimix/domain/usecases/get_listening_stats.dart';
import 'package:reimix/presentation/providers/stats_provider.dart';
import 'package:reimix/presentation/screens/stats/stats_screen.dart';
import 'package:reimix/presentation/widgets/song_artwork.dart';

import '../helpers/test_fixtures.dart';

class _FakeStatsNotifier extends StatsNotifier {
  final ListeningStats _value;
  _FakeStatsNotifier(this._value);

  @override
  Future<ListeningStats> build() async => _value;
}

void main() {
  setUp(() {
    SongArtwork.enablePlatformArtwork = false;
  });

  Widget wrapWithStats(ListeningStats stats) {
    return ProviderScope(
      overrides: [
        statsProvider.overrideWith(() => _FakeStatsNotifier(stats)),
      ],
      child: MaterialApp(
        theme: AppTheme.buildTheme(Brightness.dark, MoodType.calm),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const StatsScreen(),
      ),
    );
  }

  group('StatsScreen', () {
    testWidgets('renders timeframe chips and empty state when no stats yet', (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        wrapWithStats(
          const ListeningStats(
            topSongs: [],
            topArtists: [],
            totalListenedMs: 0,
            weeklyMinutes: [0, 0, 0, 0, 0, 0, 0],
            streak: 0,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Listening Insights'), findsOneWidget);
      expect(find.text('7 Days'), findsOneWidget);
      expect(find.text('30 Days'), findsOneWidget);
      expect(find.text('All Time'), findsOneWidget);
      expect(
        find.text('Play a few songs to unlock your listening insights!'),
        findsOneWidget,
      );
    });

    testWidgets('renders Bento metrics, top songs, and top artists when populated', (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final top = fakeSong(id: 1, title: 'Starlight Drive', artist: 'Luna', playCount: 15);
      final stats = ListeningStats(
        topSongs: [top],
        topArtists: const [ArtistStat(name: 'Luna', totalPlays: 15)],
        totalListenedMs: 5400000, // 1h 30m
        totalPlays: 15,
        uniqueSongsCount: 1,
        weeklyMinutes: const [5, 10, 0, 15, 20, 10, 30],
        streak: 4,
        timeOfDayPlays: const [2, 3, 5, 5],
        peakHour: 21,
        recentHistory: [
          PlayHistory(
            id: 1,
            song: top,
            timestamp: DateTime.now(),
            durationMs: 210000,
          ),
        ],
      );

      await tester.pumpWidget(wrapWithStats(stats));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('1h 30m'), findsOneWidget);
      expect(find.text('15'), findsOneWidget);
      expect(find.text('21:00'), findsOneWidget);
      expect(find.text('Starlight Drive'), findsWidgets);
      expect(find.text('Luna'), findsWidgets);
    });
  });
}
