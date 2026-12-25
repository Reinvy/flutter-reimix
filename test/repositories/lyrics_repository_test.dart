import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:reimix/data/repositories_impl/lyrics_repository_impl.dart';

import '../helpers/mock_repositories.dart';

void main() {
  late MockObjectBoxDatasource mockDb;
  late MockLyricsBox mockLyricsBox;
  late LyricsRepositoryImpl repo;

  setUp(() {
    mockDb = MockObjectBoxDatasource();
    mockLyricsBox = MockLyricsBox();
    when(() => mockDb.lyricsBox).thenReturn(mockLyricsBox);
    repo = LyricsRepositoryImpl(mockDb);
  });

  group('parseLrc', () {
    test('parses 2-digit and 3-digit millisecond timestamps and sorts chronologically', () {
      const raw = '''
[00:15.500] Second line
[00:02.05] First line
Invalid metadata line
[01:02.30] Third line
''';
      final lines = parseLrc(raw);

      expect(lines.length, 3);
      expect(lines[0].text, 'First line');
      expect(lines[0].timestamp, const Duration(seconds: 2, milliseconds: 50));
      expect(lines[1].text, 'Second line');
      expect(lines[1].timestamp, const Duration(seconds: 15, milliseconds: 500));
      expect(lines[2].text, 'Third line');
      expect(lines[2].timestamp, const Duration(minutes: 1, seconds: 2, milliseconds: 300));
    });

    test('returns empty list for plain text without timestamps', () {
      expect(parseLrc('Just plain lyrics\nSecond line'), isEmpty);
    });
  });

  group('LyricsRepositoryImpl', () {
    test('loadLocalLrcFile returns null for online youtube:// and http URLs', () async {
      expect(await repo.loadLocalLrcFile(1, 'youtube://abc123'), isNull);
      expect(await repo.loadLocalLrcFile(2, 'https://example.com/song.mp3'), isNull);
    });

    test('loadLocalLrcFile returns null when sidecar .lrc does not exist', () async {
      final dir = Directory.systemTemp.createTempSync('reimix_lrc_test_');
      try {
        final audioPath = '${dir.path}/track.mp3';
        expect(await repo.loadLocalLrcFile(1, audioPath), isNull);
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('loadLocalLrcFile ignores empty sidecar .lrc file', () async {
      final dir = Directory.systemTemp.createTempSync('reimix_lrc_empty_');
      try {
        final lrc = File('${dir.path}/track.lrc')..writeAsStringSync('   \n  ');
        expect(await lrc.exists(), isTrue);
        expect(await repo.loadLocalLrcFile(1, '${dir.path}/track.mp3'), isNull);
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('clearCache calls lyricsBox.removeAll()', () async {
      when(() => mockLyricsBox.removeAll()).thenReturn(3);

      await repo.clearCache();

      verify(() => mockLyricsBox.removeAll()).called(1);
    });
  });
}
