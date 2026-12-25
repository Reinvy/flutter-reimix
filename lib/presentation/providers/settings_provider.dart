import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/app_settings_entity.dart';
import 'di_providers.dart';

/// Central reactive notifier over all persisted [AppSettingsEntity] fields.
class SettingsNotifier extends Notifier<AppSettingsEntity> {
  @override
  AppSettingsEntity build() {
    try {
      return ref.read(settingsRepositoryProvider).getSettings();
    } catch (_) {
      return const AppSettingsEntity();
    }
  }

  void update(AppSettingsEntity Function(AppSettingsEntity current) updater) {
    final next = updater(state);
    state = next;
    try {
      ref.read(settingsRepositoryProvider).saveSettings(next);
    } catch (_) {}
  }

  void replace(AppSettingsEntity next) {
    state = next;
    try {
      ref.read(settingsRepositoryProvider).saveSettings(next);
    } catch (_) {}
  }

  void refreshFromStorage() {
    try {
      state = ref.read(settingsRepositoryProvider).getSettings();
    } catch (_) {}
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettingsEntity>(
  SettingsNotifier.new,
);
