import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/innertube/player_adapter.dart';
import 'package:ytmusic_client/core/innertube/radio_adapter.dart';
import 'package:ytmusic_client/core/innertube/search_adapter.dart';
import 'package:ytmusic_client/core/links/external_music_models.dart';
import 'package:ytmusic_client/core/links/external_music_service.dart';
import 'package:ytmusic_client/core/links/link_parser.dart';
import 'package:ytmusic_client/core/links/link_resolver.dart';
import 'package:ytmusic_client/state/library_state.dart';
import 'package:ytmusic_client/state/playlist_import_state.dart';
import 'package:ytmusic_client/state/settings_state.dart';

const _kJsonUtf8Headers = {'content-type': 'application/json; charset=utf-8'};

http.Response _jsonResponse(Object payload, [int statusCode = 200]) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(payload)),
      statusCode,
      headers: _kJsonUtf8Headers,
    );

String _spotifyEmbedHtml(Map<String, dynamic> entity) {
  final payload = jsonEncode({
    'props': {
      'pageProps': {
        'state': {
          'data': {'entity': entity},
        },
      },
    },
  });
  return '<html><head></head><body>'
      '<script id="__NEXT_DATA__" type="application/json">$payload</script>'
      '</body></html>';
}

String _applePlaylistHtml({
  required String title,
  required String coverTemplate,
  required List<Map<String, dynamic>> tracks,
}) {
  final payload = jsonEncode({
    'data': [
      {
        'data': {
          'sections': [
            {
              'id': 'playlist-detail-header-section - pl.test',
              'itemKind': 'containerDetailHeaderLockup',
              'items': [
                {
                  'title': title,
                  'subtitleLinks': [
                    {'title': 'Apple Music Curator'},
                  ],
                  'artwork': {
                    'dictionary': {'url': coverTemplate},
                  },
                },
              ],
            },
            {
              'id': 'track-list - pl.test',
              'itemKind': 'trackLockup',
              'items': tracks,
            },
          ],
        },
      },
    ],
  });
  return '<html><body>'
      '<script type="application/json" id="serialized-server-data">$payload</script>'
      '</body></html>';
}

Map<String, dynamic> _ytmSearchSongResponse({
  required String videoId,
  required String title,
  required String artist,
  String duration = '3:33',
}) {
  return {
    'contents': {
      'tabbedSearchResultsRenderer': {
        'tabs': [
          {
            'tabRenderer': {
              'content': {
                'sectionListRenderer': {
                  'contents': [
                    {
                      'musicShelfRenderer': {
                        'title': {
                          'runs': [
                            {'text': 'Songs'},
                          ],
                        },
                        'contents': [
                          {
                            'musicResponsiveListItemRenderer': {
                              'playlistItemData': {'videoId': videoId},
                              'flexColumns': [
                                {
                                  'musicResponsiveListItemFlexColumnRenderer': {
                                    'text': {
                                      'runs': [
                                        {
                                          'text': title,
                                          'navigationEndpoint': {
                                            'watchEndpoint': {
                                              'videoId': videoId,
                                              'watchEndpointMusicSupportedConfigs':
                                                  {
                                                    'watchEndpointMusicConfig':
                                                        {
                                                          'musicVideoType': 'MUSIC_VIDEO_TYPE_ATV',
                                                        },
                                                  },
                                            },
                                          },
                                        },
                                      ],
                                    },
                                  },
                                },
                                {
                                  'musicResponsiveListItemFlexColumnRenderer': {
                                    'text': {
                                      'runs': [
                                        {'text': 'Song'},
                                        {'text': ' • '},
                                        {'text': artist},
                                        {'text': ' • '},
                                        {'text': duration},
                                      ],
                                    },
                                  },
                                },
                              ],
                              'thumbnail': {
                                'musicThumbnailRenderer': {
                                  'thumbnail': {
                                    'thumbnails': [
                                      {
                                        'url':
                                            'https://lh3.googleusercontent.com/$videoId',
                                        'width': 226,
                                        'height': 226,
                                      },
                                    ],
                                  },
                                },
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
}

Map<String, dynamic> _ytmSearchEntityResponse({
  required String browseId,
  required String title,
  required String pageType,
  String subtitle = '',
}) {
  return {
    'contents': {
      'tabbedSearchResultsRenderer': {
        'tabs': [
          {
            'tabRenderer': {
              'content': {
                'sectionListRenderer': {
                  'contents': [
                    {
                      'musicCardShelfRenderer': {
                        'title': {
                          'runs': [
                            {
                              'text': title,
                              'navigationEndpoint': {
                                'browseEndpoint': {
                                  'browseId': browseId,
                                  'browseEndpointContextSupportedConfigs': {
                                    'browseEndpointContextMusicConfig': {
                                      'pageType': pageType,
                                    },
                                  },
                                },
                              },
                            },
                          ],
                        },
                        'subtitle': {
                          'runs': [
                            {'text': subtitle},
                          ],
                        },
                        'thumbnail': {
                          'musicThumbnailRenderer': {
                            'thumbnail': {
                              'thumbnails': [
                                {
                                  'url':
                                      'https://lh3.googleusercontent.com/$browseId',
                                  'width': 544,
                                  'height': 544,
                                },
                              ],
                            },
                          },
                        },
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
}

void main() {
  group('LinkParser Spotify & Apple Music', () {
    test('parses Spotify track, album, artist, playlist, URI, and short links', () {
      final track = LinkParser.parse(
        'https://open.spotify.com/intl-tr/track/4cOdK2wGLETKBW3PvgPWqT?si=abc',
      );
      expect(track.isSupported, isTrue);
      expect(track.isExternal, isTrue);
      expect(track.provider, LinkSourceProvider.spotify);
      expect(track.kind, ParsedLinkKind.track);
      expect(track.externalId, '4cOdK2wGLETKBW3PvgPWqT');

      final uriTrack = LinkParser.parse('spotify:track:4cOdK2wGLETKBW3PvgPWqT');
      expect(uriTrack.kind, ParsedLinkKind.track);
      expect(uriTrack.provider, LinkSourceProvider.spotify);
      expect(uriTrack.externalId, '4cOdK2wGLETKBW3PvgPWqT');

      final album = LinkParser.parse(
        'open.spotify.com/album/4aawyAB9vmqN3uQ7FjRGTy',
      );
      expect(album.kind, ParsedLinkKind.album);
      expect(album.provider, LinkSourceProvider.spotify);

      final artist = LinkParser.parse(
        'https://open.spotify.com/artist/0OdUWJ0sBjDrqHygGUXeCF',
      );
      expect(artist.kind, ParsedLinkKind.artist);
      expect(artist.externalId, '0OdUWJ0sBjDrqHygGUXeCF');

      final legacyPlaylist = LinkParser.parse(
        'https://open.spotify.com/user/spotify/playlist/37i9dQZF1DXcBWIGoYBM5M',
      );
      expect(legacyPlaylist.kind, ParsedLinkKind.playlist);
      expect(legacyPlaylist.playlistId, '37i9dQZF1DXcBWIGoYBM5M');

      final shortLink = LinkParser.parse('https://spotify.link/abc123XYZ');
      expect(shortLink.kind, ParsedLinkKind.shortLink);
      expect(shortLink.provider, LinkSourceProvider.spotify);
    });

    test('parses Apple Music song, album?i=, album, artist, playlist, and rejects private library', () {
      final albumTrack = LinkParser.parse(
        'https://music.apple.com/tr/album/never-gonna-give-you-up/1558533900?i=1558534271',
      );
      expect(albumTrack.provider, LinkSourceProvider.appleMusic);
      expect(albumTrack.kind, ParsedLinkKind.track);
      expect(albumTrack.externalId, '1558534271');
      expect(albumTrack.countryCode, 'tr');

      final song = LinkParser.parse(
        'https://music.apple.com/us/song/blinding-lights/1488408568',
      );
      expect(song.kind, ParsedLinkKind.track);
      expect(song.externalId, '1488408568');

      final album = LinkParser.parse(
        'https://music.apple.com/us/album/in-between-dreams/1440857781',
      );
      expect(album.kind, ParsedLinkKind.album);
      expect(album.externalId, '1440857781');

      final artist = LinkParser.parse(
        'https://music.apple.com/us/artist/rick-astley/669771',
      );
      expect(artist.kind, ParsedLinkKind.artist);
      expect(artist.externalId, '669771');

      final playlist = LinkParser.parse(
        'https://music.apple.com/us/playlist/todays-hits/pl.f4d106fed2bd41149aaacabb233eb5eb',
      );
      expect(playlist.kind, ParsedLinkKind.playlist);
      expect(playlist.externalId, 'pl.f4d106fed2bd41149aaacabb233eb5eb');

      final userPlaylist = LinkParser.parse(
        'https://music.apple.com/tr/playlist/my-vibes/pl.u-aZb0kX9t123456',
      );
      expect(userPlaylist.kind, ParsedLinkKind.playlist);
      expect(userPlaylist.externalId, 'pl.u-aZb0kX9t123456');

      final shortApple = LinkParser.parse('https://apple.co/3xyz987');
      expect(shortApple.kind, ParsedLinkKind.shortLink);
      expect(shortApple.provider, LinkSourceProvider.appleMusic);

      final privateLibrary = LinkParser.parse(
        'https://music.apple.com/library/playlist/p.12345',
      );
      expect(privateLibrary.isSupported, isFalse);
      expect(privateLibrary.errorReason, contains('public'));
    });

    test('looksLikeSupportedLink detects external URLs and spotify URIs without false positives', () {
      expect(
        LinkParser.looksLikeSupportedLink('spotify:track:abc1234567'),
        isTrue,
      );
      expect(
        LinkParser.looksLikeSupportedLink('open.spotify.com/playlist/abc'),
        isTrue,
      );
      expect(
        LinkParser.looksLikeSupportedLink('music.apple.com/tr/album/123'),
        isTrue,
      );
      expect(
        LinkParser.looksLikeSupportedLink('Radiohead Weird Fishes'),
        isFalse,
      );
    });
  });

  group('ExternalMusicService metadata & matching', () {
    test(
      'extracts Spotify playlist with NBSP artists and highest-res cover',
      () async {
        final client = MockClient((req) async {
          expect(
            req.url.toString(),
            'https://open.spotify.com/embed/playlist/37i9dQZF1DXcBWIGoYBM5M',
          );
          return http.Response(
            _spotifyEmbedHtml({
              'type': 'playlist',
              'name': 'Late Night Drive',
              'subtitle': 'Sona User',
              'visualIdentity': {
                'image': [
                  {'url': 'https://i.scdn.co/small.jpg', 'maxWidth': 64},
                  {'url': 'https://i.scdn.co/large.jpg', 'maxWidth': 640},
                ],
              },
              'trackList': [
                {
                  'title': 'Nightcall',
                  'subtitle': 'Kavinsky,\u00A0Lovefoxxx',
                  'duration': 258000,
                },
                {
                  'title': 'Blinding Lights',
                  'subtitle': 'The Weeknd',
                  'duration': 200040,
                },
              ],
            }),
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        });

        final service = ExternalMusicService(httpClient: client);
        final pl = await service.fetchPlaylistFromUrl(
          'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M',
        );

        expect(pl.provider, LinkSourceProvider.spotify);
        expect(pl.title, 'Late Night Drive');
        expect(pl.owner, 'Sona User');
        expect(pl.coverUrl, 'https://i.scdn.co/large.jpg');
        expect(pl.tracks, hasLength(2));
        expect(pl.tracks[0].title, 'Nightcall');
        expect(pl.tracks[0].artists, ['Kavinsky', 'Lovefoxxx']);
        expect(pl.tracks[0].duration, const Duration(milliseconds: 258000));
      },
    );

    test('extracts Apple Music playlist from serialized-server-data and upgrades cover template', () async {
      final client = MockClient((req) async {
        return http.Response.bytes(
          utf8.encode(
            _applePlaylistHtml(
              title: 'Türkçe Indie Seçkisi',
              coverTemplate: 'https://is1-ssl.mzstatic.com/image/thumb/cover.jpg/{w}x{h}bb.{f}',
              tracks: [
                {
                  'title': 'Fırtınayt',
                  'artistName': 'Büyük Ev Ablukada',
                  'duration': 215000,
                },
                {
                  'title': 'Güneş',
                  'artistName': 'Yüzyüzeyken Konuşuruz',
                  'duration': 241000,
                },
              ],
            ),
          ),
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      });

      final service = ExternalMusicService(httpClient: client);
      final pl = await service.fetchPlaylistFromUrl(
        'https://music.apple.com/tr/playlist/turkce-indie/pl.u-abc12345',
      );

      expect(pl.provider, LinkSourceProvider.appleMusic);
      expect(pl.title, 'Türkçe Indie Seçkisi');
      expect(
        pl.coverUrl,
        'https://is1-ssl.mzstatic.com/image/thumb/cover.jpg/600x600bb.jpg',
      );
      expect(pl.tracks, hasLength(2));
      expect(pl.tracks[0].title, 'Fırtınayt');
      expect(pl.tracks[0].primaryArtist, 'Büyük Ev Ablukada');
    });

    test(
      'expands spotify.link redirect and rejects untrusted redirect hosts',
      () async {
        final goodClient = MockClient.streaming((req, _) async {
          if (req.url.host == 'spotify.link') {
            return http.StreamedResponse(
              const Stream<List<int>>.empty(),
              302,
              headers: {
                'location':
                    'https://open.spotify.com/track/4cOdK2wGLETKBW3PvgPWqT',
              },
            );
          }
          return http.StreamedResponse(const Stream<List<int>>.empty(), 404);
        });

        final service = ExternalMusicService(httpClient: goodClient);
        final expanded = await service.expandShortLink(
          LinkParser.parse('https://spotify.link/short123'),
        );
        expect(expanded.kind, ParsedLinkKind.track);
        expect(expanded.externalId, '4cOdK2wGLETKBW3PvgPWqT');

        final badClient = MockClient.streaming((req, _) async {
          return http.StreamedResponse(
            const Stream<List<int>>.empty(),
            302,
            headers: {'location': 'https://evil.example.com/steal'},
          );
        });
        final badService = ExternalMusicService(httpClient: badClient);
        await expectLater(
          badService.expandShortLink(
            LinkParser.parse('https://spotify.link/evil'),
          ),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test('scoreTrackMatch prefers official audio and penalizes unwanted karaoke/slowed variants', () {
      final source = ExternalTrackInfo(
        title: 'Never Gonna Give You Up',
        artists: const ['Rick Astley'],
        duration: const Duration(seconds: 213),
      );

      final official = Track(
        videoId: 'dQw4w9WgXcQ',
        title: 'Never Gonna Give You Up',
        artists: const [ArtistRef(name: 'Rick Astley - Topic')],
        duration: const Duration(seconds: 213),
        isVideo: false,
      );
      final karaoke = Track(
        videoId: 'karaoke1234',
        title: 'Never Gonna Give You Up (Karaoke Version)',
        artists: const [ArtistRef(name: 'Rick Astley')],
        duration: const Duration(seconds: 213),
        isVideo: false,
      );
      final slowed = Track(
        videoId: 'slowed12345',
        title: 'Never Gonna Give You Up (Slowed + Reverb)',
        artists: const [ArtistRef(name: 'Rick Astley')],
        duration: const Duration(seconds: 260),
        isVideo: true,
      );

      final officialScore = ExternalMusicService.scoreTrackMatch(
        source,
        official,
      );
      final karaokeScore = ExternalMusicService.scoreTrackMatch(
        source,
        karaoke,
      );
      final slowedScore = ExternalMusicService.scoreTrackMatch(source, slowed);

      expect(officialScore, greaterThan(95));
      expect(officialScore, greaterThan(karaokeScore + 35));
      expect(officialScore, greaterThan(slowedScore + 50));
    });
  });

  group('LinkResolver external resolution', () {
    test('resolves Spotify track, Apple Music album, and Spotify artist to YTM targets', () async {
      final client = MockClient((req) async {
        if (req.url.host == 'open.spotify.com' &&
            req.url.path == '/embed/track/4cOdK2wGLETKBW3PvgPWqT') {
          return http.Response(
            _spotifyEmbedHtml({
              'type': 'track',
              'name': 'Never Gonna Give You Up',
              'artists': [
                {'name': 'Rick Astley'},
              ],
              'duration': 213000,
            }),
            200,
          );
        }
        if (req.url.host == 'open.spotify.com' &&
            req.url.path == '/embed/artist/0OdUWJ0sBjDrqHygGUXeCF') {
          return http.Response(
            _spotifyEmbedHtml({
              'type': 'artist',
              'name': 'Band of Horses',
              'trackList': [],
            }),
            200,
          );
        }
        if (req.url.host == 'itunes.apple.com' && req.url.path == '/lookup') {
          return http.Response(
            jsonEncode({
              'resultCount': 1,
              'results': [
                {
                  'wrapperType': 'collection',
                  'collectionName': 'Souvlaki',
                  'artistName': 'Slowdive',
                  'artworkUrl100':
                      'https://is1-ssl.mzstatic.com/art/100x100bb.jpg',
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/search')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final q = (body['query'] as String? ?? '').toLowerCase();
          if (q.contains('never gonna give you up')) {
            return _jsonResponse(
              _ytmSearchSongResponse(
                videoId: 'dQw4w9WgXcQ',
                title: 'Never Gonna Give You Up',
                artist: 'Rick Astley',
              ),
            );
          }
          if (q.contains('souvlaki')) {
            return _jsonResponse(
              _ytmSearchEntityResponse(
                browseId: 'MPREb_souvlaki',
                title: 'Souvlaki',
                pageType: 'MUSIC_PAGE_TYPE_ALBUM',
                subtitle: 'Album • Slowdive • 1993',
              ),
            );
          }
          if (q.contains('band of horses')) {
            return _jsonResponse(
              _ytmSearchEntityResponse(
                browseId: 'UCbandOfHorses123',
                title: 'Band of Horses',
                pageType: 'MUSIC_PAGE_TYPE_ARTIST',
                subtitle: 'Artist',
              ),
            );
          }
        }
        if (req.url.path.endsWith('/next')) {
          return http.Response('{}', 200);
        }
        if (req.url.path.endsWith('/browse')) {
          return http.Response('{}', 200);
        }
        if (req.url.path.endsWith('/player')) {
          return http.Response(
            jsonEncode({
              'videoDetails': {
                'videoId': 'dQw4w9WgXcQ',
                'title': 'Never Gonna Give You Up',
                'author': 'Rick Astley',
                'lengthSeconds': '213',
              },
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      });

      final auth = SapisidHashAuth(store: InMemoryCredentialStore());
      final ytClient = InnerTubeClient(
        httpClient: client,
        config: AppConfig(),
        auth: auth,
        credentialStore: InMemoryCredentialStore(),
      );
      final resolver = LinkResolver(
        browseAdapter: BrowseAdapter(ytClient),
        radioAdapter: RadioAdapter(ytClient),
        playerAdapter: PlayerAdapter(ytClient),
        searchAdapter: SearchAdapter(ytClient),
        httpClient: client,
      );

      final trackRes = await resolver.resolve(
        LinkParser.parse(
          'https://open.spotify.com/track/4cOdK2wGLETKBW3PvgPWqT',
        ),
      );
      expect(trackRes.track?.videoId, 'dQw4w9WgXcQ');
      expect(trackRes.track?.title, 'Never Gonna Give You Up');

      final albumRes = await resolver.resolve(
        LinkParser.parse('https://music.apple.com/us/album/souvlaki/12345678'),
      );
      expect(albumRes.isAlbum, isTrue);
      expect(albumRes.albumBrowseId, 'MPREb_souvlaki');
      expect(albumRes.albumTitle, 'Souvlaki');

      final artistRes = await resolver.resolve(
        LinkParser.parse(
          'https://open.spotify.com/artist/0OdUWJ0sBjDrqHygGUXeCF',
        ),
      );
      expect(artistRes.isArtist, isTrue);
      expect(artistRes.artistBrowseId, 'UCbandOfHorses123');
      expect(artistRes.artistName, 'Band of Horses');
    });
  });

  group('PlaylistImportState', () {
    test('preserves original name & downloads original cover by default, and allows custom overrides', () async {
      final createdTitles = <String>[];
      final addedBatches = <List<String>>[];

      final mockHttp = MockClient((req) async {
        if (req.url.host == 'open.spotify.com') {
          return http.Response(
            _spotifyEmbedHtml({
              'type': 'playlist',
              'name': 'Synthwave Essentials',
              'subtitle': 'Spotify',
              'visualIdentity': {
                'image': [
                  {'url': 'https://i.scdn.co/synthwave.jpg', 'maxWidth': 640},
                ],
              },
              'trackList': [
                {
                  'title': 'Nightcall',
                  'subtitle': 'Kavinsky',
                  'duration': 258000,
                },
                {
                  'title': 'Nonexistent Obscure Track XYZ',
                  'subtitle': 'Nobody',
                  'duration': 180000,
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/search')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final q = (body['query'] as String? ?? '').toLowerCase();
          if (q.contains('nightcall')) {
            return _jsonResponse(
              _ytmSearchSongResponse(
                videoId: 'MV_3Dpw-BRY',
                title: 'Nightcall',
                artist: 'Kavinsky',
                duration: '4:18',
              ),
            );
          }
          return http.Response('{}', 200);
        }
        if (req.url.path.endsWith('/playlist/create')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          createdTitles.add(body['title'] as String);
          return http.Response(
            jsonEncode({
              'playlistId': 'PL_IMPORTED_${createdTitles.length}',
              'status': 'STATUS_SUCCEEDED',
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/browse/edit_playlist')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final actions = body['actions'] as List<dynamic>;
          addedBatches.add([
            for (final a in actions) (a as Map)['addedVideoId'] as String,
          ]);
          return http.Response(jsonEncode({'status': 'STATUS_SUCCEEDED'}), 200);
        }
        return http.Response('{}', 200);
      });

      final credStore = InMemoryCredentialStore();
      final auth = SapisidHashAuth(store: credStore);
      await auth.importCookieHeader('SAPISID=test_sapisid; SID=test_sid');
      final settingsStore = InMemorySettingsStore();
      final ytClient = InnerTubeClient(
        httpClient: mockHttp,
        config: AppConfig(),
        auth: auth,
        credentialStore: credStore,
      );
      final browseAdapter = BrowseAdapter(ytClient);
      final searchAdapter = SearchAdapter(ytClient);
      final settings = SettingsState(auth: auth, settingsStore: settingsStore);
      await settings.restoreAll();
      final library = LibraryState(
        browseAdapter: browseAdapter,
        settingsStore: settingsStore,
      );

      final downloadedUrls = <String>[];
      final persistedCovers = <(String, String)>[];

      final importer = PlaylistImportState(
        service: ExternalMusicService(
          httpClient: mockHttp,
          searchAdapter: searchAdapter,
        ),
        library: library,
        settings: settings,
        downloadCover: (url) async {
          downloadedUrls.add(url);
          return File('${Directory.systemTemp.path}/mock_cover.jpg').path;
        },
        persistCover: (scope, playlistId, uri) async {
          persistedCovers.add((playlistId, uri));
          return 'file:///stored/$playlistId.jpg';
        },
      );

      // 1. Default import: preserves original playlist name & cover
      final fetched = await importer.fetchPlaylist(
        'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M',
      );
      expect(fetched, isNotNull);
      expect(importer.snapshot.phase, PlaylistImportPhase.ready);

      final created1 = await importer.importPlaylist(source: fetched!);
      expect(created1, isNotNull);
      expect(createdTitles.first, 'Synthwave Essentials');
      expect(addedBatches.first, ['MV_3Dpw-BRY']);
      expect(downloadedUrls, ['https://i.scdn.co/synthwave.jpg']);
      expect(importer.snapshot.phase, PlaylistImportPhase.completed);
      expect(importer.snapshot.matchedCount, 1);
      expect(importer.snapshot.unmatchedTracks, hasLength(1));
      expect(importer.snapshot.coverApplied, isTrue);
      expect(
        settings.playlistCover('PL_IMPORTED_1'),
        'file:///stored/PL_IMPORTED_1.jpg',
      );

      // 2. Custom override: user provides custom title & custom cover file
      final created2 = await importer.importPlaylist(
        source: fetched,
        titleOverride: 'My Custom Synth Mix',
        customCoverFileUri: 'file:///user/custom.gif',
        useSourceCover: false,
      );
      expect(created2, isNotNull);
      expect(createdTitles[1], 'My Custom Synth Mix');
      expect(downloadedUrls, hasLength(1)); // Did not re-download source cover
      expect(persistedCovers.last, (
        'PL_IMPORTED_2',
        'file:///user/custom.gif',
      ));
      expect(
        settings.playlistCover('PL_IMPORTED_2'),
        'file:///stored/PL_IMPORTED_2.jpg',
      );

      importer.dispose();
      library.dispose();
      settings.dispose();
    });

    test('completes gracefully with default cover if original cover download fails', () async {
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/search')) {
          return _jsonResponse(
            _ytmSearchSongResponse(
              videoId: 'v_ok_1',
              title: 'Track One',
              artist: 'Artist One',
            ),
          );
        }
        if (req.url.path.endsWith('/playlist/create')) {
          return http.Response(
            jsonEncode({
              'playlistId': 'PL_NO_COVER',
              'status': 'STATUS_SUCCEEDED',
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/browse/edit_playlist')) {
          return http.Response(jsonEncode({'status': 'STATUS_SUCCEEDED'}), 200);
        }
        return http.Response('{}', 200);
      });

      final credStore = InMemoryCredentialStore();
      final auth = SapisidHashAuth(store: credStore);
      await auth.importCookieHeader('SAPISID=test_sapisid; SID=test_sid');
      final settingsStore = InMemorySettingsStore();
      final ytClient = InnerTubeClient(
        httpClient: mockHttp,
        config: AppConfig(),
        auth: auth,
        credentialStore: credStore,
      );
      final settings = SettingsState(auth: auth, settingsStore: settingsStore);
      await settings.restoreAll();
      final library = LibraryState(
        browseAdapter: BrowseAdapter(ytClient),
        settingsStore: settingsStore,
      );
      final importer = PlaylistImportState(
        service: ExternalMusicService(
          httpClient: mockHttp,
          searchAdapter: SearchAdapter(ytClient),
        ),
        library: library,
        settings: settings,
        downloadCover: (_) async => throw const FormatException('CDN blocked'),
      );

      final source = ExternalPlaylistInfo(
        provider: LinkSourceProvider.appleMusic,
        sourceUrl: 'https://music.apple.com/us/playlist/demo/pl.123',
        externalId: 'pl.123',
        title: 'Apple Demo',
        coverUrl: 'https://is1-ssl.mzstatic.com/broken.jpg',
        tracks: [
          ExternalTrackInfo(title: 'Track One', artists: const ['Artist One']),
        ],
      );

      final created = await importer.importPlaylist(source: source);
      expect(created, isNotNull);
      expect(importer.snapshot.phase, PlaylistImportPhase.completed);
      expect(importer.snapshot.coverApplied, isFalse);

      importer.dispose();
      library.dispose();
      settings.dispose();
    });
  });
}
