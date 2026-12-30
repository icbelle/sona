import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/state/library_state.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/innertube/search_adapter.dart';
import 'package:ytmusic_client/state/search_state.dart';

void main() {
  for (final tr in [true, false]) {
    test(
      'Artist card-shelf sub-items inherit verified YENA artist in All tab, reject conflicting menu artist, and previewArtist supports OAC + Topic fallback (tr=$tr)',
      () async {
        const yenaId = 'UC4mOLela441MNvGJNy6h8bg';
        const yenaOacSubChannelId = 'UCkrDEGNM3mqZXHk2MfnOjMw';
        final type = tr ? 'Şarkı' : 'Song';
        final plays32m = tr ? '32\u00A0Mn dinlenme' : '32M plays';
        final plays13m = tr ? '13\u00A0Mn dinlenme' : '13M plays';
        final goToArtist = tr ? 'Sanatçıya git' : 'Go to artist';

        Map<String, dynamic> cardSubRow({
          required String videoId,
          required String title,
          required String duration,
          required String plays,
          String? menuArtistBrowseId,
        }) => {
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
                            'watchEndpointMusicSupportedConfigs': {
                              'watchEndpointMusicConfig': {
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
                      {'text': type},
                      {'text': ' • '},
                      {'text': duration},
                    ],
                  },
                },
              },
              {
                'musicResponsiveListItemFlexColumnRenderer': {
                  'text': {
                    'runs': [
                      {'text': plays},
                    ],
                  },
                },
              },
            ],
            if (menuArtistBrowseId != null)
              'menu': {
                'menuRenderer': {
                  'items': [
                    {
                      'menuNavigationItemRenderer': {
                        'text': {
                          'runs': [
                            {'text': goToArtist},
                          ],
                        },
                        'icon': {'iconType': 'ARTIST'},
                        'navigationEndpoint': {
                          'browseEndpoint': {
                            'browseId': menuArtistBrowseId,
                            'browseEndpointContextSupportedConfigs': {
                              'browseEndpointContextMusicConfig': {
                                'pageType': 'MUSIC_PAGE_TYPE_ARTIST',
                              },
                            },
                          },
                        },
                      },
                    },
                  ],
                },
              },
          },
        };

        final allPayload = <String, dynamic>{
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
                                    'text': 'YENA',
                                    'navigationEndpoint': {
                                      'browseEndpoint': {
                                        'browseId': yenaId,
                                        'browseEndpointContextSupportedConfigs': {
                                          'browseEndpointContextMusicConfig': {
                                            'pageType':
                                                'MUSIC_PAGE_TYPE_ARTIST',
                                          },
                                        },
                                      },
                                    },
                                  },
                                ],
                              },
                              'subtitle': {
                                'runs': [
                                  {'text': tr ? 'Sanatçı' : 'Artist'},
                                  {'text': ' • '},
                                  {
                                    'text': tr
                                        ? 'Aylık kitle: 135\u00A0Mn'
                                        : '135M monthly audience',
                                  },
                                ],
                              },
                              'onTap': {
                                'browseEndpoint': {
                                  'browseId': yenaId,
                                  'browseEndpointContextSupportedConfigs': {
                                    'browseEndpointContextMusicConfig': {
                                      'pageType': 'MUSIC_PAGE_TYPE_ARTIST',
                                    },
                                  },
                                },
                              },
                              'contents': [
                                cardSubRow(
                                  videoId: 'RIxuPJsh4dA',
                                  title: 'Hate Rodrigo (feat. YUQI)',
                                  duration: '3:02',
                                  plays: plays32m,
                                  menuArtistBrowseId: yenaId,
                                ),
                                cardSubRow(
                                  videoId: 'g2HB8LM1_Bc',
                                  title: 'WICKED LOVE',
                                  duration: '2:47',
                                  plays: plays13m,
                                  menuArtistBrowseId: yenaId,
                                ),
                                cardSubRow(
                                  videoId: 'other_artist_row',
                                  title: 'Unrelated Track',
                                  duration: '2:50',
                                  plays: plays13m,
                                  menuArtistBrowseId: 'UC_different_artist',
                                ),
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

        final songsPayload = <String, dynamic>{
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
                                  {'text': tr ? 'Şarkılar' : 'Songs'},
                                ],
                              },
                              'contents': [
                                {
                                  'musicResponsiveListItemRenderer': {
                                    'playlistItemData': {
                                      'videoId': 'RIxuPJsh4dA',
                                    },
                                    'flexColumns': [
                                      {
                                        'musicResponsiveListItemFlexColumnRenderer':
                                            {
                                              'text': {
                                                'runs': [
                                                  {
                                                    'text': 'Hate Rodrigo (feat. YUQI)',
                                                  },
                                                ],
                                              },
                                            },
                                      },
                                      {
                                        'musicResponsiveListItemFlexColumnRenderer':
                                            {
                                              'text': {
                                                'runs': [
                                                  {
                                                    'text': 'YENA',
                                                    'navigationEndpoint': {
                                                      'browseEndpoint': {
                                                        'browseId': yenaId,
                                                      },
                                                    },
                                                  },
                                                  {'text': ' • '},
                                                  {'text': '3:02'},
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
                        ],
                      },
                    },
                  },
                },
              ],
            },
          },
        };

        final allParsed = SearchAdapter.parseSearchResponse(
          allPayload,
          query: 'YENA',
          filter: SearchFilter.all,
        );
        final songsParsed = SearchAdapter.parseSearchResponse(
          songsPayload,
          query: 'YENA',
          filter: SearchFilter.songs,
        );

        final hateAll = (allParsed.topResultSubItems[0] as FeedTrack).track;
        final wickedAll = (allParsed.topResultSubItems[1] as FeedTrack).track;
        final conflictingAll =
            (allParsed.topResultSubItems[2] as FeedTrack).track;
        final hateSongs =
            (songsParsed.shelves.single.items.single as FeedTrack).track;

        expect(hateAll.artists, hateSongs.artists);
        expect(hateAll.artists.single.id, yenaId);
        expect(hateAll.artistLabel, 'YENA');
        expect(hateAll.subtitle, '$type · YENA · 3:02 · $plays32m');
        expect(wickedAll.artists.single.id, yenaId);
        expect(wickedAll.artistLabel, 'YENA');
        expect(wickedAll.subtitle, '$type · YENA · 2:47 · $plays13m');
        // Conflicting menu artist browseId must NEVER borrow the card artist.
        expect(conflictingAll.artists, isEmpty);

        // Verify previewArtist accepts Official Artist Channels whose subscribe
        // channelId differs from browseId, resolves Topic fallback even when
        // musicVideoType is null, and rejects non-Topic uploaders/mismatches.
        final store = InMemoryCredentialStore();
        final mockHttp = MockClient((req) async {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final bid = body['browseId'] as String?;
          if (bid == yenaId) {
            return http.Response(
              jsonEncode({
                'header': {
                  'musicImmersiveHeaderRenderer': {
                    'title': {
                      'runs': [
                        {'text': 'YENA'},
                      ],
                    },
                    'subscriptionButton': {
                      'subscribeButtonRenderer': {
                        'channelId': yenaOacSubChannelId,
                        'subscribed': false,
                      },
                    },
                  },
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'header': {
                'musicImmersiveHeaderRenderer': {
                  'title': {
                    'runs': [
                      {'text': 'Wrong Artist'},
                    ],
                  },
                },
              },
            }),
            200,
          );
        });
        final client = InnerTubeClient(
          config: AppConfig(bootstrapVisitorData: false),
          auth: SapisidHashAuth(store: store),
          credentialStore: store,
          httpClient: mockHttp,
        );
        final library = LibraryState(
          browseAdapter: BrowseAdapter(client),
          fetchTrackMetadata: (vid) async {
            if (vid == 'RIxuPJsh4dA') {
              return const Track(
                videoId: 'RIxuPJsh4dA',
                title: 'Hate Rodrigo',
                artists: [ArtistRef(id: yenaId, name: 'YENA - Topic')],
              );
            }
            if (vid == 'random_ugc') {
              return const Track(
                videoId: 'random_ugc',
                title: 'Random Cover',
                artists: [ArtistRef(id: 'UC_wrong', name: 'Random Uploader')],
                videoType: 'MUSIC_VIDEO_TYPE_UGC',
              );
            }
            return null;
          },
          resolveArtistProfile: (_) =>
              throw StateError('previewArtist must never search by name'),
        );
        addTearDown(library.dispose);

        final pageFromAll = await library.previewArtist(hateAll);
        expect(pageFromAll?.name, 'YENA');
        expect(pageFromAll?.channelId, yenaOacSubChannelId);

        // Missing artists on track -> Topic channel fallback still loads YENA.
        final pageFromTopic = await library.previewArtist(
          const Track(videoId: 'RIxuPJsh4dA', title: 'Hate Rodrigo'),
        );
        expect(pageFromTopic?.name, 'YENA');

        // Unrelated non-Topic UGC channel -> never shows wrong artist card.
        expect(
          await library.previewArtist(
            const Track(videoId: 'random_ugc', title: 'Random Cover'),
          ),
          isNull,
        );

        // Mismatched artist name vs browse title -> never shows wrong artist card.
        expect(
          await library.previewArtist(
            const Track(
              videoId: 'mismatch',
              title: 'Song',
              artists: [ArtistRef(id: 'UC_wrong', name: 'YENA')],
            ),
          ),
          isNull,
        );
      },
    );
  }

  test('Delayed earlier search responses never overwrite a newer query (A -> B -> C)', () async {
    final store = InMemoryCredentialStore();
    final gateA = Completer<void>();
    final gateB = Completer<void>();
    Map<String, dynamic> songResponse(String vid, String title) => {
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
                            _responsiveSong(
                              videoId: vid,
                              title: title,
                              subtitle: 'Song • Artist • 3:00',
                            ),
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
    final search = SearchState(
      searchAdapter: SearchAdapter(
        InnerTubeClient(
          config: AppConfig(bootstrapVisitorData: false),
          auth: SapisidHashAuth(store: store),
          credentialStore: store,
          httpClient: MockClient((req) async {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final q = body['query'] as String? ?? '';
            if (q == 'Alpha') await gateA.future;
            if (q == 'Beta') await gateB.future;
            return http.Response(
              jsonEncode(songResponse('vid_$q', 'Song $q')),
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }),
        ),
      ),
    );
    addTearDown(search.dispose);

    final reqA = search.search('Alpha', filter: SearchFilter.songs);
    final reqB = search.search('Beta', filter: SearchFilter.songs);
    final reqC = search.search('Gamma', filter: SearchFilter.songs);

    await reqC;
    expect(search.query, 'Gamma');
    expect(
      (search.shelves.single.items.single as FeedTrack).track.title,
      'Song Gamma',
    );

    gateB.complete();
    gateA.complete();
    await Future.wait([reqA, reqB]);

    expect(search.query, 'Gamma');
    expect(
      (search.shelves.single.items.single as FeedTrack).track.title,
      'Song Gamma',
    );
  });

  for (final tr in [true, false]) {
    test(
      'All and Songs preserve the same linked credit and reject unrelated matches (tr=$tr)',
      () async {
        const title = 'Hate Rodrigo (feat. YUQI)';
        const id = 'video_1';
        const credit = {
          'text': 'YENA',
          'navigationEndpoint': {
            'browseEndpoint': {'browseId': 'UC_yena'},
          },
        };
        final type = tr ? 'Şarkı' : 'Song';
        final plays = tr ? '32M oynatma' : '32M plays';
        final details = {
          'runs': [
            {'text': type},
            {'text': ' · '},
            {'text': '3:02'},
            {'text': ' · '},
            {'text': plays},
          ],
        };
        Map<String, dynamic> row(String videoId, List<Object> fields) => {
          'musicResponsiveListItemRenderer': {
            'playlistItemData': {'videoId': videoId},
            'flexColumns': [
              for (final field in [
                {
                  'runs': [
                    {'text': title},
                  ],
                },
                ...fields,
              ])
                {
                  'musicResponsiveListItemFlexColumnRenderer': {'text': field},
                },
            ],
          },
        };
        Map<String, dynamic> response(bool songs) => {
          'contents': {
            'sectionListRenderer': {
              'contents': [
                if (!songs)
                  {
                    'musicCardShelfRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'Sugar'},
                        ],
                      },
                      'onTap': {
                        'watchEndpoint': {'videoId': 'sugar'},
                      },
                      'subtitle': details,
                      'secondSubtitle': {
                        'runs': [credit],
                      },
                      'contents': [
                        row('wicked', [
                          details,
                          {
                            'runs': [credit],
                          },
                        ]),
                        row('empty', [details]),
                      ],
                    },
                  },
                {
                  'musicShelfRenderer': {
                    'title': {
                      'runs': [
                        {'text': tr ? 'Şarkılar' : 'Songs'},
                      ],
                    },
                    'contents': songs
                        ? [
                            row('another', [
                              {
                                'runs': [
                                  {
                                    'text': 'Wrong artist',
                                    'navigationEndpoint': {
                                      'browseEndpoint': {
                                        'browseId': 'UC_other',
                                      },
                                    },
                                  },
                                ],
                              },
                            ]),
                            row(id, [
                              {
                                'runs': [
                                  credit,
                                  {'text': ' • '},
                                  {'text': '3:02'},
                                ],
                              },
                            ]),
                          ]
                        : [
                            row(id, [details]),
                          ],
                  },
                },
              ],
            },
          },
        };
        final raw = SearchAdapter.parseSearchResponse(
          response(false),
          query: 'YENA',
          filter: SearchFilter.all,
        );
        expect((raw.topResult as FeedTrack).track.artists.single.id, 'UC_yena');
        expect(
          (raw.topResultSubItems.first as FeedTrack).track.artists.single.id,
          'UC_yena',
        );
        expect(
          (raw.topResultSubItems.last as FeedTrack).track.artists,
          isEmpty,
        );
        expect(
          parseBylineRuns({
            'runs': [
              {'text': '$type · 3:02 · $plays'},
            ],
          }).artists,
          isEmpty,
        );
        final store = InMemoryCredentialStore();
        final requests = <String>[];
        final httpClient = MockClient((req) async {
          final body = jsonDecode(req.body);
          if (req.url.path.endsWith('/browse')) {
            requests.add(body['browseId'] as String);
            return http.Response(
              jsonEncode({
                'header': {
                  'musicImmersiveHeaderRenderer': {
                    'title': {
                      'runs': [
                        {'text': 'YENA'},
                      ],
                    },
                  },
                },
              }),
              200,
            );
          }
          final songs =
              body['params'] ==
              SearchAdapter.paramsForFilter(SearchFilter.songs);
          return http.Response(
            jsonEncode(response(songs)),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });
        final client = InnerTubeClient(
          config: AppConfig(bootstrapVisitorData: false),
          auth: SapisidHashAuth(store: store),
          credentialStore: store,
          httpClient: httpClient,
        );
        final adapter = SearchAdapter(client);
        final all = await adapter.search('YENA');
        final songs = await adapter.search('YENA', filter: SearchFilter.songs);
        final track = (all.shelves.single.items.single as FeedTrack).track;
        expect(
          track.artists,
          (songs.shelves.single.items.last as FeedTrack).track.artists,
        );
        expect(track.artists.single.id, 'UC_yena');
        expect(track.artistLabel, 'YENA');
        expect(track.subtitle, '$type · YENA · 3:02 · $plays');
        expect(track.duration, const Duration(seconds: 182));
        final library = LibraryState(
          browseAdapter: BrowseAdapter(client),
          resolveArtistProfile: (_) =>
              throw StateError('Unexpected name search'),
        );
        addTearDown(library.dispose);
        expect((await library.previewArtist(track))?.name, 'YENA');
        expect(
          await library.previewArtist(
            (all.topResultSubItems.last as FeedTrack).track,
          ),
          isNull,
        );
        expect(requests, ['UC_yena']);
      },
    );
  }
  test(
    'Empty search notices and recommendation shelves never become matches',
    () {
      Map<String, dynamic> shelf(String label) => {
        'musicShelfRenderer': {
          'title': {
            'runs': [
              {'text': label},
            ],
          },
          'contents': [
            _responsiveSong(
              videoId: 'v1',
              title: 'Wave',
              subtitle: 'Song • Someone • 3:42',
            ),
          ],
        },
      };
      SearchResults parse(
        String q,
        List<dynamic> sections,
        SearchFilter filter,
      ) => SearchAdapter.parseSearchResponse(
        {
          'contents': {
            'sectionListRenderer': {'contents': sections},
          },
        },
        query: q,
        filter: filter,
      );
      for (final filter in [SearchFilter.all, SearchFilter.songs]) {
        expect(parse('Wave', [shelf('Songs')], filter).isEmpty, isFalse);
        expect(
          parse('zzqvoutlier9876noresults', [shelf('Songs')], filter).isEmpty,
          isTrue,
        );
        expect(
          parse('unmatched', [
            {
              'messageRenderer': {
                'text': {
                  'runs': [
                    {'text': 'No results found'},
                  ],
                },
              },
            },
            shelf('Songs'),
          ], filter).isEmpty,
          isTrue,
        );
        expect(
          parse('unmatched', [shelf('Recently played')], filter).isEmpty,
          isTrue,
        );
      }
    },
  );
  test('New input immediately invalidates suggestions while keeping account history', () async {
    final store = InMemoryCredentialStore();
    final gate = Completer<void>();
    final search = SearchState(
      searchAdapter: SearchAdapter(
        InnerTubeClient(
          config: AppConfig(),
          auth: SapisidHashAuth(store: store),
          credentialStore: store,
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('/search')) {
              return http.Response('{}', 200);
            }
            final input = jsonDecode(req.body)['input'];
            if (input == 'slow') await gate.future;
            return http.Response(
              jsonEncode({
                'contents': [
                  {
                    'searchSuggestionsSectionRenderer': {
                      'contents': [
                        {
                          'searchSuggestionRenderer': {
                            'suggestion': {
                              'runs': [
                                {'text': input},
                              ],
                            },
                            'navigationEndpoint': {
                              'searchEndpoint': {'query': input},
                            },
                          },
                        },
                      ],
                    },
                  },
                ],
              }),
              200,
            );
          }),
        ),
      ),
    );
    addTearDown(search.dispose);
    expect(search.hasSearchHistory, false);
    await search.search('TV Girl');
    await search.loadSuggestions('TV');
    expect(search.suggestions, isNotEmpty);
    final pending = search.loadSuggestions('slow');
    search.prepareSuggestions('YENA');
    expect(search.suggestions, isEmpty);
    expect(search.hasSearchHistory, true);
    await search.loadSuggestions('YENA');
    expect(search.suggestions.single.query, 'YENA');
    gate.complete();
    await pending;
    expect(search.suggestions.single.query, 'YENA');
    search.clearAccountResults();
    expect(search.hasSearchHistory, false);
  });
  test('SearchAdapter parses English aurra All response: spell correction, hero topResult, musicCardShelfRenderer.contents, flat itemSectionRenderer rows, and all localized shelves', () {
    final results = SearchAdapter.parseSearchResponse(
      _sampleSearchPayload(),
      query: 'aurra',
      filter: SearchFilter.all,
    );

    // 1. Spell correction parsed cleanly without blocking subsequent sections.
    expect(results.spellCorrection, isNotNull);
    expect(results.spellCorrection!.correctedQuery, 'aurora');
    expect(results.spellCorrection!.originalQuery, 'aurra');
    expect(results.spellCorrection!.isDidYouMean, isFalse);

    // 2. Top Result hero card parsed.
    expect(results.topResult, isA<FeedTrack>());
    final hero = (results.topResult! as FeedTrack).track;
    expect(hero.videoId, 'hero_vid_001');
    expect(hero.title, 'River North - Supernova');

    // 3. Inline mixed items from BOTH musicCardShelfRenderer.contents (skipping
    // messageRenderer) AND flat itemSectionRenderer rows — preserving distinct
    // videoIds even when titles match hero, and deduplicating exact (kind, id).
    expect(results.topResultSubItems, hasLength(4));
    final sub0 = results.topResultSubItems[0] as FeedTrack;
    expect(sub0.track.videoId, 'card_song_001');
    expect(sub0.track.isVideo, isFalse);
    final sub1 = results.topResultSubItems[1] as FeedTrack;
    expect(sub1.track.videoId, 'card_video_002');
    expect(sub1.track.title, 'River North - Supernova');
    expect(sub1.track.isVideo, isTrue);
    final sub2 = results.topResultSubItems[2] as FeedTrack;
    expect(sub2.track.videoId, 'flat_song_003');
    expect(sub2.track.isVideo, isFalse);
    final sub3 = results.topResultSubItems[3] as FeedTrack;
    expect(sub3.track.videoId, 'flat_video_004');
    expect(sub3.track.isVideo, isTrue);

    // 4. All localized & custom category shelves preserved in order.
    expect(
      results.shelves.map((s) => s.title).toList(),
      equals([
        'Songs',
        'Videos',
        'Albums',
        'Artists',
        'Community playlists',
        'Other results',
      ]),
    );
    expect(results.shelves[0].showAllFilter, SearchFilter.songs);
    expect(results.shelves[1].showAllFilter, SearchFilter.videos);
    expect(results.shelves[1].isVideoShelf, isTrue);
    expect(results.shelves[2].showAllFilter, SearchFilter.albums);
    expect(results.shelves[2].items.single, isA<FeedAlbum>());
    expect(results.shelves[3].showAllFilter, SearchFilter.artists);
    expect(results.shelves[3].items.single, isA<FeedArtist>());
    expect(results.shelves[4].showAllFilter, SearchFilter.playlists);
    expect(results.shelves[4].items.single, isA<FeedPlaylist>());
    expect(results.shelves[5].items, hasLength(1));
  });

  test('SearchAdapter keeps flat itemSectionRenderer rows in a shelf on filtered category tabs', () {
    final filtered = SearchAdapter.parseSearchResponse(
      {
        'contents': {
          'tabbedSearchResultsRenderer': {
            'tabs': [
              {
                'tabRenderer': {
                  'content': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          'itemSectionRenderer': {
                            'contents': [
                              _responsiveSong(
                                videoId: 'song_only_1',
                                title: 'Aurora',
                                subtitle: 'Song • Neon River • 3:21',
                              ),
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
      },
      query: 'aurra',
      filter: SearchFilter.songs,
    );

    expect(filtered.topResultSubItems, isEmpty);
    expect(filtered.shelves, hasLength(1));
    expect(filtered.shelves.single.items, hasLength(1));
    expect(
      (filtered.shelves.single.items.single as FeedTrack).track.videoId,
      'song_only_1',
    );
  });

  test('SearchAdapter ignores reloadContinuationData and parses continuationItemRenderer + onResponseReceivedCommands', () {
    final reloadOnly = SearchAdapter.parseSearchResponse(
      {
        'contents': {
          'tabbedSearchResultsRenderer': {
            'tabs': [
              {
                'tabRenderer': {
                  'content': {
                    'sectionListRenderer': {
                      'continuations': [
                        {
                          'reloadContinuationData': {
                            'continuation': 'reload_not_pagination',
                          },
                        },
                      ],
                      'contents': [
                        {
                          'musicShelfRenderer': {
                            'title': {
                              'runs': [
                                {'text': 'Songs'},
                              ],
                            },
                            'contents': [
                              _responsiveSong(
                                videoId: 's1',
                                title: 'Song One',
                                subtitle: 'Song • Artist • 3:00',
                              ),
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
      },
      query: 'song',
      filter: SearchFilter.all,
    );
    expect(reloadOnly.continuation, isNull);

    final fromCommands = SearchAdapter.parseSearchResponse(
      {
        'onResponseReceivedCommands': [
          {
            'appendContinuationItemsAction': {
              'continuationItems': [
                _responsiveSong(
                  videoId: 'cmd_s1',
                  title: 'Command Song',
                  subtitle: 'Song • Artist • 2:45',
                ),
                {
                  'continuationItemRenderer': {
                    'continuationEndpoint': {
                      'continuationCommand': {'token': 'next_cmd_tok'},
                    },
                  },
                },
              ],
            },
          },
        ],
      },
      query: 'song',
      filter: SearchFilter.songs,
    );
    expect(fromCommands.shelves, hasLength(1));
    expect(
      (fromCommands.shelves.single.items.single as FeedTrack).track.videoId,
      'cmd_s1',
    );
    expect(fromCommands.continuation, 'next_cmd_tok');
  });

  test('SearchState.loadMore sends body-only continuation, deduplicates, appends All shelves, hops empty pages, and surfaces errors', () async {
    final requests = <({Uri url, Map<String, dynamic> body})>[];
    var shouldFail = false;

    final mockHttp = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      requests.add((url: req.url, body: body));
      if (shouldFail) {
        return http.Response('Internal Error', 500);
      }
      final cont = body['continuation'] as String?;
      if (cont == null) {
        final params = body['params'] as String?;
        if (params == null) {
          return http.Response(
            jsonEncode({
              'contents': {
                'sectionListRenderer': {
                  'continuations': [
                    {
                      'nextContinuationData': {'continuation': 'all_p2'},
                    },
                  ],
                  'contents': [
                    {
                      'musicShelfRenderer': {
                        'title': {
                          'runs': [
                            {'text': 'Songs'},
                          ],
                        },
                        'contents': [
                          _responsiveSong(
                            videoId: 'a1',
                            title: 'Alpha',
                            subtitle: 'Song • A • 3:00',
                          ),
                        ],
                      },
                    },
                  ],
                },
              },
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode({
            'contents': {
              'sectionListRenderer': {
                'contents': [
                  {
                    'musicShelfRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'Songs'},
                        ],
                      },
                      'continuations': [
                        {
                          'nextContinuationData': {
                            'continuation': 'tok_with_pct%3D',
                          },
                        },
                      ],
                      'contents': [
                        _responsiveSong(
                          videoId: 's1',
                          title: 'One',
                          subtitle: 'Song • A • 3:00',
                        ),
                        _responsiveSong(
                          videoId: 's2',
                          title: 'Two',
                          subtitle: 'Song • A • 3:10',
                        ),
                      ],
                    },
                  },
                ],
              },
            },
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (cont == 'all_p2') {
        return http.Response(
          jsonEncode({
            'continuationContents': {
              'sectionListContinuation': {
                'contents': [
                  {
                    'musicShelfRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'Videos'},
                        ],
                      },
                      'contents': [
                        _responsiveVideo(
                          videoId: 'v1',
                          title: 'Video One',
                          subtitle: 'Video • A • 4:00',
                        ),
                      ],
                    },
                  },
                  {
                    'musicShelfRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'Other'},
                        ],
                      },
                      'contents': [
                        _responsiveSong(
                          videoId: 'o1',
                          title: 'Other Song',
                          subtitle: 'Song • B • 2:30',
                        ),
                      ],
                    },
                  },
                ],
              },
            },
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (cont == 'tok_with_pct%3D') {
        // Return only duplicate items + a next token so SearchState auto-hops!
        return http.Response(
          jsonEncode({
            'continuationContents': {
              'musicShelfContinuation': {
                'continuations': [
                  {
                    'nextContinuationData': {'continuation': 'tok_p3'},
                  },
                ],
                'contents': [
                  _responsiveSong(
                    videoId: 's2',
                    title: 'Two',
                    subtitle: 'Song • A • 3:10',
                  ),
                ],
              },
            },
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (cont == 'tok_p3') {
        return http.Response(
          jsonEncode({
            'continuationContents': {
              'musicShelfContinuation': {
                'continuations': [
                  {
                    'nextContinuationData': {'continuation': 'tok_p4'},
                  },
                ],
                'contents': [
                  _responsiveSong(
                    videoId: 's2',
                    title: 'Two',
                    subtitle: 'Song • A • 3:10',
                  ),
                  _responsiveSong(
                    videoId: 's3',
                    title: 'Three',
                    subtitle: 'Song • A • 3:20',
                  ),
                ],
              },
            },
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 200);
    });

    final store = InMemoryCredentialStore();
    final client = InnerTubeClient(
      httpClient: mockHttp,
      config: AppConfig(maxRetries: 0),
      auth: SapisidHashAuth(store: store),
      credentialStore: store,
    );
    final search = SearchState(searchAdapter: SearchAdapter(client));
    addTearDown(search.dispose);

    // 1. All tab preserves multiple new shelves returned by sectionListContinuation.
    await search.search('test', filter: SearchFilter.all);
    expect(search.hasMore, isTrue);
    await search.loadMore();
    expect(
      search.shelves.map((s) => s.title).toList(),
      equals(['Songs', 'Videos', 'Other']),
    );
    expect(search.hasMore, isFalse);

    // 2. Songs tab sends body-only continuation (no double-encoded queryParams),
    //    auto-hops past duplicate-only page, and deduplicates overlapping items.
    await search.search('test', filter: SearchFilter.songs);
    expect(search.shelves.single.items, hasLength(2));
    await search.loadMore();
    final contReq = requests.firstWhere(
      (r) => r.body['continuation'] == 'tok_with_pct%3D',
    );
    expect(contReq.url.queryParameters.containsKey('ctoken'), isFalse);
    expect(contReq.url.queryParameters.containsKey('continuation'), isFalse);
    expect(
      search.shelves.single.items
          .map((i) => (i as FeedTrack).track.videoId)
          .toList(),
      equals(['s1', 's2', 's3']),
    );
    expect(search.hasMore, isTrue);

    // 3. Network failure surfaces loadMoreError cleanly instead of silent no-op.
    shouldFail = true;
    await search.loadMore();
    expect(search.loadMoreError, isNotNull);
    expect(search.hasMore, isTrue);
  });
}

Map<String, dynamic> _sampleSearchPayload() => {
  'contents': {
    'tabbedSearchResultsRenderer': {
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
                          'showingResultsForRenderer': {
                            'showingResultsFor': {
                              'runs': [
                                {'text': 'Showing results for:'},
                              ],
                            },
                            'correctedQuery': {
                              'runs': [
                                {'text': 'aurora', 'italics': true},
                              ],
                            },
                            'correctedQueryEndpoint': {
                              'searchEndpoint': {'query': 'aurora'},
                            },
                            'searchInsteadFor': {
                              'runs': [
                                {'text': 'Search instead for:'},
                              ],
                            },
                            'originalQuery': {
                              'runs': [
                                {'text': 'aurra'},
                              ],
                            },
                            'originalQueryEndpoint': {
                              'searchEndpoint': {'query': 'aurra'},
                            },
                          },
                        },
                      ],
                    },
                  },
                  {
                    'musicCardShelfRenderer': {
                      'header': {
                        'musicCardShelfHeaderBasicRenderer': {
                          'title': {
                            'runs': [
                              {'text': 'Top result'},
                            ],
                          },
                        },
                      },
                      'title': {
                        'runs': [
                          {
                            'text': 'River North - Supernova',
                            'navigationEndpoint': {
                              'watchEndpoint': {
                                'videoId': 'hero_vid_001',
                                'watchEndpointMusicSupportedConfigs': {
                                  'watchEndpointMusicConfig': {
                                    'musicVideoType': 'MUSIC_VIDEO_TYPE_OMV',
                                  },
                                },
                              },
                            },
                          },
                        ],
                      },
                      'subtitle': {
                        'runs': [
                          {'text': 'Video'},
                          {'text': ' • '},
                          {'text': 'River North'},
                          {'text': ' • '},
                          {'text': '3:45'},
                        ],
                      },
                      'thumbnail': {
                        'musicThumbnailRenderer': {
                          'thumbnail': {
                            'thumbnails': [
                              {
                                'url': 'https://img.example/hero.jpg',
                                'width': 320,
                                'height': 180,
                              },
                            ],
                          },
                        },
                      },
                      'contents': [
                        {
                          'messageRenderer': {
                            'text': {
                              'runs': [
                                {'text': 'Others'},
                              ],
                            },
                          },
                        },
                        // Exact duplicate of hero should be deduplicated cleanly.
                        _responsiveVideo(
                          videoId: 'hero_vid_001',
                          title: 'River North - Supernova',
                          subtitle: 'Video • River North • 3:45',
                        ),
                        _responsiveSong(
                          videoId: 'card_song_001',
                          title: 'Supernova',
                          subtitle: 'Song • River North • 3:42',
                        ),
                        // Same title as hero but different videoId MUST be kept.
                        _responsiveVideo(
                          videoId: 'card_video_002',
                          title: 'River North - Supernova',
                          subtitle: 'Video • BARISMANCO-TV • 3:48',
                        ),
                      ],
                    },
                  },
                  // Flat itemSectionRenderer rows (live YouTube Music 2026 All shape)
                  {
                    'itemSectionRenderer': {
                      'contents': [
                        _responsiveSong(
                          videoId: 'flat_song_003',
                          title: 'Aurora',
                          subtitle: 'Song • Neon River • 3:20',
                        ),
                      ],
                    },
                  },
                  {
                    'itemSectionRenderer': {
                      'contents': [
                        _responsiveVideo(
                          videoId: 'flat_video_004',
                          title: 'Supernova (Live)',
                          subtitle: 'Video • Winter Sky • 4:02',
                        ),
                      ],
                    },
                  },
                  {
                    'musicShelfRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'Songs'},
                        ],
                      },
                      'contents': [
                        _responsiveSong(
                          videoId: 'shelf_song_010',
                          title: 'Nightfall',
                          subtitle: 'Gazapizm • 3:15',
                        ),
                      ],
                    },
                  },
                  {
                    'musicShelfRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'Videos'},
                        ],
                      },
                      'contents': [
                        _responsiveVideo(
                          videoId: 'shelf_vid_020',
                          title: 'Aurora Video',
                          subtitle: 'BARISMANCO-TV • 4:10',
                        ),
                      ],
                    },
                  },
                  {
                    'musicShelfRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'Albums'},
                        ],
                      },
                      'contents': [
                        {
                          'musicResponsiveListItemRenderer': {
                            'navigationEndpoint': {
                              'browseEndpoint': {
                                'browseId': 'MPREb_super_aurora',
                                'browseEndpointContextSupportedConfigs': {
                                  'browseEndpointContextMusicConfig': {
                                    'pageType': 'MUSIC_PAGE_TYPE_ALBUM',
                                  },
                                },
                              },
                            },
                            'flexColumns': [
                              {
                                'musicResponsiveListItemFlexColumnRenderer': {
                                  'text': {
                                    'runs': [
                                      {'text': 'Night Journey'},
                                    ],
                                  },
                                },
                              },
                              {
                                'musicResponsiveListItemFlexColumnRenderer': {
                                  'text': {
                                    'runs': [
                                      {'text': 'Album • River North • 1986'},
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
                  {
                    'musicShelfRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'Artists'},
                        ],
                      },
                      'contents': [
                        {
                          'musicResponsiveListItemRenderer': {
                            'navigationEndpoint': {
                              'browseEndpoint': {
                                'browseId': 'UC_baris_manco',
                                'browseEndpointContextSupportedConfigs': {
                                  'browseEndpointContextMusicConfig': {
                                    'pageType': 'MUSIC_PAGE_TYPE_ARTIST',
                                  },
                                },
                              },
                            },
                            'flexColumns': [
                              {
                                'musicResponsiveListItemFlexColumnRenderer': {
                                  'text': {
                                    'runs': [
                                      {'text': 'River North'},
                                    ],
                                  },
                                },
                              },
                              {
                                'musicResponsiveListItemFlexColumnRenderer': {
                                  'text': {
                                    'runs': [
                                      {
                                        'text':
                                            'Artist • 2.1M monthly listeners',
                                      },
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
                  {
                    'musicShelfRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'Community playlists'},
                        ],
                      },
                      'contents': [
                        {
                          'musicResponsiveListItemRenderer': {
                            'navigationEndpoint': {
                              'browseEndpoint': {
                                'browseId': 'VLPL_baris_mix',
                                'browseEndpointContextSupportedConfigs': {
                                  'browseEndpointContextMusicConfig': {
                                    'pageType': 'MUSIC_PAGE_TYPE_PLAYLIST',
                                  },
                                },
                              },
                            },
                            'flexColumns': [
                              {
                                'musicResponsiveListItemFlexColumnRenderer': {
                                  'text': {
                                    'runs': [
                                      {'text': 'River North Essentials'},
                                    ],
                                  },
                                },
                              },
                              {
                                'musicResponsiveListItemFlexColumnRenderer': {
                                  'text': {
                                    'runs': [
                                      {'text': 'Playlist • 40 songs'},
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
                  {
                    'musicShelfRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'Other results'},
                        ],
                      },
                      'contents': [
                        _responsiveSong(
                          videoId: 'other_song_099',
                          title: 'Blue Skies',
                          subtitle: 'Song • Valley Road • 2:55',
                        ),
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

Map<String, dynamic> _responsiveSong({
  required String videoId,
  required String title,
  required String subtitle,
}) => {
  'musicResponsiveListItemRenderer': {
    'playlistItemData': {'videoId': videoId},
    'thumbnail': {
      'musicThumbnailRenderer': {
        'thumbnail': {
          'thumbnails': [
            {
              'url': 'https://img.example/$videoId.jpg',
              'width': 120,
              'height': 120,
            },
          ],
        },
      },
    },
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
                    'watchEndpointMusicSupportedConfigs': {
                      'watchEndpointMusicConfig': {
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
              {'text': subtitle},
            ],
          },
        },
      },
    ],
  },
};

Map<String, dynamic> _responsiveVideo({
  required String videoId,
  required String title,
  required String subtitle,
}) => {
  'musicResponsiveListItemRenderer': {
    'playlistItemData': {'videoId': videoId},
    'thumbnail': {
      'musicThumbnailRenderer': {
        'thumbnail': {
          'thumbnails': [
            {
              'url': 'https://img.example/$videoId.jpg',
              'width': 320,
              'height': 180,
            },
          ],
        },
      },
    },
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
                    'watchEndpointMusicSupportedConfigs': {
                      'watchEndpointMusicConfig': {
                        'musicVideoType': 'MUSIC_VIDEO_TYPE_UGC',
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
              {'text': subtitle},
            ],
          },
        },
      },
    ],
  },
};
