import '../entities/app_settings_entity.dart';

/// Abstract contract for persisting application settings.
abstract class SettingsRepository {
  AppSettingsEntity getSettings();

  void saveSettings(AppSettingsEntity settings);

  AppSettingsEntity updateSettings(AppSettingsEntity Function(AppSettingsEntity current) updater);
}
