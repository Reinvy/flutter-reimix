import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../../domain/entities/online_playlist.dart';
import '../../../domain/entities/song.dart';

/// Lightweight HTTP response returned by [InnertubeHttpRequester].
class InnertubeHttpResponse {
  final int statusCode;
  final String body;
  final Map<String, String> headers;

  const InnertubeHttpResponse({
    required this.statusCode,
    required this.body,
    this.headers = const {},
  });
}

/// Injectable HTTP transport signature for offline unit testing.
typedef InnertubeHttpRequester = Future<InnertubeHttpResponse> Function(
  String method,
  Uri uri, {
  Map<String, String> headers,
  String? body,
});

/// Audio stream format returned by YouTube Innertube `/player`.
class InnertubeAudioFormat {
  final int itag;
  final Uri url;
  final String mimeType;
  final int bitrate;
  final int? contentLength;
  final bool isLive;
  final Map<String, String> requestHeaders;

  const InnertubeAudioFormat({
    required this.itag,
    required this.url,
    required this.mimeType,
    required this.bitrate,
    this.contentLength,
    this.isLive = false,
    this.requestHeaders = const {},
  });

  bool get isMp4 => mimeType.toLowerCase().contains('audio/mp4');
  bool get isWebm => mimeType.toLowerCase().contains('audio/webm');
  String get fileExtension => isWebm ? 'webm' : 'm4a';
}

/// Resolved result from YouTube Innertube `/player`.
class InnertubePlayerResult {
  final bool isPlayable;
  final String status;
  final String? reason;
  final List<InnertubeAudioFormat> audioFormats;
  final Uri? hlsManifestUrl;
  final bool isLive;

  const InnertubePlayerResult({
    required this.isPlayable,
    required this.status,
    this.reason,
    this.audioFormats = const [],
    this.hlsManifestUrl,
    this.isLive = false,
  });

  bool get hasUsableStream => audioFormats.isNotEmpty || hlsManifestUrl != null;
}

class _PlayerClientSpec {
  final String label;
  final String apiUrl;
  final Map<String, dynamic> clientContext;
  final bool attachVisitorData;

  const _PlayerClientSpec({
    required this.label,
    required this.apiUrl,
    required this.clientContext,
    this.attachVisitorData = false,
  });
}

/// YouTube Innertube API client built on `dart:io` [HttpClient] with no extra
/// package dependencies.
///
/// Handles the modern `lockupViewModel` playlist/search schema, avoids HTML
/// scraping redirect loops and `youtube_explode_dart` live-search crashes, and
/// probes candidate audio streams across multiple Innertube clients.
class YoutubeInnertubeClient {
  static const String _searchUrl = 'https://www.youtube.com/youtubei/v1/search?prettyPrint=false';
  static const String _browseUrl = 'https://www.youtube.com/youtubei/v1/browse?prettyPrint=false';
  static const String _nextUrl = 'https://www.youtube.com/youtubei/v1/next?prettyPrint=false';
  static const String _swJsDataUrl = 'https://www.youtube.com/sw.js_data';

  static const Map<String, dynamic> _webClientContext = {
    'clientName': 'WEB',
    'clientVersion': '2.20250312.04.00',
    'hl': 'en',
    'gl': 'US',
  };

  static const Map<String, dynamic> _androidBrowseClientContext = {
    'clientName': 'ANDROID',
    'clientVersion': '20.10.38',
    'hl': 'en',
    'gl': 'US',
  };

  static const List<_PlayerClientSpec> _playerClients = [
    _PlayerClientSpec(
      label: 'ANDROID_SDK_LESS',
      apiUrl: 'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
      clientContext: {
        'clientName': 'ANDROID',
        'clientVersion': '20.10.38',
        'osName': 'Android',
        'osVersion': '11',
        'hl': 'en',
        'gl': 'US',
        'timeZone': 'UTC',
        'utcOffsetMinutes': 0,
      },
    ),
    _PlayerClientSpec(
      label: 'IOS',
      apiUrl:
          'https://www.youtube.com/youtubei/v1/player?key=AIzaSyB-63vPrdThhKuerbB2N_l7Kwwcxj6yUAc&prettyPrint=false',
      clientContext: {
        'clientName': 'IOS',
        'clientVersion': '20.10.4',
        'deviceMake': 'Apple',
        'deviceModel': 'iPhone16,2',
        'osName': 'iOS',
        'osVersion': '18.1.0.22B83',
        'hl': 'en',
        'gl': 'US',
        'timeZone': 'UTC',
        'utcOffsetMinutes': 0,
      },
      attachVisitorData: true,
    ),
    _PlayerClientSpec(
      label: 'ANDROID_VR',
      apiUrl: 'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
      clientContext: {
        'clientName': 'ANDROID_VR',
        'clientVersion': '1.65.10',
        'deviceMake': 'Oculus',
        'deviceModel': 'Quest 3',
        'osName': 'Android',
        'osVersion': '12L',
        'androidSdkVersion': 32,
        'hl': 'en',
        'gl': 'US',
        'timeZone': 'UTC',
        'utcOffsetMinutes': 0,
      },
    ),
    _PlayerClientSpec(
      label: 'TVHTML5',
      apiUrl: 'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
      clientContext: {
        'clientName': 'TVHTML5',
        'clientVersion': '7.20251105.10.00',
        'hl': 'en',
        'gl': 'US',
        'timeZone': 'UTC',
        'utcOffsetMinutes': 0,
      },
    ),
  ];

  final InnertubeHttpRequester _requester;
  final Future<bool> Function(Uri url, Map<String, String> headers) _probeAudio;

  String? _visitorData;

  YoutubeInnertubeClient({
    InnertubeHttpRequester? requester,
    Future<bool> Function(Uri url, Map<String, String> headers)? probeAudio,
  }) : _requester = requester ?? _defaultRequest,
       _probeAudio = probeAudio ?? _defaultProbeAudio;

  // ── Pure static helpers ────────────────────────────────────────────────────

  /// Deterministic negative 32-bit FNV-1a ID so online tracks keep stable IDs
  /// across app restarts (e.g. for lyrics caching).
  static int stableOnlineSongId(String videoId) {
    var hash = 0x811c9dc5;
    for (final unit in videoId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    final masked = hash & 0x7fffffff;
    return masked == 0 ? -1 : -masked;
  }

  /// Parses `"m:ss"` / `"h:mm:ss"` into milliseconds; returns `0` otherwise.
  static int parseDurationText(String? raw) {
    if (raw == null) return 0;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    final lower = trimmed.toLowerCase();
    if (lower.contains('live') || !RegExp(r'^[\d:]+$').hasMatch(trimmed)) {
      return 0;
    }
    final parts = trimmed.split(':').map(int.tryParse).toList();
    if (parts.any((p) => p == null)) return 0;
    if (parts.length == 2) {
      return ((parts[0]! * 60) + parts[1]!) * 1000;
    }
    if (parts.length == 3) {
      return ((parts[0]! * 3600) + (parts[1]! * 60) + parts[2]!) * 1000;
    }
    return 0;
  }

  /// Extracts integer video count from labels like `"18 videos"` or `"4,749 videos"`.
  static int parseVideoCountText(String? raw) {
    if (raw == null) return 0;
    final digits = raw.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return 0;
    return int.tryParse(digits) ?? 0;
  }

  // ── Public API methods ─────────────────────────────────────────────────────

  Future<List<Song>> searchSongs(String query) async {
    final resp = await _requester(
      'POST',
      Uri.parse(_searchUrl),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'context': const {'client': _webClientContext},
        'query': query,
        'params': 'EgIQAQ==',
      }),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('Innertube searchSongs failed with HTTP ${resp.statusCode}');
    }
    final root = jsonDecode(resp.body);
    if (root is! Map<String, dynamic>) return const [];
    return parseSearchSongsResponse(root);
  }

  Future<List<OnlinePlaylist>> searchPlaylists(String query) async {
    final resp = await _requester(
      'POST',
      Uri.parse(_searchUrl),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'context': const {'client': _webClientContext},
        'query': query,
        'params': 'EgIQAw==',
      }),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('Innertube searchPlaylists failed with HTTP ${resp.statusCode}');
    }
    final root = jsonDecode(resp.body);
    if (root is! Map<String, dynamic>) return const [];
    return parseSearchPlaylistsResponse(root);
  }

  Future<List<Song>> getPlaylistVideos(String playlistId, {int maxItems = 100}) async {
    final cleanId = playlistId.trim();
    if (cleanId.isEmpty || maxItems <= 0) return const [];
    final rawPlaylistId = cleanId.startsWith('VL') ? cleanId.substring(2) : cleanId;
    final browseId = cleanId.startsWith('VL') ? cleanId : 'VL$cleanId';

    // Tier 1: WEB browse + continuation pagination up to maxItems (max 5 pages)
    try {
      final songs = await _fetchBrowsePlaylist(
        browseId: browseId,
        clientContext: _webClientContext,
        maxItems: maxItems,
      );
      if (songs.isNotEmpty) return songs;
    } catch (_) {}

    // Tier 2: ANDROID browse fallback
    try {
      final songs = await _fetchBrowsePlaylist(
        browseId: browseId,
        clientContext: _androidBrowseClientContext,
        maxItems: maxItems,
      );
      if (songs.isNotEmpty) return songs;
    } catch (_) {}

    // Tier 3: WEB next endpoint fallback (for Mix/Radio RD... playlists)
    try {
      final resp = await _requester(
        'POST',
        Uri.parse(_nextUrl),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({
          'context': const {'client': _webClientContext},
          'playlistId': rawPlaylistId,
        }),
      );
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final root = jsonDecode(resp.body);
        if (root is Map<String, dynamic>) {
          final songs = parseNextPlaylistResponse(root);
          if (songs.isNotEmpty) {
            return songs.length > maxItems ? songs.sublist(0, maxItems) : songs;
          }
        }
      }
    } catch (_) {}

    return const [];
  }

  Future<List<Song>> _fetchBrowsePlaylist({
    required String browseId,
    required Map<String, dynamic> clientContext,
    required int maxItems,
  }) async {
    final collected = <Song>[];
    final seenPaths = <String>{};
    final seenTokens = <String>{};
    String? continuation;

    for (var page = 0; page < 5 && collected.length < maxItems; page++) {
      final payload = <String, dynamic>{
        'context': {'client': clientContext},
        if (continuation == null) 'browseId': browseId else 'continuation': continuation,
      };
      final resp = await _requester(
        'POST',
        Uri.parse(_browseUrl),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );
      if (resp.statusCode < 200 || resp.statusCode >= 300) break;

      final root = jsonDecode(resp.body);
      if (root is! Map<String, dynamic>) break;

      final parsed = parsePlaylistBrowseResponse(root);
      for (final song in parsed.songs) {
        if (seenPaths.add(song.filePath)) {
          collected.add(song);
          if (collected.length >= maxItems) break;
        }
      }

      final nextToken = parsed.continuationToken;
      if (nextToken == null || nextToken.isEmpty || !seenTokens.add(nextToken)) {
        break;
      }
      continuation = nextToken;
    }

    return collected;
  }

  Future<List<String>> getSearchSuggestions(String query) async {
    final uri = Uri.parse(
      'https://suggestqueries-clients6.youtube.com/complete/search'
      '?client=youtube&hl=en&gl=en&q=${Uri.encodeQueryComponent(query)}&callback=func',
    );
    final resp = await _requester('GET', uri);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('Search suggestions failed with HTTP ${resp.statusCode}');
    }
    final body = resp.body;
    final start = body.indexOf('(');
    final end = body.lastIndexOf(')');
    if (start < 0 || end <= start) return const [];
    final jsonStr = body.substring(start + 1, end);
    final decoded = jsonDecode(jsonStr);
    if (decoded is! List || decoded.length < 2) return const [];
    final rawSuggestions = decoded[1];
    if (rawSuggestions is! List) return const [];
    final result = <String>[];
    for (final entry in rawSuggestions) {
      if (entry is List && entry.isNotEmpty && entry[0] is String) {
        result.add(entry[0] as String);
      }
    }
    return result;
  }

  Future<InnertubePlayerResult> resolvePlayerStreams(
    String videoId, {
    bool validateReachability = true,
  }) async {
    InnertubePlayerResult? lastResult;

    for (final spec in _playerClients) {
      try {
        final clientMap = Map<String, dynamic>.from(spec.clientContext);
        if (spec.attachVisitorData) {
          final visitorData = await _getVisitorData();
          if (visitorData != null && visitorData.isNotEmpty) {
            clientMap['visitorData'] = visitorData;
          }
        }

        final headers = <String, String>{
          'Content-Type': 'application/json',
        };
        if (spec.attachVisitorData && clientMap['visitorData'] is String) {
          headers['X-Goog-Visitor-Id'] = clientMap['visitorData'] as String;
        }

        final resp = await _requester(
          'POST',
          Uri.parse(spec.apiUrl),
          headers: headers,
          body: jsonEncode({
            'context': {'client': clientMap},
            'videoId': videoId,
          }),
        );
        if (resp.statusCode < 200 || resp.statusCode >= 300) continue;

        final decoded = jsonDecode(resp.body);
        if (decoded is! Map<String, dynamic>) continue;

        final parsed = parsePlayerResponse(decoded);
        lastResult = parsed;
        if (!parsed.isPlayable || !parsed.hasUsableStream) continue;

        if (!validateReachability) {
          return parsed;
        }

        if (parsed.audioFormats.isNotEmpty) {
          final preferred = parsed.audioFormats.firstWhere(
            (f) => f.isMp4,
            orElse: () => parsed.audioFormats.first,
          );
          final reachable = await _probeAudio(preferred.url, preferred.requestHeaders);
          if (reachable) return parsed;
        } else if (parsed.hlsManifestUrl != null) {
          final reachable = await _probeAudio(parsed.hlsManifestUrl!, const {});
          if (reachable) return parsed;
        }
      } catch (_) {
        continue;
      }
    }

    return lastResult ??
        const InnertubePlayerResult(
          isPlayable: false,
          status: 'ERROR',
          reason: 'No playable Innertube client returned a valid stream',
        );
  }

  Future<String?> _getVisitorData() async {
    if (_visitorData != null && _visitorData!.isNotEmpty) return _visitorData;
    try {
      final resp = await _requester('GET', Uri.parse(_swJsDataUrl));
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      var body = resp.body;
      if (body.startsWith(")]}'")) body = body.substring(4);
      final data = jsonDecode(body);
      if (data is List && data.isNotEmpty) {
        final slot0 = data[0];
        if (slot0 is List && slot0.length > 2) {
          final slot2 = slot0[2];
          if (slot2 is List && slot2.isNotEmpty) {
            final nested = slot2[0];
            if (nested is List && nested.isNotEmpty) {
              final deep = nested[0];
              if (deep is List && deep.length > 13 && deep[13] is String) {
                _visitorData = deep[13] as String;
                return _visitorData;
              }
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  // ── Public static JSON parsers ─────────────────────────────────────────────

  static List<Song> parseSearchSongsResponse(Map<String, dynamic> root) {
    final sections = _asList(
      _readPath(
        root,
        const [
          'contents',
          'twoColumnSearchResultsRenderer',
          'primaryContents',
          'sectionListRenderer',
          'contents',
        ],
      ),
    );
    if (sections == null) return const [];

    final songs = <Song>[];
    final seen = <String>{};
    final now = DateTime.now();

    for (final section in sections) {
      final items = _asList(_readPath(section, const ['itemSectionRenderer', 'contents']));
      if (items == null) continue;
      for (final item in items) {
        final renderer = _asMap(_readPath(item, const ['videoRenderer']));
        if (renderer == null) continue;
        final videoId = _asString(renderer['videoId']);
        if (videoId == null || videoId.isEmpty) continue;
        final path = 'youtube://$videoId';
        if (!seen.add(path)) continue;

        final title = _extractText(renderer['title']) ?? '';
        if (title.isEmpty) continue;

        final author =
            _extractText(renderer['ownerText']) ??
            _extractText(renderer['longBylineText']) ??
            _extractText(renderer['shortBylineText']) ??
            'Unknown Artist';

        var durationMs = parseDurationText(_extractText(renderer['lengthText']));
        if (durationMs == 0) {
          final overlays = _asList(renderer['thumbnailOverlays']);
          if (overlays != null) {
            for (final ov in overlays) {
              final overlayText = _extractText(
                _readPath(ov, const ['thumbnailOverlayTimeStatusRenderer', 'text']),
              );
              final parsed = parseDurationText(overlayText);
              if (parsed > 0) {
                durationMs = parsed;
                break;
              }
            }
          }
        }

        final artUrl =
            _pickBestThumbnail(_asList(_readPath(renderer, const ['thumbnail', 'thumbnails']))) ??
            'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

        songs.add(
          Song(
            id: stableOnlineSongId(videoId),
            filePath: path,
            title: title,
            artist: author,
            album: 'YouTube Stream',
            durationMs: durationMs,
            albumArtPath: artUrl,
            dateAdded: now,
          ),
        );
      }
    }

    return songs;
  }

  static List<OnlinePlaylist> parseSearchPlaylistsResponse(Map<String, dynamic> root) {
    final sections = _asList(
      _readPath(
        root,
        const [
          'contents',
          'twoColumnSearchResultsRenderer',
          'primaryContents',
          'sectionListRenderer',
          'contents',
        ],
      ),
    );
    if (sections == null) return const [];

    final playlists = <OnlinePlaylist>[];
    final seen = <String>{};

    for (final section in sections) {
      final items = _asList(_readPath(section, const ['itemSectionRenderer', 'contents']));
      if (items == null) continue;
      for (final item in items) {
        final lockup = _asMap(_readPath(item, const ['lockupViewModel']));
        if (lockup != null) {
          final contentType = _asString(lockup['contentType']);
          if (contentType != 'LOCKUP_CONTENT_TYPE_PLAYLIST') continue;
          final id = _asString(lockup['contentId']);
          if (id == null || id.isEmpty || !seen.add(id)) continue;

          final title =
              _asString(
                _readPath(lockup, const [
                  'metadata',
                  'lockupMetadataViewModel',
                  'title',
                  'content',
                ]),
              ) ??
              '';
          if (title.isEmpty) continue;

          final thumbSources = _asList(
            _readPath(lockup, const [
              'contentImage',
              'collectionThumbnailViewModel',
              'primaryThumbnail',
              'thumbnailViewModel',
              'image',
              'sources',
            ]),
          );
          final thumbUrl = _pickBestThumbnail(thumbSources) ?? '';

          final overlays = _asList(
            _readPath(lockup, const [
              'contentImage',
              'collectionThumbnailViewModel',
              'primaryThumbnail',
              'thumbnailViewModel',
              'overlays',
            ]),
          );
          var videoCount = 0;
          if (overlays != null) {
            for (final ov in overlays) {
              final badgeText =
                  _asString(
                    _readPath(ov, const [
                      'thumbnailOverlayBadgeViewModel',
                      'thumbnailBadges',
                      0,
                      'thumbnailBadgeViewModel',
                      'text',
                    ]),
                  ) ??
                  _asString(
                    _readPath(ov, const [
                      'thumbnailBottomOverlayViewModel',
                      'badges',
                      0,
                      'thumbnailBadgeViewModel',
                      'text',
                    ]),
                  );
              final parsedCount = parseVideoCountText(badgeText);
              if (parsedCount > 0) {
                videoCount = parsedCount;
                break;
              }
            }
          }

          playlists.add(
            OnlinePlaylist(
              id: id,
              title: title,
              videoCount: videoCount,
              thumbnailUrl: thumbUrl,
            ),
          );
          continue;
        }

        final legacy =
            _asMap(_readPath(item, const ['playlistRenderer'])) ??
            _asMap(_readPath(item, const ['radioRenderer']));
        if (legacy != null) {
          final id = _asString(legacy['playlistId']);
          if (id == null || id.isEmpty || !seen.add(id)) continue;
          final title = _extractText(legacy['title']) ?? '';
          if (title.isEmpty) continue;
          final rawCount = legacy['videoCount'];
          final count = rawCount is int
              ? rawCount
              : parseVideoCountText(
                  rawCount?.toString() ?? _extractText(legacy['videoCountText']),
                );
          final thumbUrl =
              _pickBestThumbnail(
                _asList(_readPath(legacy, const ['thumbnails', 0, 'thumbnails'])) ??
                    _asList(_readPath(legacy, const ['thumbnail', 'thumbnails'])),
              ) ??
              '';
          playlists.add(
            OnlinePlaylist(
              id: id,
              title: title,
              videoCount: count,
              thumbnailUrl: thumbUrl,
            ),
          );
        }
      }
    }

    return playlists;
  }

  static ({List<Song> songs, String? continuationToken}) parsePlaylistBrowseResponse(
    Map<String, dynamic> root,
  ) {
    final rawItems = _extractPlaylistItems(root);
    final songs = <Song>[];
    final seen = <String>{};
    String? continuationToken;
    final now = DateTime.now();

    for (final item in rawItems) {
      final token = _extractContinuationToken(item);
      if (token != null && token.isNotEmpty) {
        continuationToken ??= token;
        continue;
      }

      final lockup = _asMap(_readPath(item, const ['lockupViewModel']));
      if (lockup != null) {
        final parsed = _parseLockupVideo(lockup, now);
        if (parsed != null && seen.add(parsed.filePath)) {
          songs.add(parsed);
        }
        continue;
      }

      final videoRenderer =
          _asMap(_readPath(item, const ['playlistVideoRenderer'])) ??
          _asMap(
            _readPath(item, const ['richItemRenderer', 'content', 'playlistVideoRenderer']),
          );
      if (videoRenderer != null) {
        final parsed = _parsePlaylistVideoRenderer(videoRenderer, now);
        if (parsed != null && seen.add(parsed.filePath)) {
          songs.add(parsed);
        }
      }
    }

    return (songs: songs, continuationToken: continuationToken);
  }

  static List<Song> parseNextPlaylistResponse(Map<String, dynamic> root) {
    final items = _asList(
      _readPath(root, const [
        'contents',
        'twoColumnWatchNextResults',
        'playlist',
        'playlist',
        'contents',
      ]),
    );
    if (items == null) return const [];

    final songs = <Song>[];
    final seen = <String>{};
    final now = DateTime.now();

    for (final item in items) {
      final renderer = _asMap(_readPath(item, const ['playlistPanelVideoRenderer']));
      if (renderer == null) continue;
      final videoId = _asString(renderer['videoId']);
      if (videoId == null || videoId.isEmpty) continue;
      final path = 'youtube://$videoId';
      if (!seen.add(path)) continue;

      final title = _extractText(renderer['title']) ?? '';
      if (title.isEmpty) continue;
      final author =
          _extractText(renderer['longBylineText']) ??
          _extractText(renderer['shortBylineText']) ??
          'Unknown Artist';
      final durationMs = parseDurationText(_extractText(renderer['lengthText']));
      final artUrl =
          _pickBestThumbnail(_asList(_readPath(renderer, const ['thumbnail', 'thumbnails']))) ??
          'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

      songs.add(
        Song(
          id: stableOnlineSongId(videoId),
          filePath: path,
          title: title,
          artist: author,
          album: 'YouTube Stream',
          durationMs: durationMs,
          albumArtPath: artUrl,
          dateAdded: now,
        ),
      );
    }

    return songs;
  }

  static InnertubePlayerResult parsePlayerResponse(Map<String, dynamic> root) {
    final status = _asString(_readPath(root, const ['playabilityStatus', 'status'])) ?? '';
    final reason = _asString(_readPath(root, const ['playabilityStatus', 'reason']));
    final isPlayable = status.toLowerCase() == 'ok';
    final isLive = _readPath(root, const ['videoDetails', 'isLive']) == true;

    final streamingData = _asMap(root['streamingData']);
    final adaptive = _asList(streamingData?['adaptiveFormats']) ?? const [];
    final audioFormats = <InnertubeAudioFormat>[];

    for (final entry in adaptive) {
      final map = _asMap(entry);
      if (map == null) continue;
      final mimeType = _asString(map['mimeType']) ?? '';
      if (!mimeType.toLowerCase().startsWith('audio/')) continue;
      final urlStr = _asString(map['url']);
      if (urlStr == null || urlStr.isEmpty) continue;
      if (map['signatureCipher'] != null || map['cipher'] != null) continue;

      final uri = Uri.tryParse(urlStr);
      if (uri == null) continue;

      final itag = map['itag'] is int ? map['itag'] as int : 0;
      final bitrate = map['bitrate'] is int
          ? map['bitrate'] as int
          : int.tryParse(map['bitrate']?.toString() ?? '') ?? 0;
      final contentLength = int.tryParse(map['contentLength']?.toString() ?? '');

      audioFormats.add(
        InnertubeAudioFormat(
          itag: itag,
          url: uri,
          mimeType: mimeType,
          bitrate: bitrate,
          contentLength: contentLength,
          isLive: isLive,
          requestHeaders: const {},
        ),
      );
    }

    final hlsRaw = _asString(streamingData?['hlsManifestUrl']);
    final hlsManifestUrl = (hlsRaw != null && hlsRaw.isNotEmpty) ? Uri.tryParse(hlsRaw) : null;

    return InnertubePlayerResult(
      isPlayable: isPlayable,
      status: status,
      reason: reason,
      audioFormats: audioFormats,
      hlsManifestUrl: hlsManifestUrl,
      isLive: isLive,
    );
  }

  // ── Private extraction helpers ─────────────────────────────────────────────

  static List<dynamic> _extractPlaylistItems(Map<String, dynamic> root) {
    final actions =
        _asList(root['onResponseReceivedActions']) ?? _asList(root['onResponseReceivedCommands']);
    if (actions != null) {
      for (final action in actions) {
        final items =
            _asList(_readPath(action, const ['appendContinuationItemsAction', 'continuationItems'])) ??
            _asList(_readPath(action, const ['reloadContinuationItemsCommand', 'continuationItems']));
        if (items != null) return items;
      }
    }

    // WEB twoColumnBrowseResultsRenderer
    final webTabs = _asList(
      _readPath(root, const ['contents', 'twoColumnBrowseResultsRenderer', 'tabs']),
    );
    if (webTabs != null) {
      final collected = <dynamic>[];
      for (final tab in webTabs) {
        final sections = _asList(
          _readPath(tab, const ['tabRenderer', 'content', 'sectionListRenderer', 'contents']),
        );
        if (sections == null) continue;
        for (final section in sections) {
          final itemSectionContents = _asList(
            _readPath(section, const ['itemSectionRenderer', 'contents']),
          );
          if (itemSectionContents != null) {
            for (final entry in itemSectionContents) {
              final nestedList = _asList(
                _readPath(entry, const ['playlistVideoListRenderer', 'contents']),
              );
              if (nestedList != null) {
                collected.addAll(nestedList);
              } else {
                collected.add(entry);
              }
            }
          }
          final directPlaylist = _asList(
            _readPath(section, const ['playlistVideoListRenderer', 'contents']),
          );
          if (directPlaylist != null) {
            collected.addAll(directPlaylist);
          }
        }
      }
      if (collected.isNotEmpty) return collected;
    }

    // ANDROID singleColumnBrowseResultsRenderer
    final mobileTabs = _asList(
      _readPath(root, const ['contents', 'singleColumnBrowseResultsRenderer', 'tabs']),
    );
    if (mobileTabs != null) {
      for (final tab in mobileTabs) {
        final sections = _asList(
          _readPath(tab, const ['tabRenderer', 'content', 'sectionListRenderer', 'contents']),
        );
        if (sections == null) continue;
        for (final section in sections) {
          final directPlaylist = _asList(
            _readPath(section, const ['playlistVideoListRenderer', 'contents']),
          );
          if (directPlaylist != null && directPlaylist.isNotEmpty) return directPlaylist;
          final itemContents = _asList(
            _readPath(section, const ['itemSectionRenderer', 'contents']),
          );
          if (itemContents != null && itemContents.isNotEmpty) return itemContents;
        }
      }
    }

    return const [];
  }

  static Song? _parseLockupVideo(Map<String, dynamic> lockup, DateTime now) {
    final contentType = _asString(lockup['contentType']);
    final contentId = _asString(lockup['contentId']);
    if (contentType != null &&
        contentType != 'LOCKUP_CONTENT_TYPE_VIDEO' &&
        contentType.isNotEmpty) {
      return null;
    }
    final videoId =
        (contentId != null && contentId.isNotEmpty)
            ? contentId
            : _asString(
              _readPath(lockup, const [
                'rendererContext',
                'commandContext',
                'onTap',
                'innertubeCommand',
                'watchEndpoint',
                'videoId',
              ]),
            );
    if (videoId == null || videoId.isEmpty) return null;

    final title =
        _asString(
          _readPath(lockup, const ['metadata', 'lockupMetadataViewModel', 'title', 'content']),
        ) ??
        '';
    if (title.isEmpty) return null;

    final author =
        _asString(
          _readPath(lockup, const [
            'metadata',
            'lockupMetadataViewModel',
            'metadata',
            'contentMetadataViewModel',
            'metadataRows',
            0,
            'metadataParts',
            0,
            'text',
            'content',
          ]),
        ) ??
        'Unknown Artist';

    var durationMs = 0;
    final overlays = _asList(_readPath(lockup, const ['contentImage', 'thumbnailViewModel', 'overlays']));
    if (overlays != null) {
      for (final ov in overlays) {
        final badges = _asList(_readPath(ov, const ['thumbnailBottomOverlayViewModel', 'badges']));
        if (badges == null) continue;
        for (final badge in badges) {
          final text = _asString(_readPath(badge, const ['thumbnailBadgeViewModel', 'text']));
          final parsed = parseDurationText(text);
          if (parsed > 0) {
            durationMs = parsed;
            break;
          }
        }
        if (durationMs > 0) break;
      }
    }

    final artUrl =
        _pickBestThumbnail(
          _asList(
            _readPath(lockup, const ['contentImage', 'thumbnailViewModel', 'image', 'sources']),
          ),
        ) ??
        'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

    return Song(
      id: stableOnlineSongId(videoId),
      filePath: 'youtube://$videoId',
      title: title,
      artist: author,
      album: 'YouTube Stream',
      durationMs: durationMs,
      albumArtPath: artUrl,
      dateAdded: now,
    );
  }

  static Song? _parsePlaylistVideoRenderer(Map<String, dynamic> renderer, DateTime now) {
    final videoId = _asString(renderer['videoId']);
    if (videoId == null || videoId.isEmpty) return null;

    final title = _extractText(renderer['title']) ?? '';
    if (title.isEmpty) return null;

    final author =
        _extractText(renderer['shortBylineText']) ??
        _extractText(renderer['ownerText']) ??
        'Unknown Artist';

    final lenSec = int.tryParse(_asString(renderer['lengthSeconds']) ?? '');
    final durationMs =
        lenSec != null && lenSec > 0
            ? lenSec * 1000
            : parseDurationText(_extractText(renderer['lengthText']));

    final artUrl =
        _pickBestThumbnail(_asList(_readPath(renderer, const ['thumbnail', 'thumbnails']))) ??
        'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

    return Song(
      id: stableOnlineSongId(videoId),
      filePath: 'youtube://$videoId',
      title: title,
      artist: author,
      album: 'YouTube Stream',
      durationMs: durationMs,
      albumArtPath: artUrl,
      dateAdded: now,
    );
  }

  static String? _extractContinuationToken(dynamic item) {
    final renderer = _asMap(_readPath(item, const ['continuationItemRenderer']));
    if (renderer != null) {
      final endpoint = _asMap(renderer['continuationEndpoint']);
      final direct = _asString(_readPath(endpoint, const ['continuationCommand', 'token']));
      if (direct != null && direct.isNotEmpty) return direct;
      final commands = _asList(_readPath(endpoint, const ['commandExecutorCommand', 'commands']));
      if (commands != null) {
        for (final cmd in commands) {
          final tok = _asString(_readPath(cmd, const ['continuationCommand', 'token']));
          if (tok != null && tok.isNotEmpty) return tok;
        }
      }
    }

    final viewModel = _asMap(_readPath(item, const ['continuationItemViewModel']));
    if (viewModel != null) {
      final direct = _asString(
        _readPath(viewModel, const [
          'continuationCommand',
          'innertubeCommand',
          'continuationCommand',
          'token',
        ]),
      );
      if (direct != null && direct.isNotEmpty) return direct;
      final alt = _asString(_readPath(viewModel, const ['continuationCommand', 'token']));
      if (alt != null && alt.isNotEmpty) return alt;
      final endpoint = _asMap(viewModel['continuationEndpoint']);
      final epToken = _asString(_readPath(endpoint, const ['continuationCommand', 'token']));
      if (epToken != null && epToken.isNotEmpty) return epToken;
    }

    return null;
  }

  static dynamic _readPath(dynamic root, List<Object> path) {
    dynamic current = root;
    for (final segment in path) {
      if (segment is String && current is Map) {
        current = current[segment];
      } else if (segment is int && current is List) {
        if (segment < 0 || segment >= current.length) return null;
        current = current[segment];
      } else {
        return null;
      }
    }
    return current;
  }

  static Map<String, dynamic>? _asMap(dynamic value) =>
      value is Map<String, dynamic>
          ? value
          : (value is Map ? Map<String, dynamic>.from(value) : null);

  static List<dynamic>? _asList(dynamic value) => value is List ? value : null;

  static String? _asString(dynamic value) => value is String ? value : null;

  static String? _extractText(dynamic node) {
    if (node is String) return node.isNotEmpty ? node : null;
    if (node is! Map) return null;
    final simple = node['simpleText'];
    if (simple is String && simple.isNotEmpty) return simple;
    final content = node['content'];
    if (content is String && content.isNotEmpty) return content;
    final runs = node['runs'];
    if (runs is List && runs.isNotEmpty) {
      final buffer = StringBuffer();
      for (final run in runs) {
        if (run is Map && run['text'] is String) {
          buffer.write(run['text'] as String);
        }
      }
      final joined = buffer.toString().trim();
      if (joined.isNotEmpty) return joined;
    }
    return null;
  }

  static String? _pickBestThumbnail(List<dynamic>? thumbnails) {
    if (thumbnails == null || thumbnails.isEmpty) return null;
    String? bestUrl;
    var bestWidth = -1;
    for (final entry in thumbnails) {
      final map = _asMap(entry);
      if (map == null) continue;
      final url = _asString(map['url']);
      if (url == null || url.isEmpty) continue;
      final width = map['width'] is int ? map['width'] as int : 0;
      if (width >= bestWidth) {
        bestWidth = width;
        bestUrl = url.startsWith('//') ? 'https:$url' : url;
      }
    }
    return bestUrl;
  }

  // ── Default dart:io transport ──────────────────────────────────────────────

  static Future<InnertubeHttpResponse> _defaultRequest(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    String? body,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = switch (method.toUpperCase()) {
        'POST' => await client.postUrl(uri),
        'HEAD' => await client.headUrl(uri),
        _ => await client.getUrl(uri),
      };
      headers.forEach((k, v) => request.headers.set(k, v));
      if (body != null) {
        final bytes = utf8.encode(body);
        request.contentLength = bytes.length;
        request.add(bytes);
      }
      final response = await request.close().timeout(const Duration(seconds: 15));
      final text = await response.transform(utf8.decoder).join().timeout(
        const Duration(seconds: 15),
      );
      final respHeaders = <String, String>{};
      response.headers.forEach((k, vals) {
        if (vals.isNotEmpty) respHeaders[k.toLowerCase()] = vals.join(',');
      });
      return InnertubeHttpResponse(
        statusCode: response.statusCode,
        body: text,
        headers: respHeaders,
      );
    } finally {
      client.close(force: true);
    }
  }

  static Future<bool> _defaultProbeAudio(Uri url, Map<String, String> headers) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(url);
      headers.forEach((k, v) => req.headers.set(k, v));
      req.headers.set('Range', 'bytes=0-1');
      final res = await req.close().timeout(const Duration(seconds: 8));
      final ok = res.statusCode == 200 || res.statusCode == 206;
      unawaited(res.drain<void>().catchError((_) {}));
      return ok;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}
