import 'package:flutter_test/flutter_test.dart';

import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/data/mappers/song_mapper.dart';
import 'package:reimix/domain/entities/song.dart';

void main() {
  group('SongModelMapper & SongEntityMapper', () {
    test('roundtrips full Song with moodTags, mediaStoreId, and hasCustomMetadata', () {
      final original = Song(
        id: 7,
        filePath: '/storage/emulated/0/Music/rain.flac',
        title: 'Rainy Window',
        artist: 'Reimix Artist',
        album: 'Late Hours',
        genre: 'Lo-Fi',
        year: 2025,
        trackNumber: 3,
        durationMs: 245000,
        albumArtPath: '/covers/rain.jpg',
        isFavorite: true,
        playCount: 12,
        lastPlayedAt: DateTime(2025, 6, 1, 22, 30),
        totalListenedMs: 2940000,
        dateAdded: DateTime(2025, 5, 10),
        mediaStoreId: 99123,
        moodTags: const [MoodType.calm, MoodType.night],
        hasCustomMetadata: true,
      );

      final model = original.toModel();
      expect(model.id, 7);
      expect(model.mediaStoreId, 99123);
      expect(model.hasCustomMetadata, isTrue);
      expect(model.moodTagsRaw, '["calm","night"]');

      final roundtrip = model.toEntity();
      expect(roundtrip, equals(original));
      expect(roundtrip.genre, 'Lo-Fi');
      expect(roundtrip.year, 2025);
      expect(roundtrip.trackNumber, 3);
      expect(roundtrip.durationMs, 245000);
      expect(roundtrip.totalListenedMs, 2940000);
      expect(roundtrip.lastPlayedAt, DateTime(2025, 6, 1, 22, 30));
      expect(roundtrip.isOnline, isFalse);
      expect(roundtrip.youtubeVideoId, isNull);
    });

    test('negative or zero id converts to 0 for ObjectBox insert', () {
      final online = Song(
        id: -42,
        filePath: 'youtube://dQw4w9WgXcQ',
        title: 'Online Track',
        durationMs: 180000,
        dateAdded: DateTime(2025, 1, 1),
      );

      expect(online.isOnline, isTrue);
      expect(online.youtubeVideoId, 'dQw4w9WgXcQ');
      expect(online.toModel().id, 0);
    });

    test('decodeMoodTags deduplicates and ignores invalid entries gracefully', () {
      expect(decodeMoodTags('["calm","unknown","calm","focus"]'), [
        MoodType.calm,
        MoodType.focus,
      ]);
      expect(decodeMoodTags('not-json'), isEmpty);
      expect(decodeMoodTags('{}'), isEmpty);
    });

    test('encodeMoodTags deduplicates MoodType names', () {
      expect(
        encodeMoodTags([MoodType.sad, MoodType.night, MoodType.sad]),
        '["sad","night"]',
      );
    });
  });
}
