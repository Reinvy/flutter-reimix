import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/datasources/audio/audio_handler.dart';
import 'data/datasources/local/objectbox_datasource.dart';
import 'data/datasources/remote/youtube_datasource.dart';
import 'data/repositories_impl/settings_repository_impl.dart';
import 'presentation/providers/di_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Open ObjectBox store; recover from corruption by deleting and re-creating.
  ObjectBoxDatasource objectBox;
  var libraryWasRebuilt = false;
  try {
    objectBox = await ObjectBoxDatasource.create();
  } catch (_) {
    final dir = await getApplicationDocumentsDirectory();
    final storeDir = Directory('${dir.path}/objectbox');
    if (await storeDir.exists()) await storeDir.delete(recursive: true);
    objectBox = await ObjectBoxDatasource.create();
    libraryWasRebuilt = true;
  }

  final prefs = await SharedPreferences.getInstance();
  final settingsRepo = SettingsRepositoryImpl(objectBox);
  final youtubeDatasource = YoutubeDatasource();

  final audioHandler = await AudioService.init(
    builder: () => ReimixAudioHandler(
      settingsRepository: settingsRepo,
      youtubeDatasource: youtubeDatasource,
    ),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.reimix.channel.audio',
      androidNotificationChannelName: 'Reimix Music',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  runApp(
    ProviderScope(
      overrides: [
        objectBoxProvider.overrideWithValue(objectBox),
        audioHandlerProvider.overrideWithValue(audioHandler),
        sharedPreferencesProvider.overrideWithValue(prefs),
        libraryWasRebuiltProvider.overrideWithValue(libraryWasRebuilt),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        youtubeDatasourceProvider.overrideWithValue(youtubeDatasource),
      ],
      child: const ReimixApp(),
    ),
  );
}
