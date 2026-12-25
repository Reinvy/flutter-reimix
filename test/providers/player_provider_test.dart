import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rxdart/rxdart.dart';

import 'package:reimix/core/errors/app_exceptions.dart';
import 'package:reimix/domain/entities/app_settings_entity.dart';
import 'package:reimix/domain/entities/song.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/providers/player_provider.dart';

import '../helpers/mock_repositories.dart';
import '../helpers/test_fixtures.dart';

ProviderContainer _makeContainer(
  MockReimixAudioHandler mock, {
  MockSongRepository? songRepo,
  MockSettingsRepository? settingsRepo,
  Stream<AudioException>? audioErrors,
}) {
  final playbackSubject = BehaviorSubject<PlaybackState>.seeded(PlaybackState());

  when(() => mock.positionStream).thenAnswer((_) => const Stream.empty());
  when(() => mock.durationStream).thenAnswer((_) => const Stream.empty());
  when(() => mock.bitrateStream).thenAnswer((_) => const Stream.empty());
  when(() => mock.playingStream).thenAnswer((_) => const Stream.empty());
  when(() => mock.playbackState).thenAnswer((_) => playbackSubject);
  when(() => mock.mediaItem).thenAnswer((_) => BehaviorSubject<MediaItem?>.seeded(null));
  when(() => mock.currentBitrate).thenReturn(null);
  when(() => mock.currentIndex).thenReturn(0);
  when(() => mock.audioErrors).thenAnswer((_) => audioErrors ?? const Stream.empty());

  return ProviderContainer(
    overrides: [
      audioHandlerProvider.overrideWithValue(mock),
      if (songRepo != null) songRepositoryProvider.overrideWithValue(songRepo),
      if (settingsRepo != null) settingsRepositoryProvider.overrideWithValue(settingsRepo),
    ],
  );
}

void main() {
  late MockReimixAudioHandler mockHandler;
  late MockSongRepository mockSongRepo;
  late MockSettingsRepository mockSettingsRepo;
  late ProviderContainer container;

  setUpAll(() {
    registerFallbackValue(song1);
    registerFallbackValue(<Song>[]);
    registerFallbackValue(Duration.zero);
    registerFallbackValue(AudioServiceShuffleMode.none);
    registerFallbackValue(const AppSettingsEntity());
  });

  setUp(() {
    mockHandler = MockReimixAudioHandler();
    mockSongRepo = MockSongRepository();
    mockSettingsRepo = MockSettingsRepository();
    when(() => mockSettingsRepo.getSettings()).thenReturn(const AppSettingsEntity());
    when(() => mockSettingsRepo.saveSettings(any())).thenReturn(null);
    when(() => mockSongRepo.getAllSongs()).thenAnswer((_) async => [song1, song2]);
    when(() => mockSongRepo.watchAllSongs()).thenAnswer((_) => const Stream.empty());
    container = _makeContainer(
      mockHandler,
      songRepo: mockSongRepo,
      settingsRepo: mockSettingsRepo,
    );
  });

  tearDown(() {
    container.dispose();
  });

  group('PlayerProvider – initial state', () {
    test('starts with empty/default values', () {
      final state = container.read(playerProvider);

      expect(state.currentSong, isNull);
      expect(state.queue, isEmpty);
      expect(state.isPlaying, isFalse);
      expect(state.isLoading, isFalse);
      expect(state.position, Duration.zero);
      expect(state.shuffleMode, ShuffleMode.off);
      expect(state.repeatMode, RepeatMode.off);
      expect(state.volume, 1.0);
      expect(state.pitch, 1.0);
      expect(state.hasAbLoop, isFalse);
    });
  });

  group('PlayerProvider.play', () {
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

    test('sets currentSong synchronously', () async {
      await container.read(playerProvider.notifier).play(song1);

      expect(container.read(playerProvider).currentSong, equals(song1));
    });

    test('sets isLoading to true while handler call is in flight', () async {
      PlayerState? stateBeforeHandler;
      when(
        () => mockHandler.playFromSong(
          any(),
          queue: any(named: 'queue'),
          queueIndex: any(named: 'queueIndex'),
          initialPosition: any(named: 'initialPosition'),
          autoPlay: any(named: 'autoPlay'),
        ),
      ).thenAnswer((_) async {
        stateBeforeHandler = container.read(playerProvider);
      });

      await container.read(playerProvider.notifier).play(song1);

      expect(stateBeforeHandler?.isLoading, isTrue);
    });

    test('stores full queue when provided', () async {
      final queue = [song1, song2];
      await container.read(playerProvider.notifier).play(song1, queue: queue);

      expect(container.read(playerProvider).queue, equals(queue));
    });

    test('uses single-song queue when no queue passed', () async {
      await container.read(playerProvider.notifier).play(song1);

      expect(container.read(playerProvider).queue, [song1]);
    });
  });

  group('PlayerProvider.stop', () {
    setUp(() {
      when(() => mockHandler.stop()).thenAnswer((_) async {});
      when(
        () => mockHandler.playFromSong(
          any(),
          queue: any(named: 'queue'),
          queueIndex: any(named: 'queueIndex'),
          initialPosition: any(named: 'initialPosition'),
          autoPlay: any(named: 'autoPlay'),
        ),
      ).thenAnswer((_) async {});
    });

    test('resets state to defaults', () async {
      await container.read(playerProvider.notifier).play(song1);
      await container.read(playerProvider.notifier).stop();

      final state = container.read(playerProvider);
      expect(state.currentSong, isNull);
      expect(state.isPlaying, isFalse);
    });
  });

  group('PlayerProvider.toggleShuffle & skipToNext', () {
    setUp(() {
      when(() => mockHandler.setShuffleMode(any())).thenAnswer((_) async {});
      when(() => mockHandler.skipToNext()).thenAnswer((_) async {});
      when(() => mockHandler.currentSong).thenReturn(song2);
    });

    test('toggles shuffleMode off -> on -> off', () async {
      await container.read(playerProvider.notifier).toggleShuffle();
      expect(container.read(playerProvider).shuffleMode, ShuffleMode.on);

      await container.read(playerProvider.notifier).toggleShuffle();
      expect(container.read(playerProvider).shuffleMode, ShuffleMode.off);
    });

    test('updates currentSong from handler after skipToNext', () async {
      await container.read(playerProvider.notifier).skipToNext();
      expect(container.read(playerProvider).currentSong, equals(song2));
    });
  });

  group('PlayerProvider – Reimix 2.0 controls, queue, A-B loop & favorites', () {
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
      when(() => mockHandler.setVolume(any())).thenAnswer((_) async {});
      when(() => mockHandler.setSpeed(any())).thenAnswer((_) async {});
      when(() => mockHandler.setPitch(any())).thenAnswer((_) async {});
      when(() => mockHandler.insertNext(any())).thenAnswer((_) async {});
      when(() => mockHandler.enqueue(any())).thenAnswer((_) async {});
      when(() => mockHandler.moveQueueItem(any(), any())).thenAnswer((_) async {});
      when(() => mockHandler.removeQueueItemAt(any())).thenAnswer((_) async {});
      when(() => mockHandler.clearQueue()).thenAnswer((_) async {});
      when(() => mockHandler.currentSong).thenReturn(song1);
      when(() => mockHandler.currentQueue).thenReturn([song1, song2]);
    });

    test('setVolume, setSpeed, and setPitch clamp & forward to handler', () async {
      await container.read(playerProvider.notifier).setVolume(0.5);
      await container.read(playerProvider.notifier).setSpeed(1.5);
      await container.read(playerProvider.notifier).setPitch(1.25);

      final s = container.read(playerProvider);
      expect(s.volume, 0.5);
      expect(s.speed, 1.5);
      expect(s.pitch, 1.25);
      verify(() => mockHandler.setVolume(0.5)).called(1);
      verify(() => mockHandler.setSpeed(1.5)).called(1);
      verify(() => mockHandler.setPitch(1.25)).called(1);
    });

    test('playNext, addToQueue, reorderQueue, removeFromQueue, clearQueue', () async {
      final notifier = container.read(playerProvider.notifier);
      await notifier.play(song1, queue: [song1]);

      await notifier.playNext(song2);
      verify(() => mockHandler.insertNext(song2)).called(1);

      await notifier.addToQueue(song3);
      verify(() => mockHandler.enqueue(song3)).called(1);

      await notifier.reorderQueue(1, 0);
      verify(() => mockHandler.moveQueueItem(1, 0)).called(1);

      await notifier.removeFromQueue(0);
      verify(() => mockHandler.removeQueueItemAt(0)).called(1);

      await notifier.clearQueue();
      verify(() => mockHandler.clearQueue()).called(1);
      expect(container.read(playerProvider).currentSong, isNull);
      expect(container.read(playerProvider).queue, isEmpty);
    });

    test('A-B loop validates B > A and clears cleanly', () {
      final notifier = container.read(playerProvider.notifier);

      notifier.setLoopPointA(const Duration(seconds: 10));
      // Invalid B <= A ignored
      notifier.setLoopPointB(const Duration(seconds: 8));
      expect(container.read(playerProvider).hasAbLoop, isFalse);

      notifier.setLoopPointB(const Duration(seconds: 25));
      expect(container.read(playerProvider).hasAbLoop, isTrue);
      expect(container.read(playerProvider).loopPointA, const Duration(seconds: 10));
      expect(container.read(playerProvider).loopPointB, const Duration(seconds: 25));

      notifier.clearAbLoop();
      expect(container.read(playerProvider).hasAbLoop, isFalse);
    });

    test('toggleFavorite upserts online song before toggling favorite', () async {
      final online = fakeSong(id: -5, filePath: 'youtube://xyz', title: 'Stream Track');
      final persisted = online.copyWith(id: 99);
      final favorited = persisted.copyWith(isFavorite: true);

      when(() => mockHandler.currentSong).thenReturn(online);
      when(() => mockSongRepo.upsertSong(online)).thenAnswer((_) async => persisted);
      when(() => mockSongRepo.toggleFavorite(99)).thenAnswer((_) async => favorited);

      final notifier = container.read(playerProvider.notifier);
      await notifier.play(online);
      await notifier.toggleFavorite(online);

      verify(() => mockSongRepo.upsertSong(online)).called(1);
      verify(() => mockSongRepo.toggleFavorite(99)).called(1);
      expect(container.read(playerProvider).currentSong?.isFavorite, isTrue);
    });

    test('sleep timer ticks down, fades volume, and cancels cleanly', () async {
      await container.read(playerProvider.notifier).setVolume(0.8);
      container.read(playerProvider.notifier).startSleepTimer(const Duration(seconds: 10));
      expect(container.read(playerProvider).sleepTimeLeft, equals(const Duration(seconds: 10)));

      await Future<void>.delayed(const Duration(milliseconds: 1100));
      verify(() => mockHandler.setVolume(any())).called(2);

      container.read(playerProvider.notifier).cancelSleepTimer();
      expect(container.read(playerProvider).sleepTimeLeft, isNull);
    });

    test('resets isLoading to false when audioErrors emits an AudioException', () async {
      final errController = StreamController<AudioException>.broadcast();
      addTearDown(errController.close);

      final errContainer = _makeContainer(
        mockHandler,
        songRepo: mockSongRepo,
        settingsRepo: mockSettingsRepo,
        audioErrors: errController.stream,
      );
      addTearDown(errContainer.dispose);

      final online = fakeSong(id: -10, filePath: 'youtube://err1', title: 'Online Track');
      final completer = Completer<void>();
      when(
        () => mockHandler.playFromSong(
          any(),
          queue: any(named: 'queue'),
          queueIndex: any(named: 'queueIndex'),
          initialPosition: any(named: 'initialPosition'),
          autoPlay: any(named: 'autoPlay'),
        ),
      ).thenAnswer((_) => completer.future);

      final playFuture = errContainer.read(playerProvider.notifier).play(online);
      expect(errContainer.read(playerProvider).isLoading, isTrue);

      errController.add(
        const AudioException(
          'Could not load online stream',
          type: AudioErrorType.network,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(errContainer.read(playerProvider).isLoading, isFalse);

      completer.complete();
      await playFuture;
    });
  });
}
