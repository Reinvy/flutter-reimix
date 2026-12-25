import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/mood_theme.dart';
import '../../domain/entities/album.dart';
import '../../domain/entities/artist.dart';
import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import 'di_providers.dart';
import 'library_provider.dart';
import 'playlist_provider.dart';

enum SearchCategory { all, songs, albums, artists, playlists, moods }

class SearchState {
  final String rawQuery;
  final String debouncedQuery;
  final List<String> recentSearches;
  final SearchCategory category;

  const SearchState({
    this.rawQuery = '',
    this.debouncedQuery = '',
    this.recentSearches = const [],
    this.category = SearchCategory.all,
  });

  String get query => debouncedQuery;

  SearchState copyWith({
    String? rawQuery,
    String? debouncedQuery,
    List<String>? recentSearches,
    SearchCategory? category,
  }) {
    return SearchState(
      rawQuery: rawQuery ?? this.rawQuery,
      debouncedQuery: debouncedQuery ?? this.debouncedQuery,
      recentSearches: recentSearches ?? this.recentSearches,
      category: category ?? this.category,
    );
  }
}

class SearchNotifier extends Notifier<SearchState> {
  static const _prefsKey = 'local_recent_searches';
  Timer? _debounce;

  @override
  SearchState build() {
    ref.onDispose(() => _debounce?.cancel());
    final injected = ref.read(sharedPreferencesProvider);
    if (injected != null) {
      return SearchState(recentSearches: injected.getStringList(_prefsKey) ?? const []);
    }
    unawaited(_loadRecentsAsync());
    return const SearchState();
  }

  Future<void> _loadRecentsAsync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!ref.mounted) return;
      state = state.copyWith(recentSearches: prefs.getStringList(_prefsKey) ?? const []);
    } catch (_) {}
  }

  Future<void> _saveRecents(List<String> recents) async {
    try {
      final prefs = ref.read(sharedPreferencesProvider) ?? await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, recents);
    } catch (_) {}
  }

  void setQuery(String q) {
    _debounce?.cancel();
    if (q.trim().isEmpty) {
      state = state.copyWith(rawQuery: '', debouncedQuery: '');
      return;
    }
    state = state.copyWith(rawQuery: q);
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!ref.mounted) return;
      state = state.copyWith(debouncedQuery: q);
    });
  }

  void setCategory(SearchCategory category) {
    state = state.copyWith(category: category);
  }

  void selectRecent(String q) {
    _debounce?.cancel();
    state = state.copyWith(rawQuery: q, debouncedQuery: q);
  }

  void commitSearch(String q) {
    _debounce?.cancel();
    final trimmed = q.trim();
    if (trimmed.isEmpty) return;
    final updated = [trimmed, ...state.recentSearches.where((s) => s != trimmed)].take(10).toList();
    state = state.copyWith(rawQuery: trimmed, debouncedQuery: trimmed, recentSearches: updated);
    unawaited(_saveRecents(updated));
  }

  void removeRecent(String q) {
    final updated = state.recentSearches.where((s) => s != q).toList();
    state = state.copyWith(recentSearches: updated);
    unawaited(_saveRecents(updated));
  }

  void clearRecents() {
    state = state.copyWith(recentSearches: []);
    unawaited(_saveRecents(const []));
  }
}

final searchProvider = NotifierProvider<SearchNotifier, SearchState>(SearchNotifier.new);

class SearchResults {
  final List<Song> songs;
  final List<Album> albums;
  final List<Artist> artists;
  final List<Playlist> playlists;
  final List<MoodType> moods;

  const SearchResults({
    this.songs = const [],
    this.albums = const [],
    this.artists = const [],
    this.playlists = const [],
    this.moods = const [],
  });

  bool get isEmpty =>
      songs.isEmpty && albums.isEmpty && artists.isEmpty && playlists.isEmpty && moods.isEmpty;
}

final searchResultsProvider = FutureProvider<SearchResults>((ref) async {
  final q = ref.watch(searchProvider.select((s) => s.debouncedQuery.trim().toLowerCase()));
  if (q.isEmpty) return const SearchResults();

  final songsAll = await ref.watch(libraryProvider.future);
  final playlistsAll = await ref.watch(playlistProvider.future);

  final songs = songsAll
      .where(
        (s) =>
            s.title.toLowerCase().contains(q) ||
            (s.artist?.toLowerCase().contains(q) ?? false) ||
            (s.album?.toLowerCase().contains(q) ?? false),
      )
      .take(25)
      .toList();

  final albumMap = <String, Album>{};
  for (final s in songsAll) {
    if (s.isOnline) continue;
    final albumName = s.album?.trim();
    if (albumName != null && albumName.isNotEmpty && albumName.toLowerCase().contains(q)) {
      final existing = albumMap[albumName];
      if (existing == null) {
        albumMap[albumName] = Album(
          name: albumName,
          artist: s.artist,
          artPath: s.albumArtPath,
          songCount: 1,
        );
      } else {
        albumMap[albumName] = existing.copyWith(
          artPath: existing.artPath ?? s.albumArtPath,
          songCount: existing.songCount + 1,
        );
      }
    }
  }

  final artistMap = <String, Artist>{};
  for (final s in songsAll) {
    if (s.isOnline) continue;
    final artistName = s.artist?.trim();
    if (artistName != null && artistName.isNotEmpty && artistName.toLowerCase().contains(q)) {
      final existing = artistMap[artistName];
      artistMap[artistName] = Artist(name: artistName, songCount: (existing?.songCount ?? 0) + 1);
    }
  }

  final playlists = playlistsAll
      .where((p) => !p.isSmartPlaylist && p.name.toLowerCase().contains(q))
      .take(10)
      .toList();

  final moods = MoodType.values
      .where((m) => m.name.toLowerCase().contains(q))
      .toList();

  return SearchResults(
    songs: songs,
    albums: albumMap.values.take(10).toList(),
    artists: artistMap.values.take(10).toList(),
    playlists: playlists,
    moods: moods,
  );
});
