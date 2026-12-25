import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rxdart/rxdart.dart';

import 'package:reimix/domain/entities/app_settings_entity.dart';
import 'package:reimix/domain/entities/song.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/providers/player_provider.dart';
import 'package:reimix/presentation/screens/now_playing/now_playing_screen.dart';
import 'package:reimix/presentation/screens/now_playing/widgets/waveform_seekbar.dart';
import 'package:reimix/presentation/widgets/song_artwork.dart';

import '../helpers/mock_repositories.dart';
import '../helpers/test_fixtures.dart';

Widget _wrapNowPlaying(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(home: NowPlayingScreen()),
  );
}

ProviderContainer _makeContainer(
  MockReimixAudioHandler handler,
  MockSettingsRepository settingsRepo, {
  bool isPlaying = true,
}) {
  final playbackSubject = BehaviorSubject<PlaybackState>.seeded(PlaybackState(playing: isPlaying));
  when(() => handler.positionStream).thenAnswer((_) => const Stream.empty());
  when(() => handler.durationStream).thenAnswer((_) => const Stream.empty());
  when(() => handler.bitrateStream).thenAnswer((_) => const Stream.empty());
  when(() => handler.playingStream).thenAnswer((_) => const Stream.empty());
  when(() => handler.playbackState).thenAnswer((_) => playbackSubject);
  when(() => handler.mediaItem).thenAnswer((_) => BehaviorSubject<MediaItem?>.seeded(null));
  when(() => handler.currentBitrate).thenReturn(null);
  when(() => handler.currentIndex).thenReturn(0);

  return ProviderContainer(
    overrides: [
      audioHandlerProvider.overrideWithValue(handler),
      settingsRepositoryProvider.overrideWithValue(settingsRepo),
    ],
  );
}

void main() {
  late MockReimixAudioHandler mockHandler;
  late MockSettingsRepository mockSettingsRepo;
  late ProviderContainer container;

  setUpAll(() {
    registerFallbackValue(song1);
    registerFallbackValue(<Song>[]);
    registerFallbackValue(Duration.zero);
    registerFallbackValue(const AppSettingsEntity());
  });

  setUp(() {
    SongArtwork.enablePlatformArtwork = false;
    mockHandler = MockReimixAudioHandler();
    mockSettingsRepo = MockSettingsRepository();
    when(() => mockSettingsRepo.getSettings()).thenReturn(const AppSettingsEntity());
    when(() => mockSettingsRepo.saveSettings(any())).thenReturn(null);
    when(() => mockSettingsRepo.updateSettings(any())).thenReturn(const AppSettingsEntity());
    container = _makeContainer(mockHandler, mockSettingsRepo);
  });

  tearDown(() => container.dispose());

  group('NowPlayingScreen – no song loaded', () {
    testWidgets('renders without crash when currentSong is null', (tester) async {
      await tester.pumpWidget(_wrapNowPlaying(container));
      await tester.pump();
      expect(find.byType(NowPlayingScreen), findsOneWidget);
    });
  });

  group('NowPlayingScreen – song loaded', () {
    setUp(() {
      when(
        () => mockHandler.playFromSong(
          any(),
          queue: any(named: 'queue'),
          queueIndex: any(named: 'queueIndex'),
          initialPosition: any(named: 'initialPosition'),
          autoPlay: any(named: 'autoPlay'),
        ),
      ).thenAnswer((_) async {});
      when(() => mockHandler.currentSong).thenReturn(song1);
    });

    testWidgets('WaveformSeekbar widget is present', (tester) async {
      await container.read(playerProvider.notifier).play(song1);

      await tester.pumpWidget(_wrapNowPlaying(container));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(WaveformSeekbar), findsOneWidget);
    });

    testWidgets('song title and artist are displayed', (tester) async {
      await container.read(playerProvider.notifier).play(song1);

      await tester.pumpWidget(_wrapNowPlaying(container));
      await tester.pump();

      expect(find.text(song1.title), findsOneWidget);
      expect(find.text(song1.artist!), findsOneWidget);
    });

    testWidgets('dragging WaveformSeekbar calls seek on the player', (tester) async {
      when(() => mockHandler.seek(any())).thenAnswer((_) async {});

      final songWithDuration = fakeSong(id: 1, durationMs: 180000);
      await container.read(playerProvider.notifier).play(songWithDuration);

      await tester.pumpWidget(_wrapNowPlaying(container));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.drag(find.byType(WaveformSeekbar), const Offset(80, 0));
      await tester.pump();

      verify(() => mockHandler.seek(any())).called(greaterThanOrEqualTo(1));
    });
  });
}
