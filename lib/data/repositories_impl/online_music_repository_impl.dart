import '../../domain/entities/online_playlist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/online_music_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/repositories/song_repository.dart';
import '../datasources/remote/youtube_datasource.dart';

class OnlineMusicRepositoryImpl implements OnlineMusicRepository {
  final YoutubeDatasource _datasource;
  final SongRepository _songRepository;
  final SettingsRepository _settingsRepository;

  OnlineMusicRepositoryImpl(this._datasource, this._songRepository, this._settingsRepository);

  @override
  Future<List<Song>> searchSongs(String query) => _datasource.searchSongs(query);

  @override
  Future<List<OnlinePlaylist>> searchPlaylists(String query) => _datasource.searchPlaylists(query);

  @override
  Future<List<Song>> getPlaylistVideos(String playlistId) =>
      _datasource.getPlaylistVideos(playlistId);

  @override
  Future<List<String>> getSearchSuggestions(String query) =>
      _datasource.getSearchSuggestions(query);

  @override
  Future<List<Song>> getTrendingMusic() => _datasource.getTrendingMusic();

  @override
  Future<Uri> resolveStreamUri(
    Song song, {
    required String quality,
    void Function(int bitrate)? onBitrate,
    void Function(String localCachePath)? onBackgroundCached,
  }) async {
    if (!song.isOnline) return Uri.file(song.filePath);
    final videoId = song.youtubeVideoId!;
    final settings = _settingsRepository.getSettings();
    final resolved = await _datasource.resolveStream(
      videoId,
      quality: quality,
      maxCacheSizeMb: settings.maxCacheSizeMb,
    );
    onBitrate?.call(resolved.bitrate);
    if (resolved.isLocal) {
      onBackgroundCached?.call(resolved.uri.toFilePath());
    }
    return resolved.uri;
  }

  @override
  Future<bool> isSongDownloaded(String videoId) => _datasource.isDownloadedLocally(videoId);

  @override
  Future<Song> downloadSong(
    Song song, {
    required DownloadCancelToken cancelToken,
    required void Function(DownloadProgress progress) onProgress,
  }) async {
    final downloaded = await _datasource.downloadToLocalFile(
      song,
      cancelToken: cancelToken,
      onProgress: onProgress,
    );
    return _songRepository.upsertSong(downloaded);
  }
}
