/// Represents a single timed lyric line.
class LyricLine {
  final Duration timestamp;
  final String text;

  const LyricLine({required this.timestamp, required this.text});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LyricLine && other.timestamp == timestamp && other.text == text);

  @override
  int get hashCode => Object.hash(timestamp, text);
}

/// Source origin of lyrics for display badges and caching.
enum LyricsSource { cache, lrcFile, lrclib, custom }

/// Domain entity for song lyrics.
///
/// Contains both plain and timed (LRC-formatted) lyrics.
/// [syncedLines] is null when only plain lyrics are available.
class Lyrics {
  final int songId;
  final String? plainText;
  final List<LyricLine>? syncedLines;
  final DateTime fetchedAt;
  final LyricsSource source;

  const Lyrics({
    required this.songId,
    this.plainText,
    this.syncedLines,
    required this.fetchedAt,
    this.source = LyricsSource.cache,
  });

  bool get hasSynced => syncedLines != null && syncedLines!.isNotEmpty;
  bool get hasLyrics => (plainText?.isNotEmpty ?? false) || hasSynced;

  Lyrics copyWith({
    int? songId,
    String? plainText,
    List<LyricLine>? syncedLines,
    DateTime? fetchedAt,
    LyricsSource? source,
  }) {
    return Lyrics(
      songId: songId ?? this.songId,
      plainText: plainText ?? this.plainText,
      syncedLines: syncedLines ?? this.syncedLines,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      source: source ?? this.source,
    );
  }
}
