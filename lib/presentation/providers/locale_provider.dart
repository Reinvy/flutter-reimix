import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings_provider.dart';

/// Controls the active app locale (`null` = follow system, `en`, or `id`).
class LocaleNotifier extends Notifier<Locale?> {
  @override
  Locale? build() {
    final code = ref.watch(settingsProvider.select((s) => s.localeCode));
    return _fromCode(code);
  }

  static Locale? _fromCode(String code) => switch (code) {
    'en' => const Locale('en'),
    'id' => const Locale('id'),
    _ => null,
  };

  void setLocaleCode(String code) {
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(localeCode: code));
    state = _fromCode(code);
  }
}

final localeProvider = NotifierProvider<LocaleNotifier, Locale?>(LocaleNotifier.new);
