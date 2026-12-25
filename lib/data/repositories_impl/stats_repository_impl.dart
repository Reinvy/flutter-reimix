import '../../domain/entities/play_history.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/stats_repository.dart';
import '../datasources/local/objectbox_datasource.dart';
import '../mappers/song_mapper.dart';
import '../models/play_history_model.dart';

/// Concrete implementation of [StatsRepository] backed by ObjectBox.
class StatsRepositoryImpl implements StatsRepository {
  final ObjectBoxDatasource _db;

  StatsRepositoryImpl(this._db);

  PlayHistory _toPlayHistoryEntity(PlayHistoryModel m) {
    final songModel = m.song.target;
    final songEntity = songModel != null
        ? songModel.toEntity()
        : Song(
            id: 0,
            filePath: '',
            title: 'Unknown Song',
            durationMs: 0,
            dateAdded: DateTime.now(),
          );
    return PlayHistory(
      id: m.id,
      song: songEntity,
      timestamp: m.timestamp,
      durationMs: m.durationMs,
    );
  }

  @override
  Future<void> recordListen({required int songId, required int durationMs}) async {
    final song = _db.songBox.get(songId);
    if (song == null) return;

    song
      ..playCount += 1
      ..totalListenedMs += durationMs
      ..lastPlayedAt = DateTime.now();
    _db.songBox.put(song);

    final history = PlayHistoryModel()
      ..timestamp = DateTime.now()
      ..durationMs = durationMs;
    history.song.target = song;
    _db.playHistoryBox.put(history);
  }

  @override
  Future<List<PlayHistory>> getPlayHistory() async {
    return _db.playHistoryBox.getAll().map(_toPlayHistoryEntity).toList();
  }

  @override
  Stream<List<PlayHistory>> watchPlayHistory() {
    return _db.playHistoryBox
        .query()
        .watch(triggerImmediately: true)
        .map((query) => query.find().map(_toPlayHistoryEntity).toList());
  }
}
