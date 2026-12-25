import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:reimix/data/models/playlist_model.dart';
import 'package:reimix/data/models/song_model.dart';
import 'package:reimix/data/repositories_impl/playlist_repository_impl.dart';

import '../helpers/mock_repositories.dart';
import '../helpers/test_fixtures.dart';

PlaylistModel _playlistModel({
  int id = 1,
  String name = 'My Playlist',
  bool isSmartPlaylist = false,
  List<int> songOrder = const [],
}) {
  final m = PlaylistModel()
    ..id = id
    ..name = name
    ..isSmartPlaylist = isSmartPlaylist
    ..createdAt = DateTime(2024, 1, 1)
    ..songOrder = songOrder;
  return m;
}

SongModel _songModel(int id, String title) => SongModel()
  ..id = id
  ..filePath = '/music/$id.mp3'
  ..title = title
  ..durationMs = 180000
  ..dateAdded = DateTime(2024, 1, 1);

void main() {
  setUpAll(() {
    registerFallbackValue(_playlistModel());
  });

  late MockObjectBoxDatasource mockDb;
  late MockPlaylistBox mockPlaylistBox;
  late MockSongBox mockSongBox;
  late PlaylistRepositoryImpl repo;

  setUp(() {
    mockDb = MockObjectBoxDatasource();
    mockPlaylistBox = MockPlaylistBox();
    mockSongBox = MockSongBox();

    when(() => mockDb.playlistBox).thenReturn(mockPlaylistBox);
    when(() => mockDb.songBox).thenReturn(mockSongBox);

    repo = PlaylistRepositoryImpl(mockDb);
  });

  group('PlaylistRepositoryImpl.getAll', () {
    test('returns empty list when store is empty', () async {
      when(() => mockPlaylistBox.getAll()).thenReturn([]);

      final result = await repo.getAll();

      expect(result, isEmpty);
      verify(() => mockPlaylistBox.getAll()).called(1);
    });

    test('maps PlaylistModel to Playlist entity', () async {
      final model = _playlistModel(id: 42, name: 'Rock jams');
      when(() => mockPlaylistBox.getAll()).thenReturn([model]);

      final result = await repo.getAll();

      expect(result.length, 1);
      expect(result.first.id, 42);
      expect(result.first.name, 'Rock jams');
      expect(result.first.songs, isEmpty);
    });

    test('orders songs according to songOrder and appends unindexed songs', () async {
      final m = _playlistModel(id: 1, name: 'Ordered', songOrder: [3, 1, 2]);
      m.songs.addAll([
        _songModel(1, 'First Added'),
        _songModel(2, 'Second Added'),
        _songModel(3, 'Third Added'),
        _songModel(4, 'Extra Unindexed'),
      ]);
      when(() => mockPlaylistBox.getAll()).thenReturn([m]);

      final result = await repo.getAll();

      expect(result.first.songs.map((s) => s.id).toList(), [3, 1, 2, 4]);
    });
  });

  group('PlaylistRepositoryImpl.create / rename / updateCover', () {
    test('stores a new PlaylistModel and returns entity', () async {
      when(() => mockPlaylistBox.put(any())).thenAnswer((_) => 99);

      final result = await repo.create('New Playlist', coverImagePath: '/art/pl.jpg');

      expect(result.id, 99);
      expect(result.name, 'New Playlist');
      expect(result.coverImagePath, '/art/pl.jpg');
      expect(result.isSmartPlaylist, isFalse);
      verify(() => mockPlaylistBox.put(any())).called(1);
    });

    test('rename trims whitespace and ignores empty strings', () async {
      final model = _playlistModel(id: 1, name: 'Old');
      when(() => mockPlaylistBox.get(1)).thenReturn(model);
      when(() => mockPlaylistBox.put(any())).thenReturn(1);

      await repo.rename(1, '   ');
      verifyNever(() => mockPlaylistBox.put(any()));

      await repo.rename(1, '  Renamed Mix  ');
      expect(model.name, 'Renamed Mix');
      verify(() => mockPlaylistBox.put(model)).called(1);
    });

    test('updateCover persists new cover path or clears it', () async {
      final model = _playlistModel(id: 1, name: 'Cover Test');
      when(() => mockPlaylistBox.get(1)).thenReturn(model);
      when(() => mockPlaylistBox.put(any())).thenReturn(1);

      await repo.updateCover(1, '/covers/new.png');
      expect(model.coverImagePath, '/covers/new.png');

      await repo.updateCover(1, null);
      expect(model.coverImagePath, isNull);
      verify(() => mockPlaylistBox.put(model)).called(2);
    });
  });

  group('PlaylistRepositoryImpl.delete', () {
    test('calls box.remove with the correct id', () async {
      when(() => mockPlaylistBox.remove(42)).thenReturn(true);

      await repo.delete(42);

      verify(() => mockPlaylistBox.remove(42)).called(1);
    });

    test('does not throw when playlist does not exist', () async {
      when(() => mockPlaylistBox.remove(any())).thenReturn(false);

      await expectLater(repo.delete(999), completes);
    });
  });

  group('PlaylistRepositoryImpl.addSong / addSongs / removeSong', () {
    test('addSong does nothing when playlist or song model not found', () async {
      when(() => mockPlaylistBox.get(1)).thenReturn(null);
      await repo.addSong(1, song1);
      verifyNever(() => mockPlaylistBox.put(any()));

      final model = _playlistModel(id: 1);
      when(() => mockPlaylistBox.get(1)).thenReturn(model);
      when(() => mockSongBox.get(song1.id)).thenReturn(null);
      await repo.addSong(1, song1);
      verifyNever(() => mockPlaylistBox.put(any()));
    });

    test('addSong adds new track and deduplicates existing track', () async {
      final model = _playlistModel(id: 1);
      final sm = _songModel(song1.id, song1.title);
      when(() => mockPlaylistBox.get(1)).thenReturn(model);
      when(() => mockSongBox.get(song1.id)).thenReturn(sm);
      when(() => mockPlaylistBox.put(any())).thenReturn(1);

      await repo.addSong(1, song1);
      await repo.addSong(1, song1);

      expect(model.songs.length, 1);
      expect(model.songOrder, [song1.id]);
      verify(() => mockPlaylistBox.put(model)).called(1);
    });

    test('addSongs batches additions and skips duplicates', () async {
      final model = _playlistModel(id: 1);
      final sm1 = _songModel(1, 'One');
      final sm2 = _songModel(2, 'Two');
      model.songs.add(sm1);
      model.songOrder = [1];

      when(() => mockPlaylistBox.get(1)).thenReturn(model);
      when(() => mockSongBox.get(1)).thenReturn(sm1);
      when(() => mockSongBox.get(2)).thenReturn(sm2);
      when(() => mockPlaylistBox.put(any())).thenReturn(1);

      await repo.addSongs(1, [song1, song2, song2]);

      expect(model.songs.map((s) => s.id).toList(), [1, 2]);
      expect(model.songOrder, [1, 2]);
      verify(() => mockPlaylistBox.put(model)).called(1);
    });

    test('removeSong deletes from both songs relation and songOrder', () async {
      final model = _playlistModel(id: 1, songOrder: [1, 2]);
      model.songs.addAll([_songModel(1, 'One'), _songModel(2, 'Two')]);
      when(() => mockPlaylistBox.get(1)).thenReturn(model);
      when(() => mockPlaylistBox.put(any())).thenReturn(1);

      await repo.removeSong(1, 1);

      expect(model.songs.map((s) => s.id).toList(), [2]);
      expect(model.songOrder, [2]);
      verify(() => mockPlaylistBox.put(model)).called(1);
    });
  });

  group('PlaylistRepositoryImpl.reorder', () {
    test('updates songOrder and puts playlist', () async {
      final model = _playlistModel(id: 1);
      when(() => mockPlaylistBox.get(1)).thenReturn(model);
      when(() => mockPlaylistBox.put(any())).thenReturn(1);

      await repo.reorder(1, [3, 1, 2]);

      expect(model.songOrder, [3, 1, 2]);
      verify(() => mockPlaylistBox.put(model)).called(1);
    });

    test('does nothing when playlist not found', () async {
      when(() => mockPlaylistBox.get(any())).thenReturn(null);

      await repo.reorder(99, [1, 2]);

      verifyNever(() => mockPlaylistBox.put(any()));
    });
  });
}
