import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rxdart/rxdart.dart';

import 'package:reimix/core/constants/app_strings.dart';
import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/domain/entities/app_settings_entity.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/providers/mood_provider.dart';
import 'package:reimix/presentation/screens/home/home_screen.dart';

import '../helpers/mock_repositories.dart';

late MockReimixAudioHandler mockHandler;
late MockSettingsRepository mockSettingsRepo;

Widget _wrapHome({MoodType initialMood = MoodType.calm}) {
  return ProviderScope(
    overrides: [
      moodProvider.overrideWith(() => MoodNotifier(initialMood)),
      audioHandlerProvider.overrideWithValue(mockHandler),
      settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
    ],
    child: const MaterialApp(home: HomeScreen()),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const AppSettingsEntity());
  });

  setUp(() {
    mockSettingsRepo = MockSettingsRepository();
    mockHandler = MockReimixAudioHandler();

    when(() => mockSettingsRepo.getSettings()).thenReturn(const AppSettingsEntity());
    when(() => mockSettingsRepo.updateSettings(any())).thenReturn(const AppSettingsEntity());

    final playbackSubject = BehaviorSubject<PlaybackState>.seeded(PlaybackState());
    when(() => mockHandler.positionStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.durationStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.bitrateStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.playingStream).thenAnswer((_) => const Stream.empty());
    when(() => mockHandler.playbackState).thenAnswer((_) => playbackSubject);
    when(() => mockHandler.mediaItem).thenAnswer((_) => BehaviorSubject<MediaItem?>.seeded(null));
    when(() => mockHandler.currentBitrate).thenReturn(null);
    when(() => mockHandler.currentIndex).thenReturn(0);
  });

  group('MoodSelector – rendering', () {
    testWidgets('all 5 mood labels are visible', (tester) async {
      await tester.pumpWidget(_wrapHome());
      await tester.pump();

      expect(find.text(AppStrings.moodCalm), findsOneWidget);
      expect(find.text(AppStrings.moodSad), findsOneWidget);
      expect(find.text(AppStrings.moodEnergetic), findsOneWidget);
      expect(find.text(AppStrings.moodNight), findsOneWidget);
      expect(find.text(AppStrings.moodFocus), findsOneWidget);
    });
  });

  group('MoodSelector – interaction', () {
    testWidgets('tapping Sad chip updates moodProvider state', (tester) async {
      final container = ProviderContainer(
        overrides: [
          moodProvider.overrideWith(() => MoodNotifier(MoodType.calm)),
          audioHandlerProvider.overrideWithValue(mockHandler),
          settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump();

      await tester.ensureVisible(find.text(AppStrings.moodSad));
      await tester.tap(find.text(AppStrings.moodSad));
      await tester.pump();

      expect(container.read(moodProvider), MoodType.sad);
    });

    testWidgets('tapping Focus chip updates moodProvider state', (tester) async {
      final container = ProviderContainer(
        overrides: [
          moodProvider.overrideWith(() => MoodNotifier(MoodType.calm)),
          audioHandlerProvider.overrideWithValue(mockHandler),
          settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump();

      await tester.ensureVisible(find.text(AppStrings.moodFocus));
      await tester.tap(find.text(AppStrings.moodFocus));
      await tester.pump();

      expect(container.read(moodProvider), MoodType.focus);
    });
  });
}
