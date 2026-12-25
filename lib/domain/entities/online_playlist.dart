/// Pure domain entity representing a remote online playlist.
class OnlinePlaylist {
  final String id;
  final String title;
  final int videoCount;
  final String thumbnailUrl;

  const OnlinePlaylist({
    required this.id,
    required this.title,
    required this.videoCount,
    required this.thumbnailUrl,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is OnlinePlaylist && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
