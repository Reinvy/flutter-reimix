import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/utils/title_sanitizer.dart';
import '../../../domain/entities/online_playlist.dart';
import '../../../domain/entities/song.dart';
import '../../../domain/repositories/online_music_repository.dart';

class _YtCacheEntry {
  final Uri uri;
  final int bitrate;
  final DateTime resolvedAt;
  const _YtCacheEntry(this.uri, this.bitrate, this.resolvedAt);

  bool get isExpired => DateTime.now().difference(resolvedAt).inHours >= 4;
}

/// Remote YouTube streaming & downloading datasource backed by `youtube_explode_dart`.
class YoutubeDatasource {
  final Map<String, _YtCacheEntry> _memoryCache = {};
  final Set<String> _inFlightCacheIds = {};

  static const Map<String, String> streamHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Accept': '*/*',
    'Accept-Encoding': 'gzip, deflate, br',
    'Connection': 'keep-alive',
    'Origin': 'https://www.youtube.com',
    'Referer': 'https://www.youtube.com/',
  };

  Future<Directory> getCacheDirectory() async {
    final cacheBase = await getApplicationCacheDirectory();
    final dir = Directory('${cacheBase.path}/yt_cache');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<int> getCacheSizeBytes() async {
    try {
      final dir = await getCacheDirectory();
      if (!await dir.exists()) return 0;
      int total = 0;
      await for (final entity in dir.list(recursive: true)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<void> clearCache() async {
    _memoryCache.clear();
    try {
      final dir = await getCacheDirectory();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }

  void evictMemoryCache(String videoId) {
    _memoryCache.remove(videoId);
  }

  Future<List<Song>> searchSongs(String query) async {
    final yt = YoutubeExplode();
    try {
      final results = await yt.search.search(query);
      return results.map(_videoToSong).toList();
    } finally {
      yt.close();
    }
  }

  Future<List<OnlinePlaylist>> searchPlaylists(String query) async {
    final yt = YoutubeExplode();
    try {
      final results = await yt.search.searchContent(query, filter: TypeFilters.playlist);
      return results
          .whereType<SearchPlaylist>()
          .map(
            (res) => OnlinePlaylist(
              id: res.id.value,
              title: res.title,
              videoCount: res.videoCount,
              thumbnailUrl: res.thumbnails.isNotEmpty ? res.thumbnails.first.url.toString() : '',
            ),
          )
          .toList();
    } finally {
      yt.close();
    }
  }

  Future<List<Song>> getPlaylistVideos(String playlistId) async {
    final yt = YoutubeExplode();
    try {
      final videos = await yt.playlists.getVideos(playlistId).toList();
      return videos.map(_videoToSong).toList();
    } finally {
      yt.close();
    }
  }

  Future<List<String>> getSearchSuggestions(String query) async {
    final yt = YoutubeExplode();
    try {
      return await yt.search.getQuerySuggestions(query);
    } finally {
      yt.close();
    }
  }

  Future<List<Song>> getTrendingMusic() async {
    final yt = YoutubeExplode();
    try {
      final results = await yt.search.search('Trending Music');
      return results.map(_videoToSong).toList();
    } finally {
      yt.close();
    }
  }

  /// Resolves a playable URI for a YouTube videoId (disk cache -> memory -> remote).
  Future<(Uri uri, int bitrate)> resolveStreamUri(
    String videoId, {
    required String quality,
    required int maxCacheSizeMb,
  }) async {
    // 1. Check disk cache first
    try {
      final cacheDir = await getCacheDirectory();
      final cacheFile = File('${cacheDir.path}/$videoId.m4a');
      if (await cacheFile.exists()) {
        try {
          await cacheFile.setLastModified(DateTime.now());
        } catch (_) {}
        return (Uri.file(cacheFile.path), -1); // -1 indicates cached locally
      }
    } catch (_) {}

    // 2. Check memory cache
    final mem = _memoryCache[videoId];
    if (mem != null && !mem.isExpired) {
      return (mem.uri, mem.bitrate);
    }

    // 3. Resolve online stream URL
    final yt = YoutubeExplode();
    try {
      final manifest = await yt.videos.streams.getManifest(
        videoId,
        ytClients: [
          YoutubeApiClient.androidVr,
          YoutubeApiClient.safari,
          YoutubeApiClient.android,
          YoutubeApiClient.ios,
        ],
      );
      final audioStream = _selectStream(manifest, quality);
      final url = audioStream.url;
      final bitrate = audioStream.bitrate.bitsPerSecond;
      _memoryCache[videoId] = _YtCacheEntry(url, bitrate, DateTime.now());

      // Fire-and-forget single-flight background cache write
      _startBackgroundCache(videoId, audioStream, maxCacheSizeMb: maxCacheSizeMb);
      return (url, bitrate);
    } catch (e) {
      throw AudioException('Failed to resolve YouTube audio stream for $videoId', cause: e);
    } finally {
      yt.close();
    }
  }

  AudioStreamInfo _selectStream(StreamManifest manifest, String quality) {
    final audioStreams = manifest.audioOnly.toList();
    if (audioStreams.isEmpty) {
      throw StateError('No audio streams available');
    }
    audioStreams.sort((a, b) => b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond));

    return switch (quality) {
      'high' => audioStreams.first,
      'low' => audioStreams.last,
      'medium' => audioStreams.reduce((best, curr) {
        final bestDiff = (best.bitrate.bitsPerSecond - 128000).abs();
        final currDiff = (curr.bitrate.bitsPerSecond - 128000).abs();
        return currDiff < bestDiff ? curr : best;
      }),
      _ => audioStreams.first,
    };
  }

  void _startBackgroundCache(
    String videoId,
    AudioStreamInfo streamInfo, {
    required int maxCacheSizeMb,
  }) {
    if (_inFlightCacheIds.contains(videoId)) return;
    _inFlightCacheIds.add(videoId);

    Future<void>(() async {
      final yt = YoutubeExplode();
      IOSink? fileSink;
      try {
        final cacheDir = await getCacheDirectory();
        await _enforceLruCacheLimit(cacheDir, maxCacheSizeMb: maxCacheSizeMb);

        final targetFile = File('${cacheDir.path}/$videoId.m4a');
        if (await targetFile.exists()) return;

        final tempFile = File('${cacheDir.path}/$videoId.temp');
        if (await tempFile.exists()) await tempFile.delete();

        final stream = yt.videos.streams.get(streamInfo);
        fileSink = tempFile.openWrite();
        await for (final chunk in stream) {
          fileSink.add(chunk);
        }
        await fileSink.close();
        fileSink = null;

        await tempFile.rename(targetFile.path);
      } catch (_) {
        // Silent background caching failure
      } finally {
        _inFlightCacheIds.remove(videoId);
        yt.close();
        if (fileSink != null) {
          try {
            await fileSink.close();
          } catch (_) {}
        }
      }
    });
  }

  Future<void> _enforceLruCacheLimit(Directory cacheDir, {required int maxCacheSizeMb}) async {
    try {
      final maxBytes = maxCacheSizeMb * 1024 * 1024;
      final files = await cacheDir
          .list()
          .where((entity) => entity is File && entity.path.endsWith('.m4a'))
          .cast<File>()
          .toList();

      int totalSize = 0;
      final fileStats = <File, DateTime>{};
      for (final file in files) {
        totalSize += await file.length();
        fileStats[file] = await file.lastModified();
      }
      if (totalSize < maxBytes) return;

      files.sort(
        (a, b) => (fileStats[a] ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
          fileStats[b] ?? DateTime.fromMillisecondsSinceEpoch(0),
        ),
      );

      for (final file in files) {
        if (totalSize < maxBytes) break;
        final size = await file.length();
        await file.delete();
        totalSize -= size;
      }
    } catch (_) {}
  }

  /// Downloads [song] to the app Documents/Downloads directory, returning metadata.
  Future<Song> downloadToLocalFile(
    Song song, {
    required DownloadCancelToken cancelToken,
    required void Function(DownloadProgress progress) onProgress,
  }) async {
    final videoId = song.filePath.replaceFirst('youtube://', '');
    final yt = YoutubeExplode();
    IOSink? fileSink;
    File? file;

    try {
      final manifest = await yt.videos.streams.getManifest(videoId);
      final audioStream = manifest.audioOnly.withHighestBitrate();
      final totalBytes = audioStream.size.totalBytes;

      final docsDir = await getApplicationDocumentsDirectory();
      final downloadsDir = Directory('${docsDir.path}/Downloads');
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }

      final localPath = '${downloadsDir.path}/youtube_$videoId.m4a';
      file = File(localPath);
      if (await file.exists()) await file.delete();

      final stream = yt.videos.streams.get(audioStream);
      fileSink = file.openWrite();

      int downloadedBytes = 0;
      final startTime = DateTime.now();
      var lastUpdateTime = startTime;

      await for (final chunk in stream) {
        if (cancelToken.isCancelled) {
          throw StateError('Download cancelled');
        }
        fileSink.add(chunk);
        downloadedBytes += chunk.length;

        final now = DateTime.now();
        final deltaMs = now.difference(lastUpdateTime).inMilliseconds;
        if (deltaMs >= 350 || downloadedBytes == totalBytes) {
          final progress = totalBytes > 0 ? (downloadedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;
          final elapsedSec = now.difference(startTime).inMilliseconds / 1000.0;
          final speedBps = elapsedSec > 0 ? downloadedBytes / elapsedSec : 0.0;
          final speedLabel = speedBps > 1024 * 1024
              ? '${(speedBps / (1024 * 1024)).toStringAsFixed(1)} MB/s'
              : '${(speedBps / 1024).toStringAsFixed(0)} KB/s';
          String etaLabel = '--:--';
          if (speedBps > 0 && totalBytes > downloadedBytes) {
            final remainingSec = ((totalBytes - downloadedBytes) / speedBps).round();
            final m = (remainingSec ~/ 60).toString().padLeft(2, '0');
            final s = (remainingSec % 60).toString().padLeft(2, '0');
            etaLabel = '$m:$s';
          }
          onProgress(
            DownloadProgress(
              downloadedBytes: downloadedBytes,
              totalBytes: totalBytes,
              progress: progress,
              speedLabel: speedLabel,
              etaLabel: etaLabel,
            ),
          );
          lastUpdateTime = now;
        }
      }

      await fileSink.close();
      fileSink = null;

      final sanitized = TitleSanitizer.sanitize(song.title, channelName: song.artist);
      return song.copyWith(
        id: 0,
        filePath: file.path,
        title: sanitized.title,
        artist: sanitized.artist,
        album: 'YouTube Download',
        dateAdded: DateTime.now(),
      );
    } catch (_) {
      if (fileSink != null) {
        try {
          await fileSink.close();
        } catch (_) {}
        fileSink = null;
      }
      if (file != null && await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      yt.close();
      if (fileSink != null) {
        try {
          await fileSink.close();
        } catch (_) {}
      }
    }
  }

  Song _videoToSong(Video video) {
    final id = -video.id.value.hashCode.abs();
    return Song(
      id: id == 0 ? -1 : id,
      filePath: 'youtube://${video.id.value}',
      title: video.title,
      artist: video.author,
      album: 'YouTube Stream',
      durationMs: video.duration?.inMilliseconds ?? 0,
      albumArtPath: video.thumbnails.highResUrl,
      dateAdded: DateTime.now(),
    );
  }
}
