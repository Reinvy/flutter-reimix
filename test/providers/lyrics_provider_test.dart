import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:reimix/domain/entities/lyrics.dart';
import 'package:reimix/presentation/providers/lyrics_provider.dart';

import '../helpers/mock_repositories.dart';
import '../helpers/test_fixtures.dart';

void main() {
  late MockLyricsRepository mockLyricsRepo;

  setUp(() {
    mockLyricsRepo = MockLyricsRepository();
  });

  ProviderContainer makeContainer() {
    return ProviderContainer(
      overrides: [lyricsRepositoryProvider.overrideWithValue(mockLyricsRepo)],
    );
  }

  Lyrics fakeLyrics(int songId, String text, {LyricsSource source = LyricsSource.cache}) => Lyrics(
    songId: songId,
    plainText: text,
    fetchedAt: DateTime(2026, 1, 1),
    source: source,
  );

  group('LyricsNotifier', () {
    test('returns cached lyrics immediately without hitting local or remote', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      when(() => mockLyricsRepo.getCachedLyrics(song1.id))
          .thenAnswer((_) async => fakeLyrics(song1.id, 'Cached words'));

      await container.read(lyricsProvider.notifier).loadLyrics(song1);

      final state = container.read(lyricsProvider);
      expect(state.lyrics?.plainText, 'Cached words');
      expect(state.lyrics?.source, LyricsSource.cache);
      expect(state.notFound, isFalse);
      verifyNever(() => mockLyricsRepo.loadLocalLrcFile(any(), any()));
      verifyNever(
        () => mockLyricsRepo.fetchLyrics(
          songId: any(named: 'songId'),
          title: any(named: 'title'),
          artist: any(named: 'artist'),
          durationSeconds: any(named: 'durationSeconds'),
        ),
      );
    });

    test('falls back to local .lrc before network fetch', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      when(() => mockLyricsRepo.getCachedLyrics(song1.id)).thenAnswer((_) async => null);
      when(() => mockLyricsRepo.loadLocalLrcFile(song1.id, song1.filePath)).thenAnswer(
        (_) async => fakeLyrics(song1.id, 'Local LRC', source: LyricsSource.lrcFile),
      );

      await container.read(lyricsProvider.notifier).loadLyrics(song1);

      expect(container.read(lyricsProvider).lyrics?.source, LyricsSource.lrcFile);
      verifyNever(
        () => mockLyricsRepo.fetchLyrics(
          songId: any(named: 'songId'),
          title: any(named: 'title'),
          artist: any(named: 'artist'),
          durationSeconds: any(named: 'durationSeconds'),
        ),
      );
    });

    test('fetches from LRCLIB when cache and local .lrc miss, sets notFound on null', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      when(() => mockLyricsRepo.getCachedLyrics(song1.id)).thenAnswer((_) async => null);
      when(() => mockLyricsRepo.loadLocalLrcFile(song1.id, song1.filePath))
          .thenAnswer((_) async => null);
      when(
        () => mockLyricsRepo.fetchLyrics(
          songId: song1.id,
          title: song1.title,
          artist: song1.artist!,
          durationSeconds: song1.durationMs ~/ 1000,
        ),
      ).thenAnswer((_) async => null);

      await container.read(lyricsProvider.notifier).loadLyrics(song1);

      expect(container.read(lyricsProvider).notFound, isTrue);
      expect(container.read(lyricsProvider).lyrics, isNull);
    });

    test('rapid-skip race guard discards stale responses', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final slowCompleter = Completer<Lyrics?>();
      when(() => mockLyricsRepo.getCachedLyrics(song1.id)).thenAnswer((_) => slowCompleter.future);
      when(() => mockLyricsRepo.getCachedLyrics(song2.id))
          .thenAnswer((_) async => fakeLyrics(song2.id, 'Song 2 lyrics'));

      final firstLoad = container.read(lyricsProvider.notifier).loadLyrics(song1);
      await container.read(lyricsProvider.notifier).loadLyrics(song2);

      // Complete stale song1 response AFTER song2 already resolved.
      slowCompleter.complete(fakeLyrics(song1.id, 'Stale song 1 lyrics'));
      await firstLoad;

      final state = container.read(lyricsProvider);
      expect(state.songId, song2.id);
      expect(state.lyrics?.plainText, 'Song 2 lyrics');
    });

    test('saveCustomLyrics saves and immediately updates state', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      when(() => mockLyricsRepo.saveCustomLyrics(song1.id, 'My custom line')).thenAnswer(
        (_) async => fakeLyrics(song1.id, 'My custom line', source: LyricsSource.custom),
      );

      await container.read(lyricsProvider.notifier).saveCustomLyrics(song1, 'My custom line');

      final state = container.read(lyricsProvider);
      expect(state.songId, song1.id);
      expect(state.lyrics?.plainText, 'My custom line');
      expect(state.lyrics?.source, LyricsSource.custom);
    });
  });
}
