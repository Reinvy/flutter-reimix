import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rxdart/rxdart.dart';

import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/domain/entities/app_settings_entity.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/providers/mood_provider.dart';
import 'package:reimix/presentation/screens/home/home_screen.dart';
import 'package:reimix/presentation/widgets/song_artwork.dart';

import '../helpers/mock_repositories.dart';

late MockReimixAudioHandler mockHandler;
late MockSettingsRepository mockSettingsRepo;
late MockSongRepository mockSongRepo;
late MockPlaylistRepository mockPlaylistRepo;

Widget _wrapHome({MoodType initialMood = MoodType.calm}) {
  return ProviderScope(
    overrides: [
      moodProvider.overrideWith(() => MoodNotifier(initialMood)),
      audioHandlerProvider.overrideWithValue(mockHandler),
      settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
      songRepositoryProvider.overrideWithValue(mockSongRepo),
      playlistRepositoryProvider.overrideWithValue(mockPlaylistRepo),
    ],
    child: const MaterialApp(home: HomeScreen()),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const AppSettingsEntity());
  });

  setUp(() {
    SongArtwork.enablePlatformArtwork = false;
    mockSettingsRepo = MockSettingsRepository();
    mockSongRepo = MockSongRepository();
    mockPlaylistRepo = MockPlaylistRepository();
    mockHandler = MockReimixAudioHandler();

    when(() => mockSettingsRepo.getSettings()).thenReturn(const AppSettingsEntity());
    when(() => mockSettingsRepo.saveSettings(any())).thenReturn(null);
    when(() => mockSettingsRepo.updateSettings(any())).thenReturn(const AppSettingsEntity());
    when(() => mockSongRepo.getAllSongs()).thenAnswer((_) async => []);
    when(() => mockSongRepo.watchAllSongs()).thenAnswer((_) => const Stream.empty());
    when(() => mockPlaylistRepo.getAll()).thenAnswer((_) async => []);

    final playbackSubject = BehaviorSubject<PlaybackState>.seeded(PlaybackState());
    when(() => mockHandler.positionStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.durationStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.bitrateStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.playingStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.playbackState).thenAnswer((_) => playbackSubject);
    when(() => mockHandler.mediaItem).thenAnswer((_) => BehaviorSubject<MediaItem?>.seeded(null));
    when(() => mockHandler.currentBitrate).thenReturn(null);
    when(() => mockHandler.currentIndex).thenReturn(0);
  });

  group('MoodSelector – rendering', () {
    testWidgets('all 5 mood labels are visible', (tester) async {
      await tester.pumpWidget(_wrapHome());
      await tester.pump();

      expect(find.text('Calm'), findsOneWidget);
      expect(find.text('Sad'), findsOneWidget);
      expect(find.text('Energetic'), findsOneWidget);
      expect(find.text('Night'), findsOneWidget);
      expect(find.text('Focus'), findsOneWidget);
    });
  });

  group('MoodSelector – interaction', () {
    testWidgets('tapping Sad card updates moodProvider state', (tester) async {
      final container = ProviderContainer(
        overrides: [
          moodProvider.overrideWith(() => MoodNotifier(MoodType.calm)),
          audioHandlerProvider.overrideWithValue(mockHandler),
          settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
          songRepositoryProvider.overrideWithValue(mockSongRepo),
          playlistRepositoryProvider.overrideWithValue(mockPlaylistRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump();

      await tester.ensureVisible(find.text('Sad'));
      await tester.tap(find.text('Sad'));
      await tester.pump();

      expect(container.read(moodProvider), MoodType.sad);
    });

    testWidgets('tapping Focus card updates moodProvider state', (tester) async {
      final container = ProviderContainer(
        overrides: [
          moodProvider.overrideWith(() => MoodNotifier(MoodType.calm)),
          audioHandlerProvider.overrideWithValue(mockHandler),
          settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
          songRepositoryProvider.overrideWithValue(mockSongRepo),
          playlistRepositoryProvider.overrideWithValue(mockPlaylistRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump();

      await tester.ensureVisible(find.text('Focus'));
      await tester.tap(find.text('Focus'));
      await tester.pump();

      expect(container.read(moodProvider), MoodType.focus);
    });
  });
}
