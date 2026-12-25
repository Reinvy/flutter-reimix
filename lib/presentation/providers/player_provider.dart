import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exceptions.dart';
import '../../data/datasources/audio/audio_handler.dart';
import '../../domain/entities/song.dart';
import 'di_providers.dart';
import 'library_provider.dart';

export 'di_providers.dart' show audioHandlerProvider;

// ── Enums ─────────────────────────────────────────────────────────────────────

enum RepeatMode { off, one, all }

enum ShuffleMode { off, on }

// ── Value class ───────────────────────────────────────────────────────────────

class PlayerState {
  final Song? currentSong;
  final List<Song> queue;
  final int currentIndex;
  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final bool isLoading;
  final ShuffleMode shuffleMode;
  final RepeatMode repeatMode;
  final double volume;
  final double speed;
  final double pitch;
  final Duration? sleepTimeLeft;
  final bool sleepAtEndOfSong;
  final int? currentBitrate;
  final Duration? loopPointA;
  final Duration? loopPointB;

  const PlayerState({
    this.currentSong,
    this.queue = const [],
    this.currentIndex = 0,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.isPlaying = false,
    this.isLoading = false,
    this.shuffleMode = ShuffleMode.off,
    this.repeatMode = RepeatMode.off,
    this.volume = 1.0,
    this.speed = 1.0,
    this.pitch = 1.0,
    this.sleepTimeLeft,
    this.sleepAtEndOfSong = false,
    this.currentBitrate,
    this.loopPointA,
    this.loopPointB,
  });

  bool get hasAbLoop => loopPointA != null && loopPointB != null;

  Duration get effectiveDuration =>
      duration > Duration.zero
          ? duration
          : Duration(milliseconds: currentSong?.durationMs ?? 0);

  PlayerState copyWith({
    Song? currentSong,
    bool clearCurrentSong = false,
    List<Song>? queue,
    int? currentIndex,
    Duration? position,
    Duration? duration,
    bool? isPlaying,
    bool? isLoading,
    ShuffleMode? shuffleMode,
    RepeatMode? repeatMode,
    double? volume,
    double? speed,
    double? pitch,
    Duration? sleepTimeLeft,
    bool? sleepAtEndOfSong,
    int? currentBitrate,
    Duration? loopPointA,
    Duration? loopPointB,
    bool clearSleepTimer = false,
    bool clearBitrate = false,
    bool clearAbLoop = false,
  }) {
    return PlayerState(
      currentSong: clearCurrentSong ? null : (currentSong ?? this.currentSong),
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
      shuffleMode: shuffleMode ?? this.shuffleMode,
      repeatMode: repeatMode ?? this.repeatMode,
      volume: volume ?? this.volume,
      speed: speed ?? this.speed,
      pitch: pitch ?? this.pitch,
      sleepTimeLeft: clearSleepTimer ? null : (sleepTimeLeft ?? this.sleepTimeLeft),
      sleepAtEndOfSong: clearSleepTimer ? false : (sleepAtEndOfSong ?? this.sleepAtEndOfSong),
      currentBitrate: clearBitrate ? null : (currentBitrate ?? this.currentBitrate),
      loopPointA: clearAbLoop ? null : (loopPointA ?? this.loopPointA),
      loopPointB: clearAbLoop ? null : (loopPointB ?? this.loopPointB),
    );
  }
}

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Bridges [ReimixAudioHandler] streams with Riverpod 3.x state, plus
/// advanced queue ops, A-B looping, pitch control, and session persistence.
class PlayerNotifier extends Notifier<PlayerState> {
  late ReimixAudioHandler _handler;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<PlaybackState>? _playbackSub;
  StreamSubscription<MediaItem?>? _mediaItemSub;
  StreamSubscription<List<int>?>? _shuffleSub;
  StreamSubscription<int?>? _bitrateSub;
  StreamSubscription<AudioException>? _errorSub;
  Timer? _sleepTimer;
  double? _originalVolume;
  DateTime _lastSessionSavedAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _restoredSession = false;

  /// Guards against recording the same song multiple times per queue session.
  final _recordedSongs = <int>{};

  @override
  PlayerState build() {
    _handler = ref.read(audioHandlerProvider);

    var initial = const PlayerState();
    try {
      final settings = ref.read(settingsRepositoryProvider).getSettings();
      initial = initial.copyWith(
        volume: settings.volumeLevel.clamp(0.0, 1.0),
        speed: settings.playbackSpeed.clamp(0.5, 2.0),
        pitch: settings.playbackPitch.clamp(0.5, 2.0),
        shuffleMode: settings.shuffleEnabled ? ShuffleMode.on : ShuffleMode.off,
        repeatMode: switch (settings.repeatMode) {
          'all' => RepeatMode.all,
          'one' => RepeatMode.one,
          _ => RepeatMode.off,
        },
      );
      unawaited(_restoreLastSessionIfEnabled());
    } catch (_) {}

    _positionSub = _handler.positionStream.listen((pos) {
      if (!ref.mounted) return;

      // Enforce A-B segment loop when both markers are active.
      final a = state.loopPointA;
      final b = state.loopPointB;
      if (a != null && b != null && b > a && pos >= b) {
        unawaited(_handler.seek(a));
        state = state.copyWith(position: a);
        return;
      }

      state = state.copyWith(position: pos);
      _checkListenThreshold(pos);
      _throttledSaveSession();
    });

    try {
      _durationSub = _handler.durationStream.listen((dur) {
        if (!ref.mounted || dur == null) return;
        state = state.copyWith(duration: dur);
      });
    } catch (_) {}

    _playingSub = _handler.playingStream.listen((playing) {
      if (!ref.mounted) return;
      state = state.copyWith(isPlaying: playing);
      if (!playing) _saveSessionNow();
    });

    _playbackSub = _handler.playbackState.listen((pb) {
      if (!ref.mounted) return;
      final loading =
          pb.processingState == AudioProcessingState.loading ||
          pb.processingState == AudioProcessingState.buffering;
      int? bitrate;
      try {
        bitrate = _handler.currentBitrate;
      } catch (_) {}
      state = state.copyWith(
        isPlaying: pb.playing,
        isLoading: loading,
        position: pb.updatePosition,
        speed: pb.speed,
        currentBitrate: bitrate,
      );
    });

    _mediaItemSub = _handler.mediaItem.listen((item) {
      if (!ref.mounted) return;
      List<Song>? handlerQueue;
      try {
        final dynamic q = _handler.currentQueue;
        if (q is List<Song>) handlerQueue = q;
      } catch (_) {}

      Song? nextSong;
      try {
        nextSong = _handler.currentSong;
      } catch (_) {}
      final prevSong = state.currentSong;
      int? bitrate;
      try {
        bitrate = _handler.currentBitrate;
      } catch (_) {}

      final trackChanged = prevSong != null && nextSong != null && prevSong.id != nextSong.id;
      int? nextIndex;
      try {
        nextIndex = _handler.currentIndex;
      } catch (_) {}
      state = state.copyWith(
        currentSong: nextSong,
        queue: handlerQueue ?? state.queue,
        currentIndex: nextIndex ?? state.currentIndex,
        currentBitrate: bitrate,
        clearAbLoop: trackChanged,
      );

      if (trackChanged) {
        _saveSessionNow();
      }
      if (state.sleepAtEndOfSong && trackChanged) {
        _sleepTimerExpired();
      }
    });

    _shuffleSub = _handler.shuffleIndicesStream.listen((_) {
      if (!ref.mounted) return;
      try {
        state = state.copyWith(queue: _handler.currentQueue);
      } catch (_) {}
    });

    try {
      _bitrateSub = _handler.bitrateStream.listen((bitrate) {
        if (!ref.mounted) return;
        state = state.copyWith(currentBitrate: bitrate, clearBitrate: bitrate == null);
      });
    } catch (_) {}

    try {
      _errorSub = _handler.audioErrors.listen((_) {
        if (!ref.mounted) return;
        state = state.copyWith(isLoading: false);
      });
    } catch (_) {}

    ref.onDispose(() {
      _positionSub?.cancel();
      _durationSub?.cancel();
      _playingSub?.cancel();
      _playbackSub?.cancel();
      _mediaItemSub?.cancel();
      _shuffleSub?.cancel();
      _bitrateSub?.cancel();
      _errorSub?.cancel();
      _sleepTimer?.cancel();
    });

    return initial;
  }

  Future<void> _restoreLastSessionIfEnabled() async {
    if (_restoredSession) return;
    _restoredSession = true;
    try {
      final settings = ref.read(settingsRepositoryProvider).getSettings();
      if (!settings.restoreLastSession) return;
      final lastPath = settings.lastSongPath;
      final paths = settings.lastQueuePaths;
      if (lastPath == null || paths.isEmpty) return;

      final songs = await ref.read(songRepositoryProvider).getAllSongs();
      if (!ref.mounted || state.currentSong != null) return;

      final byPath = {for (final s in songs) s.filePath: s};
      final restoredQueue = <Song>[
        for (final p in paths)
          if (byPath[p] != null) byPath[p]!,
      ];
      if (restoredQueue.isEmpty) return;

      final idx = restoredQueue.indexWhere((s) => s.filePath == lastPath);
      final targetIndex = idx >= 0 ? idx : 0;
      final targetSong = restoredQueue[targetIndex];
      final pos = Duration(milliseconds: settings.lastPositionMs.clamp(0, targetSong.durationMs));

      state = state.copyWith(
        currentSong: targetSong,
        queue: restoredQueue,
        currentIndex: targetIndex,
        position: pos,
        duration: Duration(milliseconds: targetSong.durationMs),
      );
      await _handler.playFromSong(
        targetSong,
        queue: restoredQueue,
        queueIndex: targetIndex,
        initialPosition: pos,
        autoPlay: false,
      );
    } catch (_) {}
  }

  void _throttledSaveSession() {
    final now = DateTime.now();
    if (now.difference(_lastSessionSavedAt).inSeconds < 5) return;
    _lastSessionSavedAt = now;
    _saveSessionNow();
  }

  void _saveSessionNow() {
    try {
      final settingsRepo = ref.read(settingsRepositoryProvider);
      final song = state.currentSong;
      settingsRepo.updateSettings(
        (s) => s.copyWith(
          lastSongPath: song?.filePath,
          clearLastSongPath: song == null,
          lastQueuePaths: state.queue.map((e) => e.filePath).take(100).toList(),
          lastPositionMs: state.position.inMilliseconds,
        ),
      );
    } catch (_) {}
  }

  void _checkListenThreshold(Duration position) {
    final song = state.currentSong;
    if (song == null || song.id <= 0 || song.durationMs <= 0) return;
    if (_recordedSongs.contains(song.id)) return;
    final pct = position.inMilliseconds / song.durationMs;
    if (pct >= 0.8) {
      _recordedSongs.add(song.id);
      try {
        ref.read(statsRepositoryProvider).recordListen(
          songId: song.id,
          durationMs: (song.durationMs * 0.8).round(),
        );
      } catch (_) {}
    }
  }

  // ── Playback controls ───────────────────────────────────────────────────────

  Future<void> play(Song song, {List<Song>? queue, int index = 0}) async {
    _recordedSongs.clear();
    final effectiveQueue = queue ?? [song];
    final safeIdx = index.clamp(0, effectiveQueue.length - 1);
    state = state.copyWith(
      currentSong: song,
      queue: effectiveQueue,
      currentIndex: safeIdx,
      position: Duration.zero,
      duration: Duration(milliseconds: song.durationMs),
      isLoading: true,
      clearAbLoop: true,
    );
    try {
      await _handler.playFromSong(song, queue: effectiveQueue, queueIndex: safeIdx);
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(isLoading: false);
      }
      rethrow;
    }
    _saveSessionNow();
  }

  Future<void> resume() => _handler.play();

  Future<void> pause() => _handler.pause();

  Future<void> stop() async {
    await _handler.stop();
    if (!ref.mounted) return;
    state = PlayerState(
      volume: state.volume,
      speed: state.speed,
      pitch: state.pitch,
      shuffleMode: state.shuffleMode,
      repeatMode: state.repeatMode,
    );
    _saveSessionNow();
  }

  Future<void> seek(Duration position) async {
    await _handler.seek(position);
    if (!ref.mounted) return;
    state = state.copyWith(position: position);
  }

  Future<void> skipToNext() async {
    await _handler.skipToNext();
    if (!ref.mounted) return;
    state = state.copyWith(currentSong: _handler.currentSong, clearAbLoop: true);
  }

  Future<void> skipToPrevious() async {
    await _handler.skipToPrevious();
    if (!ref.mounted) return;
    state = state.copyWith(currentSong: _handler.currentSong, clearAbLoop: true);
  }

  // ── Advanced Queue Management ───────────────────────────────────────────────

  Future<void> playNext(Song song) async {
    if (state.currentSong == null) {
      await play(song);
      return;
    }
    await _handler.insertNext(song);
    if (!ref.mounted) return;
    state = state.copyWith(queue: _handler.currentQueue);
    _saveSessionNow();
  }

  Future<void> addToQueue(Song song) async {
    if (state.currentSong == null) {
      await play(song);
      return;
    }
    await _handler.enqueue(song);
    if (!ref.mounted) return;
    state = state.copyWith(queue: _handler.currentQueue);
    _saveSessionNow();
  }

  Future<void> addAllToQueue(List<Song> songs) async {
    if (songs.isEmpty) return;
    if (state.currentSong == null) {
      await play(songs.first, queue: songs, index: 0);
      return;
    }
    await _handler.enqueueAll(songs);
    if (!ref.mounted) return;
    state = state.copyWith(queue: _handler.currentQueue);
    _saveSessionNow();
  }

  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    await _handler.moveQueueItem(oldIndex, newIndex);
    if (!ref.mounted) return;
    state = state.copyWith(
      queue: _handler.currentQueue,
      currentIndex: _handler.currentIndex,
    );
    _saveSessionNow();
  }

  Future<void> jumpToQueueIndex(int index) async {
    await _handler.jumpToIndex(index);
    if (!ref.mounted) return;
    state = state.copyWith(
      currentSong: _handler.currentSong,
      currentIndex: index,
      clearAbLoop: true,
    );
  }

  Future<void> removeFromQueue(int index) async {
    await _handler.removeQueueItemAt(index);
    if (!ref.mounted) return;
    final nextQueue = _handler.currentQueue;
    state = state.copyWith(
      currentSong: _handler.currentSong,
      clearCurrentSong: nextQueue.isEmpty,
      queue: nextQueue,
    );
    _saveSessionNow();
  }

  Future<void> clearQueue() async {
    await _handler.clearQueue();
    if (!ref.mounted) return;
    state = PlayerState(
      volume: state.volume,
      speed: state.speed,
      pitch: state.pitch,
      shuffleMode: state.shuffleMode,
      repeatMode: state.repeatMode,
    );
    _saveSessionNow();
  }

  // ── Mode toggles ────────────────────────────────────────────────────────────

  Future<void> toggleShuffle() async {
    final next = state.shuffleMode == ShuffleMode.off ? ShuffleMode.on : ShuffleMode.off;
    await _handler.setShuffleMode(
      next == ShuffleMode.on ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
    );
    if (!ref.mounted) return;
    state = state.copyWith(shuffleMode: next);
    try {
      ref
          .read(settingsRepositoryProvider)
          .updateSettings((s) => s.copyWith(shuffleEnabled: next == ShuffleMode.on));
    } catch (_) {}
  }

  Future<void> cycleRepeatMode() async {
    final next = switch (state.repeatMode) {
      RepeatMode.off => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.off,
    };
    await _handler.setRepeatMode(
      {
        RepeatMode.off: AudioServiceRepeatMode.none,
        RepeatMode.all: AudioServiceRepeatMode.all,
        RepeatMode.one: AudioServiceRepeatMode.one,
      }[next]!,
    );
    if (!ref.mounted) return;
    state = state.copyWith(repeatMode: next);
    try {
      ref
          .read(settingsRepositoryProvider)
          .updateSettings((s) => s.copyWith(repeatMode: next.name));
    } catch (_) {}
  }

  // ── Volume, Speed & Pitch ───────────────────────────────────────────────────

  Future<void> setVolume(double volume) async {
    final v = volume.clamp(0.0, 1.0);
    await _handler.setVolume(v);
    if (!ref.mounted) return;
    state = state.copyWith(volume: v);
    try {
      ref.read(settingsRepositoryProvider).updateSettings((s) => s.copyWith(volumeLevel: v));
    } catch (_) {}
  }

  Future<void> setSpeed(double speed) async {
    final sp = speed.clamp(0.5, 2.0);
    await _handler.setSpeed(sp);
    if (!ref.mounted) return;
    state = state.copyWith(speed: sp);
    try {
      ref.read(settingsRepositoryProvider).updateSettings((s) => s.copyWith(playbackSpeed: sp));
    } catch (_) {}
  }

  Future<void> setPitch(double pitch) async {
    final p = pitch.clamp(0.5, 2.0);
    await _handler.setPitch(p);
    if (!ref.mounted) return;
    state = state.copyWith(pitch: p);
    try {
      ref.read(settingsRepositoryProvider).updateSettings((s) => s.copyWith(playbackPitch: p));
    } catch (_) {}
  }

  // ── A-B Segment Loop ────────────────────────────────────────────────────────

  void setLoopPointA([Duration? point]) {
    final target = point ?? state.position;
    state = state.copyWith(loopPointA: target);
  }

  void setLoopPointB([Duration? point]) {
    final target = point ?? state.position;
    final a = state.loopPointA;
    if (a == null || target <= a) return;
    state = state.copyWith(loopPointB: target);
  }

  void clearAbLoop() {
    state = state.copyWith(clearAbLoop: true);
  }

  // ── Sleep Timer ────────────────────────────────────────────────────────────

  void _sleepTimerExpired() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (_originalVolume != null) {
      setVolume(_originalVolume!);
      _originalVolume = null;
    }
    pause();
    if (!ref.mounted) return;
    state = state.copyWith(sleepTimeLeft: Duration.zero);
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!ref.mounted) return;
      state = state.copyWith(clearSleepTimer: true);
    });
  }

  void startSleepTimer(Duration duration, {bool endOfSong = false}) {
    _sleepTimer?.cancel();
    if (_originalVolume != null) {
      setVolume(_originalVolume!);
      _originalVolume = null;
    }

    if (endOfSong) {
      state = state.copyWith(clearSleepTimer: true, sleepAtEndOfSong: true);
      return;
    }

    _originalVolume = state.volume;
    state = state.copyWith(sleepTimeLeft: duration, sleepAtEndOfSong: false);
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!ref.mounted) {
        timer.cancel();
        return;
      }
      final left = state.sleepTimeLeft;
      if (left == null || left.inSeconds <= 1) {
        _sleepTimerExpired();
      } else {
        final newLeft = left - const Duration(seconds: 1);
        state = state.copyWith(sleepTimeLeft: newLeft);
        if (newLeft.inSeconds <= 10) {
          final factor = newLeft.inSeconds / 10.0;
          final fadeVolume = (_originalVolume ?? state.volume) * factor;
          _handler.setVolume(fadeVolume);
        }
      }
    });
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (_originalVolume != null) {
      setVolume(_originalVolume!);
      _originalVolume = null;
    }
    state = state.copyWith(clearSleepTimer: true);
  }

  // ── Favorite Toggle (Online-Safe) ──────────────────────────────────────────

  Future<void> toggleFavorite(Song song) async {
    final repo = ref.read(songRepositoryProvider);
    final target = (song.isOnline || song.id <= 0) ? await repo.upsertSong(song) : song;
    final updated = await repo.toggleFavorite(target.id);
    if (!ref.mounted) return;
    state = state.copyWith(
      currentSong:
          state.currentSong?.filePath == song.filePath ? updated : state.currentSong,
      queue: state.queue
          .map((s) => s.filePath == song.filePath ? updated : s)
          .toList(),
    );
    ref.invalidate(libraryProvider);
  }
}

// ── Providers ─────────────────────────────────────────────────────────────────

final playerProvider = NotifierProvider<PlayerNotifier, PlayerState>(PlayerNotifier.new);

final audioErrorStreamProvider = StreamProvider<AudioException>((ref) {
  return ref.read(audioHandlerProvider).audioErrors;
});
