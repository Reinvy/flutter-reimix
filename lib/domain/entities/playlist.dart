import 'song.dart';

/// Pure domain entity representing a playlist.
class Playlist {
  final int id;
  final String name;
  final String? coverImagePath;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isSmartPlaylist;
  final String? smartPlaylistType;
  final List<Song> songs;

  const Playlist({
    required this.id,
    required this.name,
    this.coverImagePath,
    required this.createdAt,
    this.updatedAt,
    this.isSmartPlaylist = false,
    this.smartPlaylistType,
    this.songs = const [],
  });

  Playlist copyWith({
    int? id,
    String? name,
    String? coverImagePath,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isSmartPlaylist,
    String? smartPlaylistType,
    List<Song>? songs,
    bool clearCoverImagePath = false,
  }) {
    return Playlist(
      id: id ?? this.id,
      name: name ?? this.name,
      coverImagePath: clearCoverImagePath ? null : (coverImagePath ?? this.coverImagePath),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSmartPlaylist: isSmartPlaylist ?? this.isSmartPlaylist,
      smartPlaylistType: smartPlaylistType ?? this.smartPlaylistType,
      songs: songs ?? this.songs,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Playlist) return false;
    if (other.id != id ||
        other.name != name ||
        other.coverImagePath != coverImagePath ||
        other.isSmartPlaylist != isSmartPlaylist ||
        other.smartPlaylistType != smartPlaylistType ||
        other.songs.length != songs.length) {
      return false;
    }
    for (int i = 0; i < songs.length; i++) {
      if (other.songs[i].id != songs[i].id) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    coverImagePath,
    isSmartPlaylist,
    smartPlaylistType,
    Object.hashAll(songs.map((s) => s.id)),
  );
}
