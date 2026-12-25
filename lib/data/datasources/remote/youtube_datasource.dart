import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/utils/title_sanitizer.dart';
import '../../../domain/entities/online_playlist.dart';
import '../../../domain/entities/song.dart';
import '../../../domain/repositories/online_music_repository.dart';
import 'youtube_innertube_client.dart';

class _YtCacheEntry {
  final ResolvedAudioStream stream;
  final DateTime resolvedAt;
  const _YtCacheEntry(this.stream, this.resolvedAt);

  bool get isExpired => DateTime.now().difference(resolvedAt).inHours >= 4;
}

/// Playable audio stream metadata returned by [YoutubeDatasource.resolveStream].
class ResolvedAudioStream {
  final Uri uri;
  final int bitrate;
  final Map<String, String> headers;
  final String fileExtension;
  final bool isLocal;
  final bool isLive;
  final int? contentLength;

  const ResolvedAudioStream({
    required this.uri,
    required this.bitrate,
    this.headers = const {},
    this.fileExtension = 'm4a',
    this.isLocal = false,
    this.isLive = false,
    this.contentLength,
  });
}

/// Remote YouTube streaming & downloading datasource backed by
/// [YoutubeInnertubeClient] with `youtube_explode_dart` as a final fallback.
class YoutubeDatasource {
  static const int _maxCacheFileBytes = 40 * 1024 * 1024;
  static const int _defaultPlaylistLimit = 100;

  /// Clean default headers for audio streaming (`just_audio` uses native
  /// defaults without conflicting `Accept-Encoding`, `Origin`, or `Referer`).
  static const Map<String, String> streamHeaders = {};

  final YoutubeInnertubeClient _innertube;
  final Future<Directory> Function() _cacheDirectoryProvider;
  final Future<Directory> Function() _documentsDirectoryProvider;
  final bool _allowWebmFallback;
  final bool _enableBackgroundCache;

  final Map<String, _YtCacheEntry> _memoryCache = {};
  final Set<String> _inFlightCacheIds = {};

  YoutubeDatasource({
    YoutubeInnertubeClient? innertubeClient,
    Future<Directory> Function()? cacheDirectoryProvider,
    Future<Directory> Function()? documentsDirectoryProvider,
    bool? allowWebmFallback,
    this._enableBackgroundCache = true,
  }) : _innertube = innertubeClient ?? YoutubeInnertubeClient(),
       _cacheDirectoryProvider = cacheDirectoryProvider ?? _defaultCacheDir,
       _documentsDirectoryProvider =
           documentsDirectoryProvider ?? getApplicationDocumentsDirectory,
       _allowWebmFallback = allowWebmFallback ?? !(Platform.isIOS || Platform.isMacOS);

  static Future<Directory> _defaultCacheDir() async {
    final cacheBase = await getApplicationCacheDirectory();
    final dir = Directory('${cacheBase.path}/yt_cache');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getCacheDirectory() async {
    final dir = await _cacheDirectoryProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> _getDownloadsDirectory() async {
    final docsDir = await _documentsDirectoryProvider();
    final downloadsDir = Directory('${docsDir.path}/Downloads');
    if (!await downloadsDir.exists()) {
      await downloadsDir.create(recursive: true);
    }
    return downloadsDir;
  }

  Future<int> getCacheSizeBytes() async {
    try {
      final dir = await getCacheDirectory();
      if (!await dir.exists()) return 0;
      var total = 0;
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
    final prefix = '$videoId:';
    _memoryCache.removeWhere((key, _) => key == videoId || key.startsWith(prefix));
  }

  /// Removes all memory and disk cache entries (including `.temp`) for [videoId].
  Future<void> evictCache(String videoId) async {
    evictMemoryCache(videoId);
    try {
      final dir = await getCacheDirectory();
      for (final ext in const ['m4a', 'webm', 'temp']) {
        final f = File('${dir.path}/$videoId.$ext');
        if (await f.exists()) {
          await f.delete();
        }
      }
    } catch (_) {}
  }

  Future<File?> _findLocalFile(Directory dir, String prefix) async {
    final extensions = _allowWebmFallback ? const ['m4a', 'webm'] : const ['m4a'];
    for (final ext in extensions) {
      final candidate = File('${dir.path}/$prefix.$ext');
      if (await candidate.exists()) {
        final length = await candidate.length();
        if (length > 0) return candidate;
        try {
          await candidate.delete();
        } catch (_) {}
      }
    }
    return null;
  }

  /// Returns `true` when [videoId] already exists as a valid file in `Downloads/`.
  Future<bool> isDownloadedLocally(String videoId) async {
    try {
      final downloadsDir = await _getDownloadsDirectory();
      return await _findLocalFile(downloadsDir, 'youtube_$videoId') != null;
    } catch (_) {
      return false;
    }
  }

  // ── Search, Playlists & Trending ───────────────────────────────────────────

  Future<List<Song>> searchSongs(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    try {
      final songs = await _innertube.searchSongs(trimmed);
      if (songs.isNotEmpty) return songs;
    } catch (_) {}

    final yt = YoutubeExplode();
    try {
      final results = await yt.search.search(trimmed);
      return results.map(_videoToSong).toList();
    } finally {
      yt.close();
    }
  }

  Future<List<OnlinePlaylist>> searchPlaylists(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    try {
      final playlists = await _innertube.searchPlaylists(trimmed);
      if (playlists.isNotEmpty) return playlists;
    } catch (_) {}

    final yt = YoutubeExplode();
    try {
      final results = await yt.search.searchContent(trimmed, filter: TypeFilters.playlist);
      return results
          .whereType<SearchPlaylist>()
          .map(
            (res) => OnlinePlaylist(
              id: res.id.value,
              title: res.title,
              videoCount: res.videoCount,
              thumbnailUrl: res.thumbnails.isNotEmpty ? res.thumbnails.last.url.toString() : '',
            ),
          )
          .toList();
    } finally {
      yt.close();
    }
  }

  Future<List<Song>> getPlaylistVideos(
    String playlistId, {
    int maxItems = _defaultPlaylistLimit,
  }) async {
    final trimmed = playlistId.trim();
    if (trimmed.isEmpty) return const [];

    try {
      final songs = await _innertube.getPlaylistVideos(trimmed, maxItems: maxItems);
      if (songs.isNotEmpty) return songs;
    } catch (_) {}

    final yt = YoutubeExplode();
    try {
      final videos = await yt.playlists.getVideos(trimmed).take(maxItems).toList();
      return videos.map(_videoToSong).toList();
    } finally {
      yt.close();
    }
  }

  Future<List<String>> getSearchSuggestions(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    try {
      final suggestions = await _innertube.getSearchSuggestions(trimmed);
      if (suggestions.isNotEmpty) return suggestions;
    } catch (_) {}

    final yt = YoutubeExplode();
    try {
      return await yt.search.getQuerySuggestions(trimmed);
    } finally {
      yt.close();
    }
  }

  Future<List<Song>> getTrendingMusic() async {
    final songs = await searchSongs('Top Music Hits');
    final withDuration = songs.where((s) => s.durationMs > 0).toList();
    return withDuration.isNotEmpty ? withDuration : songs;
  }

  // ── Format Selection & Stream Resolution ───────────────────────────────────

  /// Selects the best audio format for [quality], preferring `audio/mp4` (AAC/M4A)
  /// over WebM/Opus for cross-platform reliability and accurate `.m4a` storage.
  static InnertubeAudioFormat selectAudioFormat(
    List<InnertubeAudioFormat> formats, {
    required String quality,
    required bool allowWebmFallback,
  }) {
    if (formats.isEmpty) {
      throw StateError('No audio formats available');
    }

    final mp4 = formats.where((f) => f.isMp4).toList();
    final List<InnertubeAudioFormat> pool;
    if (mp4.isNotEmpty) {
      pool = mp4;
    } else if (allowWebmFallback) {
      pool = List<InnertubeAudioFormat>.from(formats);
    } else {
      throw StateError('No compatible audio/mp4 stream available for this platform');
    }

    pool.sort((a, b) => b.bitrate.compareTo(a.bitrate));

    return switch (quality) {
      'high' => pool.first,
      'low' => pool.last,
      'medium' || 'auto' => pool.reduce((best, curr) {
        final bestDiff = (best.bitrate - 128000).abs();
        final currDiff = (curr.bitrate - 128000).abs();
        return currDiff < bestDiff ? curr : best;
      }),
      _ => pool.reduce((best, curr) {
        final bestDiff = (best.bitrate - 128000).abs();
        final currDiff = (curr.bitrate - 128000).abs();
        return currDiff < bestDiff ? curr : best;
      }),
    };
  }

  /// Resolves a playable [ResolvedAudioStream] for [videoId]
  /// (`Downloads/` -> disk cache -> memory cache -> Innertube -> `YoutubeExplode`).
  Future<ResolvedAudioStream> resolveStream(
    String videoId, {
    required String quality,
    required int maxCacheSizeMb,
  }) async {
    // 0. Check already downloaded local file first (offline-ready)
    try {
      final downloadsDir = await _getDownloadsDirectory();
      final downloadedFile = await _findLocalFile(downloadsDir, 'youtube_$videoId');
      if (downloadedFile != null) {
        final ext = downloadedFile.path.endsWith('.webm') ? 'webm' : 'm4a';
        return ResolvedAudioStream(
          uri: Uri.file(downloadedFile.path),
          bitrate: -1,
          fileExtension: ext,
          isLocal: true,
        );
      }
    } catch (_) {}

    // 1. Check disk cache (deleting corrupted 0-byte files automatically)
    try {
      final cacheDir = await getCacheDirectory();
      final cacheFile = await _findLocalFile(cacheDir, videoId);
      if (cacheFile != null) {
        try {
          await cacheFile.setLastModified(DateTime.now());
        } catch (_) {}
        final ext = cacheFile.path.endsWith('.webm') ? 'webm' : 'm4a';
        return ResolvedAudioStream(
          uri: Uri.file(cacheFile.path),
          bitrate: -1,
          fileExtension: ext,
          isLocal: true,
        );
      }
    } catch (_) {}

    // 2. Check memory cache keyed by videoId + quality
    final memKey = '$videoId:$quality';
    final mem = _memoryCache[memKey];
    if (mem != null && !mem.isExpired) {
      return mem.stream;
    }

    // 3. Resolve online stream URL (Innertube multi-client -> YoutubeExplode fallback)
    final resolved = await _resolveRemoteStream(videoId, quality: quality);
    _memoryCache[memKey] = _YtCacheEntry(resolved, DateTime.now());

    // 4. Delayed single-flight background cache write (skip live & > 40 MB)
    final withinSizeLimit =
        resolved.contentLength == null || resolved.contentLength! <= _maxCacheFileBytes;
    if (_enableBackgroundCache && !resolved.isLocal && !resolved.isLive && withinSizeLimit) {
      _startBackgroundCache(
        videoId,
        resolved,
        maxCacheSizeMb: maxCacheSizeMb,
      );
    }

    return resolved;
  }

  /// Compatibility wrapper returning `(uri, bitrate)`.
  Future<(Uri uri, int bitrate)> resolveStreamUri(
    String videoId, {
    required String quality,
    required int maxCacheSizeMb,
  }) async {
    final resolved = await resolveStream(
      videoId,
      quality: quality,
      maxCacheSizeMb: maxCacheSizeMb,
    );
    return (resolved.uri, resolved.bitrate);
  }

  Future<ResolvedAudioStream> _resolveRemoteStream(
    String videoId, {
    required String quality,
  }) async {
    String? unavailableReason;
    Object? lastError;

    // Tier 1: Innertube multi-client resolver (ANDROID_SDK_LESS -> IOS -> ANDROID_VR -> TVHTML5)
    try {
      final result = await _innertube.resolvePlayerStreams(videoId);
      if (result.isPlayable) {
        if (result.audioFormats.isNotEmpty) {
          final chosen = selectAudioFormat(
            result.audioFormats,
            quality: quality,
            allowWebmFallback: _allowWebmFallback,
          );
          return ResolvedAudioStream(
            uri: chosen.url,
            bitrate: chosen.bitrate,
            headers: chosen.requestHeaders,
            fileExtension: chosen.fileExtension,
            isLive: chosen.isLive,
            contentLength: chosen.contentLength,
          );
        }
        if (result.hlsManifestUrl != null) {
          return ResolvedAudioStream(
            uri: result.hlsManifestUrl!,
            bitrate: 0,
            isLive: true,
          );
        }
      } else {
        unavailableReason = result.reason;
      }
    } catch (e) {
      lastError = e;
    }

    // Tier 2: YoutubeExplode fallback (requireWatchPage: false, then default clients)
    final yt = YoutubeExplode();
    try {
      StreamManifest? manifest;
      try {
        manifest = await yt.videos.streams.getManifest(videoId, requireWatchPage: false);
      } catch (e) {
        lastError = e;
      }
      manifest ??= await yt.videos.streams.getManifest(videoId);
      final chosen = _selectExplodeStream(manifest, quality);
      final isWebm = chosen.container.name.toLowerCase().contains('webm');
      return ResolvedAudioStream(
        uri: chosen.url,
        bitrate: chosen.bitrate.bitsPerSecond,
        headers: const {},
        fileExtension: isWebm ? 'webm' : 'm4a',
        contentLength: chosen.size.totalBytes,
      );
    } catch (e) {
      lastError = e;
      final errorText = '${unavailableReason ?? ''} $e'.toLowerCase();
      final isUnavailable =
          e is VideoUnavailableException ||
          e is VideoUnplayableException ||
          e is VideoRequiresPurchaseException ||
          errorText.contains('private') ||
          errorText.contains('unavailable') ||
          errorText.contains('unplayable') ||
          errorText.contains('not available');
      throw AudioException(
        'Failed to resolve YouTube audio stream for $videoId',
        cause: unavailableReason ?? lastError,
        type: isUnavailable ? AudioErrorType.streamUnavailable : AudioErrorType.network,
      );
    } finally {
      yt.close();
    }
  }

  AudioStreamInfo _selectExplodeStream(StreamManifest manifest, String quality) {
    final audioStreams = manifest.audioOnly.toList();
    if (audioStreams.isEmpty) {
      throw StateError('No audio streams available');
    }

    final mp4 = audioStreams
        .where((s) => s.container.name.toLowerCase().contains('mp4'))
        .toList();
    final List<AudioStreamInfo> pool;
    if (mp4.isNotEmpty) {
      pool = mp4;
    } else if (_allowWebmFallback) {
      pool = audioStreams;
    } else {
      throw StateError('No compatible audio/mp4 stream available for this platform');
    }

    pool.sort((a, b) => b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond));

    return switch (quality) {
      'high' => pool.first,
      'low' => pool.last,
      'medium' || 'auto' => pool.reduce((best, curr) {
        final bestDiff = (best.bitrate.bitsPerSecond - 128000).abs();
        final currDiff = (curr.bitrate.bitsPerSecond - 128000).abs();
        return currDiff < bestDiff ? curr : best;
      }),
      _ => pool.reduce((best, curr) {
        final bestDiff = (best.bitrate.bitsPerSecond - 128000).abs();
        final currDiff = (curr.bitrate.bitsPerSecond - 128000).abs();
        return currDiff < bestDiff ? curr : best;
      }),
    };
  }

  // ── Background Cache ───────────────────────────────────────────────────────

  void _startBackgroundCache(
    String videoId,
    ResolvedAudioStream resolved, {
    required int maxCacheSizeMb,
  }) {
    if (_inFlightCacheIds.contains(videoId)) return;
    _inFlightCacheIds.add(videoId);

    Future<void>(() async {
      HttpClient? client;
      IOSink? fileSink;
      File? tempFile;
      try {
        // Delay slightly so background caching does not contend with initial buffering.
        await Future<void>.delayed(const Duration(seconds: 2));

        final cacheDir = await getCacheDirectory();
        await _enforceLruCacheLimit(cacheDir, maxCacheSizeMb: maxCacheSizeMb);

        final targetFile = File('${cacheDir.path}/$videoId.${resolved.fileExtension}');
        if (await targetFile.exists() && await targetFile.length() > 0) return;

        tempFile = File('${cacheDir.path}/$videoId.temp');
        if (await tempFile.exists()) await tempFile.delete();

        client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
        final request = await client.getUrl(resolved.uri);
        resolved.headers.forEach((k, v) => request.headers.set(k, v));
        final response = await request.close().timeout(const Duration(seconds: 30));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          unawaited(response.drain<void>().catchError((_) {}));
          return;
        }

        final expectedBytes =
            resolved.contentLength ??
            (response.contentLength > 0 ? response.contentLength : null);
        if (expectedBytes != null && expectedBytes > _maxCacheFileBytes) {
          unawaited(response.drain<void>().catchError((_) {}));
          return;
        }

        fileSink = tempFile.openWrite();
        var bytesWritten = 0;
        await for (final chunk in response) {
          bytesWritten += chunk.length;
          if (bytesWritten > _maxCacheFileBytes) {
            throw StateError('Cache file exceeded maximum size');
          }
          fileSink.add(chunk);
        }
        await fileSink.close();
        fileSink = null;

        if (bytesWritten <= 0 || (expectedBytes != null && bytesWritten < expectedBytes)) {
          if (await tempFile.exists()) await tempFile.delete();
          return;
        }

        await tempFile.rename(targetFile.path);
        tempFile = null;
      } catch (_) {
        // Silent background caching failure; clean up partial temp file below.
      } finally {
        _inFlightCacheIds.remove(videoId);
        if (fileSink != null) {
          try {
            await fileSink.close();
          } catch (_) {}
        }
        if (tempFile != null && await tempFile.exists()) {
          try {
            await tempFile.delete();
          } catch (_) {}
        }
        client?.close(force: true);
      }
    });
  }

  Future<void> _enforceLruCacheLimit(Directory cacheDir, {required int maxCacheSizeMb}) async {
    try {
      final maxBytes = maxCacheSizeMb * 1024 * 1024;
      final files = await cacheDir
          .list()
          .where(
            (entity) =>
                entity is File && (entity.path.endsWith('.m4a') || entity.path.endsWith('.webm')),
          )
          .cast<File>()
          .toList();

      var totalSize = 0;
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

  // ── Downloads ──────────────────────────────────────────────────────────────

  /// Downloads [song] atomically into `Documents/Downloads/`, returning updated metadata.
  Future<Song> downloadToLocalFile(
    Song song, {
    required DownloadCancelToken cancelToken,
    required void Function(DownloadProgress progress) onProgress,
  }) async {
    final videoId = song.filePath.replaceFirst('youtube://', '');
    HttpClient? client;
    IOSink? fileSink;
    File? partFile;

    try {
      final resolved = await _resolveRemoteStream(videoId, quality: 'high');
      if (cancelToken.isCancelled) {
        throw StateError('Download cancelled');
      }
      if (resolved.isLive) {
        throw const AudioException(
          'Live streams cannot be downloaded',
          type: AudioErrorType.streamUnavailable,
        );
      }

      final downloadsDir = await _getDownloadsDirectory();
      final ext = resolved.fileExtension;
      final finalPath = '${downloadsDir.path}/youtube_$videoId.$ext';
      partFile = File('$finalPath.part');
      if (await partFile.exists()) await partFile.delete();

      client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final request = await client.getUrl(resolved.uri);
      resolved.headers.forEach((k, v) => request.headers.set(k, v));
      final response = await request.close().timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        unawaited(response.drain<void>().catchError((_) {}));
        throw HttpException('Download failed with HTTP ${response.statusCode}');
      }

      final totalBytes =
          resolved.contentLength ?? (response.contentLength > 0 ? response.contentLength : 0);

      fileSink = partFile.openWrite();
      var downloadedBytes = 0;
      final startTime = DateTime.now();
      var lastUpdateTime = startTime;

      await for (final chunk in response) {
        if (cancelToken.isCancelled) {
          throw StateError('Download cancelled');
        }
        fileSink.add(chunk);
        downloadedBytes += chunk.length;

        final now = DateTime.now();
        final deltaMs = now.difference(lastUpdateTime).inMilliseconds;
        if (deltaMs >= 350 || (totalBytes > 0 && downloadedBytes >= totalBytes)) {
          final progress = totalBytes > 0 ? (downloadedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;
          final elapsedSec = now.difference(startTime).inMilliseconds / 1000.0;
          final speedBps = elapsedSec > 0 ? downloadedBytes / elapsedSec : 0.0;
          final speedLabel = speedBps > 1024 * 1024
              ? '${(speedBps / (1024 * 1024)).toStringAsFixed(1)} MB/s'
              : '${(speedBps / 1024).toStringAsFixed(0)} KB/s';
          var etaLabel = '--:--';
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

      if (downloadedBytes <= 0) {
        throw StateError('Downloaded file is empty');
      }

      final targetFile = File(finalPath);
      if (await targetFile.exists()) await targetFile.delete();
      await partFile.rename(targetFile.path);
      partFile = null;

      final sanitized = TitleSanitizer.sanitize(song.title, channelName: song.artist);
      return song.copyWith(
        id: 0,
        filePath: targetFile.path,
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
      if (partFile != null && await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      if (fileSink != null) {
        try {
          await fileSink.close();
        } catch (_) {}
      }
      client?.close(force: true);
    }
  }

  Song _videoToSong(Video video) {
    return Song(
      id: YoutubeInnertubeClient.stableOnlineSongId(video.id.value),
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
