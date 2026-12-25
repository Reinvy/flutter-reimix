import '../entities/lyrics.dart';

/// Abstract contract for fetching, sidecar-loading, editing, and caching lyrics.
abstract class LyricsRepository {
  Future<Lyrics?> getCachedLyrics(int songId);

  Future<Lyrics?> loadLocalLrcFile(int songId, String audioFilePath);

  Future<Lyrics?> fetchLyrics({
    required int songId,
    required String title,
    required String artist,
    int? durationSeconds,
  });

  Future<void> cacheLyrics(Lyrics lyrics);

  Future<Lyrics> saveCustomLyrics(int songId, String rawText);

  Future<void> clearCache();
}
