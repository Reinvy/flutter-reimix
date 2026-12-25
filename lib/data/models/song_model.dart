import 'package:objectbox/objectbox.dart';

@Entity()
class SongModel {
  @Id()
  int id = 0;

  late String filePath;
  late String title;
  String? artist;
  String? album;
  String? genre;
  int? year;
  int? trackNumber;
  late int durationMs;
  String? albumArtPath;
  bool isFavorite = false;
  int playCount = 0;

  @Property(type: PropertyType.date)
  DateTime? lastPlayedAt;

  int totalListenedMs = 0;

  @Property(type: PropertyType.date)
  late DateTime dateAdded;

  // Additive Reimix 2.0 fields
  int? mediaStoreId;

  /// Serialized JSON array of MoodType names (e.g. '["calm","focus"]').
  String moodTagsRaw = '[]';

  /// True when the user edited metadata in-app so rescans do not overwrite it.
  bool hasCustomMetadata = false;
}
