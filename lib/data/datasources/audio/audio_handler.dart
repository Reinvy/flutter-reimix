import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../domain/entities/song.dart';
import '../../../domain/repositories/settings_repository.dart';
import '../remote/youtube_datasource.dart';

/// Metadata for a single Android equalizer band.
class EqBandInfo {
  final int index;
  final double centerFrequencyHz;
  final double gainDb;
  final double minDb;
  final double maxDb;

  const EqBandInfo({
    required this.index,
    required this.centerFrequencyHz,
    required this.gainDb,
    required this.minDb,
    required this.maxDb,
  });
}

/// Background-capable audio handler using `just_audio` 0.10.x playlist APIs,
/// Android native Equalizer + Loudness Enhancer, safe on-demand YouTube
/// resolution, and proper per-track bitrate tracking.
class ReimixAudioHandler extends BaseAudioHandler with SeekHandler {
  final SettingsRepository? _settingsRepository;
  final YoutubeDatasource _youtubeDatasource;

  late final AndroidEqualizer? _equalizer;
  late final AndroidLoudnessEnhancer? _loudnessEnhancer;
  late final AudioPlayer _player;

  final _errorController = StreamController<AudioException>.broadcast();
  final _bitrateSubject = BehaviorSubject<int?>.seeded(null);
  final Map<String, int> _bitrateByPath = {};
  final Set<int> _resolvedIndices = {};
  final Map<String, Future<bool>> _inFlightResolves = {};

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  List<Song> _queue = [];
  int _currentIndex = 0;
  int _consecutiveErrors = 0;
  bool _hasPlaylistLoaded = false;
  int _playGeneration = 0;
  bool _isReplacingSource = false;

  /// True when platform supports hardware equalizer/loudness effects.
  bool get isEqualizerSupported => Platform.isAndroid && _equalizer != null;

  int? get currentBitrate {
    final song = currentSong;
    if (song == null) return null;
    if (!song.isOnline) return null;
    return _bitrateByPath[song.filePath] ?? _bitrateSubject.valueOrNull;
  }

  Stream<int?> get bitrateStream => _bitrateSubject.stream;

  ReimixAudioHandler({
    this._settingsRepository,
    YoutubeDatasource? youtubeDatasource,
  }) : _youtubeDatasource = youtubeDatasource ?? YoutubeDatasource() {
    if (Platform.isAndroid) {
      final eq = AndroidEqualizer();
      final loudness = AndroidLoudnessEnhancer();
      _equalizer = eq;
      _loudnessEnhancer = loudness;
      _player = AudioPlayer(
        handleInterruptions: false,
        audioPipeline: AudioPipeline(
          androidAudioEffects: [loudness, eq],
        ),
        useProxyForRequestHeaders: false,
      );
    } else {
      _equalizer = null;
      _loudnessEnhancer = null;
      _player = AudioPlayer(
        handleInterruptions: false,
        useProxyForRequestHeaders: false,
      );
    }

    _initAudioSession();

    _subscriptions.add(
      _player.playbackEventStream.listen(
        _broadcastState,
        onError: (Object e, StackTrace st) {
          unawaited(_handlePlaybackError(e));
        },
      ),
    );

    _subscriptions.add(
      _player.currentIndexStream.listen((index) {
        if (_isReplacingSource) return;
        if (index == null || index < 0 || index >= _queue.length) return;
        _currentIndex = index;
        final song = _queue[_currentIndex];
        _consecutiveErrors = 0;
        mediaItem.add(song.toMediaItem());
        _bitrateSubject.add(song.isOnline ? _bitrateByPath[song.filePath] : null);

        // If user jumped/shuffled into an unresolved YouTube track, pause placeholder,
        // emit loading state, and resolve it before playing.
        if (song.isOnline && !_resolvedIndices.contains(index)) {
          final shouldPlay = _player.playing || playbackState.value.playing;
          unawaited(_player.pause());
          _emitProcessingState(
            AudioProcessingState.loading,
            playing: false,
            queueIndex: index,
          );
          unawaited(
            _resolveActiveOnlineTrack(
              index,
              generation: _playGeneration,
              autoPlay: shouldPlay,
            ),
          );
          return;
        }
        // Preload adjacent tracks without overwriting current bitrate.
        unawaited(_preloadIndex(index + 1, generation: _playGeneration));
      }),
    );
  }

  Future<void> _initAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());

      _subscriptions.add(
        session.interruptionEventStream.listen((event) {
          final shouldPause = _settingsRepository?.getSettings().audioFocusPause ?? true;
          if (!shouldPause) return;

          if (event.begin) {
            switch (event.type) {
              case AudioInterruptionType.duck:
                _player.setVolume(0.2);
                break;
              case AudioInterruptionType.pause:
              case AudioInterruptionType.unknown:
                pause();
                break;
            }
          } else {
            switch (event.type) {
              case AudioInterruptionType.duck:
                final savedVol = _settingsRepository?.getSettings().volumeLevel ?? 1.0;
                _player.setVolume(savedVol);
                break;
              case AudioInterruptionType.pause:
              case AudioInterruptionType.unknown:
                break;
            }
          }
        }),
      );
    } catch (_) {}
  }

  Future<void> _handlePlaybackError(Object error) async {
    _consecutiveErrors++;
    final song = currentSong;
    if (song == null) {
      _emitProcessingState(AudioProcessingState.idle, playing: false);
      return;
    }

    // Attempt one YouTube cache eviction + URL refresh if online stream expired/corrupt.
    if (song.isOnline && _consecutiveErrors <= 1) {
      final videoId = song.youtubeVideoId!;
      await _youtubeDatasource.evictCache(videoId);
      final refreshed = await _resolveAndReplaceAt(
        _currentIndex,
        generation: _playGeneration,
        autoPlay: true,
      );
      if (refreshed) return;
    }

    // Stop auto-skip loops if every track fails consecutively.
    final isFatalLoop = _consecutiveErrors >= 3 || _consecutiveErrors >= _queue.length;
    final AudioErrorType errorType;
    final String message;
    if (song.isOnline) {
      errorType = AudioErrorType.network;
      message = 'Could not load online stream for "${song.title}".';
    } else if (!File(song.filePath).existsSync()) {
      errorType = AudioErrorType.missingFile;
      message = 'Cannot play "${song.title}" — file may be missing or deleted.';
    } else {
      errorType = AudioErrorType.playbackFailed;
      message = 'Cannot play "${song.title}" — file may be corrupt.';
    }

    if (isFatalLoop) {
      await _player.pause();
    }
    _emitProcessingState(AudioProcessingState.idle, playing: false);
    _errorController.add(AudioException(message, cause: error, type: errorType));
  }

  // ── Internal helpers ────────────────────────────────────────────────────────

  void _emitProcessingState(
    AudioProcessingState processingState, {
    bool? playing,
    int? queueIndex,
  }) {
    playbackState.add(
      playbackState.value.copyWith(
        processingState: processingState,
        playing: playing ?? playbackState.value.playing,
        queueIndex: queueIndex ?? _currentIndex,
      ),
    );
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
        androidCompactActionIndices: const [0, 1, 3],
        processingState: {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player.processingState]!,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _currentIndex,
      ),
    );
  }

  Uri _localUriForPath(String filePath) {
    if (filePath.startsWith('http://') ||
        filePath.startsWith('https://') ||
        filePath.startsWith('content://') ||
        filePath.startsWith('file://')) {
      return Uri.parse(filePath);
    }
    return Uri.file(filePath);
  }

  Future<AudioSource> _createResolvedSource(Song song) async {
    if (song.isOnline) {
      final settings = _settingsRepository?.getSettings();
      final quality = settings?.streamingQuality ?? 'auto';
      final maxCacheMb = settings?.maxCacheSizeMb ?? 500;
      final resolved = await _youtubeDatasource.resolveStream(
        song.youtubeVideoId!,
        quality: quality,
        maxCacheSizeMb: maxCacheMb,
      );
      _bitrateByPath[song.filePath] = resolved.bitrate;
      if (currentSong?.filePath == song.filePath) {
        _bitrateSubject.add(resolved.bitrate);
      }
      return AudioSource.uri(
        resolved.uri,
        headers: (resolved.isLocal || resolved.headers.isEmpty) ? null : resolved.headers,
        tag: song.toMediaItem(),
      );
    }
    return AudioSource.uri(_localUriForPath(song.filePath), tag: song.toMediaItem());
  }

  AudioSource _createPlaceholderSource(Song song) {
    // Use a safe silent placeholder duration (at least 60s when unknown) so the
    // queue never immediately finishes and cascades skips before resolution completes.
    return SilenceAudioSource(
      duration: Duration(milliseconds: song.durationMs > 0 ? song.durationMs : 60000),
      tag: song.toMediaItem(),
    );
  }

  Future<void> _resolveActiveOnlineTrack(
    int index, {
    required int generation,
    required bool autoPlay,
  }) async {
    if (generation != _playGeneration || index < 0 || index >= _queue.length) return;
    final song = _queue[index];
    final ok = await _resolveAndReplaceAt(
      index,
      generation: generation,
      autoPlay: autoPlay,
      startFromZero: true,
    );
    if (generation != _playGeneration) return;
    if (!ok) {
      _emitProcessingState(AudioProcessingState.idle, playing: false);
      _errorController.add(
        AudioException(
          'Could not load online stream for "${song.title}".',
          type: AudioErrorType.network,
        ),
      );
      return;
    }
    unawaited(_preloadIndex(index + 1, generation: generation));
  }

  Future<bool> _resolveAndReplaceAt(
    int index, {
    int? generation,
    bool autoPlay = false,
    bool startFromZero = false,
  }) async {
    if (index < 0 || index >= _queue.length) return false;
    final song = _queue[index];
    if (!song.isOnline) return true;
    final gen = generation ?? _playGeneration;

    final key = '${gen}_${song.filePath}';
    final existing = _inFlightResolves[key];
    if (existing != null) {
      return existing;
    }

    final future = () async {
      try {
        final resolved = await _createResolvedSource(song);
        if (gen != _playGeneration || index >= _queue.length || _queue[index].filePath != song.filePath) {
          return false;
        }
        _isReplacingSource = true;
        try {
          final targetPos =
              (index == _currentIndex && !startFromZero) ? _player.position : Duration.zero;
          await _player.insertAudioSource(index, resolved);
          await _player.removeAudioSourceAt(index + 1);
          _resolvedIndices.add(index);

          if (index == _currentIndex) {
            await _player.seek(targetPos, index: index);
            if (autoPlay) await _player.play();
          }
        } finally {
          _isReplacingSource = false;
        }
        return true;
      } catch (_) {
        return false;
      }
    }();

    _inFlightResolves[key] = future;
    future.whenComplete(() {
      if (identical(_inFlightResolves[key], future)) {
        _inFlightResolves.remove(key);
      }
    });
    return future;
  }

  Future<void> _preloadIndex(int index, {int? generation}) async {
    final gen = generation ?? _playGeneration;
    if (gen != _playGeneration) return;
    if (index < 0 || index >= _queue.length) return;
    if (_resolvedIndices.contains(index)) return;
    final nextSong = _queue[index];
    if (!nextSong.isOnline) return;
    await _resolveAndReplaceAt(index, generation: gen, autoPlay: false);
  }

  // ── Public Playback & Queue API ─────────────────────────────────────────────

  /// Starts playback (or loads paused when [autoPlay] is false) of [song].
  Future<void> playFromSong(
    Song song, {
    List<Song>? queue,
    int queueIndex = 0,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    final gen = ++_playGeneration;
    _inFlightResolves.clear();
    _queue = List<Song>.from(queue ?? [song]);
    _currentIndex = queueIndex.clamp(0, _queue.length - 1);
    _resolvedIndices.clear();
    _consecutiveErrors = 0;

    final activeSong = _queue[_currentIndex];
    mediaItem.add(activeSong.toMediaItem());
    _bitrateSubject.add(activeSong.isOnline ? _bitrateByPath[activeSong.filePath] : null);
    _emitProcessingState(
      AudioProcessingState.loading,
      playing: false,
      queueIndex: _currentIndex,
    );

    try {
      final sources = <AudioSource>[];
      for (int i = 0; i < _queue.length; i++) {
        final s = _queue[i];
        if (i == _currentIndex) {
          sources.add(await _createResolvedSource(s));
          if (gen != _playGeneration) return;
          _resolvedIndices.add(i);
        } else if (s.isOnline) {
          sources.add(_createPlaceholderSource(s));
        } else {
          sources.add(AudioSource.uri(_localUriForPath(s.filePath), tag: s.toMediaItem()));
          _resolvedIndices.add(i);
        }
      }

      if (gen != _playGeneration) return;
      _isReplacingSource = true;
      try {
        await _player.setAudioSources(
          sources,
          initialIndex: _currentIndex,
          initialPosition: initialPosition,
        );
      } finally {
        _isReplacingSource = false;
      }
      _hasPlaylistLoaded = true;
      if (autoPlay) {
        await _player.play();
      }
      unawaited(_preloadIndex(_currentIndex + 1, generation: gen));
    } catch (e) {
      if (gen != _playGeneration) return;
      _emitProcessingState(AudioProcessingState.idle, playing: false);
      if (e is AudioException) {
        _errorController.add(e);
      } else if (activeSong.isOnline) {
        _errorController.add(
          AudioException(
            'Could not load online stream for "${activeSong.title}".',
            cause: e,
            type: AudioErrorType.network,
          ),
        );
      } else {
        _errorController.add(
          AudioException(
            'Cannot play "${activeSong.title}" — file may be missing or deleted.',
            cause: e,
            type: AudioErrorType.missingFile,
          ),
        );
      }
    }
  }

  /// Inserts [song] immediately after the currently playing track.
  Future<void> insertNext(Song song) async {
    if (_queue.isEmpty || !_hasPlaylistLoaded) {
      await playFromSong(song);
      return;
    }
    final insertAt = (_currentIndex + 1).clamp(0, _queue.length);
    final source = song.isOnline
        ? _createPlaceholderSource(song)
        : AudioSource.uri(_localUriForPath(song.filePath), tag: song.toMediaItem());
    _queue.insert(insertAt, song);
    _shiftResolvedIndicesOnInsert(insertAt);
    if (!song.isOnline) _resolvedIndices.add(insertAt);
    await _player.insertAudioSource(insertAt, source);
    if (song.isOnline && insertAt == _currentIndex + 1) {
      unawaited(_resolveAndReplaceAt(insertAt));
    }
  }

  /// Appends [song] to the end of the queue.
  Future<void> enqueue(Song song) async {
    if (_queue.isEmpty || !_hasPlaylistLoaded) {
      await playFromSong(song);
      return;
    }
    final insertAt = _queue.length;
    final source = song.isOnline
        ? _createPlaceholderSource(song)
        : AudioSource.uri(_localUriForPath(song.filePath), tag: song.toMediaItem());
    _queue.add(song);
    if (!song.isOnline) _resolvedIndices.add(insertAt);
    await _player.addAudioSource(source);
  }

  /// Appends multiple [songs] to the end of the queue.
  Future<void> enqueueAll(List<Song> songs) async {
    if (songs.isEmpty) return;
    if (_queue.isEmpty || !_hasPlaylistLoaded) {
      await playFromSong(songs.first, queue: songs, queueIndex: 0);
      return;
    }
    final startIdx = _queue.length;
    final sources = <AudioSource>[];
    for (int i = 0; i < songs.length; i++) {
      final s = songs[i];
      _queue.add(s);
      if (s.isOnline) {
        sources.add(_createPlaceholderSource(s));
      } else {
        sources.add(AudioSource.uri(_localUriForPath(s.filePath), tag: s.toMediaItem()));
        _resolvedIndices.add(startIdx + i);
      }
    }
    await _player.addAudioSources(sources);
  }

  /// Reorders an item within the active queue.
  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    if (newIndex < 0 || newIndex >= _queue.length) return;
    if (oldIndex == newIndex) return;

    final item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);

    final wasResolved = _resolvedIndices.remove(oldIndex);
    final updated = <int>{};
    for (final idx in _resolvedIndices) {
      var mapped = idx;
      if (oldIndex < idx) mapped -= 1;
      if (newIndex <= mapped) mapped += 1;
      updated.add(mapped);
    }
    if (wasResolved) updated.add(newIndex);
    _resolvedIndices
      ..clear()
      ..addAll(updated);

    if (oldIndex == _currentIndex) {
      _currentIndex = newIndex;
    } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
      _currentIndex -= 1;
    } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
      _currentIndex += 1;
    }

    await _player.moveAudioSource(oldIndex, newIndex);
  }

  /// Jumps directly to [index] in the current queue.
  Future<void> jumpToIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _currentIndex = index;
    final song = _queue[index];
    mediaItem.add(song.toMediaItem());
    if (song.isOnline && !_resolvedIndices.contains(index)) {
      await _player.pause();
      _emitProcessingState(AudioProcessingState.loading, playing: false, queueIndex: index);
      final ok = await _resolveAndReplaceAt(
        index,
        generation: _playGeneration,
        autoPlay: true,
        startFromZero: true,
      );
      if (!ok) {
        _emitProcessingState(AudioProcessingState.idle, playing: false);
        _errorController.add(
          AudioException(
            'Could not load online stream for "${song.title}".',
            type: AudioErrorType.network,
          ),
        );
      }
      return;
    }
    await _player.seek(Duration.zero, index: index);
    await _player.play();
  }

  /// Clears the queue and stops playback.
  Future<void> clearQueue() async {
    _playGeneration++;
    _inFlightResolves.clear();
    _queue.clear();
    _resolvedIndices.clear();
    _currentIndex = 0;
    _hasPlaylistLoaded = false;
    await _player.stop();
    await _player.clearAudioSources();
    mediaItem.add(null);
    _bitrateSubject.add(null);
  }

  void _shiftResolvedIndicesOnInsert(int insertAt) {
    final shifted = <int>{
      for (final idx in _resolvedIndices) idx >= insertAt ? idx + 1 : idx,
    };
    _resolvedIndices
      ..clear()
      ..addAll(shifted);
  }

  // ── BaseAudioHandler overrides ───────────────────────────────────────────────

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    _hasPlaylistLoaded = false;
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (_player.hasNext) {
      await _player.seekToNext();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
    } else if (_player.hasPrevious) {
      await _player.seekToPrevious();
    } else {
      await _player.seek(Duration.zero);
    }
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final enabled = shuffleMode != AudioServiceShuffleMode.none;
    await _player.setShuffleModeEnabled(enabled);
    await super.setShuffleMode(shuffleMode);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    await _player.setLoopMode(
      {
        AudioServiceRepeatMode.none: LoopMode.off,
        AudioServiceRepeatMode.one: LoopMode.one,
        AudioServiceRepeatMode.all: LoopMode.all,
        AudioServiceRepeatMode.group: LoopMode.all,
      }[repeatMode]!,
    );
    await super.setRepeatMode(repeatMode);
  }

  Future<void> setVolume(double volume) => _player.setVolume(volume.clamp(0.0, 1.0));

  @override
  Future<void> setSpeed(double speed) async {
    await _player.setSpeed(speed.clamp(0.5, 2.0));
    await super.setSpeed(speed);
  }

  Future<void> setPitch(double pitch) => _player.setPitch(pitch.clamp(0.5, 2.0));

  @override
  Future<void> removeQueueItemAt(int index) async {
    if (index < 0 || index >= _queue.length) return;
    if (_queue.length == 1) {
      await clearQueue();
      return;
    }

    _queue.removeAt(index);
    final shifted = <int>{};
    for (final idx in _resolvedIndices) {
      if (idx < index) {
        shifted.add(idx);
      } else if (idx > index) {
        shifted.add(idx - 1);
      }
    }
    _resolvedIndices
      ..clear()
      ..addAll(shifted);
    if (_currentIndex >= _queue.length) {
      _currentIndex = _queue.length - 1;
    }
    await _player.removeAudioSourceAt(index);
  }

  // ── Equalizer & Loudness Effects (Android) ──────────────────────────────────

  Future<List<EqBandInfo>> getEqualizerParameters() async {
    if (!isEqualizerSupported) return const [];
    try {
      final params = await _equalizer!.parameters;
      return List.generate(params.bands.length, (i) {
        final b = params.bands[i];
        return EqBandInfo(
          index: i,
          centerFrequencyHz: b.centerFrequency,
          gainDb: b.gain,
          minDb: params.minDecibels,
          maxDb: params.maxDecibels,
        );
      });
    } catch (_) {
      return const [];
    }
  }

  Future<void> applyEqualizer({
    required bool enabled,
    required List<double> bandLevelsDb,
    required int loudnessGainMb,
  }) async {
    if (!isEqualizerSupported) return;
    try {
      await _equalizer!.setEnabled(enabled);
      final params = await _equalizer.parameters;
      for (int i = 0; i < params.bands.length && i < bandLevelsDb.length; i++) {
        final clamped = bandLevelsDb[i].clamp(params.minDecibels, params.maxDecibels);
        await params.bands[i].setGain(clamped);
      }
      if (_loudnessEnhancer != null) {
        await _loudnessEnhancer.setEnabled(enabled && loudnessGainMb > 0);
        await _loudnessEnhancer.setTargetGain(loudnessGainMb / 100.0);
      }
    } catch (_) {}
  }

  // ── Cache Helpers ───────────────────────────────────────────────────────────

  Future<int> getCacheSizeBytes() => _youtubeDatasource.getCacheSizeBytes();

  Future<void> clearAudioCache() => _youtubeDatasource.clearCache();

  // ── Convenience streams & getters ───────────────────────────────────────────

  Song? get currentSong =>
      _queue.isNotEmpty && _currentIndex < _queue.length ? _queue[_currentIndex] : null;

  int get currentIndex => _currentIndex;

  List<Song> get currentQueue {
    final effective = _player.effectiveIndices;
    if (effective.length == _queue.length) {
      return List.unmodifiable(effective.map((i) => _queue[i]).toList());
    }
    return List.unmodifiable(_queue);
  }

  Stream<List<int>?> get shuffleIndicesStream => _player.shuffleIndicesStream;

  Stream<Duration> get positionStream => _player.positionStream;

  Stream<bool> get playingStream => _player.playingStream;

  Stream<Duration?> get durationStream => _player.durationStream;

  Stream<AudioException> get audioErrors => _errorController.stream;

  Future<void> dispose() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    await _errorController.close();
    await _bitrateSubject.close();
    await _player.dispose();
  }
}

extension SongToMediaItem on Song {
  MediaItem toMediaItem() => MediaItem(
    id: filePath,
    title: title,
    artist: artist,
    album: album,
    duration: Duration(milliseconds: durationMs),
    artUri: albumArtPath != null && albumArtPath!.isNotEmpty
        ? (albumArtPath!.startsWith('http')
            ? Uri.parse(albumArtPath!)
            : Uri.file(albumArtPath!))
        : null,
  );
}
