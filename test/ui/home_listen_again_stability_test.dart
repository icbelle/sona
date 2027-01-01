import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/listening_session_dao.dart';
import 'package:ytmusic_client/core/storage/track_dao.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/production_app.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

ListeningSessionRecord _session({
  required String id,
  required String videoId,
  required String title,
  required String artist,
  String? albumId,
  String? albumName,
  String? thumbUrl,
  required int startedAtMs,
  int activeMs = 180000,
  PlayEventOutcome outcome = PlayEventOutcome.completed,
}) => ListeningSessionRecord(
  id: id,
  accountId: 'acc_primary',
  provider: 'youtubeMusic',
  videoId: videoId,
  title: title,
  artistLabel: artist,
  albumId: albumId,
  albumName: albumName,
  thumbnailUrl: thumbUrl,
  startedAtMs: startedAtMs,
  endedAtMs: startedAtMs + activeMs,
  activeMs: activeMs,
  trackDurationMs: 180000,
  source: AnalyticsSource.home,
  offline: false,
  outcome: outcome,
  deviceId: 'dev_test',
  appVersion: '1.6.0',
  createdAtMs: startedAtMs,
  updatedAtMs: startedAtMs + activeMs,
);

Map<String, dynamic> _shelf(String title, String vid, String song) => {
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
    'contents': [
      {
        'musicTwoRowItemRenderer': {
          'title': {
            'runs': [
              {'text': song},
            ],
          },
          'subtitle': {
            'runs': [
              {'text': 'Artist'},
            ],
          },
          'navigationEndpoint': {
            'watchEndpoint': {'videoId': vid},
          },
        },
      },
    ],
  },
};

void main() {
  group('Home "Yeniden dinleyin" stability & relevance regression', () {
    test('resolves directly from meaningful local sessions, excludes skips/errors, and stays 100% invariant across staggered Home/Likes/History waves', () {
      final baseMs = DateTime(2027, 1, 1, 20, 0).millisecondsSinceEpoch;
      final sessions = [
        // 2-second accidental skip on unrelated ambient album -> MUST be ignored!
        _session(
          id: 'skip_rain',
          videoId: 'vid_rain_1',
          title: 'Soft Falling Rain',
          artist: 'Robbins Island',
          albumId: 'MPREb_NATURE_SFX',
          albumName: 'Nature Sound Effects',
          thumbUrl: 'https://lh3.googleusercontent.com/rain=w226',
          startedAtMs: baseMs + 600000,
          activeMs: 2000,
          outcome: PlayEventOutcome.skipped,
        ),
        // Failed playback error on unrelated weather album -> MUST be ignored!
        _session(
          id: 'err_weather',
          videoId: 'vid_weather_1',
          title: 'Rainfall',
          artist: 'Weather Sounds',
          albumId: 'MPREb_WEATHER',
          albumName: 'Weather Sounds for Relaxation',
          thumbUrl: 'https://lh3.googleusercontent.com/weather=w226',
          startedAtMs: baseMs + 500000,
          activeMs: 0,
          outcome: PlayEventOutcome.error,
        ),
        // 4 real meaningful album listens in Sona
        _session(
          id: 'real_1',
          videoId: 'vid_sorry',
          title: 'Sorry',
          artist: 'Alex G',
          albumId: 'MPREb_DSU',
          albumName: 'DSU',
          thumbUrl: 'https://lh3.googleusercontent.com/dsu=w226',
          startedAtMs: baseMs + 400000,
        ),
        _session(
          id: 'real_2',
          videoId: 'vid_louise',
          title: 'Louise',
          artist: 'TV Girl',
          albumId: 'MPREb_FRENCH',
          albumName: 'French Exit',
          thumbUrl: 'https://lh3.googleusercontent.com/french=w226',
          startedAtMs: baseMs + 300000,
        ),
        _session(
          id: 'real_3',
          videoId: 'vid_hate',
          title: 'Hate Rodrigo',
          artist: 'YENA',
          albumId: 'MPREb_HATEXX',
          albumName: 'HATE XX',
          thumbUrl: 'https://lh3.googleusercontent.com/hatexx=w226',
          startedAtMs: baseMs + 200000,
        ),
        _session(
          id: 'real_4',
          videoId: 'vid_wrc',
          title: 'Not Allowed',
          artist: 'TV Girl',
          albumId: 'MPREb_WRC',
          albumName: 'Who Really Cares',
          thumbUrl: 'https://lh3.googleusercontent.com/wrc=w226',
          startedAtMs: baseMs + 100000,
        ),
      ];

      List<String> albumTitlesOf(Map<String, SmartHomeShelfData> built) =>
          built[HomeShelfKey.localRecentCollections]!.items
              .whereType<FeedAlbum>()
              .map((a) => a.album.name)
              .toList();

      // Wave 0: Frame 0 — ONLY local sessions loaded (no feed, no likes, no remote history!)
      final wave0 = HomeSmartShelvesBuilder.build(
        feed: null,
        homeSessions: sessions,
        analyticsSummary: AnalyticsSummary.empty(),
        artistProfileLookup: (_) => null,
        pinnedTracks: const [],
        userPinnedPlaylists: const [],
        allPlaylists: const [],
        playlistCoverLookup: (_) => null,
      );
      expect(albumTitlesOf(wave0), [
        'DSU',
        'French Exit',
        'HATE XX',
        'Who Really Cares',
      ]);

      // Wave 1: Home Page 1 + background continuation pages arrive
      final feedWithContinuations = HomeFeed(
        rows: [
          const FeedRow(
            title: 'Listen again',
            items: [
              FeedTrack(
                track: Track(
                  videoId: 'vid_louise',
                  title: 'Louise',
                  artists: [ArtistRef(name: 'TV Girl')],
                  album: AlbumRef(id: 'MPREb_FRENCH', name: 'French Exit'),
                ),
              ),
            ],
          ),
          const FeedRow(
            title: 'Trending',
            items: [
              FeedTrack(
                track: Track(
                  videoId: 'vid_cont_1',
                  title: 'Random Continuation Song',
                  artists: [ArtistRef(name: 'Random')],
                  album: AlbumRef(id: 'MPREb_RAND', name: 'Random Album'),
                ),
              ),
            ],
          ),
        ],
      );
      final wave1 = HomeSmartShelvesBuilder.build(
        feed: feedWithContinuations,
        initialPageRowCount: 1,
        homeSessions: sessions,
        analyticsSummary: AnalyticsSummary.empty(),
        artistProfileLookup: (_) => null,
        pinnedTracks: const [],
        userPinnedPlaylists: const [],
        allPlaylists: const [],
        playlistCoverLookup: (_) => null,
      );
      expect(albumTitlesOf(wave1), albumTitlesOf(wave0));

      // Wave 2: Liked tracks arrive
      final wave2 = HomeSmartShelvesBuilder.build(
        feed: feedWithContinuations,
        initialPageRowCount: 1,
        homeSessions: sessions,
        analyticsSummary: AnalyticsSummary.empty(),
        artistProfileLookup: (_) => null,
        likedTracks: const [
          Track(
            videoId: 'vid_liked_extra',
            title: 'Some Liked Song',
            artists: [ArtistRef(name: 'Someone')],
            album: AlbumRef(id: 'MPREb_LIKED', name: 'Liked Album'),
          ),
        ],
        pinnedTracks: const [],
        userPinnedPlaylists: const [],
        allPlaylists: const [],
        playlistCoverLookup: (_) => null,
      );
      expect(albumTitlesOf(wave2), albumTitlesOf(wave0));

      // Wave 3: Remote YouTube Music listeningHistory arrives containing unrelated
      // ambient/rain albums -> MUST NOT overwrite or pollute Yeniden dinleyin!
      final remoteHistory = const HomeFeed(
        rows: [
          FeedRow(
            title: 'Today',
            items: [
              FeedTrack(
                track: Track(
                  videoId: 'vid_remote_1',
                  title: 'Soft Falling Rain',
                  artists: [ArtistRef(name: 'Robbins Island')],
                  album: AlbumRef(
                    id: 'MPREb_NATURE_SFX',
                    name: 'Nature Sound Effects',
                  ),
                ),
              ),
              FeedTrack(
                track: Track(
                  videoId: 'vid_remote_2',
                  title: 'Teenage Dirtbag',
                  artists: [ArtistRef(name: 'Wheatus')],
                  album: AlbumRef(id: 'MPREb_WHEATUS', name: 'Wheatus'),
                ),
              ),
            ],
          ),
        ],
      );
      final wave3 = HomeSmartShelvesBuilder.build(
        feed: feedWithContinuations,
        initialPageRowCount: 1,
        homeSessions: sessions,
        analyticsSummary: AnalyticsSummary.empty(),
        artistProfileLookup: (_) => null,
        listeningHistory: remoteHistory,
        pinnedTracks: const [],
        userPinnedPlaylists: const [],
        allPlaylists: const [],
        playlistCoverLookup: (_) => null,
      );
      expect(albumTitlesOf(wave3), albumTitlesOf(wave0));
      expect(albumTitlesOf(wave3), isNot(contains('Nature Sound Effects')));
      expect(
        albumTitlesOf(wave3),
        isNot(contains('Weather Sounds for Relaxation')),
      );
      expect(albumTitlesOf(wave3), isNot(contains('Wheatus')));
    });

    test('fresh-install fallback prioritizes repeated albums in remote listeningHistory over single one-off entries', () {
      final history = const HomeFeed(
        rows: [
          FeedRow(
            title: 'Today',
            items: [
              FeedTrack(
                track: Track(
                  videoId: 'v_once',
                  title: 'One-off Rain',
                  artists: [ArtistRef(name: 'Rain')],
                  album: AlbumRef(id: 'MPREb_RAIN', name: 'Rain Sounds'),
                ),
              ),
              FeedTrack(
                track: Track(
                  videoId: 'v_rep_1',
                  title: 'Track 1',
                  artists: [ArtistRef(name: 'TV Girl')],
                  album: AlbumRef(id: 'MPREb_FE', name: 'French Exit'),
                ),
              ),
              FeedTrack(
                track: Track(
                  videoId: 'v_rep_2',
                  title: 'Track 2',
                  artists: [ArtistRef(name: 'TV Girl')],
                  album: AlbumRef(id: 'MPREb_FE', name: 'French Exit'),
                ),
              ),
            ],
          ),
        ],
      );

      final built = HomeSmartShelvesBuilder.build(
        feed: null,
        homeSessions: const [],
        analyticsSummary: AnalyticsSummary.empty(),
        artistProfileLookup: (_) => null,
        listeningHistory: history,
        pinnedTracks: const [],
        userPinnedPlaylists: const [],
        allPlaylists: const [],
        playlistCoverLookup: (_) => null,
      );
      final albums = built[HomeShelfKey.localRecentCollections]!.items
          .whereType<FeedAlbum>()
          .map((a) => a.album.name)
          .toList();
      expect(albums.first, 'French Exit');
    });

    test('HomeState batches multi-page continuations into a single notification and AppState.init(deferBackgroundWarmup: true) preloads Frame-0 homeSessions', () async {
      final db = await AppDatabase.openInMemory();
      addTearDown(db.close);

      const activeId = 'test_ytm_account';
      final credStore = signedInCredentialStore(id: activeId);

      final trackDao = TrackDao(db);
      final sessionDao = ListeningSessionDao(db);
      final t0 = DateTime(2027, 1, 1, 18, 0).toUtc().millisecondsSinceEpoch;
      await trackDao.upsertTrack(
        const Track(
          videoId: 'v_frame0',
          title: 'Sorry',
          artists: [ArtistRef(id: 'UC_AG', name: 'Alex G')],
          album: AlbumRef(
            id: 'MPREb_DSU',
            name: 'DSU',
            source: AlbumMetadataSource.verifiedYoutubeId,
          ),
          thumbnails: [
            Thumbnail(
              url: 'https://lh3.googleusercontent.com/dsu=w226',
              width: 226,
              height: 226,
            ),
          ],
          duration: Duration(seconds: 180),
        ),
      );
      await sessionDao.insertCompletedSession(
        ListeningSessionRecord(
          id: 'sess_f0',
          accountId: activeId,
          provider: 'youtubeMusic',
          videoId: 'v_frame0',
          title: 'Sorry',
          artistLabel: 'Alex G',
          startedAtMs: t0,
          endedAtMs: t0 + 180000,
          activeMs: 180000,
          trackDurationMs: 180000,
          source: AnalyticsSource.home,
          offline: false,
          outcome: PlayEventOutcome.completed,
          deviceId: 'dev_test',
          appVersion: '1.6.0',
          createdAtMs: t0,
          updatedAtMs: t0 + 180000,
        ),
      );

      final mockClient = MockClient((req) async {
        if (req.url.path.endsWith('/browse')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final cont = body['continuation']?.toString();
          if (cont == 'tok_2') {
            return http.Response(
              jsonEncode({
                'continuationContents': {
                  'sectionListContinuation': {
                    'contents': [
                      _shelf('Shelf P2', 'v_p2', 'Song P2'),
                      {
                        'continuationItemRenderer': {
                          'continuationEndpoint': {
                            'continuationCommand': {'token': 'tok_3'},
                          },
                        },
                      },
                    ],
                  },
                },
              }),
              200,
            );
          }
          if (cont == 'tok_3') {
            return http.Response(
              jsonEncode({
                'continuationContents': {
                  'sectionListContinuation': {
                    'contents': [
                      _shelf('Shelf P3', 'v_p3', 'Song P3'),
                      {
                        'continuationItemRenderer': {
                          'continuationEndpoint': {
                            'continuationCommand': {'token': 'tok_4'},
                          },
                        },
                      },
                    ],
                  },
                },
              }),
              200,
            );
          }
          if (cont == 'tok_4') {
            return http.Response(
              jsonEncode({
                'continuationContents': {
                  'sectionListContinuation': {
                    'contents': [_shelf('Shelf P4', 'v_p4', 'Song P4')],
                  },
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'contents': {
                'singleColumnBrowseResultsRenderer': {
                  'tabs': [
                    {
                      'tabRenderer': {
                        'content': {
                          'sectionListRenderer': {
                            'contents': [
                              _shelf('Listen again', 'v_p1', 'Song P1'),
                              {
                                'continuationItemRenderer': {
                                  'continuationEndpoint': {
                                    'continuationCommand': {'token': 'tok_2'},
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
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      });
      addTearDown(mockClient.close);

      final app = AppState(
        uiMode: UiMode.real,
        credentialStore: credStore,
        settingsStore: InMemorySettingsStore(),
        audioEngine: FakeAudioEngine(),
        httpClient: mockClient,
        database: db,
      );
      addTearDown(app.dispose);

      // 1. Frame-0 init preloads active account's homeSessions immediately!
      await app.init(deferBackgroundWarmup: true);
      expect(app.analytics.homeSessions, hasLength(1));
      expect(app.analytics.homeSessions.first.albumId, 'MPREb_DSU');
      expect(app.analytics.homeSessions.first.albumName, 'DSU');

      // 2. Multi-page continuations (3 extra pages) emit ONLY 1 batched
      //    notification after Page 1 finishes (never 3 separate storms!).
      var homeNotifications = 0;
      app.home.addListener(() => homeNotifications++);
      await app.home.refresh(silent: true);
      final afterPage1 = homeNotifications;
      // Wait for background continuation batch to complete
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        if ((app.home.snapshot.feed?.rows.length ?? 0) >= 4) break;
      }
      expect(app.home.snapshot.feed?.rows.length, 4);
      expect(app.home.initialPageRowCount, 1);
      expect(homeNotifications - afterPage1, 1);
    });

    testWidgets(
      'Quick Access stays anchored on silent post-splash refresh, prioritizes Listen again over Quick picks, and updates on manual refresh',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        Map<String, dynamic> trackItem(
          String id,
          String title,
          String artist,
        ) => {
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
              'watchEndpoint': {'videoId': id},
            },
          },
        };

        Map<String, dynamic> shelfJson(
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

        Map<String, dynamic> homeResponse(List<Map<String, dynamic>> shelves) =>
            {
              'contents': {
                'singleColumnBrowseResultsRenderer': {
                  'tabs': [
                    {
                      'tabRenderer': {
                        'content': {
                          'sectionListRenderer': {'contents': shelves},
                        },
                      },
                    },
                  ],
                },
              },
            };

        var phase = 1;
        final sharedSettings = InMemorySettingsStore();
        final mockClient = MockClient((req) async {
          if (req.url.path.endsWith('/browse')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            if (body['browseId'] == 'FEmusic_home') {
              if (phase == 1) {
                return http.Response(
                  jsonEncode(
                    homeResponse([
                      shelfJson('Listen again', [
                        for (var i = 1; i <= 10; i++)
                          trackItem(
                            'cached_$i',
                            'Cached Track $i',
                            'Artist $i',
                          ),
                      ]),
                    ]),
                  ),
                  200,
                );
              }
              // Live response puts Quick picks BEFORE Listen again with new tracks.
              return http.Response(
                jsonEncode(
                  homeResponse([
                    shelfJson('Quick picks', [
                      for (var i = 1; i <= 9; i++)
                        trackItem('qp_$i', 'Random Pick $i', 'Random $i'),
                    ]),
                    shelfJson('Listen again', [
                      for (var i = 1; i <= 10; i++)
                        trackItem('live_$i', 'Live Replay $i', 'Artist $i'),
                    ]),
                  ]),
                ),
                200,
              );
            }
          }
          return http.Response('{}', 200);
        });
        addTearDown(mockClient.close);

        // Session 1: populate cachedHomeFeed with 10 Listen again items.
        final db1 = await AppDatabase.openInMemory();
        final run1 = AppState(
          uiMode: UiMode.real,
          credentialStore: signedInCredentialStore(),
          settingsStore: sharedSettings,
          audioEngine: FakeAudioEngine(),
          httpClient: mockClient,
          database: db1,
        );
        await tester.runAsync(() async {
          await run1.init();
          await run1.settings.setPerformanceMode(true);
          await run1.home.refresh();
          await run1.home.flushPendingCache();
          await run1.dispose();
          await db1.close();
        });

        // Session 2: cold restart with deferBackgroundWarmup: true.
        phase = 2;
        final db2 = await AppDatabase.openInMemory();
        final run2 = AppState(
          uiMode: UiMode.real,
          credentialStore: signedInCredentialStore(),
          settingsStore: sharedSettings,
          audioEngine: FakeAudioEngine(),
          httpClient: mockClient,
          database: db2,
        );
        addTearDown(() async {
          await tester.runAsync(() async {
            await run2.dispose();
            await db2.close();
          });
        });

        await tester.runAsync(() => run2.init(deferBackgroundWarmup: true));
        await tester.pumpWidget(
          ProductionApp(appState: run2, enableStartupSplash: false),
        );
        await tester.pumpAndSettle();

        final pageView = find.byKey(const ValueKey('quick-access-page-view'));
        expect(
          find.descendant(of: pageView, matching: find.text('Cached Track 1')),
          findsOneWidget,
        );
        final epochBeforeSilent = run2.home.refreshEpoch;

        // Silent post-splash refresh finishes with completely different tracks:
        // Quick Access MUST NOT snap/flash away from Cached Track 1..9 or bump refreshEpoch!
        await tester.runAsync(() => run2.home.refresh(silent: true));
        await tester.pumpAndSettle();
        expect(run2.home.isShowingCachedFeed, isFalse);
        expect(run2.home.refreshEpoch, epochBeforeSilent);
        expect(
          find.descendant(of: pageView, matching: find.text('Cached Track 1')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: pageView, matching: find.text('Live Replay 1')),
          findsNothing,
        );
        expect(
          find.descendant(of: pageView, matching: find.text('Random Pick 1')),
          findsNothing,
        );

        // Explicit manual refresh updates Quick Access immediately AND strictly
        // prioritizes Tier-1 "Listen again" ahead of Tier-2 "Quick picks" even
        // though "Quick picks" appeared first in YouTube Music's JSON!
        await tester.runAsync(() => run2.home.refresh());
        await tester.pumpAndSettle();
        expect(run2.home.refreshEpoch, epochBeforeSilent + 1);
        expect(
          find.descendant(of: pageView, matching: find.text('Live Replay 1')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: pageView, matching: find.text('Random Pick 1')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Compact TrackArtwork keeps decoded image without flash or re-fetch when YouTube refreshes signed ?sqp= query tokens',
      (tester) async {
        TrackArtwork.clearResolvedCacheForTest();
        addTearDown(TrackArtwork.clearResolvedCacheForTest);

        final onePixelPng = base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/PchI7wAAAABJRU5ErkJggg==',
        );
        final requestedUrls = <String>[];

        ImageProvider<Object> providerFor(String url) {
          requestedUrls.add(url);
          return MemoryImage(onePixelPng);
        }

        const urlA =
            'https://i.ytimg.com/vi/N2JWlNxGw8M/hq720.jpg?sqp=tokenA&rs=sigA';
        const urlB =
            'https://i.ytimg.com/vi/N2JWlNxGw8M/hq720.jpg?sqp=tokenB&rs=sigB';

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TrackArtwork(
                url: urlA,
                size: 60,
                imageProviderOverride: providerFor,
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(RawImage), findsOneWidget);
        expect(requestedUrls, [urlA]);

        // Update to same canonical YouTube video thumbnail with a new signed token.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TrackArtwork(
                url: urlB,
                size: 60,
                imageProviderOverride: providerFor,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(RawImage), findsOneWidget);
        expect(requestedUrls, [urlA]);
      },
    );
  });
}
