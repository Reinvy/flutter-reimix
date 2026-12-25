import 'dart:convert';

import '../../core/theme/mood_theme.dart';
import '../../domain/entities/song.dart';
import '../models/song_model.dart';

/// Unified mapper between ObjectBox [SongModel] and domain [Song].
extension SongModelMapper on SongModel {
  Song toEntity() => Song(
    id: id,
    filePath: filePath,
    title: title,
    artist: artist,
    album: album,
    genre: genre,
    year: year,
    trackNumber: trackNumber,
    durationMs: durationMs,
    albumArtPath: albumArtPath,
    isFavorite: isFavorite,
    playCount: playCount,
    lastPlayedAt: lastPlayedAt,
    totalListenedMs: totalListenedMs,
    dateAdded: dateAdded,
    mediaStoreId: mediaStoreId,
    moodTags: decodeMoodTags(moodTagsRaw),
    hasCustomMetadata: hasCustomMetadata,
  );
}

extension SongEntityMapper on Song {
  SongModel toModel() {
    return SongModel()
      ..id = id > 0 ? id : 0
      ..filePath = filePath
      ..title = title
      ..artist = artist
      ..album = album
      ..genre = genre
      ..year = year
      ..trackNumber = trackNumber
      ..durationMs = durationMs
      ..albumArtPath = albumArtPath
      ..isFavorite = isFavorite
      ..playCount = playCount
      ..lastPlayedAt = lastPlayedAt
      ..totalListenedMs = totalListenedMs
      ..dateAdded = dateAdded
      ..mediaStoreId = mediaStoreId
      ..moodTagsRaw = encodeMoodTags(moodTags)
      ..hasCustomMetadata = hasCustomMetadata;
  }
}

List<MoodType> decodeMoodTags(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    final result = <MoodType>[];
    for (final item in decoded) {
      final name = item.toString();
      for (final mood in MoodType.values) {
        if (mood.name == name && !result.contains(mood)) {
          result.add(mood);
        }
      }
    }
    return result;
  } catch (_) {
    return const [];
  }
}

String encodeMoodTags(List<MoodType> tags) {
  final uniqueNames = tags.map((t) => t.name).toSet().toList();
  return jsonEncode(uniqueNames);
}
