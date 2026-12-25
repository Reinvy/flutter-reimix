import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/playlist_repository.dart';
import '../datasources/local/objectbox_datasource.dart';
import '../mappers/song_mapper.dart';
import '../models/playlist_model.dart';

/// Concrete implementation of [PlaylistRepository] backed by ObjectBox.
///
/// Correctly persists and restores manual track ordering via [PlaylistModel.songOrder].
class PlaylistRepositoryImpl implements PlaylistRepository {
  final ObjectBoxDatasource _db;

  PlaylistRepositoryImpl(this._db);

  Playlist _toEntity(PlaylistModel m) {
    final songsById = {for (final s in m.songs) s.id: s.toEntity()};
    final ordered = <Song>[];
    final orderIds = _safeSongOrder(m.songOrderRaw);
    for (final id in orderIds) {
      final s = songsById.remove(id);
      if (s != null) ordered.add(s);
    }
    // Append any tracks not yet listed in songOrderRaw.
    ordered.addAll(songsById.values);

    return Playlist(
      id: m.id,
      name: m.name,
      coverImagePath: m.coverImagePath,
      createdAt: m.createdAt,
      updatedAt: m.updatedAt,
      isSmartPlaylist: m.isSmartPlaylist,
      smartPlaylistType: m.smartPlaylistType,
      songs: ordered,
    );
  }

  List<int> _safeSongOrder(String raw) {
    if (raw.trim().isEmpty) return const [];
    final ids = <int>[];
    for (final token in raw.split(',')) {
      final parsed = int.tryParse(token.trim());
      if (parsed != null) ids.add(parsed);
    }
    return ids;
  }

  @override
  Future<List<Playlist>> getAll() async {
    return _db.playlistBox.getAll().map(_toEntity).toList();
  }

  @override
  Future<Playlist> create(String name, {String? coverImagePath}) async {
    final model = PlaylistModel()
      ..name = name
      ..coverImagePath = coverImagePath
      ..createdAt = DateTime.now()
      ..updatedAt = DateTime.now()
      ..isSmartPlaylist = false;
    final id = _db.playlistBox.put(model);
    model.id = id;
    return _toEntity(model);
  }

  @override
  Future<void> rename(int playlistId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final playlist = _db.playlistBox.get(playlistId);
    if (playlist == null) return;
    playlist
      ..name = trimmed
      ..updatedAt = DateTime.now();
    _db.playlistBox.put(playlist);
  }

  @override
  Future<void> updateCover(int playlistId, String? coverImagePath) async {
    final playlist = _db.playlistBox.get(playlistId);
    if (playlist == null) return;
    playlist
      ..coverImagePath = coverImagePath
      ..updatedAt = DateTime.now();
    _db.playlistBox.put(playlist);
  }

  @override
  Future<void> addSong(int playlistId, Song song) async {
    final playlist = _db.playlistBox.get(playlistId);
    if (playlist == null) return;
    final songModel = _db.songBox.get(song.id);
    if (songModel == null) return;

    final alreadyExists = playlist.songs.any((s) => s.id == songModel.id);
    if (alreadyExists) return;

    playlist.songs.add(songModel);
    final order = _safeSongOrder(playlist.songOrderRaw).toList();
    if (!order.contains(songModel.id)) {
      order.add(songModel.id);
    }
    playlist
      ..songOrder = order
      ..updatedAt = DateTime.now();
    _db.playlistBox.put(playlist);
  }

  @override
  Future<void> addSongs(int playlistId, List<Song> songs) async {
    final playlist = _db.playlistBox.get(playlistId);
    if (playlist == null || songs.isEmpty) return;

    final existingIds = playlist.songs.map((s) => s.id).toSet();
    final order = _safeSongOrder(playlist.songOrderRaw).toList();
    var added = false;

    for (final s in songs) {
      final songModel = _db.songBox.get(s.id);
      if (songModel == null || existingIds.contains(songModel.id)) continue;
      playlist.songs.add(songModel);
      existingIds.add(songModel.id);
      if (!order.contains(songModel.id)) order.add(songModel.id);
      added = true;
    }

    if (!added) return;
    playlist
      ..songOrder = order
      ..updatedAt = DateTime.now();
    _db.playlistBox.put(playlist);
  }

  @override
  Future<void> removeSong(int playlistId, int songId) async {
    final playlist = _db.playlistBox.get(playlistId);
    if (playlist == null) return;
    playlist.songs.removeWhere((s) => s.id == songId);
    final order = _safeSongOrder(playlist.songOrderRaw).where((id) => id != songId).toList();
    playlist
      ..songOrder = order
      ..updatedAt = DateTime.now();
    _db.playlistBox.put(playlist);
  }

  @override
  Future<void> reorder(int playlistId, List<int> songIds) async {
    final playlist = _db.playlistBox.get(playlistId);
    if (playlist == null) return;
    playlist
      ..songOrder = songIds
      ..updatedAt = DateTime.now();
    _db.playlistBox.put(playlist);
  }

  @override
  Future<void> delete(int playlistId) async {
    _db.playlistBox.remove(playlistId);
  }
}
