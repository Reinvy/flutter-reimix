import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/online_playlist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/online_music_repository.dart';
import 'di_providers.dart';
import 'library_provider.dart';

export '../../domain/entities/online_playlist.dart';

// ── YouTube Search Notifier ──────────────────────────────────────────────────

class YoutubeSearchNotifier extends Notifier<AsyncValue<List<Song>>> {
  @override
  AsyncValue<List<Song>> build() => const AsyncValue.data([]);

  Future<void> search(String query) async {
    if (query.trim().isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }
    state = const AsyncValue.loading();
    try {
      final songs = await ref.read(onlineMusicRepositoryProvider).searchSongs(query);
      if (!ref.mounted) return;
      state = AsyncValue.data(songs);
    } catch (e, stack) {
      if (!ref.mounted) return;
      state = AsyncValue.error(e, stack);
    }
  }
}

final youtubeSearchProvider =
    NotifierProvider<YoutubeSearchNotifier, AsyncValue<List<Song>>>(YoutubeSearchNotifier.new);

// ── Download Queue Notifier ──────────────────────────────────────────────────

class DownloadQueueNotifier extends Notifier<Map<String, double>> {
  final List<Song> _downloadQueue = [];
  final Set<String> _activeDownloads = {};
  final Map<String, DownloadCancelToken> _cancelTokens = {};
  final Map<String, String> _speeds = {};
  final Map<String, String> _etas = {};

  @override
  Map<String, double> build() {
    scheduleMicrotask(_loadQueue);
    return {};
  }

  bool isDownloading(String videoId) => state.containsKey(videoId);
  double? getProgress(String videoId) => state[videoId];
  bool isQueued(String videoId) => state[videoId] == -1.0;
  String getSpeed(String videoId) => _speeds[videoId] ?? '0 KB/s';
  String getEta(String videoId) => _etas[videoId] ?? '--:--';

  Future<void> _loadQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!ref.mounted) return;
      final queueJson = prefs.getString('pending_download_queue');
      if (queueJson != null) {
        final list = jsonDecode(queueJson) as List;
        final songs = list.map((item) => _mapToSong(item as Map<String, dynamic>)).toList();
        for (final song in songs) {
          _enqueue(song);
        }
      }
    } catch (_) {}
  }

  Future<void> _saveQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _downloadQueue.map(_songToMap).toList();
      await prefs.setString('pending_download_queue', jsonEncode(list));
    } catch (_) {}
  }

  void _enqueue(Song song) {
    final videoId = song.filePath.replaceFirst('youtube://', '');
    if (state.containsKey(videoId)) return;

    if (_activeDownloads.length < 3) {
      _activeDownloads.add(videoId);
      state = {...state, videoId: 0.0};
      _startDownload(song);
    } else {
      _downloadQueue.add(song);
      state = {...state, videoId: -1.0};
      _saveQueue();
    }
  }

  Future<bool> download(Song song, [WidgetRef? widgetRef]) async {
    final videoId = song.filePath.replaceFirst('youtube://', '');
    if (state.containsKey(videoId)) return false;
    _enqueue(song);
    return true;
  }

  void cancel(String videoId) {
    _cancelTokens[videoId]?.cancel();
    _downloadQueue.removeWhere((s) => s.filePath == 'youtube://$videoId');
    _activeDownloads.remove(videoId);
    _speeds.remove(videoId);
    _etas.remove(videoId);
    if (ref.mounted) {
      final updated = Map<String, double>.from(state)..remove(videoId);
      state = updated;
    }
    _saveQueue();
  }

  Future<void> _startDownload(Song song) async {
    final videoId = song.filePath.replaceFirst('youtube://', '');
    final token = DownloadCancelToken();
    _cancelTokens[videoId] = token;

    try {
      final repo = ref.read(onlineMusicRepositoryProvider);
      await repo.downloadSong(
        song,
        cancelToken: token,
        onProgress: (p) {
          _speeds[videoId] = p.speedLabel;
          _etas[videoId] = p.etaLabel;
          if (ref.mounted) {
            state = {...state, videoId: p.progress};
          }
        },
      );
    } catch (_) {
      // Handled gracefully; surfaced in Phase 8 Download Manager
    } finally {
      _cancelTokens.remove(videoId);
      _speeds.remove(videoId);
      _etas.remove(videoId);
      _activeDownloads.remove(videoId);

      if (ref.mounted) {
        final updated = Map<String, double>.from(state)..remove(videoId);
        state = updated;
        ref.invalidate(libraryProvider);
      }

      if (_downloadQueue.isNotEmpty) {
        final nextSong = _downloadQueue.removeAt(0);
        final nextVideoId = nextSong.filePath.replaceFirst('youtube://', '');
        _activeDownloads.add(nextVideoId);
        if (ref.mounted) {
          state = {...state, nextVideoId: 0.0};
        }
        _saveQueue();
        unawaited(_startDownload(nextSong));
      }
    }
  }

  Map<String, dynamic> _songToMap(Song song) => {
    'id': song.id,
    'filePath': song.filePath,
    'title': song.title,
    'artist': song.artist,
    'album': song.album,
    'durationMs': song.durationMs,
    'albumArtPath': song.albumArtPath,
    'dateAdded': song.dateAdded.toIso8601String(),
  };

  Song _mapToSong(Map<String, dynamic> map) => Song(
    id: map['id'] as int,
    filePath: map['filePath'] as String,
    title: map['title'] as String,
    artist: map['artist'] as String?,
    album: map['album'] as String?,
    durationMs: map['durationMs'] as int,
    albumArtPath: map['albumArtPath'] as String?,
    dateAdded: DateTime.tryParse(map['dateAdded'] as String) ?? DateTime.now(),
  );
}

final downloadQueueProvider =
    NotifierProvider<DownloadQueueNotifier, Map<String, double>>(DownloadQueueNotifier.new);

// ── Online Recent Searches Notifier ──────────────────────────────────────────

class OnlineRecentsNotifier extends AsyncNotifier<List<String>> {
  static const _key = 'online_recent_searches';

  @override
  FutureOr<List<String>> build() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_key) ?? [];
    } catch (_) {
      return [];
    }
  }

  Future<void> add(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;

    final current = state.value ?? [];
    final updated = [q, ...current.where((item) => item != q)].take(10).toList();
    state = AsyncValue.data(updated);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, updated);
    } catch (_) {}
  }

  Future<void> remove(String query) async {
    final current = state.value ?? [];
    final updated = current.where((item) => item != query).toList();
    state = AsyncValue.data(updated);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, updated);
    } catch (_) {}
  }

  Future<void> clear() async {
    state = const AsyncValue.data([]);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}

final onlineRecentsProvider = AsyncNotifierProvider<OnlineRecentsNotifier, List<String>>(
  OnlineRecentsNotifier.new,
);

// ── Online Search Autocomplete Suggestions ───────────────────────────────────

class OnlineSuggestNotifier extends Notifier<AsyncValue<List<String>>> {
  @override
  AsyncValue<List<String>> build() => const AsyncValue.data([]);

  Future<void> fetchSuggestions(String query) async {
    if (query.trim().isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }
    state = const AsyncValue.loading();
    try {
      final suggestions = await ref.read(onlineMusicRepositoryProvider).getSearchSuggestions(query);
      if (!ref.mounted) return;
      state = AsyncValue.data(suggestions);
    } catch (e, stack) {
      if (!ref.mounted) return;
      state = AsyncValue.error(e, stack);
    }
  }

  void clear() {
    state = const AsyncValue.data([]);
  }
}

final onlineSuggestProvider =
    NotifierProvider<OnlineSuggestNotifier, AsyncValue<List<String>>>(OnlineSuggestNotifier.new);

// ── Online Playlist Search Notifier ──────────────────────────────────────────

class YoutubePlaylistSearchNotifier extends Notifier<AsyncValue<List<OnlinePlaylist>>> {
  @override
  AsyncValue<List<OnlinePlaylist>> build() => const AsyncValue.data([]);

  Future<void> search(String query) async {
    if (query.trim().isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }
    state = const AsyncValue.loading();
    try {
      final playlists = await ref.read(onlineMusicRepositoryProvider).searchPlaylists(query);
      if (!ref.mounted) return;
      state = AsyncValue.data(playlists);
    } catch (e, stack) {
      if (!ref.mounted) return;
      state = AsyncValue.error(e, stack);
    }
  }

  void clear() {
    state = const AsyncValue.data([]);
  }
}

final youtubePlaylistSearchProvider =
    NotifierProvider<YoutubePlaylistSearchNotifier, AsyncValue<List<OnlinePlaylist>>>(
      YoutubePlaylistSearchNotifier.new,
    );

// ── Playlist Videos Provider ──────────────────────────────────────────────────

final playlistVideosProvider = FutureProvider.family<List<Song>, String>((ref, playlistId) {
  return ref.read(onlineMusicRepositoryProvider).getPlaylistVideos(playlistId);
});

// ── YouTube Trending Music Notifier ──────────────────────────────────────────

class YoutubeTrendingNotifier extends Notifier<AsyncValue<List<Song>>> {
  @override
  AsyncValue<List<Song>> build() => const AsyncValue.data([]);

  Future<void> fetchTrending() async {
    state = const AsyncValue.loading();
    try {
      final songs = await ref.read(onlineMusicRepositoryProvider).getTrendingMusic();
      if (!ref.mounted) return;
      state = AsyncValue.data(songs);
    } catch (e, stack) {
      if (!ref.mounted) return;
      state = AsyncValue.error(e, stack);
    }
  }
}

final youtubeTrendingProvider =
    NotifierProvider<YoutubeTrendingNotifier, AsyncValue<List<Song>>>(YoutubeTrendingNotifier.new);
