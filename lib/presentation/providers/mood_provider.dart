import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/mood_theme.dart';
import 'di_providers.dart';

/// Controls the currently selected mood.
///
/// Persists the active mood via [SettingsRepository] so it survives restarts.
class MoodNotifier extends Notifier<MoodType> {
  final MoodType? _initialOverride;

  MoodNotifier([this._initialOverride]);

  @override
  MoodType build() {
    if (_initialOverride != null) return _initialOverride;
    final settings = ref.read(settingsRepositoryProvider).getSettings();
    return _fromString(settings.activeMood);
  }

  static MoodType _fromString(String s) {
    return MoodType.values.firstWhere((m) => m.name == s, orElse: () => MoodType.calm);
  }

  void setMood(MoodType mood) {
    state = mood;
    try {
      ref.read(settingsRepositoryProvider).updateSettings((s) => s.copyWith(activeMood: mood.name));
    } catch (_) {}
  }

  /// Sets the mood without persisting. Used in tests.
  void setMoodWithoutPersistence(MoodType mood) {
    state = mood;
  }
}

final moodProvider = NotifierProvider<MoodNotifier, MoodType>(MoodNotifier.new);
