import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:reimix/data/datasources/remote/youtube_datasource.dart';
import 'package:reimix/data/datasources/remote/youtube_innertube_client.dart';

void main() {
  late Directory tempRoot;
  late Directory cacheDir;
  late Directory docsDir;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('reimix_yt_ds_test_');
    cacheDir = Directory('${tempRoot.path}/yt_cache')..createSync(recursive: true);
    docsDir = Directory('${tempRoot.path}/docs')..createSync(recursive: true);
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('YoutubeDatasource.selectAudioFormat', () {
    final formats = [
      InnertubeAudioFormat(
        itag: 251,
        url: Uri.parse('https://cdn.example/high.webm'),
        mimeType: 'audio/webm; codecs="opus"',
        bitrate: 160000,
      ),
      InnertubeAudioFormat(
        itag: 139,
        url: Uri.parse('https://cdn.example/low.m4a'),
        mimeType: 'audio/mp4; codecs="mp4a.40.5"',
        bitrate: 49000,
      ),
      InnertubeAudioFormat(
        itag: 140,
        url: Uri.parse('https://cdn.example/med.m4a'),
        mimeType: 'audio/mp4; codecs="mp4a.40.2"',
        bitrate: 128000,
      ),
      InnertubeAudioFormat(
        itag: 141,
        url: Uri.parse('https://cdn.example/high.m4a'),
        mimeType: 'audio/mp4; codecs="mp4a.40.2"',
        bitrate: 256000,
      ),
    ];

    test('prefers audio/mp4 over audio/webm across all quality presets', () {
      expect(
        YoutubeDatasource.selectAudioFormat(
          formats,
          quality: 'high',
          allowWebmFallback: true,
        ).itag,
        141,
      );
      expect(
        YoutubeDatasource.selectAudioFormat(
          formats,
          quality: 'medium',
          allowWebmFallback: true,
        ).itag,
        140,
      );
      expect(
        YoutubeDatasource.selectAudioFormat(
          formats,
          quality: 'auto',
          allowWebmFallback: true,
        ).itag,
        140,
      );
      expect(
        YoutubeDatasource.selectAudioFormat(
          formats,
          quality: 'low',
          allowWebmFallback: true,
        ).itag,
        139,
      );
    });

    test('falls back to webm only when allowWebmFallback is true and no mp4 exists', () {
      final webmOnly = [
        InnertubeAudioFormat(
          itag: 251,
          url: Uri.parse('https://cdn.example/only.webm'),
          mimeType: 'audio/webm; codecs="opus"',
          bitrate: 133000,
        ),
      ];

      final picked = YoutubeDatasource.selectAudioFormat(
        webmOnly,
        quality: 'auto',
        allowWebmFallback: true,
      );
      expect(picked.fileExtension, 'webm');

      expect(
        () => YoutubeDatasource.selectAudioFormat(
          webmOnly,
          quality: 'auto',
          allowWebmFallback: false,
        ),
        throwsStateError,
      );
    });
  });

  group('YoutubeDatasource.resolveStream & cache lifecycle', () {
    test('prefers downloaded local file before disk cache and network', () async {
      final downloadsDir = Directory('${docsDir.path}/Downloads')..createSync(recursive: true);
      final downloadedFile = File('${downloadsDir.path}/youtube_vidLocal.m4a')
        ..writeAsBytesSync([1, 2, 3, 4]);
      var networkCalls = 0;

      final ds = YoutubeDatasource(
        innertubeClient: YoutubeInnertubeClient(
          requester: (method, uri, {headers = const {}, body}) async {
            networkCalls++;
            return const InnertubeHttpResponse(statusCode: 500, body: '{}');
          },
        ),
        cacheDirectoryProvider: () async => cacheDir,
        documentsDirectoryProvider: () async => docsDir,
        enableBackgroundCache: false,
      );

      final resolved = await ds.resolveStream('vidLocal', quality: 'auto', maxCacheSizeMb: 500);
      expect(resolved.isLocal, isTrue);
      expect(resolved.bitrate, -1);
      expect(resolved.uri.toFilePath(), downloadedFile.path);
      expect(networkCalls, 0);
      expect(await ds.isDownloadedLocally('vidLocal'), isTrue);
    });

    test('deletes corrupted 0-byte disk cache and keys memory cache by quality', () async {
      final corrupt = File('${cacheDir.path}/vidQual.m4a')..writeAsBytesSync(const []);
      var playerCalls = 0;

      final ds = YoutubeDatasource(
        innertubeClient: YoutubeInnertubeClient(
          requester: (method, uri, {headers = const {}, body}) async {
            playerCalls++;
            return InnertubeHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'playabilityStatus': {'status': 'OK'},
                'streamingData': {
                  'adaptiveFormats': [
                    {
                      'itag': 139,
                      'url': 'https://cdn.example/low.m4a',
                      'mimeType': 'audio/mp4; codecs="mp4a.40.5"',
                      'bitrate': 49000,
                    },
                    {
                      'itag': 140,
                      'url': 'https://cdn.example/high.m4a',
                      'mimeType': 'audio/mp4; codecs="mp4a.40.2"',
                      'bitrate': 128000,
                    },
                  ],
                },
              }),
            );
          },
          probeAudio: (_, _) async => true,
        ),
        cacheDirectoryProvider: () async => cacheDir,
        documentsDirectoryProvider: () async => docsDir,
        enableBackgroundCache: false,
      );

      final low = await ds.resolveStream('vidQual', quality: 'low', maxCacheSizeMb: 500);
      expect(await corrupt.exists(), isFalse);
      expect(low.uri.toString(), 'https://cdn.example/low.m4a');
      expect(playerCalls, 1);

      // Same quality hits memory cache
      final lowCached = await ds.resolveStream('vidQual', quality: 'low', maxCacheSizeMb: 500);
      expect(lowCached.uri.toString(), 'https://cdn.example/low.m4a');
      expect(playerCalls, 1);

      // Different quality bypasses memory cache for 'low'
      final high = await ds.resolveStream('vidQual', quality: 'high', maxCacheSizeMb: 500);
      expect(high.uri.toString(), 'https://cdn.example/high.m4a');
      expect(playerCalls, 2);

      // evictCache removes memory entries and disk files
      final cachedFile = File('${cacheDir.path}/vidQual.m4a')..writeAsBytesSync([9, 8, 7]);
      final tempFile = File('${cacheDir.path}/vidQual.temp')..writeAsBytesSync([1]);
      await ds.evictCache('vidQual');
      expect(await cachedFile.exists(), isFalse);
      expect(await tempFile.exists(), isFalse);

      await ds.resolveStream('vidQual', quality: 'low', maxCacheSizeMb: 500);
      expect(playerCalls, 3);
    });
  });
}
