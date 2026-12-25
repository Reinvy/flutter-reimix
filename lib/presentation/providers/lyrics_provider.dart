import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/lyrics.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/lyrics_repository.dart';
import 'di_providers.dart';

export 'di_providers.dart' show lyricsRepositoryProvider;

/// State for the lyrics loading process.
class LyricsState {
  final int? songId;
  final bool isLoading;
  final Lyrics? lyrics;
  final bool notFound;

  const LyricsState({
    this.songId,
    this.isLoading = false,
    this.lyrics,
    this.notFound = false,
  });

  LyricsState copyWith({
    int? songId,
    bool? isLoading,
    Lyrics? lyrics,
    bool? notFound,
  }) {
    return LyricsState(
      songId: songId ?? this.songId,
      isLoading: isLoading ?? this.isLoading,
      lyrics: lyrics ?? this.lyrics,
      notFound: notFound ?? this.notFound,
    );
  }
}

class LyricsNotifier extends Notifier<LyricsState> {
  int _activeRequestId = 0;

  @override
  LyricsState build() => const LyricsState();

  LyricsRepository get _repo => ref.read(lyricsRepositoryProvider);

  /// Loads lyrics for [song]: cache -> local sidecar `.lrc` -> LRCLIB get/search.
  /// Guarded with a request token so rapid skips never display stale lyrics.
  Future<void> loadLyrics(Song song, {bool forceRefresh = false}) async {
    if (!forceRefresh && state.songId == song.id && (state.isLoading || state.lyrics != null)) {
      return;
    }

    final requestId = ++_activeRequestId;
    state = LyricsState(songId: song.id, isLoading: true);

    if (!forceRefresh) {
      final cached = await _repo.getCachedLyrics(song.id);
      if (!ref.mounted || requestId != _activeRequestId) return;
      if (cached != null) {
        state = LyricsState(songId: song.id, lyrics: cached);
        return;
      }

      final localLrc = await _repo.loadLocalLrcFile(song.id, song.filePath);
      if (!ref.mounted || requestId != _activeRequestId) return;
      if (localLrc != null) {
        state = LyricsState(songId: song.id, lyrics: localLrc);
        return;
      }
    }

    final durationSec = song.durationMs > 0 ? song.durationMs ~/ 1000 : null;
    final fetched = await _repo.fetchLyrics(
      songId: song.id,
      title: song.title,
      artist: song.artist ?? '',
      durationSeconds: durationSec,
    );
    if (!ref.mounted || requestId != _activeRequestId) return;

    if (fetched != null) {
      state = LyricsState(songId: song.id, lyrics: fetched);
    } else {
      state = LyricsState(songId: song.id, notFound: true);
    }
  }

  /// Saves user-entered plain or LRC lyrics for [song].
  Future<void> saveCustomLyrics(Song song, String rawText) async {
    final requestId = ++_activeRequestId;
    final saved = await _repo.saveCustomLyrics(song.id, rawText);
    if (!ref.mounted || requestId != _activeRequestId) return;
    state = LyricsState(songId: song.id, lyrics: saved);
  }

  void clear() {
    _activeRequestId++;
    state = const LyricsState();
  }
}

final lyricsProvider = NotifierProvider<LyricsNotifier, LyricsState>(LyricsNotifier.new);
