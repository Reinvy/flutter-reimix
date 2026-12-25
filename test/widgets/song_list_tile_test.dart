import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reimix/core/l10n/app_localizations.dart';
import 'package:reimix/core/theme/app_theme.dart';
import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/presentation/widgets/song_artwork.dart';
import 'package:reimix/presentation/widgets/song_list_tile.dart';

import '../helpers/test_fixtures.dart';

Widget _wrap(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.buildTheme(Brightness.light, MoodType.calm),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(() {
    SongArtwork.enablePlatformArtwork = false;
  });

  group('SongListTile – rendering', () {
    testWidgets('displays song title', (tester) async {
      await tester.pumpWidget(_wrap(SongListTile(song: song1)));
      await tester.pump();

      expect(find.text(song1.title), findsOneWidget);
    });

    testWidgets('displays artist name', (tester) async {
      await tester.pumpWidget(_wrap(SongListTile(song: song1)));
      await tester.pump();

      expect(find.text(song1.artist!), findsOneWidget);
    });

    testWidgets('shows "Unknown Artist" when artist is null', (tester) async {
      await tester.pumpWidget(_wrap(SongListTile(song: songNoArtist)));
      await tester.pump();

      expect(find.text('Unknown Artist'), findsOneWidget);
    });

    testWidgets('does not throw for song with minimal data', (tester) async {
      final minimal = fakeSong(
        id: 99,
        title: 'Minimal',
        artist: null,
        album: null,
        albumArtPath: null,
      );

      await tester.pumpWidget(_wrap(SongListTile(song: minimal)));
      await tester.pump();
      expect(find.byType(SongListTile), findsOneWidget);
    });

    testWidgets('renders multi-select checkbox state and compact mode', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SongListTile(
            song: song1,
            isCompact: true,
            isSelectable: true,
            isSelected: true,
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(SongListTile), findsOneWidget);
      expect(find.text(song1.title), findsOneWidget);
    });
  });

  group('SongListTile – interactions', () {
    testWidgets('onTap callback fires on tap', (tester) async {
      var tapped = false;
      await tester.pumpWidget(_wrap(SongListTile(song: song1, onTap: () => tapped = true)));
      await tester.pump();

      await tester.tap(find.text(song1.title));
      expect(tapped, isTrue);
    });

    testWidgets('renders without crash when isPlaying is true', (tester) async {
      await tester.pumpWidget(_wrap(SongListTile(song: song1, isPlaying: true)));
      await tester.pump();
      expect(find.byType(SongListTile), findsOneWidget);
    });

    testWidgets('long press opens context menu with key actions', (tester) async {
      await tester.pumpWidget(_wrap(SongListTile(song: song1)));
      await tester.pump();

      await tester.longPress(find.text(song1.title));
      await tester.pumpAndSettle();

      expect(find.text('Play Next'), findsOneWidget);
      expect(find.text('Add to Queue'), findsOneWidget);
      expect(find.text('Add to Playlist'), findsOneWidget);
      expect(find.text('Mood Tags'), findsOneWidget);
      expect(find.text('Song Info / Edit Tags'), findsOneWidget);
    });
  });
}
