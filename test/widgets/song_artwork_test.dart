import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'package:reimix/core/theme/app_theme.dart';
import 'package:reimix/core/theme/mood_theme.dart';
import 'package:reimix/presentation/widgets/song_artwork.dart';

import '../helpers/test_fixtures.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.buildTheme(Brightness.light, MoodType.calm),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  setUp(() {
    SongArtwork.enablePlatformArtwork = false;
  });

  group('SongArtwork', () {
    testWidgets('renders fallback icon when artPath and mediaStoreId are null', (tester) async {
      await tester.pumpWidget(
        _wrap(const SongArtwork(artPath: null, size: 64)),
      );

      expect(find.byType(SongArtwork), findsOneWidget);
      expect(find.byType(FaIcon), findsOneWidget);
    });

    testWidgets('renders circular clip when isCircular is true', (tester) async {
      await tester.pumpWidget(
        _wrap(const SongArtwork(size: 80, isCircular: true)),
      );

      expect(find.byType(ClipOval), findsOneWidget);
    });

    testWidgets('renders rounded rectangle clip when isCircular is false', (tester) async {
      await tester.pumpWidget(
        _wrap(SongArtwork.fromSong(song1, size: 56, borderRadius: 12, isPlaying: true)),
      );

      expect(find.byType(ClipRRect), findsOneWidget);
      expect(find.byType(SongArtwork), findsOneWidget);
    });
  });
}
