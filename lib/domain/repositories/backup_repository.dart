import '../entities/playlist.dart';

/// Summary of an imported backup or M3U operation.
class RestoreSummary {
  final int playlistsRestored;
  final int favoritesRestored;
  final int metadataRestored;
  final bool settingsRestored;

  const RestoreSummary({
    this.playlistsRestored = 0,
    this.favoritesRestored = 0,
    this.metadataRestored = 0,
    this.settingsRestored = false,
  });
}

/// Abstract contract for JSON app backup/restore and M3U playlist import/export.
abstract class BackupRepository {
  Future<String> exportBackupJson();

  Future<RestoreSummary> importBackupJson(String rawJson);

  String exportPlaylistM3u(Playlist playlist);

  List<String> parseM3uPaths(String rawContent);
}
