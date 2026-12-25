import '../../core/theme/mood_theme.dart';
import '../entities/album.dart';
import '../entities/artist.dart';
import '../entities/song.dart';

/// Abstract contract for all song-related data operations.
abstract class SongRepository {
  Future<List<Song>> getAllSongs();

  Future<List<Song>> scanAndSave();

  Future<List<Song>> getSongsByArtist(String artist);

  Future<List<Song>> getSongsByAlbum(String album);

  Future<Song?> getSongByFilePath(String filePath);

  /// Inserts or updates a song by [Song.filePath] (safe for online tracks).
  Future<Song> upsertSong(Song song);

  Future<Song> toggleFavorite(int songId);

  Future<Song> updateMoodTags(int songId, List<MoodType> tags);

  Future<Song> updateMetadata(
    int songId, {
    required String title,
    String? artist,
    String? album,
    String? genre,
    int? year,
  });

  Stream<List<Song>> watchAllSongs();

  Future<List<Album>> getAllAlbums();

  Future<List<Artist>> getAllArtists();
}
