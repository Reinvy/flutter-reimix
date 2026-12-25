import 'package:flutter/foundation.dart';

/// Immutable domain entity for all persisted application settings.
class AppSettingsEntity {
  final String themeMode; // 'light' | 'dark' | 'system'
  final String activeMood; // 'calm' | 'sad' | 'energetic' | 'night' | 'focus'
  final bool moodOverlayEnabled;
  final bool equalizerEnabled;
  final String equalizerPreset;
  final List<double> equalizerBandLevels;
  final int loudnessGainMb;
  final int sleepTimerMinutes;
  final double volumeLevel;
  final bool audioFocusPause;
  final String repeatMode; // 'off' | 'all' | 'one'
  final bool shuffleEnabled;
  final double playbackSpeed;
  final double playbackPitch;
  final bool onboardingComplete;
  final int scanMinDurationSeconds;
  final List<String> excludedFolders;
  final String streamingQuality; // 'high' | 'medium' | 'low' | 'auto'
  final int maxCacheSizeMb;
  final String localeCode; // 'system' | 'en' | 'id'
  final String? lastSongPath;
  final List<String> lastQueuePaths;
  final int lastPositionMs;
  final bool restoreLastSession;
  final bool vinylModeEnabled;
  final String visualizerMode; // 'waves' | 'aura' | 'spectrum'
  final int pomodoroFocusMinutes;
  final int pomodoroBreakMinutes;
  final int pomodoroCompletedSessions;

  const AppSettingsEntity({
    this.themeMode = 'system',
    this.activeMood = 'calm',
    this.moodOverlayEnabled = true,
    this.equalizerEnabled = false,
    this.equalizerPreset = 'flat',
    this.equalizerBandLevels = const [],
    this.loudnessGainMb = 0,
    this.sleepTimerMinutes = 0,
    this.volumeLevel = 1.0,
    this.audioFocusPause = true,
    this.repeatMode = 'off',
    this.shuffleEnabled = false,
    this.playbackSpeed = 1.0,
    this.playbackPitch = 1.0,
    this.onboardingComplete = false,
    this.scanMinDurationSeconds = 30,
    this.excludedFolders = const [],
    this.streamingQuality = 'auto',
    this.maxCacheSizeMb = 500,
    this.localeCode = 'system',
    this.lastSongPath,
    this.lastQueuePaths = const [],
    this.lastPositionMs = 0,
    this.restoreLastSession = true,
    this.vinylModeEnabled = false,
    this.visualizerMode = 'waves',
    this.pomodoroFocusMinutes = 25,
    this.pomodoroBreakMinutes = 5,
    this.pomodoroCompletedSessions = 0,
  });

  AppSettingsEntity copyWith({
    String? themeMode,
    String? activeMood,
    bool? moodOverlayEnabled,
    bool? equalizerEnabled,
    String? equalizerPreset,
    List<double>? equalizerBandLevels,
    int? loudnessGainMb,
    int? sleepTimerMinutes,
    double? volumeLevel,
    bool? audioFocusPause,
    String? repeatMode,
    bool? shuffleEnabled,
    double? playbackSpeed,
    double? playbackPitch,
    bool? onboardingComplete,
    int? scanMinDurationSeconds,
    List<String>? excludedFolders,
    String? streamingQuality,
    int? maxCacheSizeMb,
    String? localeCode,
    String? lastSongPath,
    bool clearLastSongPath = false,
    List<String>? lastQueuePaths,
    int? lastPositionMs,
    bool? restoreLastSession,
    bool? vinylModeEnabled,
    String? visualizerMode,
    int? pomodoroFocusMinutes,
    int? pomodoroBreakMinutes,
    int? pomodoroCompletedSessions,
  }) {
    return AppSettingsEntity(
      themeMode: themeMode ?? this.themeMode,
      activeMood: activeMood ?? this.activeMood,
      moodOverlayEnabled: moodOverlayEnabled ?? this.moodOverlayEnabled,
      equalizerEnabled: equalizerEnabled ?? this.equalizerEnabled,
      equalizerPreset: equalizerPreset ?? this.equalizerPreset,
      equalizerBandLevels: equalizerBandLevels ?? this.equalizerBandLevels,
      loudnessGainMb: loudnessGainMb ?? this.loudnessGainMb,
      sleepTimerMinutes: sleepTimerMinutes ?? this.sleepTimerMinutes,
      volumeLevel: volumeLevel ?? this.volumeLevel,
      audioFocusPause: audioFocusPause ?? this.audioFocusPause,
      repeatMode: repeatMode ?? this.repeatMode,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      playbackPitch: playbackPitch ?? this.playbackPitch,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      scanMinDurationSeconds: scanMinDurationSeconds ?? this.scanMinDurationSeconds,
      excludedFolders: excludedFolders ?? this.excludedFolders,
      streamingQuality: streamingQuality ?? this.streamingQuality,
      maxCacheSizeMb: maxCacheSizeMb ?? this.maxCacheSizeMb,
      localeCode: localeCode ?? this.localeCode,
      lastSongPath: clearLastSongPath ? null : (lastSongPath ?? this.lastSongPath),
      lastQueuePaths: lastQueuePaths ?? this.lastQueuePaths,
      lastPositionMs: lastPositionMs ?? this.lastPositionMs,
      restoreLastSession: restoreLastSession ?? this.restoreLastSession,
      vinylModeEnabled: vinylModeEnabled ?? this.vinylModeEnabled,
      visualizerMode: visualizerMode ?? this.visualizerMode,
      pomodoroFocusMinutes: pomodoroFocusMinutes ?? this.pomodoroFocusMinutes,
      pomodoroBreakMinutes: pomodoroBreakMinutes ?? this.pomodoroBreakMinutes,
      pomodoroCompletedSessions: pomodoroCompletedSessions ?? this.pomodoroCompletedSessions,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AppSettingsEntity &&
            other.themeMode == themeMode &&
            other.activeMood == activeMood &&
            other.moodOverlayEnabled == moodOverlayEnabled &&
            other.equalizerEnabled == equalizerEnabled &&
            other.equalizerPreset == equalizerPreset &&
            listEquals(other.equalizerBandLevels, equalizerBandLevels) &&
            other.loudnessGainMb == loudnessGainMb &&
            other.sleepTimerMinutes == sleepTimerMinutes &&
            other.volumeLevel == volumeLevel &&
            other.audioFocusPause == audioFocusPause &&
            other.repeatMode == repeatMode &&
            other.shuffleEnabled == shuffleEnabled &&
            other.playbackSpeed == playbackSpeed &&
            other.playbackPitch == playbackPitch &&
            other.onboardingComplete == onboardingComplete &&
            other.scanMinDurationSeconds == scanMinDurationSeconds &&
            listEquals(other.excludedFolders, excludedFolders) &&
            other.streamingQuality == streamingQuality &&
            other.maxCacheSizeMb == maxCacheSizeMb &&
            other.localeCode == localeCode &&
            other.lastSongPath == lastSongPath &&
            listEquals(other.lastQueuePaths, lastQueuePaths) &&
            other.lastPositionMs == lastPositionMs &&
            other.restoreLastSession == restoreLastSession &&
            other.vinylModeEnabled == vinylModeEnabled &&
            other.visualizerMode == visualizerMode &&
            other.pomodoroFocusMinutes == pomodoroFocusMinutes &&
            other.pomodoroBreakMinutes == pomodoroBreakMinutes &&
            other.pomodoroCompletedSessions == pomodoroCompletedSessions);
  }

  @override
  int get hashCode => Object.hashAll([
    themeMode,
    activeMood,
    moodOverlayEnabled,
    equalizerEnabled,
    equalizerPreset,
    Object.hashAll(equalizerBandLevels),
    loudnessGainMb,
    sleepTimerMinutes,
    volumeLevel,
    audioFocusPause,
    repeatMode,
    shuffleEnabled,
    playbackSpeed,
    playbackPitch,
    onboardingComplete,
    scanMinDurationSeconds,
    Object.hashAll(excludedFolders),
    streamingQuality,
    maxCacheSizeMb,
    localeCode,
    lastSongPath,
    Object.hashAll(lastQueuePaths),
    lastPositionMs,
    restoreLastSession,
    vinylModeEnabled,
    visualizerMode,
    pomodoroFocusMinutes,
    pomodoroBreakMinutes,
    pomodoroCompletedSessions,
  ]);
}
