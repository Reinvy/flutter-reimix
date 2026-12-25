import '../../core/theme/mood_theme.dart';
import '../../domain/entities/album.dart';
import '../../domain/entities/artist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/song_repository.dart';
import '../../objectbox.g.dart';
import '../datasources/local/media_store_datasource.dart';
import '../datasources/local/objectbox_datasource.dart';
import '../mappers/song_mapper.dart';

/// Concrete implementation of [SongRepository].
class SongRepositoryImpl implements SongRepository {
  final MediaStoreDatasource _mediaStore;
  final ObjectBoxDatasource _db;

  SongRepositoryImpl(this._mediaStore, this._db);

  @override
  Future<List<Song>> getAllSongs() async {
    return _db.songBox.getAll().map((m) => m.toEntity()).toList();
  }

  @override
  Future<List<Song>> scanAndSave() async {
    final models = await _mediaStore.scanAndSave();
    return models.map((m) => m.toEntity()).toList();
  }

  @override
  Future<List<Song>> getSongsByArtist(String artist) async {
    final query = _db.songBox.query(SongModel_.artist.equals(artist)).build();
    final results = query.find().map((m) => m.toEntity()).toList();
    query.close();
    return results;
  }

  @override
  Future<List<Song>> getSongsByAlbum(String album) async {
    final query = _db.songBox.query(SongModel_.album.equals(album)).build();
    final results = query.find().map((m) => m.toEntity()).toList();
    query.close();
    return results;
  }

  @override
  Future<Song?> getSongByFilePath(String filePath) async {
    final query = _db.songBox.query(SongModel_.filePath.equals(filePath)).build();
    final model = query.findFirst();
    query.close();
    return model?.toEntity();
  }

  @override
  Future<Song> upsertSong(Song song) async {
    final query = _db.songBox.query(SongModel_.filePath.equals(song.filePath)).build();
    final existing = query.findFirst();
    query.close();

    if (existing != null) {
      existing
        ..title = song.title
        ..artist = song.artist ?? existing.artist
        ..album = song.album ?? existing.album
        ..durationMs = song.durationMs > 0 ? song.durationMs : existing.durationMs
        ..albumArtPath = song.albumArtPath ?? existing.albumArtPath;
      _db.songBox.put(existing);
      return existing.toEntity();
    }

    final model = song.toModel()..id = 0;
    final insertedId = _db.songBox.put(model);
    model.id = insertedId;
    return model.toEntity();
  }

  @override
  Future<Song> toggleFavorite(int songId) async {
    final model = _db.songBox.get(songId);
    if (model == null) throw StateError('Song not found: $songId');
    model.isFavorite = !model.isFavorite;
    _db.songBox.put(model);
    return model.toEntity();
  }

  @override
  Future<Song> updateMoodTags(int songId, List<MoodType> tags) async {
    final model = _db.songBox.get(songId);
    if (model == null) throw StateError('Song not found: $songId');
    model.moodTagsRaw = encodeMoodTags(tags);
    _db.songBox.put(model);
    return model.toEntity();
  }

  @override
  Future<Song> updateMetadata(
    int songId, {
    required String title,
    String? artist,
    String? album,
    String? genre,
    int? year,
  }) async {
    final model = _db.songBox.get(songId);
    if (model == null) throw StateError('Song not found: $songId');
    model
      ..title = title.trim()
      ..artist = (artist?.trim().isEmpty ?? true) ? null : artist!.trim()
      ..album = (album?.trim().isEmpty ?? true) ? null : album!.trim()
      ..genre = (genre?.trim().isEmpty ?? true) ? null : genre!.trim()
      ..year = year
      ..hasCustomMetadata = true;
    _db.songBox.put(model);
    return model.toEntity();
  }

  @override
  Stream<List<Song>> watchAllSongs() {
    return _db.songBox
        .query()
        .watch(triggerImmediately: true)
        .map((query) => query.find().map((m) => m.toEntity()).toList());
  }

  @override
  Future<List<Album>> getAllAlbums() async {
    final songs = _db.songBox.getAll();
    final albumMap = <String, Album>{};
    for (final s in songs) {
      final name = s.album ?? 'Unknown Album';
      final existing = albumMap[name];
      if (existing == null) {
        albumMap[name] = Album(name: name, artist: s.artist, artPath: s.albumArtPath, songCount: 1);
      } else {
        albumMap[name] = existing.copyWith(
          artPath: existing.artPath ?? s.albumArtPath,
          songCount: existing.songCount + 1,
        );
      }
    }
    return albumMap.values.toList();
  }

  @override
  Future<List<Artist>> getAllArtists() async {
    final songs = _db.songBox.getAll();
    final artistMap = <String, int>{};
    for (final s in songs) {
      final name = s.artist ?? 'Unknown Artist';
      artistMap[name] = (artistMap[name] ?? 0) + 1;
    }
    return artistMap.entries.map((e) => Artist(name: e.key, songCount: e.value)).toList();
  }
}
