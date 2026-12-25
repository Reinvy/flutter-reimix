import '../../domain/entities/app_settings_entity.dart';
import '../../domain/repositories/settings_repository.dart';
import '../datasources/local/objectbox_datasource.dart';
import '../models/stats_model.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final ObjectBoxDatasource _db;

  SettingsRepositoryImpl(this._db);

  AppSettingsEntity _toEntity(AppSettings m) => AppSettingsEntity(
    themeMode: m.themeMode,
    activeMood: m.activeMood,
    moodOverlayEnabled: m.moodOverlayEnabled,
    equalizerEnabled: m.equalizerEnabled,
    equalizerPreset: m.equalizerPreset,
    equalizerBandLevels: m.equalizerBandLevels,
    loudnessGainMb: m.loudnessGainMb,
    sleepTimerMinutes: m.sleepTimerMinutes,
    volumeLevel: m.volumeLevel,
    audioFocusPause: m.audioFocusPause,
    repeatMode: m.repeatMode,
    shuffleEnabled: m.shuffleEnabled,
    playbackSpeed: m.playbackSpeed,
    playbackPitch: m.playbackPitch,
    onboardingComplete: m.onboardingComplete,
    scanMinDurationSeconds: m.scanMinDurationSeconds,
    excludedFolders: m.excludedFolders,
    streamingQuality: m.streamingQuality,
    maxCacheSizeMb: m.maxCacheSizeMb,
    localeCode: m.localeCode,
    lastSongPath: m.lastSongPath,
    lastQueuePaths: m.lastQueuePaths,
    lastPositionMs: m.lastPositionMs,
    restoreLastSession: m.restoreLastSession,
    vinylModeEnabled: m.vinylModeEnabled,
    visualizerMode: m.visualizerMode,
    pomodoroFocusMinutes: m.pomodoroFocusMinutes,
    pomodoroBreakMinutes: m.pomodoroBreakMinutes,
    pomodoroCompletedSessions: m.pomodoroCompletedSessions,
  );

  void _applyToModel(AppSettings m, AppSettingsEntity e) {
    m
      ..themeMode = e.themeMode
      ..activeMood = e.activeMood
      ..moodOverlayEnabled = e.moodOverlayEnabled
      ..equalizerEnabled = e.equalizerEnabled
      ..equalizerPreset = e.equalizerPreset
      ..equalizerBandLevels = e.equalizerBandLevels
      ..loudnessGainMb = e.loudnessGainMb
      ..sleepTimerMinutes = e.sleepTimerMinutes
      ..volumeLevel = e.volumeLevel
      ..audioFocusPause = e.audioFocusPause
      ..repeatMode = e.repeatMode
      ..shuffleEnabled = e.shuffleEnabled
      ..playbackSpeed = e.playbackSpeed
      ..playbackPitch = e.playbackPitch
      ..onboardingComplete = e.onboardingComplete
      ..scanMinDurationSeconds = e.scanMinDurationSeconds
      ..excludedFolders = e.excludedFolders
      ..streamingQuality = e.streamingQuality
      ..maxCacheSizeMb = e.maxCacheSizeMb
      ..localeCode = e.localeCode
      ..lastSongPath = e.lastSongPath
      ..lastQueuePaths = e.lastQueuePaths
      ..lastPositionMs = e.lastPositionMs
      ..restoreLastSession = e.restoreLastSession
      ..vinylModeEnabled = e.vinylModeEnabled
      ..visualizerMode = e.visualizerMode
      ..pomodoroFocusMinutes = e.pomodoroFocusMinutes
      ..pomodoroBreakMinutes = e.pomodoroBreakMinutes
      ..pomodoroCompletedSessions = e.pomodoroCompletedSessions;
  }

  @override
  AppSettingsEntity getSettings() => _toEntity(_db.getSettings());

  @override
  void saveSettings(AppSettingsEntity settings) {
    final model = _db.getSettings();
    _applyToModel(model, settings);
    _db.settingsBox.put(model);
  }

  @override
  AppSettingsEntity updateSettings(AppSettingsEntity Function(AppSettingsEntity current) updater) {
    final model = _db.getSettings();
    final updated = updater(_toEntity(model));
    _applyToModel(model, updated);
    _db.settingsBox.put(model);
    return updated;
  }
}
