import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/library_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/screens/playlist_detail_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';

import '../helpers/fake_audio_engine.dart';

Map<String, dynamic> _trackRow(
  String videoId, {
  String? title,
  String? setVideoId,
  String artist = 'Test Artist',
  String duration = '3:15',
}) {
  return {
    'musicResponsiveListItemRenderer': {
      'playlistItemData': {
        'videoId': videoId,
        'playlistSetVideoId': ?setVideoId,
      },
      'flexColumns': [
        {
          'musicResponsiveListItemFlexColumnRenderer': {
            'text': {
              'runs': [
                {
                  'text': title ?? 'Track $videoId',
                  'navigationEndpoint': {
                    'watchEndpoint': {'videoId': videoId},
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
                {'text': artist},
                {'text': ' • '},
                {'text': duration},
              ],
            },
          },
        },
      ],
    },
  };
}

Map<String, dynamic> _continuationItem(String token) {
  return {
    'continuationItemRenderer': {
      'trigger': 'CONTINUATION_TRIGGER_ON_ITEM_SHOWN',
      'continuationEndpoint': {
        'continuationCommand': {
          'token': token,
          'request': 'CONTINUATION_REQUEST_TYPE_BROWSE',
        },
      },
    },
  };
}

Map<String, dynamic> _playlistPage1Json({
  required List<Map<String, dynamic>> tracks,
  String? shelfContinuationToken,
  bool includeTrailingSuggestionsShelf = false,
  String? trailingSectionContinuationToken,
  bool editable = true,
}) {
  return {
    'contents': {
      'twoColumnBrowseResultsRenderer': {
        'tabs': [
          {
            'tabRenderer': {
              'content': {
                'sectionListRenderer': {
                  'contents': [
                    {
                      if (editable)
                        'musicEditablePlaylistDetailHeaderRenderer': {
                          'header': {
                            'musicResponsiveHeaderRenderer': {
                              'title': {
                                'runs': [
                                  {'text': 'Big Playlist'},
                                ],
                              },
                            },
                          },
                        }
                      else
                        'musicResponsiveHeaderRenderer': {
                          'title': {
                            'runs': [
                              {'text': 'Big Playlist'},
                            ],
                          },
                        },
                    },
                  ],
                },
              },
            },
          },
        ],
        'secondaryContents': {
          'sectionListRenderer': {
            'contents': [
              {
                'musicPlaylistShelfRenderer': {
                  'contents': [
                    ...tracks,
                    if (shelfContinuationToken != null)
                      _continuationItem(shelfContinuationToken),
                  ],
                },
              },
              if (includeTrailingSuggestionsShelf)
                {
                  'musicShelfRenderer': {
                    'title': {
                      'runs': [
                        {'text': 'Suggestions'},
                      ],
                    },
                    'contents': [_trackRow('suggested_only_1')],
                  },
                },
              if (trailingSectionContinuationToken != null)
                _continuationItem(trailingSectionContinuationToken),
            ],
          },
        },
      },
    },
  };
}

Map<String, dynamic> _appendContinuationJson({
  required List<Map<String, dynamic>> tracks,
  String? nextToken,
  String wrapperKey = 'onResponseReceivedActions',
}) {
  return {
    wrapperKey: [
      {
        'appendContinuationItemsAction': {
          'continuationItems': [
            ...tracks,
            if (nextToken != null) _continuationItem(nextToken),
          ],
        },
      },
    ],
  };
}

BrowseAdapter _makeBrowseAdapter(MockClient client) {
  final creds = InMemoryCredentialStore();
  final auth = SapisidHashAuth(store: creds);
  final innerTube = InnerTubeClient(
    httpClient: client,
    config: AppConfig(),
    auth: auth,
    credentialStore: creds,
  );
  return BrowseAdapter(innerTube);
}

void main() {
  group('BrowseAdapter playlist continuation parsing & safety', () {
    test('parses modern continuationItemRenderer + onResponseReceivedActions and ignores sibling Suggestions shelf & continuation', () {
      final page1 = BrowseAdapter.parsePlaylistBrowseResponse(
        _playlistPage1Json(
          tracks: [
            _trackRow('vid_001', setVideoId: 'set_001'),
            _trackRow('vid_002', setVideoId: 'set_002'),
          ],
          shelfContinuationToken: 'tok_page_2%3D%3D',
          includeTrailingSuggestionsShelf: true,
          trailingSectionContinuationToken: 'tok_suggestions_ignore',
        ),
      );
      expect(page1.tracks.map((t) => t.videoId), ['vid_001', 'vid_002']);
      expect(page1.continuation, 'tok_page_2%3D%3D');
      expect(page1.isEditablePlaylist, isTrue);

      // When musicPlaylistShelfRenderer has no continuation, sibling
      // sectionListRenderer continuation (e.g. YouTube Suggestions) is ignored.
      final shortPlaylist = BrowseAdapter.parsePlaylistBrowseResponse(
        _playlistPage1Json(
          tracks: [_trackRow('vid_only_1', setVideoId: 'set_only_1')],
          includeTrailingSuggestionsShelf: true,
          trailingSectionContinuationToken: 'tok_suggestions_only',
        ),
      );
      expect(shortPlaylist.tracks.map((t) => t.videoId), ['vid_only_1']);
      expect(shortPlaylist.continuation, isNull);

      // Continuation response using onResponseReceivedActions.
      final page2 = BrowseAdapter.parsePlaylistBrowseResponse(
        _appendContinuationJson(
          tracks: [
            _trackRow('vid_101', setVideoId: 'set_101'),
            _trackRow('vid_102', setVideoId: 'set_102'),
          ],
          nextToken: 'tok_page_3',
        ),
      );
      expect(page2.tracks.map((t) => t.videoId), ['vid_101', 'vid_102']);
      expect(page2.continuation, 'tok_page_3');

      // Final continuation response (no continuationItemRenderer).
      final page3 = BrowseAdapter.parsePlaylistBrowseResponse(
        _appendContinuationJson(
          tracks: [_trackRow('vid_201', setVideoId: 'set_201')],
        ),
      );
      expect(page3.tracks.map((t) => t.videoId), ['vid_201']);
      expect(page3.continuation, isNull);
    });

    test('fetchAllPlaylistTracks loads 491 tracks across 5 pages without ctoken query param, guards repeated tokens, and deduplicates tracks', () async {
      final continuationRequests = <http.Request>[];
      final client = MockClient((req) async {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (body['browseId'] == 'VLPL_BIG_491') {
          return http.Response(
            jsonEncode(
              _playlistPage1Json(
                tracks: [
                  for (var i = 0; i < 100; i++)
                    _trackRow('v_$i', setVideoId: 's_$i'),
                ],
                shelfContinuationToken: 'tok_2%3D',
              ),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }
        final cont = body['continuation'] as String?;
        if (cont != null) {
          continuationRequests.add(req);
          final pageIndex = switch (cont) {
            'tok_2%3D' => 1,
            'tok_3' => 2,
            'tok_4' => 3,
            'tok_5' => 4,
            _ => -1,
          };
          if (pageIndex >= 1 && pageIndex <= 4) {
            final start = pageIndex * 100;
            final count = pageIndex == 4 ? 91 : 100;
            final nextToken = pageIndex < 4 ? 'tok_${pageIndex + 2}' : null;
            return http.Response(
              jsonEncode(
                _appendContinuationJson(
                  tracks: [
                    // Inject a repeated item from the prior page to verify dedup.
                    _trackRow('v_${start - 1}', setVideoId: 's_${start - 1}'),
                    for (var i = start; i < start + count; i++)
                      _trackRow('v_$i', setVideoId: 's_$i'),
                  ],
                  // Final page deliberately repeats tok_2%3D to test loop protection.
                  nextToken: nextToken ?? 'tok_2%3D',
                ),
              ),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
        }
        return http.Response('{}', 200);
      });

      final adapter = _makeBrowseAdapter(client);
      final full = await adapter.fetchAllPlaylistTracks('VLPL_BIG_491');

      expect(full.tracks.length, 491);
      expect(full.tracks.first.videoId, 'v_0');
      expect(full.tracks.last.videoId, 'v_490');
      // Repeated token on page 5 must terminate cleanly instead of looping.
      expect(continuationRequests.length, 4);
      expect(full.continuation, isNull);
      for (final req in continuationRequests) {
        expect(req.url.queryParameters.containsKey('ctoken'), isFalse);
        expect(req.url.queryParameters.containsKey('continuation'), isFalse);
      }
    });
  });

  group('LibraryState playlist pagination, cancellation & full-list actions', () {
    test('openPlaylist shows first 100 tracks immediately, completes remaining 391 in background, resumes after transient error, and cancels on rapid playlist switch', () async {
      final gatePage2 = Completer<void>();
      var failPage3Once = true;

      final client = MockClient((req) async {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final browseId = body['browseId'] as String?;
        final cont = body['continuation'] as String?;

        if (browseId == 'VLPL_491') {
          return http.Response(
            jsonEncode(
              _playlistPage1Json(
                tracks: [
                  for (var i = 0; i < 100; i++)
                    _trackRow('p491_$i', setVideoId: 'set491_$i'),
                ],
                shelfContinuationToken: 'p491_tok_2',
              ),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }
        if (cont == 'p491_tok_2') {
          await gatePage2.future;
          return http.Response(
            jsonEncode(
              _appendContinuationJson(
                tracks: [
                  for (var i = 100; i < 200; i++)
                    _trackRow('p491_$i', setVideoId: 'set491_$i'),
                ],
                nextToken: 'p491_tok_3',
              ),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }
        if (cont == 'p491_tok_3') {
          if (failPage3Once) {
            failPage3Once = false;
            return http.Response('temporary error', 400);
          }
          return http.Response(
            jsonEncode(
              _appendContinuationJson(
                tracks: [
                  for (var i = 200; i < 300; i++)
                    _trackRow('p491_$i', setVideoId: 'set491_$i'),
                ],
                nextToken: 'p491_tok_4',
              ),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }
        if (cont == 'p491_tok_4') {
          return http.Response(
            jsonEncode(
              _appendContinuationJson(
                tracks: [
                  for (var i = 300; i < 400; i++)
                    _trackRow('p491_$i', setVideoId: 'set491_$i'),
                ],
                nextToken: 'p491_tok_5',
              ),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }
        if (cont == 'p491_tok_5') {
          return http.Response(
            jsonEncode(
              _appendContinuationJson(
                tracks: [
                  for (var i = 400; i < 491; i++)
                    _trackRow('p491_$i', setVideoId: 'set491_$i'),
                ],
              ),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }

        // Second playlist for race-condition cancellation check.
        if (browseId == 'VLPL_SMALL') {
          return http.Response(
            jsonEncode(
              _playlistPage1Json(
                tracks: [
                  for (var i = 0; i < 12; i++)
                    _trackRow('small_$i', setVideoId: 'ss_$i'),
                ],
              ),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }

        return http.Response('{}', 200);
      });

      final adapter = _makeBrowseAdapter(client);
      List<Track> playedDirect = const [];
      final lib = LibraryState(
        browseAdapter: adapter,
        settingsStore: InMemorySettingsStore(),
        playOrEnqueueTracks:
            (tracks, {required enqueueOnly, sourceLabel}) async {
              playedDirect = tracks;
              return CommandSuccess<int>(tracks.length);
            },
      );
      addTearDown(lib.dispose);

      const bigPlaylist = LibraryPlaylist(
        browseId: 'VLPL_491',
        title: 'Big 491',
      );

      // 1. Page 1 resolves immediately with first 100 tracks while page 2 is still in flight.
      await lib.openPlaylist(bigPlaylist);
      expect(lib.activePlaylistLoading, isFalse);
      expect(lib.activePlaylistTracks.length, 100);
      expect(lib.activePlaylistHasMore, isTrue);
      expect(lib.activePlaylistLoadingMore, isTrue);

      // 2. Release page 2; page 3 fails once, leaving 200 tracks & resumable continuation.
      gatePage2.complete();
      await lib.ensureActivePlaylistFullyLoaded(
        expectedPlaylistId: bigPlaylist.playlistId,
      );
      expect(lib.activePlaylistTracks.length, 200);
      expect(lib.activePlaylistHasMore, isTrue);
      expect(lib.activePlaylistLoadingMore, isFalse);

      // 3. Resuming (e.g. scrolling down or clicking Play All) completes all 491 tracks.
      final completed = await lib.ensureActivePlaylistFullyLoaded(
        expectedPlaylistId: bigPlaylist.playlistId,
      );
      expect(completed.length, 491);
      expect(lib.activePlaylistTracks.length, 491);
      expect(lib.activePlaylistHasMore, isFalse);
      expect(lib.activePlaylistLoadingMore, isFalse);

      // 4. Direct sidebar play also receives all 491 tracks.
      await lib.playPlaylistDirect(bigPlaylist);
      expect(playedDirect.length, 491);

      // 5. Race-condition cancellation: open slow playlist A, then immediately switch to B.
      final slowGate = Completer<void>();
      final raceClient = MockClient((req) async {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (body['browseId'] == 'VLPL_A') {
          return http.Response(
            jsonEncode(
              _playlistPage1Json(
                tracks: [_trackRow('a_1', setVideoId: 'sa_1')],
                shelfContinuationToken: 'tok_a_2',
              ),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }
        if (body['continuation'] == 'tok_a_2') {
          await slowGate.future;
          return http.Response(
            jsonEncode(
              _appendContinuationJson(
                tracks: [_trackRow('a_2_stale', setVideoId: 'sa_2')],
              ),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }
        if (body['browseId'] == 'VLPL_B') {
          return http.Response(
            jsonEncode(
              _playlistPage1Json(
                tracks: [
                  for (var i = 0; i < 5; i++)
                    _trackRow('b_$i', setVideoId: 'sb_$i'),
                ],
              ),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 200);
      });
      final raceLib = LibraryState(
        browseAdapter: _makeBrowseAdapter(raceClient),
        settingsStore: InMemorySettingsStore(),
      );
      addTearDown(raceLib.dispose);

      await raceLib.openPlaylist(
        const LibraryPlaylist(browseId: 'VLPL_A', title: 'Playlist A'),
      );
      expect(raceLib.activePlaylistTracks.map((t) => t.videoId), ['a_1']);
      expect(raceLib.activePlaylistLoadingMore, isTrue);

      // Immediately switch to Playlist B before Playlist A's page 2 resolves.
      await raceLib.openPlaylist(
        const LibraryPlaylist(browseId: 'VLPL_B', title: 'Playlist B'),
      );
      slowGate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(raceLib.activePlaylist?.playlistId, 'PL_B');
      expect(raceLib.activePlaylistTracks.map((t) => t.videoId), [
        'b_0',
        'b_1',
        'b_2',
        'b_3',
        'b_4',
      ]);
      expect(raceLib.activePlaylistHasMore, isFalse);
    });

    testWidgets(
      'PlaylistDetailScreen Play All, Shuffle, and Download All wait for remaining pages and operate on all 491 tracks',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var page2Gate = Zone.root.run(Completer<void>.new);

        final httpClient = MockClient((req) async {
          final body = req.body.isEmpty
              ? const <String, dynamic>{}
              : (jsonDecode(req.body) as Map<String, dynamic>);
          if (body['browseId'] == 'VLPL_UI_491') {
            return http.Response(
              jsonEncode(
                _playlistPage1Json(
                  tracks: [
                    for (var i = 0; i < 100; i++)
                      _trackRow('u_$i', setVideoId: 'us_$i'),
                  ],
                  shelfContinuationToken: 'ui_tok_2',
                ),
              ),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
          final cont = body['continuation'] as String?;
          if (cont == 'ui_tok_2') {
            await page2Gate.future;
            return http.Response(
              jsonEncode(
                _appendContinuationJson(
                  tracks: [
                    for (var i = 100; i < 300; i++)
                      _trackRow('u_$i', setVideoId: 'us_$i'),
                  ],
                  nextToken: 'ui_tok_3',
                ),
              ),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
          if (cont == 'ui_tok_3') {
            return http.Response(
              jsonEncode(
                _appendContinuationJson(
                  tracks: [
                    for (var i = 300; i < 491; i++)
                      _trackRow('u_$i', setVideoId: 'us_$i'),
                  ],
                ),
              ),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 200);
        });

        final db = await tester.runAsync(AppDatabase.openInMemory);
        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(
            requestTimeout: const Duration(seconds: 2),
            maxRetries: 0,
            bootstrapVisitorData: false,
          ),
          database: db,
          httpClient: httpClient,
          audioEngine: FakeAudioEngine(),
          settingsStore: InMemorySettingsStore(),
          credentialStore: InMemoryCredentialStore(),
        );
        await tester.runAsync(app.init);
        addTearDown(() async {
          await tester.runAsync(() async {
            await app.dispose();
            await db?.close();
          });
        });

        const pl = LibraryPlaylist(
          browseId: 'VLPL_UI_491',
          title: 'Mega Mix 491',
        );
        await tester.runAsync(() => app.library.openPlaylist(pl));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(TrackPalette.fallback),
            home: AppToastHost(
              controller: AppToastController(),
              child: Scaffold(
                body: PlaylistDetailScreen(
                  appState: app,
                  strings: AppStrings.en,
                  filterQuery: '',
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // First 100 tracks are visible immediately while background paging runs.
        expect(app.library.activePlaylistTracks.length, 100);
        expect(app.library.activePlaylistLoadingMore, isTrue);
        expect(find.text('100 tracks'), findsOneWidget);

        // Tap Play All BEFORE page 2 completes -> waits and queues all 491 tracks!
        await tester.tap(find.text(AppStrings.en.playAll));
        await tester.pump();

        await tester.runAsync(() async {
          page2Gate.complete();
          await app.library.ensureActivePlaylistFullyLoaded(
            expectedPlaylistId: pl.playlistId,
          );
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(app.library.activePlaylistTracks.length, 491);
        expect(app.library.activePlaylistLoadingMore, isFalse);
        expect(find.text('491 tracks'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('yt-playlist-loading-more')),
          findsNothing,
        );
        expect(app.queue.snapshot.items.length, 491);
        expect(app.queue.snapshot.items.first.track.videoId, 'u_0');
        expect(app.queue.snapshot.items.last.track.videoId, 'u_490');

        // Tap Shuffle -> loads all 491 tracks in shuffled order.
        await tester.tap(find.text(AppStrings.en.shufflePlay));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(app.queue.snapshot.items.length, 491);
        expect(
          app.queue.snapshot.items.map((e) => e.track.videoId).toSet().length,
          491,
        );

        // Reopen with a gated page 2 to verify Shuffle waits for all 491 tracks too.
        page2Gate = Zone.root.run(Completer<void>.new);
        await tester.runAsync(() => app.library.openPlaylist(pl));
        await tester.pump();
        expect(app.library.activePlaylistTracks.length, 100);
        await tester.tap(find.text(AppStrings.en.shufflePlay));
        await tester.pump();
        await tester.runAsync(() async {
          page2Gate.complete();
          await app.library.ensureActivePlaylistFullyLoaded(
            expectedPlaylistId: pl.playlistId,
          );
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(app.queue.snapshot.items.length, 491);

        // Reopen with a gated page 2 and tap Download All immediately -> waits
        // for all 491 tracks and queues the entire playlist into DownloadsState.
        page2Gate = Zone.root.run(Completer<void>.new);
        await tester.runAsync(() => app.library.openPlaylist(pl));
        await tester.pump();
        expect(app.library.activePlaylistTracks.length, 100);
        await tester.tap(find.byKey(const ValueKey('yt-download-all')));
        await tester.pump();
        await tester.runAsync(() async {
          page2Gate.complete();
          await app.library.ensureActivePlaylistFullyLoaded(
            expectedPlaylistId: pl.playlistId,
          );
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(app.downloads.batchTotal, 491);
        unawaited(app.downloads.cancelBatch());
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}
