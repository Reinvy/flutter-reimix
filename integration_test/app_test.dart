// ignore_for_file: avoid_print
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:reimix/main.dart' as app;
import 'package:reimix/presentation/widgets/mini_player.dart';
import 'package:reimix/presentation/widgets/song_list_tile.dart';

/// Integration tests for critical Reimix 2.0 user journeys.
///
/// Run on a connected device/emulator with audio files:
/// `flutter test integration_test/app_test.dart -d <device-id>`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Integration: Onboarding → Scan → Play', () {
    testWidgets('grants permission or skips, opens Library, taps song, MiniPlayer appears', (
      tester,
    ) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 3));

      // Splash auto-navigates to Permission or Home.
      await tester.pumpAndSettle(const Duration(seconds: 3));

      final grantButton = find.text('Grant Access');
      if (tester.any(grantButton)) {
        await tester.tap(grantButton);
        await tester.pumpAndSettle(const Duration(seconds: 3));
      }

      await tester.pumpAndSettle(const Duration(seconds: 8));

      final libraryTab = find.text('Library');
      if (tester.any(libraryTab)) {
        await tester.tap(libraryTab.first);
        await tester.pumpAndSettle();
      }

      final firstSong = find.byType(SongListTile);
      if (tester.any(firstSong)) {
        await tester.tap(firstSong.first);
        await tester.pumpAndSettle(const Duration(seconds: 2));

        expect(find.byType(MiniPlayer), findsOneWidget);
        print('✓ MiniPlayer is visible after tapping a song');
      } else {
        print('SKIP: No songs found in library — add audio files to test device.');
      }
    });
  });

  group('Integration: Playlist CRUD', () {
    testWidgets('creates a playlist, verifies it, and deletes it', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      final playlistsTab = find.text('Playlists');
      if (!tester.any(playlistsTab)) {
        print('SKIP: Playlists tab not found — complete onboarding first.');
        return;
      }
      await tester.tap(playlistsTab.first);
      await tester.pumpAndSettle();

      final fab = find.byType(FloatingActionButton);
      if (!tester.any(fab)) {
        print('SKIP: Create playlist FAB not visible.');
        return;
      }
      await tester.tap(fab);
      await tester.pumpAndSettle();

      final nameField = find.byType(TextField).first;
      await tester.enterText(nameField, 'Integration Test Playlist');
      await tester.pumpAndSettle();

      final createButton = find.text('Create');
      if (tester.any(createButton)) {
        await tester.tap(createButton);
      } else {
        await tester.tap(find.text('OK'));
      }
      await tester.pumpAndSettle();

      expect(find.text('Integration Test Playlist'), findsOneWidget);
      print('✓ Playlist created');

      // Delete created playlist via long-press context menu.
      await tester.longPress(find.text('Integration Test Playlist'));
      await tester.pumpAndSettle();

      final deleteOption = find.textContaining('Delete');
      if (tester.any(deleteOption)) {
        await tester.tap(deleteOption.first);
        await tester.pumpAndSettle();

        final confirm = find.text('Delete');
        if (tester.any(confirm)) {
          await tester.tap(confirm.last);
          await tester.pumpAndSettle();
        }
      }
      expect(find.text('Integration Test Playlist'), findsNothing);
      print('✓ Playlist deleted');
    });
  });
}
