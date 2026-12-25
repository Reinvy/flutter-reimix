import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reimix/core/l10n/app_localizations.dart';
import 'package:reimix/core/theme/mood_theme.dart';

void main() {
  const en = AppLocalizations(Locale('en'));
  const id = AppLocalizations(Locale('id'));

  group('AppLocalizations EN & ID parity', () {
    test('supportedLocales includes en and id', () {
      expect(AppLocalizations.supportedLocales.map((l) => l.languageCode), ['en', 'id']);
      expect(AppLocalizations.delegate.isSupported(const Locale('en')), isTrue);
      expect(AppLocalizations.delegate.isSupported(const Locale('id')), isTrue);
      expect(AppLocalizations.delegate.isSupported(const Locale('fr')), isFalse);
    });

    test('core navigation and screen strings are non-empty and localized', () {
      expect(en.appName, 'Reimix');
      expect(id.appName, 'Reimix');

      final pairs = <(String, String)>[
        (en.navHome, id.navHome),
        (en.navLibrary, id.navLibrary),
        (en.navPlaylists, id.navPlaylists),
        (en.navSearch, id.navSearch),
        (en.cancel, id.cancel),
        (en.save, id.save),
        (en.delete, id.delete),
        (en.settings, id.settings),
        (en.focusMode, id.focusMode),
        (en.sleepTimer, id.sleepTimer),
        (en.stats, id.stats),
        (en.downloadManager, id.downloadManager),
        (en.exportBackup, id.exportBackup),
        (en.restoreBackup, id.restoreBackup),
        (en.playNext, id.playNext),
        (en.addToQueue, id.addToQueue),
        (en.lyrics, id.lyrics),
        (en.noLyrics, id.noLyrics),
        (en.errorLog, id.errorLog),
        (en.permissionTitle, id.permissionTitle),
        (en.skipBrowseOnline, id.skipBrowseOnline),
        (en.breathing, id.breathing),
        (en.inhale, id.inhale),
        (en.exhale, id.exhale),
        (en.rescanLibrary, id.rescanLibrary),
        (en.moreOptions, id.moreOptions),
        (en.audioErrorStreamUnavailable, id.audioErrorStreamUnavailable),
      ];

      expect(en.liveBadge, isNotEmpty);
      expect(id.liveBadge, isNotEmpty);

      for (final (enVal, idVal) in pairs) {
        expect(enVal.trim(), isNotEmpty);
        expect(idVal.trim(), isNotEmpty);
        expect(idVal, isNot(equals(enVal)));
      }
    });

    test('moodName and moodSubtitle cover every MoodType', () {
      for (final mood in MoodType.values) {
        expect(en.moodName(mood), isNotEmpty);
        expect(id.moodName(mood), isNotEmpty);
        expect(en.moodSubtitle(mood), isNotEmpty);
        expect(id.moodSubtitle(mood), isNotEmpty);
        expect(en.moodMixTitle(mood), isNotEmpty);
        expect(id.moodMixTitle(mood), isNotEmpty);
      }
    });

    test('eqPresetLabel covers all presets', () {
      for (final preset in [
        'flat',
        'bassBoost',
        'pop',
        'rock',
        'vocal',
        'acoustic',
        'lofiNight',
        'custom',
      ]) {
        expect(en.eqPresetLabel(preset), isNotEmpty);
        expect(id.eqPresetLabel(preset), isNotEmpty);
      }
    });

    test('parameterized strings format properly in EN and ID', () {
      expect(en.songsCount(1), '1 song');
      expect(en.songsCount(5), '5 songs');
      expect(id.songsCount(1), '1 lagu');
      expect(id.songsCount(5), '5 lagu');

      expect(en.daysCount(1), '1 day');
      expect(en.daysCount(3), '3 days');
      expect(id.daysCount(3), '3 hari');

      expect(en.minDurationSub(30), contains('30s'));
      expect(id.minDurationSub(30), contains('30d'));

      expect(en.deletePlaylistBody('Chill'), contains('Chill'));
      expect(id.deletePlaylistBody('Chill'), contains('Chill'));

      expect(en.noResultsFor('lofi'), contains('lofi'));
      expect(id.noResultsFor('lofi'), contains('lofi'));
    });
  });
}
