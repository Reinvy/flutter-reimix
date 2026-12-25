import 'package:on_audio_query_pluse/on_audio_query.dart' hide SongModel;
import 'package:path_provider/path_provider.dart';

import '../../models/song_model.dart';
import 'objectbox_datasource.dart';

/// Wraps [OnAudioQuery] to scan device MediaStore and persist results.
///
/// Queries both EXTERNAL and INTERNAL storage, deduplicates by [filePath],
/// updates changed non-custom metadata, captures [mediaStoreId], and preserves
/// user-owned data (favorites, play counts, mood tags, custom metadata).
class MediaStoreDatasource {
  final ObjectBoxDatasource _db;
  final OnAudioQuery _audioQuery = OnAudioQuery();

  /// Guards against concurrent [querySongs] calls which crash with
  /// "Reply already submitted" on the platform channel.
  Future<List<SongModel>>? _ongoingScan;

  MediaStoreDatasource(this._db);

  Future<List<SongModel>> scanAndSave() {
    _ongoingScan ??= _doScan().whenComplete(() => _ongoingScan = null);
    return _ongoingScan!;
  }

  Future<List<SongModel>> _doScan() async {
    final hasPermission = await _audioQuery.checkAndRequest();
    if (!hasPermission) return _db.songBox.getAll();

    final results = await Future.wait([
      _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      ),
      _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.INTERNAL,
        ignoreCase: true,
      ),
    ]);

    final seen = <String>{};
    final now = DateTime.now();
    final incoming = results
        .expand((list) => list)
        .where((s) => seen.add(s.data))
        .map((s) {
          return SongModel()
            ..filePath = s.data
            ..title = s.title
            ..artist = s.artist
            ..album = s.album
            ..genre = s.genre
            ..year = _parseYear(s.getMap['year'])
            ..trackNumber = s.track
            ..durationMs = s.duration ?? 0
            ..albumArtPath = null
            ..isFavorite = false
            ..playCount = 0
            ..totalListenedMs = 0
            ..dateAdded = now
            ..mediaStoreId = s.id;
        })
        .toList();

    final settings = _db.getSettings();
    final minDurationMs = settings.scanMinDurationSeconds * 1000;
    final excludedFolders = settings.excludedFolders
        .map((f) => f.trim().replaceAll('\\', '/').toLowerCase())
        .where((f) => f.isNotEmpty)
        .toList();

    final filteredIncoming = incoming.where((s) {
      if (s.durationMs < minDurationMs) return false;
      final normalizedPath = s.filePath.replaceAll('\\', '/').toLowerCase();
      for (final folder in excludedFolders) {
        if (normalizedPath.contains(folder)) return false;
      }
      return true;
    }).toList();

    String? appDownloadsPrefix;
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      appDownloadsPrefix = '${docsDir.path}/Downloads'.replaceAll('\\', '/').toLowerCase();
    } catch (_) {}

    _mergeIntoDatabase(filteredIncoming, appDownloadsPrefix: appDownloadsPrefix);
    return _db.songBox.getAll();
  }

  /// Merges [incoming] into ObjectBox in O(N) time.
  void _mergeIntoDatabase(List<SongModel> incoming, {String? appDownloadsPrefix}) {
    final existing = _db.songBox.getAll();
    final existingByPath = <String, SongModel>{
      for (final e in existing) e.filePath: e,
    };
    final incomingPaths = <String>{
      for (final s in incoming) s.filePath,
    };

    final toPut = <SongModel>[];
    for (final m in incoming) {
      final prev = existingByPath[m.filePath];
      if (prev == null) {
        toPut.add(m);
      } else {
        // Refresh mediaStoreId and non-custom metadata if changed.
        var changed = false;
        if (prev.mediaStoreId != m.mediaStoreId) {
          prev.mediaStoreId = m.mediaStoreId;
          changed = true;
        }
        if (prev.durationMs != m.durationMs && m.durationMs > 0) {
          prev.durationMs = m.durationMs;
          changed = true;
        }
        if (!prev.hasCustomMetadata) {
          if (prev.title != m.title ||
              prev.artist != m.artist ||
              prev.album != m.album ||
              prev.genre != m.genre ||
              prev.year != m.year ||
              prev.trackNumber != m.trackNumber) {
            prev.title = m.title;
            prev.artist = m.artist;
            prev.album = m.album;
            prev.genre = m.genre;
            prev.year = m.year;
            prev.trackNumber = m.trackNumber;
            changed = true;
          }
        }
        if (changed) toPut.add(prev);
      }
    }

    if (toPut.isNotEmpty) {
      _db.songBox.putMany(toPut);
    }

    final toRemove = existing.where((e) {
      if (e.filePath.startsWith('youtube://')) return false;
      final normalized = e.filePath.replaceAll('\\', '/').toLowerCase();
      if (appDownloadsPrefix != null && normalized.startsWith(appDownloadsPrefix)) {
        return false;
      }
      if (normalized.contains('/downloads/youtube_')) return false;
      return !incomingPaths.contains(e.filePath);
    }).toList();

    if (toRemove.isNotEmpty) {
      _db.songBox.removeMany(toRemove.map((s) => s.id).toList());
    }
  }

  int? _parseYear(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    return int.tryParse(raw.toString().trim().split('-').first);
  }
}
