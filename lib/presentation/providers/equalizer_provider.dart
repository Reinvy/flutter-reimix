import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/audio/audio_handler.dart';
import 'di_providers.dart';
import 'settings_provider.dart';

/// Standard equalizer presets mapped to 5-band gain offsets in dB.
const Map<String, List<double>> equalizerPresets = {
  'flat': [0, 0, 0, 0, 0],
  'bassBoost': [6, 4, 0, 1, 2],
  'pop': [-1, 2, 4, 2, -1],
  'rock': [5, 3, -1, 3, 5],
  'vocal': [-2, 0, 4, 4, 1],
  'acoustic': [3, 1, 2, 3, 2],
  'lofiNight': [3, 2, -1, -2, -4],
};

class EqualizerState {
  final bool supported;
  final bool enabled;
  final String preset;
  final List<double> bandLevelsDb;
  final List<EqBandInfo> bands;
  final int loudnessGainMb;

  const EqualizerState({
    this.supported = false,
    this.enabled = false,
    this.preset = 'flat',
    this.bandLevelsDb = const [0, 0, 0, 0, 0],
    this.bands = const [],
    this.loudnessGainMb = 0,
  });

  EqualizerState copyWith({
    bool? supported,
    bool? enabled,
    String? preset,
    List<double>? bandLevelsDb,
    List<EqBandInfo>? bands,
    int? loudnessGainMb,
  }) {
    return EqualizerState(
      supported: supported ?? this.supported,
      enabled: enabled ?? this.enabled,
      preset: preset ?? this.preset,
      bandLevelsDb: bandLevelsDb ?? this.bandLevelsDb,
      bands: bands ?? this.bands,
      loudnessGainMb: loudnessGainMb ?? this.loudnessGainMb,
    );
  }
}

class EqualizerNotifier extends Notifier<EqualizerState> {
  @override
  EqualizerState build() {
    final handler = ref.read(audioHandlerProvider);
    final settings = ref.read(settingsProvider);
    final initialLevels = settings.equalizerBandLevels.isNotEmpty
        ? settings.equalizerBandLevels
        : List<double>.from(equalizerPresets[settings.equalizerPreset] ?? equalizerPresets['flat']!);

    var supported = false;
    try {
      supported = handler.isEqualizerSupported;
    } catch (_) {}

    if (supported) {
      unawaited(_loadBandsAndApply(handler, settings.equalizerEnabled, initialLevels, settings.loudnessGainMb));
    }

    return EqualizerState(
      supported: supported,
      enabled: settings.equalizerEnabled,
      preset: settings.equalizerPreset,
      bandLevelsDb: initialLevels,
      loudnessGainMb: settings.loudnessGainMb,
    );
  }

  Future<void> _loadBandsAndApply(
    ReimixAudioHandler handler,
    bool enabled,
    List<double> levels,
    int loudnessGainMb,
  ) async {
    final bands = await handler.getEqualizerParameters();
    if (!ref.mounted) return;
    final aligned = bands.isEmpty
        ? levels
        : List<double>.generate(
            bands.length,
            (i) => i < levels.length ? levels[i] : 0.0,
          );
    state = state.copyWith(bands: bands, bandLevelsDb: aligned);
    await handler.applyEqualizer(
      enabled: enabled,
      bandLevelsDb: aligned,
      loudnessGainMb: loudnessGainMb,
    );
  }

  Future<void> setEnabled(bool enabled) async {
    state = state.copyWith(enabled: enabled);
    await _persistAndApply();
  }

  Future<void> applyPreset(String preset) async {
    final base = equalizerPresets[preset] ?? equalizerPresets['flat']!;
    final targetLength = state.bandLevelsDb.isNotEmpty ? state.bandLevelsDb.length : base.length;
    final levels = List<double>.generate(
      targetLength,
      (i) => base[(i * base.length ~/ targetLength).clamp(0, base.length - 1)],
    );
    state = state.copyWith(preset: preset, bandLevelsDb: levels);
    await _persistAndApply();
  }

  Future<void> setBandLevel(int index, double gainDb) async {
    if (index < 0 || index >= state.bandLevelsDb.length) return;
    final next = List<double>.from(state.bandLevelsDb);
    next[index] = gainDb;
    state = state.copyWith(preset: 'custom', bandLevelsDb: next);
    await _persistAndApply();
  }

  Future<void> setLoudnessGainMb(int gainMb) async {
    state = state.copyWith(loudnessGainMb: gainMb.clamp(0, 1500));
    await _persistAndApply();
  }

  Future<void> reset() async {
    final zeros = List<double>.filled(state.bandLevelsDb.length, 0.0);
    state = state.copyWith(preset: 'flat', bandLevelsDb: zeros, loudnessGainMb: 0);
    await _persistAndApply();
  }

  Future<void> _persistAndApply() async {
    ref.read(settingsProvider.notifier).update(
      (s) => s.copyWith(
        equalizerEnabled: state.enabled,
        equalizerPreset: state.preset,
        equalizerBandLevels: state.bandLevelsDb,
        loudnessGainMb: state.loudnessGainMb,
      ),
    );
    if (state.supported) {
      await ref.read(audioHandlerProvider).applyEqualizer(
        enabled: state.enabled,
        bandLevelsDb: state.bandLevelsDb,
        loudnessGainMb: state.loudnessGainMb,
      );
    }
  }
}

final equalizerProvider = NotifierProvider<EqualizerNotifier, EqualizerState>(
  EqualizerNotifier.new,
);
