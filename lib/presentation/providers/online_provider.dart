import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/notification_service.dart';
import '../../domain/entities/online_playlist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/online_music_repository.dart';
import 'di_providers.dart';
import 'error_log_provider.dart';
import 'library_provider.dart';

export '../../domain/entities/online_playlist.dart';

// ── Download Task Metadata ───────────────────────────────────────────────────

enum DownloadTaskStatus { queued, downloading, completed, failed }

class DownloadTaskInfo {
  final Song song;
  final String videoId;
  final DownloadTaskStatus status;
  final double progress;
  final String speedLabel;
  final String etaLabel;
  final String? errorMessage;

  const DownloadTaskInfo({
    required this.song,
    required this.videoId,
    required this.status,
    this.progress = 0.0,
    this.speedLabel = '0 KB/s',
    this.etaLabel = '--:--',
    this.errorMessage,
  });

  DownloadTaskInfo copyWith({
    DownloadTaskStatus? status,
    double? progress,
    String? speedLabel,
    String? etaLabel,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DownloadTaskInfo(
      song: song,
      videoId: videoId,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      speedLabel: speedLabel ?? this.speedLabel,
      etaLabel: etaLabel ?? this.etaLabel,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class DownloadTasksNotifier extends Notifier<Map<String, DownloadTaskInfo>> {
  @override
  Map<String, DownloadTaskInfo> build() => {};

  void put(DownloadTaskInfo info) {
    state = {...state, info.videoId: info};
  }

  void update(String videoId, DownloadTaskInfo Function(DownloadTaskInfo current) fn) {
    final current = state[videoId];
    if (current == null) return;
    state = {...state, videoId: fn(current)};
  }

  void remove(String videoId) {
    if (!state.containsKey(videoId)) return;
    final next = Map<String, DownloadTaskInfo>.from(state)..remove(videoId);
    state = next;
  }

  void clearCompleted() {
    final next = Map<String, DownloadTaskInfo>.from(state)
      ..removeWhere((_, v) => v.status == DownloadTaskStatus.completed);
    state = next;
  }
}

final downloadTasksProvider =
    NotifierProvider<DownloadTasksNotifier, Map<String, DownloadTaskInfo>>(
      DownloadTasksNotifier.new,
    );

// ── YouTube Search Notifier ──────────────────────────────────────────────────

class YoutubeSearchNotifier extends Notifier<AsyncValue<List<Song>>> {
  int _requestId = 0;

  @override
  AsyncValue<List<Song>> build() => const AsyncValue.data([]);

  Future<void> search(String query) async {
    final reqId = ++_requestId;
    if (query.trim().isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }
    state = const AsyncValue.loading();
    try {
      final songs = await ref.read(onlineMusicRepositoryProvider).searchSongs(query);
      if (!ref.mounted || reqId != _requestId) return;
      state = AsyncValue.data(songs);
    } catch (e, stack) {
      if (!ref.mounted || reqId != _requestId) return;
      state = AsyncValue.error(e, stack);
    }
  }
}

final youtubeSearchProvider =
    NotifierProvider<YoutubeSearchNotifier, AsyncValue<List<Song>>>(YoutubeSearchNotifier.new);

// ── Download Queue Notifier ──────────────────────────────────────────────────

class DownloadQueueNotifier extends Notifier<Map<String, double>> {
  static const int maxConcurrentDownloads = 3;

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

  bool isCompleted(String videoId) =>
      ref.read(downloadTasksProvider)[videoId]?.status == DownloadTaskStatus.completed;

  bool isFailed(String videoId) =>
      ref.read(downloadTasksProvider)[videoId]?.status == DownloadTaskStatus.failed;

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

  String _extractVideoId(Song song) => song.filePath.replaceFirst('youtube://', '');

  void _enqueue(Song song) {
    final videoId = _extractVideoId(song);
    if (state.containsKey(videoId)) return;

    final tasks = ref.read(downloadTasksProvider.notifier);
    if (_activeDownloads.length < maxConcurrentDownloads) {
      _activeDownloads.add(videoId);
      state = {...state, videoId: 0.0};
      tasks.put(
        DownloadTaskInfo(
          song: song,
          videoId: videoId,
          status: DownloadTaskStatus.downloading,
          progress: 0.0,
        ),
      );
      unawaited(_startDownload(song));
    } else {
      _downloadQueue.add(song);
      state = {...state, videoId: -1.0};
      tasks.put(
        DownloadTaskInfo(
          song: song,
          videoId: videoId,
          status: DownloadTaskStatus.queued,
          progress: -1.0,
        ),
      );
      unawaited(_saveQueue());
    }
  }

  Future<bool> download(Song song, [WidgetRef? widgetRef]) async {
    final videoId = _extractVideoId(song);
    if (state.containsKey(videoId) || isCompleted(videoId)) return false;

    // Synchronously skip tracks already present in the scanned local library.
    try {
      final librarySongs = ref.read(libraryProvider).value;
      if (librarySongs != null) {
        final targetMarker = 'youtube_$videoId.';
        final existsInLibrary = librarySongs.any(
          (s) => !s.isOnline && s.filePath.contains(targetMarker),
        );
        if (existsInLibrary) {
          ref.read(downloadTasksProvider.notifier).put(
            DownloadTaskInfo(
              song: song,
              videoId: videoId,
              status: DownloadTaskStatus.completed,
              progress: 1.0,
            ),
          );
          return false;
        }
      }
    } catch (_) {
      // Safe in isolated unit tests where objectBoxProvider isn't overridden.
    }

    _enqueue(song);
    return true;
  }

  void retry(String videoId) {
    final info = ref.read(downloadTasksProvider)[videoId];
    if (info == null) return;
    ref.read(downloadTasksProvider.notifier).remove(videoId);
    _enqueue(info.song);
  }

  void dismissTask(String videoId) {
    if (state.containsKey(videoId)) {
      cancel(videoId);
      return;
    }
    ref.read(downloadTasksProvider.notifier).remove(videoId);
  }

  void clearCompleted() {
    ref.read(downloadTasksProvider.notifier).clearCompleted();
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
      ref.read(downloadTasksProvider.notifier).remove(videoId);
    }
    unawaited(_saveQueue());
  }

  Future<void> _startDownload(Song song) async {
    final videoId = _extractVideoId(song);
    final token = DownloadCancelToken();
    _cancelTokens[videoId] = token;
    var succeeded = false;
    Object? failure;

    try {
      final repo = ref.read(onlineMusicRepositoryProvider);
      var alreadyOnDisk = false;
      try {
        alreadyOnDisk = await repo.isSongDownloaded(videoId);
      } catch (_) {}
      if (token.isCancelled) {
        succeeded = false;
      } else if (alreadyOnDisk) {
        succeeded = true;
      } else {
        await repo.downloadSong(
          song,
          cancelToken: token,
          onProgress: (p) {
            if (token.isCancelled) return;
            _speeds[videoId] = p.speedLabel;
            _etas[videoId] = p.etaLabel;
            if (ref.mounted) {
              state = {...state, videoId: p.progress};
              ref
                  .read(downloadTasksProvider.notifier)
                  .update(
                    videoId,
                    (cur) => cur.copyWith(
                      status: DownloadTaskStatus.downloading,
                      progress: p.progress,
                      speedLabel: p.speedLabel,
                      etaLabel: p.etaLabel,
                    ),
                  );
            }
          },
        );
        succeeded = !token.isCancelled;
      }
    } catch (e) {
      failure = e;
    } finally {
      _cancelTokens.remove(videoId);
      _speeds.remove(videoId);
      _etas.remove(videoId);
      _activeDownloads.remove(videoId);

      if (ref.mounted) {
        final updated = Map<String, double>.from(state)..remove(videoId);
        state = updated;

        final tasks = ref.read(downloadTasksProvider.notifier);
        if (token.isCancelled) {
          tasks.remove(videoId);
        } else if (succeeded) {
          tasks.put(
            DownloadTaskInfo(
              song: song,
              videoId: videoId,
              status: DownloadTaskStatus.completed,
              progress: 1.0,
            ),
          );
          unawaited(NotificationService.instance.showDownloadComplete(song.title));
          ref.invalidate(libraryProvider);
        } else {
          final msg = failure?.toString() ?? 'Unknown download error';
          tasks.put(
            DownloadTaskInfo(
              song: song,
              videoId: videoId,
              status: DownloadTaskStatus.failed,
              progress: 0.0,
              errorMessage: msg,
            ),
          );
          try {
            ref
                .read(errorLogProvider.notifier)
                .logError('Download failed: ${song.title}', details: msg);
          } catch (_) {
            // Safe in isolated unit tests where audioHandlerProvider isn't overridden.
          }
        }
      }

      if (_downloadQueue.isNotEmpty && ref.mounted) {
        final nextSong = _downloadQueue.removeAt(0);
        final nextVideoId = _extractVideoId(nextSong);
        _activeDownloads.add(nextVideoId);
        state = {...state, nextVideoId: 0.0};
        ref
            .read(downloadTasksProvider.notifier)
            .put(
              DownloadTaskInfo(
                song: nextSong,
                videoId: nextVideoId,
                status: DownloadTaskStatus.downloading,
                progress: 0.0,
              ),
            );
        unawaited(_saveQueue());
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
  int _requestId = 0;

  @override
  AsyncValue<List<String>> build() => const AsyncValue.data([]);

  Future<void> fetchSuggestions(String query) async {
    final reqId = ++_requestId;
    if (query.trim().isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }
    state = const AsyncValue.loading();
    try {
      final suggestions = await ref.read(onlineMusicRepositoryProvider).getSearchSuggestions(query);
      if (!ref.mounted || reqId != _requestId) return;
      state = AsyncValue.data(suggestions);
    } catch (e, stack) {
      if (!ref.mounted || reqId != _requestId) return;
      state = AsyncValue.error(e, stack);
    }
  }

  void clear() {
    _requestId++;
    state = const AsyncValue.data([]);
  }
}

final onlineSuggestProvider =
    NotifierProvider<OnlineSuggestNotifier, AsyncValue<List<String>>>(OnlineSuggestNotifier.new);

// ── Online Playlist Search Notifier ──────────────────────────────────────────

class YoutubePlaylistSearchNotifier extends Notifier<AsyncValue<List<OnlinePlaylist>>> {
  int _requestId = 0;

  @override
  AsyncValue<List<OnlinePlaylist>> build() => const AsyncValue.data([]);

  Future<void> search(String query) async {
    final reqId = ++_requestId;
    if (query.trim().isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }
    state = const AsyncValue.loading();
    try {
      final playlists = await ref.read(onlineMusicRepositoryProvider).searchPlaylists(query);
      if (!ref.mounted || reqId != _requestId) return;
      state = AsyncValue.data(playlists);
    } catch (e, stack) {
      if (!ref.mounted || reqId != _requestId) return;
      state = AsyncValue.error(e, stack);
    }
  }

  void clear() {
    _requestId++;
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
  int _requestId = 0;

  @override
  AsyncValue<List<Song>> build() => const AsyncValue.data([]);

  Future<void> fetchTrending() async {
    final reqId = ++_requestId;
    state = const AsyncValue.loading();
    try {
      final songs = await ref.read(onlineMusicRepositoryProvider).getTrendingMusic();
      if (!ref.mounted || reqId != _requestId) return;
      state = AsyncValue.data(songs);
    } catch (e, stack) {
      if (!ref.mounted || reqId != _requestId) return;
      state = AsyncValue.error(e, stack);
    }
  }
}

final youtubeTrendingProvider =
    NotifierProvider<YoutubeTrendingNotifier, AsyncValue<List<Song>>>(YoutubeTrendingNotifier.new);
