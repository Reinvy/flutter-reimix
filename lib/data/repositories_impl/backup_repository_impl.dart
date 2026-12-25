import 'dart:convert';

import '../../core/theme/mood_theme.dart';
import '../../domain/entities/app_settings_entity.dart';
import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/backup_repository.dart';
import '../../domain/repositories/playlist_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/repositories/song_repository.dart';

class BackupRepositoryImpl implements BackupRepository {
  final SongRepository _songRepo;
  final PlaylistRepository _playlistRepo;
  final SettingsRepository _settingsRepo;

  BackupRepositoryImpl(this._songRepo, this._playlistRepo, this._settingsRepo);

  @override
  Future<String> exportBackupJson() async {
    final songs = await _songRepo.getAllSongs();
    final playlists = await _playlistRepo.getAll();
    final settings = _settingsRepo.getSettings();

    final payload = <String, dynamic>{
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': {
        'themeMode': settings.themeMode,
        'activeMood': settings.activeMood,
        'moodOverlayEnabled': settings.moodOverlayEnabled,
        'equalizerEnabled': settings.equalizerEnabled,
        'equalizerPreset': settings.equalizerPreset,
        'equalizerBandLevels': settings.equalizerBandLevels,
        'loudnessGainMb': settings.loudnessGainMb,
        'volumeLevel': settings.volumeLevel,
        'audioFocusPause': settings.audioFocusPause,
        'repeatMode': settings.repeatMode,
        'shuffleEnabled': settings.shuffleEnabled,
        'playbackSpeed': settings.playbackSpeed,
        'playbackPitch': settings.playbackPitch,
        'scanMinDurationSeconds': settings.scanMinDurationSeconds,
        'excludedFolders': settings.excludedFolders,
        'streamingQuality': settings.streamingQuality,
        'maxCacheSizeMb': settings.maxCacheSizeMb,
        'localeCode': settings.localeCode,
        'restoreLastSession': settings.restoreLastSession,
        'vinylModeEnabled': settings.vinylModeEnabled,
        'visualizerMode': settings.visualizerMode,
        'pomodoroFocusMinutes': settings.pomodoroFocusMinutes,
        'pomodoroBreakMinutes': settings.pomodoroBreakMinutes,
        'pomodoroCompletedSessions': settings.pomodoroCompletedSessions,
      },
      'favorites': songs.where((s) => s.isFavorite).map((s) => s.filePath).toList(),
      'songMeta': songs
          .where((s) => s.hasCustomMetadata || s.moodTags.isNotEmpty)
          .map(
            (s) => {
              'filePath': s.filePath,
              'title': s.title,
              'artist': s.artist,
              'album': s.album,
              'genre': s.genre,
              'year': s.year,
              'hasCustomMetadata': s.hasCustomMetadata,
              'moodTags': s.moodTags.map((m) => m.name).toList(),
            },
          )
          .toList(),
      'playlists': playlists
          .where((p) => !p.isSmartPlaylist)
          .map(
            (p) => {
              'name': p.name,
              'coverImagePath': p.coverImagePath,
              'songPaths': p.songs.map((s) => s.filePath).toList(),
            },
          )
          .toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  @override
  Future<RestoreSummary> importBackupJson(String rawJson) async {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    int playlistsRestored = 0;
    int favoritesRestored = 0;
    int metadataRestored = 0;
    bool settingsRestored = false;

    final songs = await _songRepo.getAllSongs();
    final songsByPath = {for (final s in songs) s.filePath: s};

    // 1. Restore settings
    final rawSettings = decoded['settings'];
    if (rawSettings is Map<String, dynamic>) {
      final current = _settingsRepo.getSettings();
      _settingsRepo.saveSettings(
        AppSettingsEntity(
          themeMode: rawSettings['themeMode'] as String? ?? current.themeMode,
          activeMood: rawSettings['activeMood'] as String? ?? current.activeMood,
          moodOverlayEnabled:
              rawSettings['moodOverlayEnabled'] as bool? ?? current.moodOverlayEnabled,
          equalizerEnabled: rawSettings['equalizerEnabled'] as bool? ?? current.equalizerEnabled,
          equalizerPreset: rawSettings['equalizerPreset'] as String? ?? current.equalizerPreset,
          equalizerBandLevels:
              (rawSettings['equalizerBandLevels'] as List?)
                  ?.map((e) => (e as num).toDouble())
                  .toList() ??
              current.equalizerBandLevels,
          loudnessGainMb: rawSettings['loudnessGainMb'] as int? ?? current.loudnessGainMb,
          volumeLevel: (rawSettings['volumeLevel'] as num?)?.toDouble() ?? current.volumeLevel,
          audioFocusPause: rawSettings['audioFocusPause'] as bool? ?? current.audioFocusPause,
          repeatMode: rawSettings['repeatMode'] as String? ?? current.repeatMode,
          shuffleEnabled: rawSettings['shuffleEnabled'] as bool? ?? current.shuffleEnabled,
          playbackSpeed:
              (rawSettings['playbackSpeed'] as num?)?.toDouble() ?? current.playbackSpeed,
          playbackPitch:
              (rawSettings['playbackPitch'] as num?)?.toDouble() ?? current.playbackPitch,
          onboardingComplete: current.onboardingComplete,
          scanMinDurationSeconds:
              rawSettings['scanMinDurationSeconds'] as int? ?? current.scanMinDurationSeconds,
          excludedFolders:
              (rawSettings['excludedFolders'] as List?)?.map((e) => e.toString()).toList() ??
              current.excludedFolders,
          streamingQuality: rawSettings['streamingQuality'] as String? ?? current.streamingQuality,
          maxCacheSizeMb: rawSettings['maxCacheSizeMb'] as int? ?? current.maxCacheSizeMb,
          localeCode: rawSettings['localeCode'] as String? ?? current.localeCode,
          restoreLastSession:
              rawSettings['restoreLastSession'] as bool? ?? current.restoreLastSession,
          vinylModeEnabled: rawSettings['vinylModeEnabled'] as bool? ?? current.vinylModeEnabled,
          visualizerMode: rawSettings['visualizerMode'] as String? ?? current.visualizerMode,
          pomodoroFocusMinutes:
              rawSettings['pomodoroFocusMinutes'] as int? ?? current.pomodoroFocusMinutes,
          pomodoroBreakMinutes:
              rawSettings['pomodoroBreakMinutes'] as int? ?? current.pomodoroBreakMinutes,
          pomodoroCompletedSessions:
              rawSettings['pomodoroCompletedSessions'] as int? ?? current.pomodoroCompletedSessions,
          lastSongPath: current.lastSongPath,
          lastQueuePaths: current.lastQueuePaths,
          lastPositionMs: current.lastPositionMs,
        ),
      );
      settingsRestored = true;
    }

    // 2. Restore favorites
    final favs = decoded['favorites'];
    if (favs is List) {
      for (final path in favs.map((e) => e.toString())) {
        final song = songsByPath[path];
        if (song != null && !song.isFavorite) {
          await _songRepo.toggleFavorite(song.id);
          favoritesRestored++;
        }
      }
    }

    // 3. Restore custom metadata & mood tags
    final metas = decoded['songMeta'];
    if (metas is List) {
      for (final entry in metas) {
        if (entry is! Map<String, dynamic>) continue;
        final path = entry['filePath'] as String?;
        final song = path != null ? songsByPath[path] : null;
        if (song == null) continue;

        final moodNames = (entry['moodTags'] as List?)?.map((e) => e.toString()).toList() ?? [];
        final moodTags = moodNames
            .map((name) => MoodType.values.where((m) => m.name == name).firstOrNull)
            .whereType<MoodType>()
            .toList();
        if (moodTags.isNotEmpty) {
          await _songRepo.updateMoodTags(song.id, moodTags);
        }
        if (entry['hasCustomMetadata'] == true) {
          await _songRepo.updateMetadata(
            song.id,
            title: entry['title'] as String? ?? song.title,
            artist: entry['artist'] as String?,
            album: entry['album'] as String?,
            genre: entry['genre'] as String?,
            year: entry['year'] as int?,
          );
        }
        metadataRestored++;
      }
    }

    // 4. Restore playlists
    final rawPlaylists = decoded['playlists'];
    if (rawPlaylists is List) {
      final existing = await _playlistRepo.getAll();
      final existingNames = existing.map((p) => p.name.toLowerCase()).toSet();

      for (final item in rawPlaylists) {
        if (item is! Map<String, dynamic>) continue;
        final name = (item['name'] as String?)?.trim();
        if (name == null || name.isEmpty || existingNames.contains(name.toLowerCase())) continue;

        final created = await _playlistRepo.create(
          name,
          coverImagePath: item['coverImagePath'] as String?,
        );
        final paths = (item['songPaths'] as List?)?.map((e) => e.toString()).toList() ?? [];
        final matchingSongs = <Song>[
          for (final p in paths)
            if (songsByPath[p] != null) songsByPath[p]!,
        ];
        if (matchingSongs.isNotEmpty) {
          await _playlistRepo.addSongs(created.id, matchingSongs);
        }
        existingNames.add(name.toLowerCase());
        playlistsRestored++;
      }
    }

    return RestoreSummary(
      playlistsRestored: playlistsRestored,
      favoritesRestored: favoritesRestored,
      metadataRestored: metadataRestored,
      settingsRestored: settingsRestored,
    );
  }

  @override
  String exportPlaylistM3u(Playlist playlist) {
    final buffer = StringBuffer('#EXTM3U\n');
    buffer.writeln('#PLAYLIST:${playlist.name}');
    for (final song in playlist.songs) {
      final seconds = (song.durationMs / 1000).round();
      final label = song.artist != null && song.artist!.isNotEmpty
          ? '${song.artist} - ${song.title}'
          : song.title;
      buffer.writeln('#EXTINF:$seconds,$label');
      buffer.writeln(song.filePath);
    }
    return buffer.toString();
  }

  @override
  List<String> parseM3uPaths(String rawContent) {
    final paths = <String>[];
    for (final line in const LineSplitter().convert(rawContent)) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      paths.add(trimmed);
    }
    return paths;
  }
}
