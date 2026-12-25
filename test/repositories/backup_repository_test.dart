import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/data/repositories_impl/backup_repository_impl.dart';
import 'package:reimix/domain/entities/app_settings_entity.dart';
import 'package:reimix/domain/entities/song.dart';

import '../helpers/mock_repositories.dart';
import '../helpers/test_fixtures.dart';

void main() {
  late MockSongRepository mockSongRepo;
  late MockPlaylistRepository mockPlaylistRepo;
  late MockSettingsRepository mockSettingsRepo;
  late BackupRepositoryImpl repo;

  setUpAll(() {
    registerFallbackValue(const AppSettingsEntity());
    registerFallbackValue(<Song>[]);
    registerFallbackValue(<MoodType>[]);
  });

  setUp(() {
    mockSongRepo = MockSongRepository();
    mockPlaylistRepo = MockPlaylistRepository();
    mockSettingsRepo = MockSettingsRepository();
    repo = BackupRepositoryImpl(mockSongRepo, mockPlaylistRepo, mockSettingsRepo);
  });

  group('BackupRepositoryImpl M3U', () {
    test('exportPlaylistM3u emits #EXTM3U header, #PLAYLIST, #EXTINF, and paths', () {
      final pl = fakePlaylist(
        id: 1,
        name: 'Evening Chill',
        songs: [
          fakeSong(id: 1, filePath: '/music/a.mp3', title: 'Alpha', artist: 'Artist A', durationMs: 120000),
          fakeSong(id: 2, filePath: '/music/b.flac', title: 'Beta', artist: null, durationMs: 95400),
        ],
      );

      final m3u = repo.exportPlaylistM3u(pl);
      final lines = const LineSplitter().convert(m3u);

      expect(lines[0], '#EXTM3U');
      expect(lines[1], '#PLAYLIST:Evening Chill');
      expect(lines[2], '#EXTINF:120,Artist A - Alpha');
      expect(lines[3], '/music/a.mp3');
      expect(lines[4], '#EXTINF:95,Beta');
      expect(lines[5], '/music/b.flac');
    });

    test('parseM3uPaths skips comments and blank lines', () {
      const raw = '''
#EXTM3U
#PLAYLIST:Mix

#EXTINF:180,Artist - Song
/music/song1.mp3
   /music/song2.flac   
# comment
''';
      expect(repo.parseM3uPaths(raw), ['/music/song1.mp3', '/music/song2.flac']);
    });
  });

  group('BackupRepositoryImpl JSON backup & restore', () {
    test('exportBackupJson includes settings, favorites, custom metadata, and user playlists only', () async {
      final s1 = fakeSong(
        id: 1,
        filePath: '/music/one.mp3',
        title: 'One',
        isFavorite: true,
        moodTags: const [MoodType.calm, MoodType.night],
      );
      final s2 = fakeSong(
        id: 2,
        filePath: '/music/two.mp3',
        title: 'Edited Two',
        artist: 'Custom Artist',
        hasCustomMetadata: true,
      );
      final userPl = fakePlaylist(id: 10, name: 'Roadtrip', songs: [s1, s2]);
      final smartPl = fakePlaylist(id: 11, name: 'Favorites', isSmartPlaylist: true, songs: [s1]);

      when(() => mockSongRepo.getAllSongs()).thenAnswer((_) async => [s1, s2]);
      when(() => mockPlaylistRepo.getAll()).thenAnswer((_) async => [userPl, smartPl]);
      when(() => mockSettingsRepo.getSettings()).thenReturn(
        const AppSettingsEntity(localeCode: 'id', activeMood: 'night', vinylModeEnabled: true),
      );

      final jsonStr = await repo.exportBackupJson();
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;

      expect(decoded['version'], 2);
      expect((decoded['settings'] as Map<String, dynamic>)['localeCode'], 'id');
      expect((decoded['settings'] as Map<String, dynamic>)['vinylModeEnabled'], isTrue);
      expect(decoded['favorites'], ['/music/one.mp3']);
      expect((decoded['songMeta'] as List).length, 2);
      expect((decoded['playlists'] as List).length, 1);
      expect(((decoded['playlists'] as List).first as Map<String, dynamic>)['name'], 'Roadtrip');
    });

    test('importBackupJson restores settings, favorites, mood tags, metadata, and new playlists', () async {
      final s1 = fakeSong(id: 1, filePath: '/music/one.mp3', title: 'One', isFavorite: false);
      final s2 = fakeSong(id: 2, filePath: '/music/two.mp3', title: 'Two');
      final existingPl = fakePlaylist(id: 5, name: 'Existing');
      final createdPl = fakePlaylist(id: 20, name: 'Restored Mix');

      when(() => mockSongRepo.getAllSongs()).thenAnswer((_) async => [s1, s2]);
      when(() => mockSettingsRepo.getSettings()).thenReturn(const AppSettingsEntity());
      when(() => mockSettingsRepo.saveSettings(any())).thenReturn(null);
      when(() => mockSongRepo.toggleFavorite(1))
          .thenAnswer((_) async => s1.copyWith(isFavorite: true));
      when(() => mockSongRepo.updateMoodTags(1, any()))
          .thenAnswer((_) async => s1.copyWith(moodTags: const [MoodType.calm, MoodType.focus]));
      when(
        () => mockSongRepo.updateMetadata(
          2,
          title: any(named: 'title'),
          artist: any(named: 'artist'),
          album: any(named: 'album'),
          genre: any(named: 'genre'),
          year: any(named: 'year'),
        ),
      ).thenAnswer(
        (_) async => s2.copyWith(title: 'Two (Remaster)', artist: 'Artist X', hasCustomMetadata: true),
      );
      when(() => mockPlaylistRepo.getAll()).thenAnswer((_) async => [existingPl]);
      when(() => mockPlaylistRepo.create('Restored Mix', coverImagePath: any(named: 'coverImagePath')))
          .thenAnswer((_) async => createdPl);
      when(() => mockPlaylistRepo.addSongs(20, any())).thenAnswer((_) async {});

      final payload = jsonEncode({
        'version': 2,
        'settings': {'themeMode': 'dark', 'localeCode': 'id', 'activeMood': 'focus'},
        'favorites': ['/music/one.mp3'],
        'songMeta': [
          {
            'filePath': '/music/one.mp3',
            'moodTags': ['calm', 'focus'],
            'hasCustomMetadata': false,
          },
          {
            'filePath': '/music/two.mp3',
            'title': 'Two (Remaster)',
            'artist': 'Artist X',
            'hasCustomMetadata': true,
            'moodTags': [],
          },
        ],
        'playlists': [
          {'name': 'Existing', 'songPaths': ['/music/one.mp3']},
          {'name': 'Restored Mix', 'songPaths': ['/music/one.mp3', '/music/missing.mp3']},
        ],
      });

      final summary = await repo.importBackupJson(payload);

      expect(summary.settingsRestored, isTrue);
      expect(summary.favoritesRestored, 1);
      expect(summary.metadataRestored, 2);
      expect(summary.playlistsRestored, 1);

      verify(() => mockSettingsRepo.saveSettings(any())).called(1);
      verify(() => mockSongRepo.toggleFavorite(1)).called(1);
      verify(() => mockSongRepo.updateMoodTags(1, [MoodType.calm, MoodType.focus])).called(1);
      verify(
        () => mockSongRepo.updateMetadata(
          2,
          title: 'Two (Remaster)',
          artist: 'Artist X',
          album: null,
          genre: null,
          year: null,
        ),
      ).called(1);
      verify(() => mockPlaylistRepo.addSongs(20, [s1])).called(1);
    });
  });
}
