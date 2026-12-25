import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/datasources/audio/audio_handler.dart';
import '../../data/datasources/local/media_store_datasource.dart';
import '../../data/datasources/local/objectbox_datasource.dart';
import '../../data/datasources/remote/youtube_datasource.dart';
import '../../data/repositories_impl/backup_repository_impl.dart';
import '../../data/repositories_impl/lyrics_repository_impl.dart';
import '../../data/repositories_impl/online_music_repository_impl.dart';
import '../../data/repositories_impl/playlist_repository_impl.dart';
import '../../data/repositories_impl/settings_repository_impl.dart';
import '../../data/repositories_impl/song_repository_impl.dart';
import '../../data/repositories_impl/stats_repository_impl.dart';
import '../../domain/repositories/backup_repository.dart';
import '../../domain/repositories/lyrics_repository.dart';
import '../../domain/repositories/online_music_repository.dart';
import '../../domain/repositories/playlist_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/repositories/song_repository.dart';
import '../../domain/repositories/stats_repository.dart';

// ── Bootstrap singletons (overridden in main.dart ProviderScope) ─────────────

final objectBoxProvider = Provider<ObjectBoxDatasource>((_) {
  throw UnimplementedError('objectBoxProvider must be overridden in ProviderScope');
});

final audioHandlerProvider = Provider<ReimixAudioHandler>((_) {
  throw UnimplementedError('audioHandlerProvider must be overridden in ProviderScope');
});

final sharedPreferencesProvider = Provider<SharedPreferences?>((_) => null);

final libraryWasRebuiltProvider = Provider<bool>((_) => false);

// ── Datasource providers ─────────────────────────────────────────────────────

final mediaStoreDatasourceProvider = Provider<MediaStoreDatasource>((ref) {
  return MediaStoreDatasource(ref.read(objectBoxProvider));
});

final youtubeDatasourceProvider = Provider<YoutubeDatasource>((_) {
  return YoutubeDatasource();
});

// ── Domain-interface-typed repository providers ──────────────────────────────

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepositoryImpl(ref.read(objectBoxProvider));
});

final songRepositoryProvider = Provider<SongRepository>((ref) {
  return SongRepositoryImpl(
    ref.read(mediaStoreDatasourceProvider),
    ref.read(objectBoxProvider),
  );
});

final playlistRepositoryProvider = Provider<PlaylistRepository>((ref) {
  return PlaylistRepositoryImpl(ref.read(objectBoxProvider));
});

final lyricsRepositoryProvider = Provider<LyricsRepository>((ref) {
  return LyricsRepositoryImpl(ref.read(objectBoxProvider));
});

final statsRepositoryProvider = Provider<StatsRepository>((ref) {
  return StatsRepositoryImpl(ref.read(objectBoxProvider));
});

final onlineMusicRepositoryProvider = Provider<OnlineMusicRepository>((ref) {
  return OnlineMusicRepositoryImpl(
    ref.read(youtubeDatasourceProvider),
    ref.read(songRepositoryProvider),
    ref.read(settingsRepositoryProvider),
  );
});

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  return BackupRepositoryImpl(
    ref.read(songRepositoryProvider),
    ref.read(playlistRepositoryProvider),
    ref.read(settingsRepositoryProvider),
  );
});
