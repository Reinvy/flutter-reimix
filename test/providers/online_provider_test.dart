import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:reimix/domain/entities/song.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/providers/online_provider.dart';

import '../helpers/mock_repositories.dart';
import '../helpers/test_fixtures.dart';

void main() {
  late MockOnlineMusicRepository mockRepo;

  setUp(() {
    mockRepo = MockOnlineMusicRepository();
  });

  ProviderContainer makeContainer() => ProviderContainer(
    overrides: [onlineMusicRepositoryProvider.overrideWithValue(mockRepo)],
  );

  group('Online providers request-ID race guards', () {
    test('YoutubeSearchNotifier discards stale out-of-order response', () async {
      final first = Completer<List<Song>>();
      final second = Completer<List<Song>>();

      when(() => mockRepo.searchSongs('first')).thenAnswer((_) => first.future);
      when(() => mockRepo.searchSongs('second')).thenAnswer((_) => second.future);

      final container = makeContainer();
      addTearDown(container.dispose);

      final notifier = container.read(youtubeSearchProvider.notifier);
      final f1 = notifier.search('first');
      final f2 = notifier.search('second');

      final newerSongs = [fakeSong(id: -2, filePath: 'youtube://new', title: 'New Song')];
      final staleSongs = [fakeSong(id: -1, filePath: 'youtube://old', title: 'Old Song')];

      second.complete(newerSongs);
      await f2;
      first.complete(staleSongs);
      await f1;

      expect(container.read(youtubeSearchProvider).value, newerSongs);
    });

    test('YoutubePlaylistSearchNotifier discards stale response and respects clear', () async {
      final first = Completer<List<OnlinePlaylist>>();
      when(() => mockRepo.searchPlaylists('lofi')).thenAnswer((_) => first.future);

      final container = makeContainer();
      addTearDown(container.dispose);

      final notifier = container.read(youtubePlaylistSearchProvider.notifier);
      final f1 = notifier.search('lofi');
      notifier.clear();
      first.complete(const [
        OnlinePlaylist(id: 'PL1', title: 'Stale', videoCount: 5, thumbnailUrl: ''),
      ]);
      await f1;

      expect(container.read(youtubePlaylistSearchProvider).value, isEmpty);
    });

    test('OnlineSuggestNotifier discards stale autocomplete response', () async {
      final first = Completer<List<String>>();
      final second = Completer<List<String>>();
      when(() => mockRepo.getSearchSuggestions('a')).thenAnswer((_) => first.future);
      when(() => mockRepo.getSearchSuggestions('al')).thenAnswer((_) => second.future);

      final container = makeContainer();
      addTearDown(container.dispose);

      final notifier = container.read(onlineSuggestProvider.notifier);
      final f1 = notifier.fetchSuggestions('a');
      final f2 = notifier.fetchSuggestions('al');

      second.complete(['alan walker']);
      await f2;
      first.complete(['abc']);
      await f1;

      expect(container.read(onlineSuggestProvider).value, ['alan walker']);
    });

    test('YoutubeTrendingNotifier discards stale fetch response', () async {
      final first = Completer<List<Song>>();
      final second = Completer<List<Song>>();
      var call = 0;
      when(() => mockRepo.getTrendingMusic()).thenAnswer((_) {
        call++;
        return call == 1 ? first.future : second.future;
      });

      final container = makeContainer();
      addTearDown(container.dispose);

      final notifier = container.read(youtubeTrendingProvider.notifier);
      final f1 = notifier.fetchTrending();
      final f2 = notifier.fetchTrending();

      final latest = [fakeSong(id: -9, filePath: 'youtube://t2', title: 'Latest Trend')];
      second.complete(latest);
      await f2;
      first.complete([fakeSong(id: -8, filePath: 'youtube://t1', title: 'Stale Trend')]);
      await f1;

      expect(container.read(youtubeTrendingProvider).value, latest);
    });
  });
}
