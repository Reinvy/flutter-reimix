import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:reimix/domain/entities/app_settings_entity.dart';
import 'package:reimix/domain/repositories/online_music_repository.dart';
import 'package:reimix/presentation/providers/di_providers.dart';
import 'package:reimix/presentation/providers/online_provider.dart';

import '../helpers/mock_repositories.dart';
import '../helpers/test_fixtures.dart';

void main() {
  late MockOnlineMusicRepository mockOnlineRepo;

  setUpAll(() {
    registerFallbackValue(song1);
    registerFallbackValue(DownloadCancelToken());
    registerFallbackValue(const AppSettingsEntity());
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockOnlineRepo = MockOnlineMusicRepository();
    when(
      () => mockOnlineRepo.downloadSong(
        any(),
        cancelToken: any(named: 'cancelToken'),
        onProgress: any(named: 'onProgress'),
      ),
    ).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 5));
      return song1;
    });
  });

  ProviderContainer makeContainer() {
    return ProviderContainer(
      overrides: [onlineMusicRepositoryProvider.overrideWithValue(mockOnlineRepo)],
    );
  }

  group('DownloadQueueNotifier Concurrency & Queue Tests', () {
    test('initial state is empty', () {
      final container = makeContainer();
      addTearDown(container.dispose);

      final state = container.read(downloadQueueProvider);
      expect(state, isEmpty);
    });

    test('first 3 downloads start immediately with 0.0 progress', () {
      final container = makeContainer();
      addTearDown(container.dispose);

      final notifier = container.read(downloadQueueProvider.notifier);

      final s1 = fakeSong(id: -101, filePath: 'youtube://vid1');
      final s2 = fakeSong(id: -102, filePath: 'youtube://vid2');
      final s3 = fakeSong(id: -103, filePath: 'youtube://vid3');

      notifier.download(s1);
      notifier.download(s2);
      notifier.download(s3);

      final state = container.read(downloadQueueProvider);
      expect(state['vid1'], equals(0.0));
      expect(state['vid2'], equals(0.0));
      expect(state['vid3'], equals(0.0));
    });

    test('4th and subsequent downloads are queued with -1.0 progress', () {
      final container = makeContainer();
      addTearDown(container.dispose);

      final notifier = container.read(downloadQueueProvider.notifier);

      final s1 = fakeSong(id: -101, filePath: 'youtube://vid1');
      final s2 = fakeSong(id: -102, filePath: 'youtube://vid2');
      final s3 = fakeSong(id: -103, filePath: 'youtube://vid3');
      final s4 = fakeSong(id: -104, filePath: 'youtube://vid4');
      final s5 = fakeSong(id: -105, filePath: 'youtube://vid5');

      notifier.download(s1);
      notifier.download(s2);
      notifier.download(s3);
      notifier.download(s4);
      notifier.download(s5);

      final state = container.read(downloadQueueProvider);
      expect(state['vid1'], equals(0.0));
      expect(state['vid2'], equals(0.0));
      expect(state['vid3'], equals(0.0));
      expect(state['vid4'], equals(-1.0));
      expect(state['vid5'], equals(-1.0));

      expect(notifier.isQueued('vid4'), isTrue);
      expect(notifier.isQueued('vid1'), isFalse);
    });
  });
}
