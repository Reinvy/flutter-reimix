import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/mood_theme.dart';
import '../../domain/entities/album.dart';
import '../../domain/entities/artist.dart';
import '../../domain/entities/song.dart';
import 'di_providers.dart';

export 'di_providers.dart'
    show mediaStoreDatasourceProvider, songRepositoryProvider, statsRepositoryProvider;

// ── Library notifier ─────────────────────────────────────────────────────────

class LibraryNotifier extends AsyncNotifier<List<Song>> {
  @override
  Future<List<Song>> build() async {
    final repo = ref.read(songRepositoryProvider);
    final subscription = repo.watchAllSongs().listen((songs) {
      if (ref.mounted) {
        state = AsyncValue.data(songs);
      }
    });
    ref.onDispose(subscription.cancel);
    return repo.getAllSongs();
  }

  Future<void> scan() async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() => ref.read(songRepositoryProvider).scanAndSave());
    if (!ref.mounted) return;
    state = result;
    if (result is AsyncData) {
      ref.read(scanCompleteCountProvider.notifier).increment();
    }
  }
}

final libraryProvider = AsyncNotifierProvider<LibraryNotifier, List<Song>>(LibraryNotifier.new);

class ScanCompleteCountNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void increment() => state++;
}

final scanCompleteCountProvider = NotifierProvider<ScanCompleteCountNotifier, int>(
  ScanCompleteCountNotifier.new,
);

// ── Reactive Derived Providers ────────────────────────────────────────────────

/// Last 20 songs played, sorted by lastPlayedAt descending.
final recentlyPlayedProvider = FutureProvider<List<Song>>((ref) async {
  final songs = await ref.watch(libraryProvider.future);
  final played = songs.where((s) => s.lastPlayedAt != null).toList()
    ..sort((a, b) => b.lastPlayedAt!.compareTo(a.lastPlayedAt!));
  return played.take(20).toList();
});

/// All favorite songs (uncapped for smart playlists).
final allFavoritesProvider = FutureProvider<List<Song>>((ref) async {
  final songs = await ref.watch(libraryProvider.future);
  return songs.where((s) => s.isFavorite).toList();
});

/// Up to 12 favorite songs for Home preview.
final favoritesProvider = FutureProvider<List<Song>>((ref) async {
  final favs = await ref.watch(allFavoritesProvider.future);
  return favs.take(12).toList();
});

/// Most played songs (`playCount >= 1`), sorted by playCount descending.
final mostPlayedProvider = FutureProvider<List<Song>>((ref) async {
  final songs = await ref.watch(libraryProvider.future);
  final played = songs.where((s) => s.playCount >= 1).toList()
    ..sort((a, b) => b.playCount.compareTo(a.playCount));
  return played;
});

/// Top 20 played songs.
final topPlayedProvider = FutureProvider<List<Song>>((ref) async {
  final played = await ref.watch(mostPlayedProvider.future);
  return played.take(20).toList();
});

/// Songs never played.
final neverPlayedProvider = FutureProvider<List<Song>>((ref) async {
  final songs = await ref.watch(libraryProvider.future);
  return songs.where((s) => s.playCount == 0).toList();
});

/// Songs added within the last 7 days.
final addedThisWeekProvider = FutureProvider<List<Song>>((ref) async {
  final songs = await ref.watch(libraryProvider.future);
  final oneWeekAgo = DateTime.now().subtract(const Duration(days: 7));
  return songs.where((s) => s.dateAdded.isAfter(oneWeekAgo)).toList()
    ..sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
});

/// Songs tagged with a specific [MoodType] (falls back to all library songs
/// when empty so Mood Mix buttons always play music seamlessly).
final moodSongsProvider = FutureProvider.family<List<Song>, MoodType>((ref, mood) async {
  final songs = await ref.watch(libraryProvider.future);
  final tagged = songs.where((s) => s.moodTags.contains(mood)).toList();
  return tagged;
});

/// Reactive albums derived from [libraryProvider].
final albumsProvider = FutureProvider<List<Album>>((ref) async {
  final songs = await ref.watch(libraryProvider.future);
  final albumMap = <String, Album>{};
  for (final s in songs) {
    if (s.isOnline) continue;
    final name = (s.album?.trim().isNotEmpty ?? false) ? s.album!.trim() : 'Unknown Album';
    final existing = albumMap[name];
    if (existing == null) {
      albumMap[name] = Album(name: name, artist: s.artist, artPath: s.albumArtPath, songCount: 1);
    } else {
      albumMap[name] = existing.copyWith(
        artPath: existing.artPath ?? s.albumArtPath,
        songCount: existing.songCount + 1,
      );
    }
  }
  final list = albumMap.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  return list;
});

/// Reactive artists derived from [libraryProvider].
final artistsProvider = FutureProvider<List<Artist>>((ref) async {
  final songs = await ref.watch(libraryProvider.future);
  final artistMap = <String, int>{};
  for (final s in songs) {
    if (s.isOnline) continue;
    final name = (s.artist?.trim().isNotEmpty ?? false) ? s.artist!.trim() : 'Unknown Artist';
    artistMap[name] = (artistMap[name] ?? 0) + 1;
  }
  final list = artistMap.entries.map((e) => Artist(name: e.key, songCount: e.value)).toList()
    ..sort((a, b) => a.name.compareTo(b.name));
  return list;
});
