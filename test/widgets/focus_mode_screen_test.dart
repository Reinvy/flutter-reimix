import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rxdart/rxdart.dart';

import 'package:reimix/core/l10n/app_localizations.dart';
import 'package:reimix/core/theme/app_theme.dart';
import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/domain/entities/app_settings_entity.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/screens/focus_mode/focus_mode_screen.dart';
import 'package:reimix/presentation/widgets/song_artwork.dart';

import '../helpers/mock_repositories.dart';

void main() {
  late MockReimixAudioHandler mockHandler;
  late MockSettingsRepository mockSettingsRepo;

  setUpAll(() {
    registerFallbackValue(const AppSettingsEntity());
  });

  setUp(() {
    SongArtwork.enablePlatformArtwork = false;
    mockHandler = MockReimixAudioHandler();
    mockSettingsRepo = MockSettingsRepository();

    when(() => mockSettingsRepo.getSettings()).thenReturn(const AppSettingsEntity());
    when(() => mockSettingsRepo.saveSettings(any())).thenReturn(null);

    when(() => mockHandler.positionStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.durationStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.bitrateStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.playingStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.playbackState).thenAnswer(
      (_) => BehaviorSubject<PlaybackState>.seeded(PlaybackState()),
    );
    when(() => mockHandler.mediaItem).thenAnswer(
      (_) => BehaviorSubject<MediaItem?>.seeded(null),
    );
    when(() => mockHandler.currentBitrate).thenReturn(null);
    when(() => mockHandler.currentIndex).thenReturn(0);
  });

  group('FocusModeScreen', () {
    testWidgets('switches cleanly between Sleep Timer, Pomodoro, and Breathing modes', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            audioHandlerProvider.overrideWithValue(mockHandler),
            settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.buildTheme(Brightness.dark, MoodType.night),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const FocusModeScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Sleep Timer'), findsWidgets);
      expect(find.text('Pomodoro'), findsOneWidget);
      expect(find.text('Breathe'), findsOneWidget);

      await tester.tap(find.text('Pomodoro'));
      await tester.pump();
      expect(find.text('25:00'), findsOneWidget);

      await tester.tap(find.text('Breathe'));
      await tester.pump();
      expect(find.text('Box 4-4-4-4'), findsOneWidget);
      expect(find.text('Relax 4-7-8'), findsOneWidget);
    });
  });
}
