import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:reimix/data/datasources/remote/youtube_innertube_client.dart';

void main() {
  group('YoutubeInnertubeClient helpers', () {
    test('stableOnlineSongId is deterministic and strictly negative', () {
      final a = YoutubeInnertubeClient.stableOnlineSongId('60ItHLz5WEA');
      final b = YoutubeInnertubeClient.stableOnlineSongId('60ItHLz5WEA');
      final c = YoutubeInnertubeClient.stableOnlineSongId('dQw4w9WgXcQ');

      expect(a, equals(b));
      expect(a, lessThan(0));
      expect(c, lessThan(0));
      expect(a, isNot(equals(c)));
    });

    test('parseDurationText handles mm:ss, h:mm:ss, and LIVE', () {
      expect(YoutubeInnertubeClient.parseDurationText('3:33'), 213000);
      expect(YoutubeInnertubeClient.parseDurationText('1:04:15'), 3855000);
      expect(YoutubeInnertubeClient.parseDurationText('LIVE'), 0);
      expect(YoutubeInnertubeClient.parseDurationText(null), 0);
      expect(YoutubeInnertubeClient.parseDurationText(''), 0);
    });

    test('parseVideoCountText strips non-digit characters', () {
      expect(YoutubeInnertubeClient.parseVideoCountText('18 videos'), 18);
      expect(YoutubeInnertubeClient.parseVideoCountText('4,749 videos'), 4749);
      expect(YoutubeInnertubeClient.parseVideoCountText('Mix'), 0);
      expect(YoutubeInnertubeClient.parseVideoCountText(null), 0);
    });
  });

  group('YoutubeInnertubeClient JSON parsers', () {
    test('parseSearchSongsResponse handles regular and live stream videos safely', () {
      final payload = {
        'contents': {
          'twoColumnSearchResultsRenderer': {
            'primaryContents': {
              'sectionListRenderer': {
                'contents': [
                  {
                    'itemSectionRenderer': {
                      'contents': [
                        {
                          'videoRenderer': {
                            'videoId': 'vidRegular1',
                            'title': {
                              'runs': [
                                {'text': 'Regular Song'},
                              ],
                            },
                            'ownerText': {
                              'runs': [
                                {'text': 'Artist One'},
                              ],
                            },
                            'lengthText': {'simpleText': '3:45'},
                            'thumbnail': {
                              'thumbnails': [
                                {'url': 'https://img.test/low.jpg', 'width': 168, 'height': 94},
                                {'url': 'https://img.test/high.jpg', 'width': 720, 'height': 404},
                              ],
                            },
                          },
                        },
                        {
                          // Live stream shape that crashed youtube_explode_dart 3.1.0
                          'videoRenderer': {
                            'videoId': 'vidLive0001',
                            'title': {'simpleText': 'Lofi Radio 24/7'},
                            'ownerText': {
                              'runs': [
                                {'text': 'Lofi Girl'},
                              ],
                            },
                            'viewCountText': {
                              'runs': [
                                {'text': '18,234'},
                                {'text': ' watching'},
                              ],
                            },
                            'thumbnail': {
                              'thumbnails': [
                                {'url': 'https://img.test/live.jpg', 'width': 480, 'height': 360},
                              ],
                            },
                          },
                        },
                      ],
                    },
                  },
                ],
              },
            },
          },
        },
      };

      final songs = YoutubeInnertubeClient.parseSearchSongsResponse(payload);
      expect(songs, hasLength(2));
      expect(songs[0].filePath, 'youtube://vidRegular1');
      expect(songs[0].title, 'Regular Song');
      expect(songs[0].artist, 'Artist One');
      expect(songs[0].durationMs, 225000);
      expect(songs[0].albumArtPath, 'https://img.test/high.jpg');
      expect(songs[0].id, YoutubeInnertubeClient.stableOnlineSongId('vidRegular1'));

      expect(songs[1].filePath, 'youtube://vidLive0001');
      expect(songs[1].durationMs, 0);
      expect(songs[1].artist, 'Lofi Girl');
    });

    test('parseSearchPlaylistsResponse parses lockupViewModel and legacy playlistRenderer', () {
      final payload = {
        'contents': {
          'twoColumnSearchResultsRenderer': {
            'primaryContents': {
              'sectionListRenderer': {
                'contents': [
                  {
                    'itemSectionRenderer': {
                      'contents': [
                        {
                          'lockupViewModel': {
                            'contentId': 'PLlockup1',
                            'contentType': 'LOCKUP_CONTENT_TYPE_PLAYLIST',
                            'contentImage': {
                              'collectionThumbnailViewModel': {
                                'primaryThumbnail': {
                                  'thumbnailViewModel': {
                                    'image': {
                                      'sources': [
                                        {
                                          'url': 'https://img.test/pl_360.jpg',
                                          'width': 360,
                                          'height': 202,
                                        },
                                        {
                                          'url': 'https://img.test/pl_720.jpg',
                                          'width': 720,
                                          'height': 404,
                                        },
                                      ],
                                    },
                                    'overlays': [
                                      {
                                        'thumbnailOverlayBadgeViewModel': {
                                          'thumbnailBadges': [
                                            {
                                              'thumbnailBadgeViewModel': {'text': '18 videos'},
                                            },
                                          ],
                                        },
                                      },
                                    ],
                                  },
                                },
                              },
                            },
                            'metadata': {
                              'lockupMetadataViewModel': {
                                'title': {'content': 'Upbeat Lofi Study'},
                              },
                            },
                          },
                        },
                        {
                          'playlistRenderer': {
                            'playlistId': 'PLlegacy2',
                            'title': {'simpleText': 'Classic Jazz Cafe'},
                            'videoCount': '42',
                            'thumbnails': [
                              {
                                'thumbnails': [
                                  {'url': 'https://img.test/leg.jpg', 'width': 480, 'height': 360},
                                ],
                              },
                            ],
                          },
                        },
                      ],
                    },
                  },
                ],
              },
            },
          },
        },
      };

      final playlists = YoutubeInnertubeClient.parseSearchPlaylistsResponse(payload);
      expect(playlists, hasLength(2));
      expect(playlists[0].id, 'PLlockup1');
      expect(playlists[0].title, 'Upbeat Lofi Study');
      expect(playlists[0].videoCount, 18);
      expect(playlists[0].thumbnailUrl, 'https://img.test/pl_720.jpg');
      expect(playlists[1].id, 'PLlegacy2');
      expect(playlists[1].videoCount, 42);
    });

    test('parsePlaylistBrowseResponse parses WEB lockupViewModel and continuation token', () {
      final payload = {
        'contents': {
          'twoColumnBrowseResultsRenderer': {
            'tabs': [
              {
                'tabRenderer': {
                  'content': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          'itemSectionRenderer': {
                            'contents': [
                              {
                                'lockupViewModel': {
                                  'contentId': 'LFVyw7QEYkA',
                                  'contentType': 'LOCKUP_CONTENT_TYPE_VIDEO',
                                  'contentImage': {
                                    'thumbnailViewModel': {
                                      'image': {
                                        'sources': [
                                          {
                                            'url': 'https://i.ytimg.com/vi/LFVyw7QEYkA/sm.jpg',
                                            'width': 168,
                                            'height': 94,
                                          },
                                          {
                                            'url': 'https://i.ytimg.com/vi/LFVyw7QEYkA/lg.jpg',
                                            'width': 336,
                                            'height': 188,
                                          },
                                        ],
                                      },
                                      'overlays': [
                                        {
                                          'thumbnailBottomOverlayViewModel': {
                                            'badges': [
                                              {
                                                'thumbnailBadgeViewModel': {'text': '1:04:15'},
                                              },
                                            ],
                                          },
                                        },
                                      ],
                                    },
                                  },
                                  'metadata': {
                                    'lockupMetadataViewModel': {
                                      'title': {'content': 'Funk Hop Beats'},
                                      'metadata': {
                                        'contentMetadataViewModel': {
                                          'metadataRows': [
                                            {
                                              'metadataParts': [
                                                {
                                                  'text': {'content': 'Comic Cat Chill'},
                                                },
                                              ],
                                            },
                                          ],
                                        },
                                      },
                                    },
                                  },
                                },
                              },
                              {
                                'continuationItemViewModel': {
                                  'continuationCommand': {
                                    'token': 'CONT_TOKEN_1',
                                  },
                                },
                              },
                            ],
                          },
                        },
                      ],
                    },
                  },
                },
              },
            ],
          },
        },
      };

      final parsed = YoutubeInnertubeClient.parsePlaylistBrowseResponse(payload);
      expect(parsed.songs, hasLength(1));
      expect(parsed.songs.first.filePath, 'youtube://LFVyw7QEYkA');
      expect(parsed.songs.first.title, 'Funk Hop Beats');
      expect(parsed.songs.first.artist, 'Comic Cat Chill');
      expect(parsed.songs.first.durationMs, 3855000);
      expect(parsed.songs.first.albumArtPath, 'https://i.ytimg.com/vi/LFVyw7QEYkA/lg.jpg');
      expect(parsed.continuationToken, 'CONT_TOKEN_1');
    });

    test('getPlaylistVideos paginates WEB continuation and respects maxItems', () async {
      final client = YoutubeInnertubeClient(
        requester: (method, uri, {headers = const {}, body}) async {
          final decoded = jsonDecode(body!) as Map<String, dynamic>;
          if (decoded['browseId'] == 'VLPLpaged') {
            return InnertubeHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'contents': {
                  'twoColumnBrowseResultsRenderer': {
                    'tabs': [
                      {
                        'tabRenderer': {
                          'content': {
                            'sectionListRenderer': {
                              'contents': [
                                {
                                  'itemSectionRenderer': {
                                    'contents': [
                                      _androidVideoItem('p1', 'Track 1'),
                                      _androidVideoItem('p2', 'Track 2'),
                                      {
                                        'continuationItemRenderer': {
                                          'continuationEndpoint': {
                                            'continuationCommand': {'token': 'PAGE_2'},
                                          },
                                        },
                                      },
                                    ],
                                  },
                                },
                              ],
                            },
                          },
                        },
                      },
                    ],
                  },
                },
              }),
            );
          }
          if (decoded['continuation'] == 'PAGE_2') {
            return InnertubeHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'onResponseReceivedActions': [
                  {
                    'appendContinuationItemsAction': {
                      'continuationItems': [
                        _androidVideoItem('p3', 'Track 3'),
                        _androidVideoItem('p4', 'Track 4'),
                      ],
                    },
                  },
                ],
              }),
            );
          }
          return const InnertubeHttpResponse(statusCode: 404, body: '{}');
        },
      );

      final songs = await client.getPlaylistVideos('PLpaged', maxItems: 3);
      expect(songs.map((s) => s.title).toList(), ['Track 1', 'Track 2', 'Track 3']);
    });

    test('getPlaylistVideos falls back WEB -> ANDROID -> next Mix endpoint', () async {
      final calls = <String>[];
      final client = YoutubeInnertubeClient(
        requester: (method, uri, {headers = const {}, body}) async {
          final decoded = jsonDecode(body!) as Map<String, dynamic>;
          final clientName = decoded['context']?['client']?['clientName'] as String?;
          calls.add('${uri.path}:$clientName');

          if (uri.path.endsWith('/browse') && clientName == 'WEB') {
            return const InnertubeHttpResponse(statusCode: 200, body: '{}');
          }
          if (uri.path.endsWith('/browse') && clientName == 'ANDROID') {
            return const InnertubeHttpResponse(statusCode: 200, body: '{}');
          }
          if (uri.path.endsWith('/next')) {
            return InnertubeHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'contents': {
                  'twoColumnWatchNextResults': {
                    'playlist': {
                      'playlist': {
                        'contents': [
                          {
                            'playlistPanelVideoRenderer': {
                              'videoId': 'mixTrack1',
                              'title': {'simpleText': 'Mix Song 1'},
                              'shortBylineText': {
                                'runs': [
                                  {'text': 'DJ Mix'},
                                ],
                              },
                              'lengthText': {'simpleText': '2:50'},
                            },
                          },
                        ],
                      },
                    },
                  },
                },
              }),
            );
          }
          return const InnertubeHttpResponse(statusCode: 404, body: '{}');
        },
      );

      final songs = await client.getPlaylistVideos('RDmix123');
      expect(calls, [
        '/youtubei/v1/browse:WEB',
        '/youtubei/v1/browse:ANDROID',
        '/youtubei/v1/next:WEB',
      ]);
      expect(songs, hasLength(1));
      expect(songs.first.title, 'Mix Song 1');
      expect(songs.first.durationMs, 170000);
    });

    test('resolvePlayerStreams falls back on LOGIN_REQUIRED and skips unreachable 403 URLs', () async {
      final requestedClients = <String>[];
      final probedUrls = <String>[];

      final client = YoutubeInnertubeClient(
        requester: (method, uri, {headers = const {}, body}) async {
          if (uri.path.endsWith('/sw.js_data')) {
            return const InnertubeHttpResponse(statusCode: 404, body: '');
          }
          final decoded = jsonDecode(body!) as Map<String, dynamic>;
          final clientName = decoded['context']['client']['clientName'] as String;
          requestedClients.add(clientName);

          if (clientName == 'ANDROID') {
            return InnertubeHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'playabilityStatus': {
                  'status': 'LOGIN_REQUIRED',
                  'reason': 'Sign in to confirm you are not a bot',
                },
              }),
            );
          }
          if (clientName == 'IOS') {
            return InnertubeHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'playabilityStatus': {'status': 'OK'},
                'streamingData': {
                  'adaptiveFormats': [
                    {
                      'itag': 140,
                      'url': 'https://cdn.example/forbidden.m4a',
                      'mimeType': 'audio/mp4; codecs="mp4a.40.2"',
                      'bitrate': 128000,
                      'contentLength': '12345',
                    },
                  ],
                },
              }),
            );
          }
          if (clientName == 'ANDROID_VR') {
            return InnertubeHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'playabilityStatus': {'status': 'OK'},
                'streamingData': {
                  'adaptiveFormats': [
                    {
                      'itag': 140,
                      'url': 'https://cdn.example/ok.m4a',
                      'mimeType': 'audio/mp4; codecs="mp4a.40.2"',
                      'bitrate': 129000,
                      'contentLength': '54321',
                    },
                  ],
                },
              }),
            );
          }
          return const InnertubeHttpResponse(statusCode: 500, body: '{}');
        },
        probeAudio: (url, headers) async {
          probedUrls.add(url.toString());
          return url.toString().contains('ok.m4a');
        },
      );

      final result = await client.resolvePlayerStreams('vid123');
      expect(result.isPlayable, isTrue);
      expect(result.audioFormats.single.url.toString(), 'https://cdn.example/ok.m4a');
      expect(requestedClients, ['ANDROID', 'IOS', 'ANDROID_VR']);
      expect(probedUrls, [
        'https://cdn.example/forbidden.m4a',
        'https://cdn.example/ok.m4a',
      ]);
    });
  });
}

Map<String, dynamic> _androidVideoItem(String id, String title) => {
  'playlistVideoRenderer': {
    'videoId': id,
    'title': {
      'runs': [
        {'text': title},
      ],
    },
    'shortBylineText': {
      'runs': [
        {'text': 'Channel'},
      ],
    },
    'lengthSeconds': '180',
    'thumbnail': {
      'thumbnails': [
        {'url': 'https://i.ytimg.com/vi/$id/hqdefault.jpg', 'width': 480, 'height': 360},
      ],
    },
  },
};
