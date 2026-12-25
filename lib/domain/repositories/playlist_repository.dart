import '../entities/playlist.dart';
import '../entities/song.dart';

/// Abstract contract for playlist CRUD operations.
abstract class PlaylistRepository {
  Future<List<Playlist>> getAll();

  Future<Playlist> create(String name, {String? coverImagePath});

  Future<void> rename(int playlistId, String newName);

  Future<void> updateCover(int playlistId, String? coverImagePath);

  Future<void> addSong(int playlistId, Song song);

  Future<void> addSongs(int playlistId, List<Song> songs);

  Future<void> removeSong(int playlistId, int songId);

  Future<void> reorder(int playlistId, List<int> songIds);

  Future<void> delete(int playlistId);
}
