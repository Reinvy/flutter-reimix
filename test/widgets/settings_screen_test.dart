import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:reimix/core/l10n/app_localizations.dart';
import 'package:reimix/core/theme/app_theme.dart';
import 'package:reimix/domain/entities/app_settings_entity.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/providers/locale_provider.dart';
import 'package:reimix/presentation/providers/mood_provider.dart';
import 'package:reimix/presentation/providers/settings_provider.dart';
import 'package:reimix/presentation/providers/theme_provider.dart';
import 'package:reimix/presentation/screens/settings/settings_screen.dart';
import 'package:reimix/presentation/widgets/song_artwork.dart';

import '../helpers/mock_repositories.dart';

void main() {
  late MockSettingsRepository mockSettingsRepo;
  late MockReimixAudioHandler mockHandler;

  setUpAll(() {
    registerFallbackValue(const AppSettingsEntity());
  });

  setUp(() {
    SongArtwork.enablePlatformArtwork = false;
    mockSettingsRepo = MockSettingsRepository();
    mockHandler = MockReimixAudioHandler();
    when(() => mockSettingsRepo.getSettings()).thenReturn(const AppSettingsEntity());
    when(() => mockSettingsRepo.saveSettings(any())).thenReturn(null);
    when(() => mockHandler.getCacheSizeBytes()).thenAnswer((_) async => 10 * 1024 * 1024);
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
        audioHandlerProvider.overrideWithValue(mockHandler),
      ],
      child: Consumer(
        builder: (context, ref, _) {
          final locale = ref.watch(localeProvider);
          final themeMode = ref.watch(themeProvider);
          final mood = ref.watch(moodProvider);
          return MaterialApp(
            locale: locale,
            themeMode: themeMode,
            theme: AppTheme.buildTheme(Brightness.light, mood),
            darkTheme: AppTheme.buildTheme(Brightness.dark, mood),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsScreen(),
          );
        },
      ),
    );
  }

  group('SettingsScreen', () {
    testWidgets('switches language EN <-> ID live and persists theme & mood choices', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildApp());
      await tester.pump();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);

      // Switch language to Indonesian
      await tester.tap(find.text('Indonesia'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Tampilan'), findsOneWidget);

      // Switch theme to Dark
      await tester.tap(find.text('Gelap'));
      await tester.pump();

      // Switch mood swatch to Malam (Night)
      await tester.tap(find.text('Malam'));
      await tester.pump();

      // Toggle Vinyl Disc Mode switch (2nd switch inside Appearance)
      final switches = find.byType(Switch);
      expect(switches, findsAtLeastNWidgets(2));
      await tester.tap(switches.at(1));
      await tester.pump();

      final container = ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)));
      final saved = container.read(settingsProvider);
      expect(saved.localeCode, 'id');
      expect(saved.themeMode, 'dark');
      expect(saved.activeMood, 'night');
      expect(saved.vinylModeEnabled, isTrue);
    });
  });
}
