import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/presentation/providers/mood_provider.dart';

void main() {
  ProviderContainer makeContainer(MoodType initial) {
    return ProviderContainer(
      overrides: [moodProvider.overrideWith(() => MoodNotifier(initial))],
    );
  }

  tearDown(() {});

  group('MoodProvider – initial state', () {
    for (final mood in MoodType.values) {
      test('withInitialState($mood) → state is $mood', () {
        final container = makeContainer(mood);
        addTearDown(container.dispose);

        expect(container.read(moodProvider), equals(mood));
      });
    }
  });

  group('MoodNotifier.setMood', () {
    test('setMood(sad) updates state to sad', () {
      final container = makeContainer(MoodType.calm);
      addTearDown(container.dispose);

      container.read(moodProvider.notifier).setMoodWithoutPersistence(MoodType.sad);

      expect(container.read(moodProvider), MoodType.sad);
    });

    test('all 5 moods can be set without error', () {
      for (final mood in MoodType.values) {
        final container = makeContainer(MoodType.calm);
        addTearDown(container.dispose);

        expect(
          () => container.read(moodProvider.notifier).setMoodWithoutPersistence(mood),
          returnsNormally,
        );
        expect(container.read(moodProvider), mood);
      }
    });
  });
}
