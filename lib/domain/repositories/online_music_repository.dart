import '../entities/online_playlist.dart';
import '../entities/song.dart';

/// Cancellation token for active downloads.
class DownloadCancelToken {
  bool _isCancelled = false;
  bool get isCancelled => _isCancelled;
  void cancel() => _isCancelled = true;
}

/// Progress snapshot emitted during an audio download.
class DownloadProgress {
  final int downloadedBytes;
  final int totalBytes;
  final double progress;
  final String speedLabel;
  final String etaLabel;

  const DownloadProgress({
    required this.downloadedBytes,
    required this.totalBytes,
    required this.progress,
    required this.speedLabel,
    required this.etaLabel,
  });
}

/// Abstract contract for remote streaming and download operations.
abstract class OnlineMusicRepository {
  Future<List<Song>> searchSongs(String query);

  Future<List<OnlinePlaylist>> searchPlaylists(String query);

  Future<List<Song>> getPlaylistVideos(String playlistId);

  Future<List<String>> getSearchSuggestions(String query);

  Future<List<Song>> getTrendingMusic();

  /// Resolves an audio file or stream URI for [song] (respecting cache & quality).
  Future<Uri> resolveStreamUri(
    Song song, {
    required String quality,
    void Function(int bitrate)? onBitrate,
    void Function(String localCachePath)? onBackgroundCached,
  });

  /// Returns `true` when [videoId] is already downloaded on disk.
  Future<bool> isSongDownloaded(String videoId);

  /// Downloads [song] to app downloads directory and persists it locally.
  Future<Song> downloadSong(
    Song song, {
    required DownloadCancelToken cancelToken,
    required void Function(DownloadProgress progress) onProgress,
  });
}
