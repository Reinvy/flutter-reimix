import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/mood_theme.dart';
import '../../main.dart' show objectBox;

/// Controls the currently selected mood.
///
/// Persists the active mood to ObjectBox [AppSettings] so it survives restarts.
class MoodNotifier extends Notifier<MoodType> {
  final MoodType? _initialOverride;

  MoodNotifier([this._initialOverride]);

  @override
  MoodType build() {
    if (_initialOverride != null) return _initialOverride;
    final settings = objectBox.getSettings();
    return _fromString(settings.activeMood);
  }

  static MoodType _fromString(String s) {
    return MoodType.values.firstWhere((m) => m.name == s, orElse: () => MoodType.calm);
  }

  void setMood(MoodType mood) {
    state = mood;
    final settings = objectBox.getSettings();
    settings.activeMood = mood.name;
    objectBox.settingsBox.put(settings);
  }

  /// Sets the mood without persisting to ObjectBox. Used in tests.
  void setMoodWithoutPersistence(MoodType mood) {
    state = mood;
  }
}

final moodProvider = NotifierProvider<MoodNotifier, MoodType>(MoodNotifier.new);
