import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/mood_theme.dart';
import 'settings_provider.dart';

/// Controls the currently selected mood.
///
/// Persists the active mood through [settingsProvider] so it survives restarts.
class MoodNotifier extends Notifier<MoodType> {
  final MoodType? _initialOverride;

  MoodNotifier([this._initialOverride]);

  @override
  MoodType build() {
    if (_initialOverride != null) return _initialOverride;
    final moodName = ref.watch(settingsProvider.select((s) => s.activeMood));
    return _fromString(moodName);
  }

  static MoodType _fromString(String s) {
    return MoodType.values.firstWhere((m) => m.name == s, orElse: () => MoodType.calm);
  }

  void setMood(MoodType mood) {
    state = mood;
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(activeMood: mood.name));
  }

  /// Sets the mood without persisting. Used in tests.
  void setMoodWithoutPersistence(MoodType mood) {
    state = mood;
  }
}

final moodProvider = NotifierProvider<MoodNotifier, MoodType>(MoodNotifier.new);
