import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:reimix/domain/entities/app_settings_entity.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/providers/equalizer_provider.dart';
import 'package:reimix/presentation/providers/locale_provider.dart';
import 'package:reimix/presentation/providers/settings_provider.dart';
import 'package:reimix/presentation/providers/theme_provider.dart';

import '../helpers/mock_repositories.dart';

void main() {
  late MockSettingsRepository mockSettingsRepo;
  late MockReimixAudioHandler mockHandler;

  setUpAll(() {
    registerFallbackValue(const AppSettingsEntity());
  });

  setUp(() {
    mockSettingsRepo = MockSettingsRepository();
    mockHandler = MockReimixAudioHandler();
    when(() => mockSettingsRepo.getSettings()).thenReturn(const AppSettingsEntity());
    when(() => mockSettingsRepo.saveSettings(any())).thenReturn(null);
    when(() => mockHandler.isEqualizerSupported).thenReturn(false);
  });

  ProviderContainer makeContainer() {
    return ProviderContainer(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
        audioHandlerProvider.overrideWithValue(mockHandler),
      ],
    );
  }

  group('settingsProvider / localeProvider / themeProvider', () {
    test('updates persist through SettingsRepository', () {
      final container = makeContainer();
      addTearDown(container.dispose);

      container.read(settingsProvider.notifier).update((s) => s.copyWith(vinylModeEnabled: true));
      expect(container.read(settingsProvider).vinylModeEnabled, isTrue);
      verify(() => mockSettingsRepo.saveSettings(any())).called(1);
    });

    test('localeProvider switches between system, en, and id', () {
      final container = makeContainer();
      addTearDown(container.dispose);

      expect(container.read(localeProvider), isNull);

      container.read(localeProvider.notifier).setLocaleCode('id');
      expect(container.read(localeProvider), const Locale('id'));
      expect(container.read(settingsProvider).localeCode, 'id');

      container.read(localeProvider.notifier).setLocaleCode('en');
      expect(container.read(localeProvider), const Locale('en'));

      container.read(localeProvider.notifier).setLocaleCode('system');
      expect(container.read(localeProvider), isNull);
    });

    test('themeProvider switches between light, dark, and system', () {
      final container = makeContainer();
      addTearDown(container.dispose);

      expect(container.read(themeProvider), ThemeMode.system);

      container.read(themeProvider.notifier).setTheme(ThemeMode.dark);
      expect(container.read(themeProvider), ThemeMode.dark);
      expect(container.read(settingsProvider).themeMode, 'dark');

      container.read(themeProvider.notifier).setTheme(ThemeMode.light);
      expect(container.read(themeProvider), ThemeMode.light);
      expect(container.read(settingsProvider).themeMode, 'light');
    });
  });

  group('equalizerProvider', () {
    test('preset selection, band edit -> custom, loudness clamp, and reset', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final notifier = container.read(equalizerProvider.notifier);

      await notifier.setEnabled(true);
      expect(container.read(equalizerProvider).enabled, isTrue);

      await notifier.applyPreset('bassBoost');
      expect(container.read(equalizerProvider).preset, 'bassBoost');
      expect(container.read(equalizerProvider).bandLevelsDb, equalizerPresets['bassBoost']);

      await notifier.setBandLevel(2, 3.5);
      expect(container.read(equalizerProvider).preset, 'custom');
      expect(container.read(equalizerProvider).bandLevelsDb[2], 3.5);

      await notifier.setLoudnessGainMb(9999);
      expect(container.read(equalizerProvider).loudnessGainMb, 1500);

      await notifier.reset();
      expect(container.read(equalizerProvider).preset, 'flat');
      expect(container.read(equalizerProvider).loudnessGainMb, 0);
      expect(container.read(equalizerProvider).bandLevelsDb, everyElement(0.0));
    });
  });
}
