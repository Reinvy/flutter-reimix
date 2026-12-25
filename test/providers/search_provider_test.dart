import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/providers/search_provider.dart';

import '../helpers/mock_repositories.dart';
import '../helpers/test_fixtures.dart';

void main() {
  late MockSongRepository mockSongRepo;
  late MockPlaylistRepository mockPlaylistRepo;

  final s1 = fakeSong(id: 1, title: 'Midnight Rain', artist: 'Luna', album: 'Night Sky');
  final s2 = fakeSong(id: 2, title: 'Starlight', artist: 'Luna', album: 'Night Sky');
  final s3 = fakeSong(id: 3, title: 'Morning Coffee', artist: 'Sol', album: 'Dawn');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockSongRepo = MockSongRepository();
    mockPlaylistRepo = MockPlaylistRepository();

    when(() => mockSongRepo.getAllSongs()).thenAnswer((_) async => [s1, s2, s3]);
    when(() => mockSongRepo.watchAllSongs()).thenAnswer((_) => const Stream.empty());
    when(() => mockPlaylistRepo.getAll()).thenAnswer(
      (_) async => [
        fakePlaylist(id: 1, name: 'Night Vibes', songs: [s1]),
        fakePlaylist(id: 2, name: 'Smart Fav', isSmartPlaylist: true, songs: [s3]),
      ],
    );
  });

  Future<ProviderContainer> makeContainer() async {
    final prefs = await SharedPreferences.getInstance();
    return ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        songRepositoryProvider.overrideWithValue(mockSongRepo),
        playlistRepositoryProvider.overrideWithValue(mockPlaylistRepo),
      ],
    );
  }

  group('SearchNotifier & searchResultsProvider', () {
    test('setQuery debounces query update by 300ms', () async {
      final container = await makeContainer();
      addTearDown(container.dispose);

      container.read(searchProvider.notifier).setQuery('night');

      // Immediately after setQuery: rawQuery updated, debouncedQuery still empty
      expect(container.read(searchProvider).rawQuery, 'night');
      expect(container.read(searchProvider).debouncedQuery, isEmpty);

      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(container.read(searchProvider).debouncedQuery, 'night');
    });

    test('searchResultsProvider computes accurate Album.songCount and matches moods', () async {
      final container = await makeContainer();
      addTearDown(container.dispose);

      container.read(searchProvider.notifier).selectRecent('night');
      final results = await container.read(searchResultsProvider.future);

      expect(results.songs.map((s) => s.id), [1, 2]);
      expect(results.albums.length, 1);
      expect(results.albums.first.name, 'Night Sky');
      expect(results.albums.first.songCount, 2);
      expect(results.playlists.length, 1);
      expect(results.playlists.first.name, 'Night Vibes');
      expect(results.moods, contains(MoodType.night));
    });

    test('commitSearch, removeRecent, and clearRecents persist to SharedPreferences', () async {
      final container = await makeContainer();
      addTearDown(container.dispose);

      final notifier = container.read(searchProvider.notifier);
      notifier.commitSearch('Luna');
      notifier.commitSearch('Coffee');
      notifier.commitSearch('Luna'); // moves to front without duplicating

      expect(container.read(searchProvider).recentSearches, ['Luna', 'Coffee']);

      notifier.removeRecent('Coffee');
      expect(container.read(searchProvider).recentSearches, ['Luna']);

      notifier.clearRecents();
      expect(container.read(searchProvider).recentSearches, isEmpty);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('local_recent_searches'), isEmpty);
    });

    test('setCategory updates selected SearchCategory', () async {
      final container = await makeContainer();
      addTearDown(container.dispose);

      expect(container.read(searchProvider).category, SearchCategory.all);
      container.read(searchProvider.notifier).setCategory(SearchCategory.albums);
      expect(container.read(searchProvider).category, SearchCategory.albums);
    });
  });
}
