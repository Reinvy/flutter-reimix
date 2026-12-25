import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rxdart/rxdart.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:reimix/core/l10n/app_localizations.dart';
import 'package:reimix/core/theme/app_theme.dart';
import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/domain/entities/app_settings_entity.dart';
import 'package:reimix/domain/entities/online_playlist.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/screens/online/online_music_screen.dart';
import 'package:reimix/presentation/widgets/song_artwork.dart';

import '../helpers/mock_repositories.dart';
import '../helpers/test_fixtures.dart';

void main() {
  late MockOnlineMusicRepository mockOnlineRepo;
  late MockReimixAudioHandler mockHandler;
  late MockSettingsRepository mockSettingsRepo;

  setUpAll(() {
    registerFallbackValue(const AppSettingsEntity());
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SongArtwork.enablePlatformArtwork = false;
    mockOnlineRepo = MockOnlineMusicRepository();
    mockHandler = MockReimixAudioHandler();
    mockSettingsRepo = MockSettingsRepository();

    when(() => mockSettingsRepo.getSettings()).thenReturn(const AppSettingsEntity());
    when(() => mockSettingsRepo.saveSettings(any())).thenReturn(null);

    when(() => mockHandler.positionStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.durationStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.bitrateStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.playingStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.playbackState).thenAnswer(
      (_) => BehaviorSubject<PlaybackState>.seeded(PlaybackState()),
    );
    when(() => mockHandler.mediaItem).thenAnswer(
      (_) => BehaviorSubject<MediaItem?>.seeded(null),
    );
    when(() => mockHandler.audioErrors).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.currentBitrate).thenReturn(null);
    when(() => mockHandler.currentIndex).thenReturn(0);

    when(() => mockOnlineRepo.getTrendingMusic()).thenAnswer(
      (_) async => [
        fakeSong(
          id: -1,
          filePath: 'youtube://trend1',
          title: 'Trending Track One',
          artist: 'Artist A',
          durationMs: 210000,
        ),
        fakeSong(
          id: -2,
          filePath: 'youtube://live1',
          title: 'Live Stream Radio',
          artist: 'Radio Channel',
          durationMs: 0,
        ),
      ],
    );
    when(() => mockOnlineRepo.getSearchSuggestions(any())).thenAnswer(
      (_) async => ['lofi hip hop', 'lofi study'],
    );
    when(() => mockOnlineRepo.searchSongs(any())).thenAnswer(
      (_) async => [
        fakeSong(
          id: -10,
          filePath: 'youtube://search1',
          title: 'Found Chill Track',
          artist: 'Chill Artist',
          durationMs: 185000,
        ),
      ],
    );
    when(() => mockOnlineRepo.searchPlaylists(any())).thenAnswer(
      (_) async => const [
        OnlinePlaylist(
          id: 'PLtest1',
          title: 'Chill Study Playlist',
          videoCount: 18,
          thumbnailUrl: '',
        ),
      ],
    );
    when(() => mockOnlineRepo.getPlaylistVideos('PLtest1')).thenAnswer(
      (_) async => [
        fakeSong(
          id: -20,
          filePath: 'youtube://plSong1',
          title: 'Playlist Track Alpha',
          artist: 'Alpha Artist',
          durationMs: 200000,
        ),
        fakeSong(
          id: -21,
          filePath: 'youtube://plSong2',
          title: 'Playlist Track Beta',
          artist: 'Beta Artist',
          durationMs: 220000,
        ),
      ],
    );
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        onlineMusicRepositoryProvider.overrideWithValue(mockOnlineRepo),
        audioHandlerProvider.overrideWithValue(mockHandler),
        settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        theme: AppTheme.buildTheme(Brightness.light, MoodType.calm),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const OnlineMusicScreen(),
      ),
    );
  }

  group('OnlineMusicScreen', () {
    testWidgets('unfocusing search field before submit keeps Explore view visible', (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Explore Mood Radios'), findsOneWidget);
      expect(find.text('LIVE'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'lofi');
      await tester.pump(const Duration(milliseconds: 300));

      // Unfocus without submitting
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Explore Mood Radios'), findsOneWidget);
      expect(find.text('No results for "lofi"'), findsNothing);
    });

    testWidgets('submitting search opens Playlists tab and detail sheet with actual count & actions', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final field = find.byType(TextField);
      await tester.enterText(field, 'lofi');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Found Chill Track'), findsOneWidget);
      expect(find.byTooltip('More options'), findsOneWidget);

      // Switch to Playlists tab
      await tester.tap(find.text('Playlists'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Chill Study Playlist'), findsOneWidget);
      expect(find.text('18 songs'), findsOneWidget);

      // Open online playlist detail sheet
      await tester.tap(find.text('Chill Study Playlist'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Playlist Track Alpha'), findsOneWidget);
      expect(find.text('Playlist Track Beta'), findsOneWidget);
      // Updated actual count from loaded videos (2 songs instead of stale 18)
      expect(find.text('2 songs'), findsOneWidget);
      expect(find.text('Play Playlist'), findsOneWidget);
      expect(find.text('Save as Playlist'), findsOneWidget);
    });
  });
}
