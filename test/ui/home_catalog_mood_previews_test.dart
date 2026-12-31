import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/home_adapter.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/production_app.dart';
import 'package:ytmusic_client/ui/widgets/home_layout_editor_dialog.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

Map<String, dynamic> _trackCard(
  String videoId,
  String title,
  String artist, {
  bool withThumb = true,
}) => {
  'musicTwoRowItemRenderer': {
    'title': {
      'runs': [
        {'text': title},
      ],
    },
    'subtitle': {
      'runs': [
        {'text': artist},
      ],
    },
    'navigationEndpoint': {
      'watchEndpoint': {'videoId': videoId},
    },
    if (withThumb)
      'thumbnailRenderer': {
        'musicThumbnailRenderer': {
          'thumbnail': {
            'thumbnails': [
              {
                'url': 'https://lh3.googleusercontent.com/$videoId=w226',
                'width': 226,
                'height': 226,
              },
            ],
          },
        },
      },
  },
};

Map<String, dynamic> _artistCard(String browseId, String name) => {
  'musicTwoRowItemRenderer': {
    'title': {
      'runs': [
        {'text': name},
      ],
    },
    'subtitle': {
      'runs': [
        {'text': '1.2M subscribers'},
      ],
    },
    'navigationEndpoint': {
      'browseEndpoint': {
        'browseId': browseId,
        'browseEndpointContextSupportedConfigs': {
          'browseEndpointContextMusicConfig': {
            'pageType': 'MUSIC_PAGE_TYPE_ARTIST',
          },
        },
      },
    },
    'thumbnailRenderer': {
      'musicThumbnailRenderer': {
        'thumbnail': {
          'thumbnails': [
            {
              'url': 'https://lh3.googleusercontent.com/$browseId=w226',
              'width': 226,
              'height': 226,
            },
          ],
        },
      },
    },
  },
};

Map<String, dynamic> _playlistCardNoThumb(String browseId, String title) => {
  'musicTwoRowItemRenderer': {
    'title': {
      'runs': [
        {'text': title},
      ],
    },
    'subtitle': {
      'runs': [
        {'text': 'Playlist'},
      ],
    },
    'navigationEndpoint': {
      'browseEndpoint': {
        'browseId': browseId,
        'browseEndpointContextSupportedConfigs': {
          'browseEndpointContextMusicConfig': {
            'pageType': 'MUSIC_PAGE_TYPE_PLAYLIST',
          },
        },
      },
    },
  },
};

Map<String, dynamic> _shelfJson(
  String title,
  List<Map<String, dynamic>> items,
) => {
  'musicCarouselShelfRenderer': {
    'header': {
      'musicCarouselShelfBasicHeaderRenderer': {
        'title': {
          'runs': [
            {'text': title},
          ],
        },
      },
    },
    'contents': items,
  },
};

Map<String, dynamic> _homePage1Payload({
  bool includeContinuation = true,
  bool includeMissingCoverShelf = true,
}) => {
  'contents': {
    'singleColumnBrowseResultsRenderer': {
      'tabs': [
        {
          'tabRenderer': {
            'content': {
              'sectionListRenderer': {
                'header': {
                  'chipCloudRenderer': {
                    'chips': [
                      {
                        'chipCloudChipRenderer': {
                          'text': {
                            'runs': [
                              {'text': 'Energize'},
                            ],
                          },
                          'isSelected': false,
                          'navigationEndpoint': {
                            'browseEndpoint': {
                              'browseId': 'FEmusic_home',
                              'params': 'mood_energize',
                            },
                          },
                        },
                      },
                      {
                        'chipCloudChipRenderer': {
                          'text': {
                            'runs': [
                              {'text': 'Relax'},
                            ],
                          },
                          'isSelected': false,
                          'navigationEndpoint': {
                            'browseEndpoint': {
                              'browseId': 'FEmusic_home',
                              'params': 'mood_relax',
                            },
                          },
                        },
                      },
                    ],
                  },
                },
                'contents': [
                  _shelfJson('Listen again', [
                    _trackCard('la_1', 'Song 1', 'Artist 1'),
                    _trackCard('la_2', 'Song 2', 'Artist 2'),
                    _trackCard('la_3', 'Song 3', 'Artist 3'),
                    _trackCard('la_4', 'Song 4', 'Artist 4'),
                    _trackCard('la_5', 'Song 5', 'Artist 5'),
                  ]),
                  _shelfJson('Quick picks', [
                    _trackCard('qp_1', 'Pick 1', 'Artist P'),
                  ]),
                  _shelfJson('Recommended artists', [
                    _artistCard('UC_art_1', 'Daft Punk'),
                    _artistCard('UC_art_2', 'Parcels'),
                  ]),
                  if (includeMissingCoverShelf)
                    _shelfJson('From the community', [
                      _playlistCardNoThumb('VLPL_nocover_1', 'Community Mix'),
                    ]),
                  if (includeContinuation)
                    {
                      'continuationItemRenderer': {
                        'continuationEndpoint': {
                          'continuationCommand': {'token': 'home_cont_p2'},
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

Map<String, dynamic> _homePage2ContinuationPayload() => {
  'continuationContents': {
    'sectionListContinuation': {
      'contents': [
        _shelfJson('Recaps', [
          _trackCard('rc_1', 'Recap Song 1', 'Recap Artist'),
          _trackCard('rc_2', 'Recap Song 2', 'Recap Artist'),
        ]),
        _shelfJson('Soothing tunes', [
          _trackCard('st_1', 'Calm Song', 'Ambient Artist'),
        ]),
      ],
    },
  },
};

Map<String, dynamic> _homeEnergizeFilteredPayload() => {
  'contents': {
    'singleColumnBrowseResultsRenderer': {
      'tabs': [
        {
          'tabRenderer': {
            'content': {
              'sectionListRenderer': {
                'header': {
                  'chipCloudRenderer': {
                    'chips': [
                      {
                        'chipCloudChipRenderer': {
                          'text': {
                            'runs': [
                              {'text': 'Energize'},
                            ],
                          },
                          'isSelected': true,
                          'navigationEndpoint': {
                            'browseEndpoint': {
                              'browseId': 'FEmusic_home',
                              'params': 'mood_energize',
                            },
                          },
                        },
                      },
                      {
                        'chipCloudChipRenderer': {
                          'text': {
                            'runs': [
                              {'text': 'Relax'},
                            ],
                          },
                          'isSelected': false,
                          'navigationEndpoint': {
                            'browseEndpoint': {
                              'browseId': 'FEmusic_home',
                              'params': 'mood_relax',
                            },
                          },
                        },
                      },
                    ],
                  },
                },
                'contents': [
                  _shelfJson('Workout mixes', [
                    _trackCard('wk_1', 'High Voltage', 'Energy Crew'),
                  ]),
                ],
              },
            },
          },
        },
      ],
    },
  },
};

void main() {
  group('1. Home mood chips parser, smart local shelves, and catalog model', () {
    test('HomeAdapter parses chipCloudRenderer mood chips and continuationItemRenderer token', () {
      final feed = HomeAdapter.parseHomeResponse(_homePage1Payload());
      expect(feed.moodChips, hasLength(2));
      expect(feed.moodChips[0].label, 'Energize');
      expect(feed.moodChips[0].params, 'mood_energize');
      expect(feed.moodChips[1].label, 'Relax');
      expect(feed.continuation, 'home_cont_p2');
    });

    test('HomeSmartShelvesBuilder builds all 7 smart local shelves accurately and keeps empty ones empty', () {
      final now = DateTime(2026, 12, 30, 23, 0);
      const albumA = AlbumRef(name: 'Discovery', id: 'MPRE_disc');
      const trackA1 = Track(
        videoId: 'v_disc_1',
        title: 'One More Time',
        artists: [ArtistRef(name: 'Daft Punk', id: 'UC_dp')],
        album: albumA,
        thumbnails: [
          Thumbnail(
            url: 'https://lh3.googleusercontent.com/disc1=w226',
            width: 226,
            height: 226,
          ),
        ],
      );
      const trackNew = Track(
        videoId: 'v_new_dp',
        title: 'Fresh Single',
        artists: [ArtistRef(name: 'Daft Punk', id: 'UC_dp')],
        thumbnails: [
          Thumbnail(
            url: 'https://lh3.googleusercontent.com/newdp=w226',
            width: 226,
            height: 226,
          ),
        ],
      );

      // Empty local history/pins + 1-row feed -> all local shelves empty.
      final emptyBuilt = HomeSmartShelvesBuilder.build(
        feed: const HomeFeed(rows: []),
        homeSessions: const [],
        analyticsSummary: AnalyticsSummary.empty(),
        artistProfileLookup: (_) => null,
        pinnedTracks: const [],
        userPinnedPlaylists: const [],
        allPlaylists: const [],
        playlistCoverLookup: (_) => null,
        now: now,
      );
      for (final key in HomeShelfKey.allLocalShelfKeys) {
        expect(emptyBuilt[key]!.hasItems, isFalse);
      }

      // Populated sessions (including 00:30 midnight wrap within ±2h of 23:00),
      // repeated album listens, new release matching user artist, and pins.
      final sessions = [
        ListeningSessionRecord(
          id: 's1',
          videoId: 'v_disc_1',
          title: 'One More Time',
          artistLabel: 'Daft Punk',
          startedAtMs: DateTime(2026, 12, 30, 0, 30).millisecondsSinceEpoch,
          activeMs: 180000,
          source: AnalyticsSource.home,
          offline: false,
          outcome: PlayEventOutcome.completed,
          deviceId: 'dev',
          appVersion: '1.4.0',
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
        ListeningSessionRecord(
          id: 's2',
          videoId: 'v_disc_1',
          title: 'One More Time',
          artistLabel: 'Daft Punk',
          startedAtMs: DateTime(2026, 12, 29, 22, 15).millisecondsSinceEpoch,
          activeMs: 200000,
          source: AnalyticsSource.home,
          offline: false,
          outcome: PlayEventOutcome.completed,
          deviceId: 'dev',
          appVersion: '1.4.0',
          createdAtMs: 2,
          updatedAtMs: 2,
        ),
      ];

      final built = HomeSmartShelvesBuilder.build(
        feed: HomeFeed(
          rows: [
            const FeedRow(
              title: 'Listen again',
              items: [FeedTrack(track: trackA1)],
            ),
            const FeedRow(
              title: 'New releases',
              items: [FeedTrack(track: trackNew)],
            ),
          ],
        ),
        homeSessions: sessions,
        analyticsSummary: AnalyticsSummary.empty(),
        artistProfileLookup: (name) => name.toLowerCase() == 'daft punk'
            ? const ArtistProfileCacheEntry(
                artistName: 'Daft Punk',
                browseId: 'UC_dp',
                avatarUrl: 'https://lh3.googleusercontent.com/dp_avatar=w226',
              )
            : null,
        pinnedTracks: const [trackA1],
        userPinnedPlaylists: const [
          LibraryPlaylist(
            browseId: 'VLPL_pin_1',
            title: 'Night Drive',
            isPinned: true,
          ),
        ],
        allPlaylists: const [],
        playlistCoverLookup: (_) => null,
        now: now,
      );

      expect(built[HomeShelfKey.localHighlights]!.hasItems, isTrue);
      expect(built[HomeShelfKey.localRecentCollections]!.hasItems, isTrue);
      expect(built[HomeShelfKey.localWeeklyArtists]!.hasItems, isTrue);
      expect(built[HomeShelfKey.localWeeklyArtists]!.isArtistShelf, isTrue);
      expect(
        built[HomeShelfKey.localWeeklyArtists]!.previewThumbs,
        contains('https://lh3.googleusercontent.com/dp_avatar=w226'),
      );
      expect(built[HomeShelfKey.localHeavyRotation]!.hasItems, isTrue);
      expect(built[HomeShelfKey.localNewFromArtists]!.hasItems, isTrue);
      expect(built[HomeShelfKey.localTimeOfDay]!.hasItems, isTrue);
      expect(built[HomeShelfKey.localShortcuts]!.items, hasLength(2));
    });

    test('Heavy rotation, New from your artists, and Shortcuts populate 4+ items and 4 stacked preview covers from liked tracks, feed albums, and library playlists', () {
      final now = DateTime(2026, 12, 30, 23, 0);
      Track makeLiked(String id, String artist, String albumId, String album) =>
          Track(
            videoId: id,
            title: 'Song $id',
            artists: [ArtistRef(name: artist)],
            album: AlbumRef(name: album, id: albumId),
            thumbnails: [
              Thumbnail(
                url: 'https://lh3.googleusercontent.com/$id=w226',
                width: 226,
                height: 226,
              ),
            ],
          );

      final likedTracks = [
        makeLiked('lk1', 'YENA', 'MPRE_a1', 'HATE XX'),
        makeLiked('lk2', 'YENA', 'MPRE_a1', 'HATE XX'),
        makeLiked('lk3', 'TV Girl', 'MPRE_a2', 'Who Really Cares'),
        makeLiked('lk4', 'TV Girl', 'MPRE_a2', 'Who Really Cares'),
        makeLiked('lk5', 'Daft Punk', 'MPRE_a3', 'Discovery'),
        makeLiked('lk6', 'Daft Punk', 'MPRE_a3', 'Discovery'),
        makeLiked('lk7', 'Alex G', 'MPRE_a4', 'Trick'),
        makeLiked('lk8', 'Alex G', 'MPRE_a4', 'Trick'),
      ];

      final feed = HomeFeed(
        rows: [
          FeedRow(
            title: 'Recommended albums',
            items: [
              for (final (id, subtitle, title) in const [
                ('MPRE_n1', 'Album • YENA', 'Good Morning'),
                ('MPRE_n2', 'EP • TV Girl', 'French Exit'),
                (
                  'MPRE_n3',
                  'Album • Daft Punk • 2013',
                  'Random Access Memories',
                ),
                ('MPRE_n4', 'Alex G', 'God Save the Animals'),
              ])
                FeedAlbum(
                  browseId: id,
                  album: AlbumRef(name: title, id: id),
                  subtitle: subtitle,
                  thumbnails: [
                    Thumbnail(
                      url: 'https://lh3.googleusercontent.com/$id=w226',
                      width: 226,
                      height: 226,
                    ),
                  ],
                ),
            ],
          ),
        ],
      );

      // Zero user signals must still leave artist-based smart shelves empty
      // even when the feed contains personal shelves.
      final zeroUserBuilt = HomeSmartShelvesBuilder.build(
        feed: feed,
        homeSessions: const [],
        analyticsSummary: AnalyticsSummary.empty(),
        artistProfileLookup: (_) => null,
        pinnedTracks: const [],
        userPinnedPlaylists: const [],
        allPlaylists: const [],
        playlistCoverLookup: (_) => null,
        now: now,
      );
      expect(zeroUserBuilt[HomeShelfKey.localHeavyRotation]!.hasItems, isFalse);
      expect(
        zeroUserBuilt[HomeShelfKey.localNewFromArtists]!.hasItems,
        isFalse,
      );

      final playlists = [
        for (var i = 1; i <= 5; i++)
          LibraryPlaylist(
            browseId: 'VLPL_sc_$i',
            title: 'Playlist $i',
            isEditable: true,
            thumbnails: [
              Thumbnail(
                url: 'https://lh3.googleusercontent.com/pl_$i=w226',
                width: 226,
                height: 226,
              ),
            ],
          ),
      ];

      final built = HomeSmartShelvesBuilder.build(
        feed: feed,
        homeSessions: const [],
        analyticsSummary: AnalyticsSummary.empty(),
        artistProfileLookup: (_) => null,
        likedTracks: likedTracks,
        pinnedTracks: const [],
        userPinnedPlaylists: [playlists.first.copyWith(isPinned: true)],
        allPlaylists: playlists,
        playlistCoverLookup: (_) => null,
        now: now,
      );

      expect(
        built[HomeShelfKey.localHeavyRotation]!.items.length,
        greaterThanOrEqualTo(4),
      );
      expect(
        built[HomeShelfKey.localHeavyRotation]!.previewThumbs,
        hasLength(4),
      );
      expect(
        built[HomeShelfKey.localNewFromArtists]!.items.length,
        greaterThanOrEqualTo(4),
      );
      expect(
        built[HomeShelfKey.localNewFromArtists]!.previewThumbs,
        hasLength(4),
      );
      expect(
        built[HomeShelfKey.localShortcuts]!.items.length,
        greaterThanOrEqualTo(4),
      );
      expect(built[HomeShelfKey.localShortcuts]!.previewThumbs, hasLength(4));
    });

    test('HomeLayoutPreferences defaults showMoodFilters to false, saves up to 4 discovered thumbs, and keeps discoveredShelves on reset', () {
      expect(HomeLayoutPreferences.defaults.showMoodFilters, isFalse);

      final parsed = HomeAdapter.parseHomeResponse(_homePage1Payload());
      var prefs = HomeLayoutPreferences.defaults
          .withMoodFilters(true)
          .mergeDiscoveredYouTubeShelves(parsed.rows, seenAtMs: 1000);

      final listenShelf = prefs.discoveredShelves['shelf:listen_again'];
      expect(listenShelf, isNotNull);
      expect(listenShelf!.previewThumbs, hasLength(4));
      expect(
        prefs.discoveredShelves['shelf:recommended_artists']?.isArtistShelf,
        isTrue,
      );

      // JSON persistence round-trip preserves everything.
      final restored = HomeLayoutPreferences.fromJson(prefs.toJson());
      expect(restored.showMoodFilters, isTrue);
      expect(restored.discoveredShelves.keys, prefs.discoveredShelves.keys);

      // Resetting restores showMoodFilters=false while keeping discovered catalog.
      final reset = restored.resetToDefault();
      expect(reset.showMoodFilters, isFalse);
      expect(reset.order, isEmpty);
      expect(reset.hidden, isEmpty);
      expect(reset.discoveredShelves, isNotEmpty);
    });
  });

  group('2. Mood filters, auto-continuation discovery, cached missing shelves, and visual previews', () {
    testWidgets(
      'Mood filters stay OFF by default, toggle ON to filter & reset Home, auto-discover continuation shelves, keep absent YT shelves with "Bugünkü akışta yok", and render all 4 preview modes',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var secondDayOmitContinuation = false;
        final store = InMemorySettingsStore();
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/browse')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            if (body['continuation'] == 'home_cont_p2') {
              return http.Response(
                jsonEncode(_homePage2ContinuationPayload()),
                200,
                headers: _jsonHeaders,
              );
            }
            if (body['browseId'] == 'FEmusic_home') {
              if (body['params'] == 'mood_energize') {
                return http.Response(
                  jsonEncode(_homeEnergizeFilteredPayload()),
                  200,
                  headers: _jsonHeaders,
                );
              }
              return http.Response(
                jsonEncode(
                  _homePage1Payload(
                    includeContinuation: !secondDayOmitContinuation,
                    includeMissingCoverShelf: !secondDayOmitContinuation,
                  ),
                ),
                200,
                headers: _jsonHeaders,
              );
            }
          }
          return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
        });

        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          settingsStore: store,
          credentialStore: signedInCredentialStore(),
          httpClient: mockHttp,
          audioEngine: FakeAudioEngine(),
        );
        await tester.runAsync(() async {
          await app.init();
          await app.settings.setPerformanceMode(true);
          await app.settings.setLocaleCode('tr');
          await app.home.refresh();
          // Let background continuation discovery finish.
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        addTearDown(() => tester.runAsync(app.dispose));

        await tester.pumpWidget(
          ProductionApp(appState: app, enableStartupSplash: false),
        );
        await tester.pumpAndSettle();

        // 1. Mood filters OFF by default -> NO mood chips on Home.
        expect(app.settings.homeLayout.showMoodFilters, isFalse);
        expect(find.byKey(const Key('home_mood_chips_bar')), findsNothing);

        // Continuation shelves (Recaps / Özetler, Soothing tunes / Dingin melodiler)
        // were auto-discovered and stored in the local shelf catalog!
        expect(
          app.settings.homeLayout.discoveredShelves.containsKey('shelf:recaps'),
          isTrue,
        );
        expect(
          app.settings.homeLayout.discoveredShelves.containsKey(
            'shelf:soothing_tunes',
          ),
          isTrue,
        );
        // Empty local shelves (e.g. Bu saatlerde, Kısayollar) NEVER render empty titles on Home!
        expect(find.text(AppStrings.tr.homeShelfTimeOfDayTitle), findsNothing);
        expect(find.text(AppStrings.tr.homeShelfShortcutsTitle), findsNothing);

        // 2. Open "Edit Home" dialog directly to inspect top Mood Filters card & all 4 visual preview modes.
        final ctx = tester.element(find.byType(Navigator).first);
        showHomeLayoutEditorDialog(ctx, appState: app, strings: AppStrings.tr);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('home_editor_mood_filters_card')),
          findsOneWidget,
        );
        expect(find.text(AppStrings.tr.homeMoodFiltersTitle), findsOneWidget);
        expect(
          find.text(AppStrings.tr.homeMoodFiltersSubtitle),
          findsOneWidget,
        );
        final moodSwitch = tester.widget<Switch>(
          find.byKey(const Key('home_editor_mood_filters_switch')),
        );
        expect(moodSwitch.value, isFalse);

        // Verify empty local shelf preview icon + "Dinledikçe dolar" note (Bu saatlerde).
        final listFinder = find.byKey(const Key('home_editor_reorder_list'));
        await tester.scrollUntilVisible(
          find.byKey(const Key('home_editor_preview_icon_local:time_of_day')),
          200,
          scrollable: find.descendant(
            of: listFinder,
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          find.byKey(const Key('home_editor_preview_icon_local:time_of_day')),
          findsOneWidget,
        );
        expect(
          find.textContaining(AppStrings.tr.homeShelfFillsAsYouListen),
          findsWidgets,
        );

        // Verify stacked 4-cover preview for Listen again (`shelf:listen_again`).
        await tester.scrollUntilVisible(
          find.byKey(const Key('home_editor_preview_stack_shelf:listen_again')),
          200,
          scrollable: find.descendant(
            of: listFinder,
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          find.byKey(const Key('home_editor_preview_stack_shelf:listen_again')),
          findsOneWidget,
        );

        // Verify circular artist avatar preview for Recommended artists (`shelf:recommended_artists`).
        await tester.scrollUntilVisible(
          find.byKey(
            const Key('home_editor_preview_artist_shelf:recommended_artists'),
          ),
          200,
          scrollable: find.descendant(
            of: listFinder,
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          find.byKey(
            const Key('home_editor_preview_artist_shelf:recommended_artists'),
          ),
          findsOneWidget,
        );

        // Verify overlapping muted music-note placeholders for shelf missing covers (`shelf:from_the_community`).
        await tester.scrollUntilVisible(
          find.byKey(
            const Key(
              'home_editor_preview_placeholder_shelf:from_the_community',
            ),
          ),
          200,
          scrollable: find.descendant(
            of: listFinder,
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          find.byKey(
            const Key(
              'home_editor_preview_placeholder_shelf:from_the_community',
            ),
          ),
          findsOneWidget,
        );

        // 3. Turn ON Mood Filters and close editor with "Bitti".
        await tester.tap(
          find.byKey(const Key('home_editor_mood_filters_switch')),
        );
        await tester.pumpAndSettle();
        expect(app.settings.homeLayout.showMoodFilters, isTrue);

        await tester.tap(find.byKey(const Key('home_editor_done_btn')));
        await tester.pumpAndSettle();

        // Mood chips row now appears at top of Home!
        expect(find.byKey(const Key('home_mood_chips_bar')), findsOneWidget);
        expect(
          find.byKey(const Key('home_mood_chip_mood_energize')),
          findsOneWidget,
        );

        // Tap "Energize" chip -> narrows Home feed to "Workout mixes" (Antrenman miksleri).
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const Key('home_mood_chip_mood_energize')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 40));
        });
        await tester.pumpAndSettle();
        expect(app.home.snapshot.activeMoodChipParams, 'mood_energize');
        expect(find.text('Antrenman miksleri'), findsOneWidget);

        // Tap "Energize" again -> clears filter and restores normal Home feed!
        await tester.tap(find.byKey(const Key('home_mood_chip_mood_energize')));
        await tester.pumpAndSettle();
        expect(app.home.snapshot.activeMoodChipParams, isNull);
        expect(find.text('Tekrar dinle'), findsOneWidget);

        // 4. Simulate a later day where Recaps & From the community are NOT in today's YT response.
        secondDayOmitContinuation = true;
        await tester.runAsync(() async {
          await app.home.refresh();
          await Future<void>.delayed(const Duration(milliseconds: 40));
        });
        await tester.pumpAndSettle();

        // Not drawn on Home...
        expect(find.text('Özetler'), findsNothing);

        // ...but preserved in Edit Home with "YouTube Music’ten · Bugünkü akışta yok"!
        showHomeLayoutEditorDialog(ctx, appState: app, strings: AppStrings.tr);
        await tester.pumpAndSettle();
        final listFinder2 = find.byKey(const Key('home_editor_reorder_list'));
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('home_editor_row_shelf:recaps')),
          240,
          scrollable: find.descendant(
            of: listFinder2,
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          find.byKey(const ValueKey('home_editor_row_shelf:recaps')),
          findsOneWidget,
        );
        expect(find.text(AppStrings.tr.homeShelfNotInTodayFeed), findsWidgets);

        // Close via Escape cleanly.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('home_layout_editor_dialog')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Quick Access stays stable across multi-page background continuations and refreshes without rotating into unrelated discovery shelves',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        Map<String, dynamic> page1() => {
          'contents': {
            'singleColumnBrowseResultsRenderer': {
              'tabs': [
                {
                  'tabRenderer': {
                    'content': {
                      'sectionListRenderer': {
                        'contents': [
                          _shelfJson('Listen again', [
                            for (var i = 1; i <= 9; i++)
                              _trackCard(
                                'pers_$i',
                                'Personal Track $i',
                                'My Artist $i',
                              ),
                          ]),
                          _shelfJson('Quick picks', [
                            for (var i = 10; i <= 18; i++)
                              _trackCard(
                                'pers_$i',
                                'Personal Track $i',
                                'My Artist $i',
                              ),
                          ]),
                          {
                            'continuationItemRenderer': {
                              'continuationEndpoint': {
                                'continuationCommand': {'token': 'cont_p2'},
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

        Map<String, dynamic> contPage(
          String shelfTitle,
          String prefix,
          String? nextToken,
        ) => {
          'continuationContents': {
            'sectionListContinuation': {
              'contents': [
                _shelfJson(shelfTitle, [
                  for (var i = 1; i <= 9; i++)
                    _trackCard(
                      '${prefix}_$i',
                      'Unrelated $prefix $i',
                      'Random Artist $i',
                    ),
                ]),
                if (nextToken != null)
                  {
                    'continuationItemRenderer': {
                      'continuationEndpoint': {
                        'continuationCommand': {'token': nextToken},
                      },
                    },
                  },
              ],
            },
          },
        };

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/browse')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final cont = body['continuation'] as String?;
            if (cont == 'cont_p2') {
              return http.Response(
                jsonEncode(contPage('Trending songs', 'trend', 'cont_p3')),
                200,
                headers: _jsonHeaders,
              );
            }
            if (cont == 'cont_p3') {
              return http.Response(
                jsonEncode(contPage('From the community', 'comm', 'cont_p4')),
                200,
                headers: _jsonHeaders,
              );
            }
            if (cont == 'cont_p4') {
              return http.Response(
                jsonEncode(contPage('Shows for you', 'show', null)),
                200,
                headers: _jsonHeaders,
              );
            }
            if (body['browseId'] == 'FEmusic_home') {
              return http.Response(
                jsonEncode(page1()),
                200,
                headers: _jsonHeaders,
              );
            }
          }
          return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
        });

        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          settingsStore: InMemorySettingsStore(),
          credentialStore: signedInCredentialStore(),
          httpClient: mockHttp,
          audioEngine: FakeAudioEngine(),
        );
        await tester.runAsync(() async {
          await app.init();
          await app.settings.setPerformanceMode(true);
          await app.home.refresh();
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        addTearDown(() => tester.runAsync(app.dispose));

        await tester.pumpWidget(
          ProductionApp(appState: app, enableStartupSplash: false),
        );
        await tester.pumpAndSettle();

        // All 4 pages (5 shelves) loaded in background, yet Quick Access Page 1
        // strictly shows Personal Track 1..9 — zero unrelated continuation songs!
        expect(app.home.snapshot.feed!.rows, hasLength(5));
        expect(app.home.initialPageRowCount, 2);
        final epochAfterInitialLoad = app.home.refreshEpoch;
        final pageView = find.byKey(const ValueKey('quick-access-page-view'));
        expect(
          find.descendant(
            of: pageView,
            matching: find.text('Personal Track 1'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: pageView,
            matching: find.text('Personal Track 9'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: pageView,
            matching: find.textContaining('Unrelated'),
          ),
          findsNothing,
        );

        // Trigger a manual refresh -> refreshEpoch advances by exactly 1 (never
        // incremented by the 3 background continuation pages) and Quick Access
        // stays strictly on Personal Track 1..9 without 3x reshuffle!
        await tester.runAsync(() async {
          await app.home.refresh();
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();
        expect(app.home.snapshot.feed!.rows, hasLength(5));
        expect(app.home.refreshEpoch, epochAfterInitialLoad + 1);
        expect(app.home.initialPageRowCount, 2);
        expect(
          find.descendant(
            of: pageView,
            matching: find.text('Personal Track 1'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: pageView,
            matching: find.textContaining('Unrelated'),
          ),
          findsNothing,
        );
      },
    );
  });
}
