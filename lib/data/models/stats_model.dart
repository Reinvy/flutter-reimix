import 'dart:convert';
import 'package:objectbox/objectbox.dart';

/// Singleton settings entity.
///
/// Class name and [sakuraModeEnabled] field are preserved so ObjectBox UIDs
/// migrate additively with zero data loss.
@Entity()
class AppSettings {
  @Id()
  int id = 0;

  /// 'light' | 'dark' | 'system'
  String themeMode = 'system';

  /// 'calm' | 'sad' | 'energetic' | 'night' | 'focus'
  String activeMood = 'calm';

  /// Preserved ObjectBox column exposed as [moodOverlayEnabled].
  bool sakuraModeEnabled = true;

  bool equalizerEnabled = false;
  int sleepTimerMinutes = 0;
  double volumeLevel = 1.0;

  /// Whether playback pauses when audio focus is lost (e.g. phone call, another app).
  bool audioFocusPause = true;

  /// 'off' | 'all' | 'one'
  String repeatMode = 'off';

  bool shuffleEnabled = false;
  bool onboardingComplete = false;

  int scanMinDurationSeconds = 30;

  /// Serialized JSON array of folder paths to exclude from scanning.
  String excludedFoldersRaw = '[]';

  /// 'high' | 'medium' | 'low' | 'auto'
  String streamingQuality = 'auto';

  /// Maximum size of disk cache in MB
  int maxCacheSizeMb = 500;

  // ── Additive Reimix 2.0 fields ──────────────────────────────────────────────

  /// 'system' | 'en' | 'id'
  String localeCode = 'system';

  /// 'flat' | 'bassBoost' | 'pop' | 'rock' | 'vocal' | 'acoustic' | 'lofiNight' | 'custom'
  String equalizerPreset = 'flat';

  /// Serialized JSON array of band gain values in dB.
  String equalizerBandLevelsRaw = '[]';

  /// Android loudness enhancer gain in millibels (0..1500).
  int loudnessGainMb = 0;

  double playbackSpeed = 1.0;
  double playbackPitch = 1.0;

  String? lastSongPath;

  /// Serialized JSON array of last queued filePaths.
  String lastQueuePathsRaw = '[]';

  int lastPositionMs = 0;
  bool restoreLastSession = true;

  bool vinylModeEnabled = false;

  /// 'waves' | 'aura' | 'spectrum'
  String visualizerMode = 'waves';

  int pomodoroFocusMinutes = 25;
  int pomodoroBreakMinutes = 5;
  int pomodoroCompletedSessions = 0;

  @Transient()
  bool get moodOverlayEnabled => sakuraModeEnabled;

  @Transient()
  set moodOverlayEnabled(bool value) {
    sakuraModeEnabled = value;
  }

  @Transient()
  List<String> get excludedFolders {
    try {
      return List<String>.from(jsonDecode(excludedFoldersRaw) as List);
    } catch (_) {
      return [];
    }
  }

  @Transient()
  set excludedFolders(List<String> list) {
    excludedFoldersRaw = jsonEncode(list);
  }

  @Transient()
  List<double> get equalizerBandLevels {
    try {
      final list = jsonDecode(equalizerBandLevelsRaw) as List;
      return list.map((e) => (e as num).toDouble()).toList();
    } catch (_) {
      return [];
    }
  }

  @Transient()
  set equalizerBandLevels(List<double> list) {
    equalizerBandLevelsRaw = jsonEncode(list);
  }

  @Transient()
  List<String> get lastQueuePaths {
    try {
      return List<String>.from(jsonDecode(lastQueuePathsRaw) as List);
    } catch (_) {
      return [];
    }
  }

  @Transient()
  set lastQueuePaths(List<String> list) {
    lastQueuePathsRaw = jsonEncode(list);
  }
}
