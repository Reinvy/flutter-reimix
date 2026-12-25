import 'package:mocktail/mocktail.dart';
import 'package:objectbox/objectbox.dart';

import 'package:reimix/data/datasources/audio/audio_handler.dart';
import 'package:reimix/data/datasources/local/objectbox_datasource.dart';
import 'package:reimix/data/datasources/remote/youtube_datasource.dart';
import 'package:reimix/data/models/lyrics_model.dart';
import 'package:reimix/data/models/playlist_model.dart';
import 'package:reimix/data/models/song_model.dart';
import 'package:reimix/data/models/stats_model.dart';
import 'package:reimix/domain/repositories/backup_repository.dart';
import 'package:reimix/domain/repositories/lyrics_repository.dart';
import 'package:reimix/domain/repositories/online_music_repository.dart';
import 'package:reimix/domain/repositories/playlist_repository.dart';
import 'package:reimix/domain/repositories/settings_repository.dart';
import 'package:reimix/domain/repositories/song_repository.dart';
import 'package:reimix/domain/repositories/stats_repository.dart';

// ── Repository mocks ──────────────────────────────────────────────────────────

class MockSongRepository extends Mock implements SongRepository {}

class MockPlaylistRepository extends Mock implements PlaylistRepository {}

class MockStatsRepository extends Mock implements StatsRepository {}

class MockLyricsRepository extends Mock implements LyricsRepository {}

class MockSettingsRepository extends Mock implements SettingsRepository {}

class MockOnlineMusicRepository extends Mock implements OnlineMusicRepository {}

class MockBackupRepository extends Mock implements BackupRepository {}

// ── Datasource / ObjectBox mocks ──────────────────────────────────────────────

class MockObjectBoxDatasource extends Mock implements ObjectBoxDatasource {}

class MockYoutubeDatasource extends Mock implements YoutubeDatasource {}

class MockSongBox extends Mock implements Box<SongModel> {}

class MockPlaylistBox extends Mock implements Box<PlaylistModel> {}

class MockLyricsBox extends Mock implements Box<LyricsModel> {}

class MockAppSettingsBox extends Mock implements Box<AppSettings> {}

// ── Audio handler mock ────────────────────────────────────────────────────────

class MockReimixAudioHandler extends Mock implements ReimixAudioHandler {
  @override
  Stream<List<int>?> get shuffleIndicesStream => const Stream.empty();
}
