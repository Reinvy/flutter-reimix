import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/playlist_repository.dart';
import '../../domain/usecases/add_song_to_playlist.dart';
import '../../domain/usecases/create_playlist.dart';
import 'di_providers.dart';

export 'di_providers.dart' show playlistRepositoryProvider;

// ── Notifier ──────────────────────────────────────────────────────────────────

class PlaylistNotifier extends AsyncNotifier<List<Playlist>> {
  PlaylistRepository get _repo => ref.read(playlistRepositoryProvider);

  @override
  Future<List<Playlist>> build() => _repo.getAll();

  Future<Playlist> create(String name, {String? coverImagePath}) async {
    final useCase = CreatePlaylist(_repo);
    final created = await useCase(name, coverImagePath: coverImagePath);
    if (ref.mounted) ref.invalidateSelf();
    return created;
  }

  Future<void> rename(int playlistId, String newName) async {
    await _repo.rename(playlistId, newName);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> updateCover(int playlistId, String? coverImagePath) async {
    await _repo.updateCover(playlistId, coverImagePath);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> addSong(int playlistId, Song song) async {
    final useCase = AddSongToPlaylist(_repo);
    await useCase(playlistId, song);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> addSongs(int playlistId, List<Song> songs) async {
    await _repo.addSongs(playlistId, songs);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> removeSong(int playlistId, int songId) async {
    await _repo.removeSong(playlistId, songId);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> reorder(int playlistId, List<int> songIds) async {
    await _repo.reorder(playlistId, songIds);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> delete(int playlistId) async {
    await _repo.delete(playlistId);
    if (ref.mounted) ref.invalidateSelf();
  }
}

final playlistProvider = AsyncNotifierProvider<PlaylistNotifier, List<Playlist>>(
  PlaylistNotifier.new,
);
