import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/play_history.dart';
import '../../domain/usecases/get_listening_stats.dart';
import 'library_provider.dart';

final playHistoryStreamProvider = StreamProvider<List<PlayHistory>>((ref) {
  return ref.watch(statsRepositoryProvider).watchPlayHistory();
});

class StatsTimeframeNotifier extends Notifier<StatsTimeframe> {
  @override
  StatsTimeframe build() => StatsTimeframe.days7;

  void setTimeframe(StatsTimeframe value) => state = value;
}

final statsTimeframeProvider = NotifierProvider<StatsTimeframeNotifier, StatsTimeframe>(
  StatsTimeframeNotifier.new,
);

class StatsNotifier extends AsyncNotifier<ListeningStats> {
  @override
  Future<ListeningStats> build() async {
    final timeframe = ref.watch(statsTimeframeProvider);
    final songs = await ref.watch(libraryProvider.future);
    final history = await ref.watch(playHistoryStreamProvider.future);
    return const GetListeningStats()(songs, history, timeframe: timeframe);
  }

  Future<void> refresh() async => ref.invalidateSelf();
}

final statsProvider = AsyncNotifierProvider<StatsNotifier, ListeningStats>(StatsNotifier.new);
