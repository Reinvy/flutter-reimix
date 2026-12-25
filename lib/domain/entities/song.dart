import '../../core/theme/mood_theme.dart';

/// Pure domain entity — no ObjectBox or platform dependencies.
class Song {
  final int id;
  final String filePath;
  final String title;
  final String? artist;
  final String? album;
  final String? genre;
  final int? year;
  final int? trackNumber;
  final int durationMs;
  final String? albumArtPath;
  final bool isFavorite;
  final int playCount;
  final DateTime? lastPlayedAt;
  final int totalListenedMs;
  final DateTime dateAdded;
  final int? mediaStoreId;
  final List<MoodType> moodTags;
  final bool hasCustomMetadata;

  const Song({
    required this.id,
    required this.filePath,
    required this.title,
    this.artist,
    this.album,
    this.genre,
    this.year,
    this.trackNumber,
    required this.durationMs,
    this.albumArtPath,
    this.isFavorite = false,
    this.playCount = 0,
    this.lastPlayedAt,
    this.totalListenedMs = 0,
    required this.dateAdded,
    this.mediaStoreId,
    this.moodTags = const [],
    this.hasCustomMetadata = false,
  });

  bool get isOnline => filePath.startsWith('youtube://');

  String? get youtubeVideoId =>
      isOnline ? filePath.replaceFirst('youtube://', '') : null;

  Song copyWith({
    int? id,
    String? filePath,
    String? title,
    String? artist,
    String? album,
    String? genre,
    int? year,
    int? trackNumber,
    int? durationMs,
    String? albumArtPath,
    bool? isFavorite,
    int? playCount,
    DateTime? lastPlayedAt,
    int? totalListenedMs,
    DateTime? dateAdded,
    int? mediaStoreId,
    List<MoodType>? moodTags,
    bool? hasCustomMetadata,
  }) {
    return Song(
      id: id ?? this.id,
      filePath: filePath ?? this.filePath,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      genre: genre ?? this.genre,
      year: year ?? this.year,
      trackNumber: trackNumber ?? this.trackNumber,
      durationMs: durationMs ?? this.durationMs,
      albumArtPath: albumArtPath ?? this.albumArtPath,
      isFavorite: isFavorite ?? this.isFavorite,
      playCount: playCount ?? this.playCount,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      totalListenedMs: totalListenedMs ?? this.totalListenedMs,
      dateAdded: dateAdded ?? this.dateAdded,
      mediaStoreId: mediaStoreId ?? this.mediaStoreId,
      moodTags: moodTags ?? this.moodTags,
      hasCustomMetadata: hasCustomMetadata ?? this.hasCustomMetadata,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Song &&
          other.id == id &&
          other.filePath == filePath &&
          other.title == title &&
          other.artist == artist &&
          other.album == album &&
          other.isFavorite == isFavorite &&
          other.playCount == playCount &&
          other.mediaStoreId == mediaStoreId &&
          other.hasCustomMetadata == hasCustomMetadata &&
          _listEquals(other.moodTags, moodTags));

  @override
  int get hashCode => Object.hash(
    id,
    filePath,
    title,
    artist,
    album,
    isFavorite,
    playCount,
    mediaStoreId,
    hasCustomMetadata,
    Object.hashAll(moodTags),
  );

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
