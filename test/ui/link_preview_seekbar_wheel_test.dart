import 'dart:async';
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/links/link_resolver.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/production_app.dart';
import 'package:ytmusic_client/ui/screens/now_playing_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/interactive_seek_bar.dart';
import 'package:ytmusic_client/ui/widgets/link_preview_card.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

Map<String, dynamic> _watchNextPayload(
  String videoId,
  String title,
  String artist,
  String durationText,
) => {
  'contents': {
    'singleColumnMusicWatchNextResultsRenderer': {
      'tabbedRenderer': {
        'watchNextTabbedResultsRenderer': {
          'tabs': [
            {
              'tabRenderer': {
                'content': {
                  'musicQueueRenderer': {
                    'content': {
                      'playlistPanelRenderer': {
                        'contents': [
                          {
                            'playlistPanelVideoRenderer': {
                              'videoId': videoId,
                              'title': {
                                'runs': [
                                  {'text': title},
                                ],
                              },
                              'longBylineText': {
                                'runs': [
                                  {'text': artist},
                                ],
                              },
                              'lengthText': {
                                'runs': [
                                  {'text': durationText},
                                ],
                              },
                              'thumbnail': {
                                'thumbnails': [
                                  {
                                    'url':
                                        'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
                                    'width': 480,
                                    'height': 360,
                                  },
                                ],
                              },
                            },
                          },
                        ],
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
  },
};

Map<String, dynamic> _playerOkPayload(
  String videoId,
  String title, {
  String author = 'Test Artist',
  int seconds = 213,
}) => {
  'playabilityStatus': {'status': 'OK'},
  'videoDetails': {
    'videoId': videoId,
    'title': title,
    'author': author,
    'lengthSeconds': '$seconds',
  },
  'streamingData': {
    'expiresInSeconds': '21600',
    'adaptiveFormats': [
      {
        'itag': 251,
        'url': 'https://example.invalid/$videoId.webm',
        'mimeType': 'audio/webm; codecs="opus"',
        'bitrate': 128000,
      },
    ],
  },
};

Map<String, dynamic> _playlistBrowsePayload({
  required String title,
  required int trackCount,
  required String firstVideoId,
}) => {
  'contents': {
    'twoColumnBrowseResultsRenderer': {
      'tabs': [
        {
          'tabRenderer': {
            'content': {
              'sectionListRenderer': {
                'contents': [
                  {
                    'musicResponsiveHeaderRenderer': {
                      'title': {
                        'runs': [
                          {'text': title},
                        ],
                      },
                      'secondSubtitle': {
                        'runs': [
                          {'text': '$trackCount songs'},
                        ],
                      },
                      'thumbnail': {
                        'musicThumbnailRenderer': {
                          'thumbnail': {
                            'thumbnails': [
                              {
                                'url': 'https://lh3.googleusercontent.com/pl_cover=w544-h544-l90-rj',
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
      'secondaryContents': {
        'sectionListRenderer': {
          'contents': [
            {
              'musicPlaylistShelfRenderer': {
                'contents': [
                  {
                    'musicResponsiveListItemRenderer': {
                      'playlistItemData': {'videoId': firstVideoId},
                      'flexColumns': [
                        {
                          'musicResponsiveListItemFlexColumnRenderer': {
                            'text': {
                              'runs': [
                                {'text': 'Opening Song'},
                              ],
                            },
                          },
                        },
                        {
                          'musicResponsiveListItemFlexColumnRenderer': {
                            'text': {
                              'runs': [
                                {'text': 'Playlist Artist'},
                                {'text': ' • '},
                                {'text': '3:15'},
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
};

String _spotifyPlaylistHtml(String title, int count) {
  final tracks = [
    for (var i = 0; i < count; i++)
      {
        'uid': 't$i',
        'title': 'Spot Track $i',
        'subtitle': 'Spot Artist $i',
        'duration': 180000,
      },
  ];
  final nextData = jsonEncode({
    'props': {
      'pageProps': {
        'state': {
          'data': {
            'entity': {
              'name': title,
              'subtitle': 'Curator • $count songs',
              'coverArt': {
                'sources': [
                  {
                    'url': 'https://i.scdn.co/image/spotcover',
                    'width': 640,
                    'height': 640,
                  },
                ],
              },
              'trackList': tracks,
            },
          },
        },
      },
    },
  });
  return '<html><head><meta property="og:title" content="$title">'
      '<meta property="og:description" content="Playlist · $count songs">'
      '</head><body><script id="__NEXT_DATA__" type="application/json">$nextData</script></body></html>';
}

void main() {
  group('1. Search bar instant floating link preview card', () {
    test('pickCroppedPreviewThumbnail converts 4:3 letterboxed ytimg stills to pure 16:9 mqdefault', () {
      final cropped = LinkResolver.pickCroppedPreviewThumbnail(const [
        Thumbnail(
          url: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
          width: 480,
          height: 360,
        ),
      ], videoId: 'dQw4w9WgXcQ');
      expect(cropped, 'https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg');

      final squareYtm = LinkResolver.pickCroppedPreviewThumbnail(const [
        Thumbnail(
          url: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
          width: 480,
          height: 360,
        ),
        Thumbnail(
          url: 'https://lh3.googleusercontent.com/cover=w544-h544-l90-rj',
          width: 544,
          height: 544,
        ),
      ], videoId: 'dQw4w9WgXcQ');
      expect(
        squareYtm,
        'https://lh3.googleusercontent.com/cover=w544-h544-l90-rj',
      );
    });

    testWidgets(
      'Shows fixed-height loading -> YouTube track preview, adds to queue without interrupting playback, supports Esc/clear/error/race cancellation, YouTube playlist open, and Spotify import',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        Completer<void>? slowGate;
        final mockHttp = MockClient((req) async {
          if (req.url.host == 'open.spotify.com' ||
              req.url.host == 'open.spotify.com'.toLowerCase()) {
            return http.Response(
              _spotifyPlaylistHtml('Late Night Coding', 28),
              200,
              headers: const {'content-type': 'text/html; charset=utf-8'},
            );
          }
          if (req.url.host == 'www.youtube.com' &&
              req.url.path.endsWith('/oembed')) {
            return http.Response('{}', 404);
          }
          if (req.url.host == 'example.invalid') {
            return http.Response('', 206);
          }
          final body = req.body.isEmpty
              ? const <String, dynamic>{}
              : jsonDecode(req.body) as Map<String, dynamic>;
          if (req.url.path.endsWith('/next')) {
            final vid = body['videoId'] as String? ?? '';
            if (vid == 'slowVid1111') {
              await slowGate?.future;
              return http.Response(
                jsonEncode(
                  _watchNextPayload(vid, 'Stale Track', 'Old Artist', '2:00'),
                ),
                200,
                headers: _jsonHeaders,
              );
            }
            if (vid == 'dQw4w9WgXcQ') {
              return http.Response(
                jsonEncode(
                  _watchNextPayload(
                    vid,
                    'Never Gonna Give You Up',
                    'Rick Astley',
                    '3:33',
                  ),
                ),
                200,
                headers: _jsonHeaders,
              );
            }
            if (vid == 'fastVid2222') {
              return http.Response(
                jsonEncode(
                  _watchNextPayload(vid, 'Fast Track', 'Fresh Artist', '4:05'),
                ),
                200,
                headers: _jsonHeaders,
              );
            }
            if (vid == 'deadVid9999') {
              return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
            }
            return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
          }
          if (req.url.path.endsWith('/player')) {
            final vid = body['videoId'] as String? ?? '';
            if (vid == 'deadVid9999') {
              return http.Response(
                jsonEncode({
                  'playabilityStatus': {'status': 'ERROR'},
                }),
                200,
                headers: _jsonHeaders,
              );
            }
            return http.Response(
              jsonEncode(_playerOkPayload(vid, 'Song $vid')),
              200,
              headers: _jsonHeaders,
            );
          }
          if (req.url.path.endsWith('/browse')) {
            final bid = body['browseId'] as String? ?? '';
            if (bid == 'VLPL_preview_42') {
              return http.Response(
                jsonEncode(
                  _playlistBrowsePayload(
                    title: 'Midnight Synthwave',
                    trackCount: 42,
                    firstVideoId: 'dQw4w9WgXcQ',
                  ),
                ),
                200,
                headers: _jsonHeaders,
              );
            }
            return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
          }
          return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
        });

        final engine = FakeAudioEngine();
        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          settingsStore: InMemorySettingsStore(),
          credentialStore: signedInCredentialStore(),
          httpClient: mockHttp,
          audioEngine: engine,
        );
        await tester.runAsync(() async {
          await app.init();
          await app.settings.setPerformanceMode(true);
          await app.settings.setLocaleCode('tr');
          // Start Track A playing so we can verify "Add to queue" does NOT interrupt it.
          await app.queue.loadTracks(const [
            Track(
              videoId: 'playingNow1',
              title: 'Currently Playing',
              artists: [ArtistRef(name: 'Current Artist')],
              duration: Duration(minutes: 3),
            ),
          ]);
        });
        addTearDown(() => tester.runAsync(app.dispose));

        await tester.pumpWidget(
          ProductionApp(appState: app, enableStartupSplash: false),
        );
        await tester.pumpAndSettle();
        expect(app.playback.snapshot.track?.videoId, 'playingNow1');
        expect(app.playback.snapshot.phase, PlaybackPhase.playing);

        final searchField = find.byKey(const Key('global-search'));

        // A. Paste slow YouTube link -> loading card has fixed 76px height,
        //    then swiftly replace with fast YouTube link -> stale slow response never overwrites!
        slowGate = Completer<void>();
        await tester.tap(searchField);
        await tester.enterText(searchField, 'https://youtu.be/slowVid1111');
        await tester.pump();

        expect(
          find.byKey(const Key('search_link_preview_card')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('link_preview_loading')), findsOneWidget);
        final loadingHeight = tester
            .getSize(find.byKey(const Key('search_link_preview_card')))
            .height;
        expect(loadingHeight, LinkPreviewCard.cardHeight);

        await tester.enterText(
          searchField,
          'https://music.youtube.com/watch?v=fastVid2222',
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Fast Track'), findsOneWidget);
        expect(find.text('Fresh Artist · 4:05'), findsOneWidget);
        final readyHeight = tester
            .getSize(find.byKey(const Key('search_link_preview_card')))
            .height;
        expect(readyHeight, loadingHeight);

        // Release old request -> must NOT overwrite Fast Track.
        slowGate.complete();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Fast Track'), findsOneWidget);
        expect(find.text('Stale Track'), findsNothing);

        // B. Click "Add to queue" -> appends fastVid2222 WITHOUT interrupting playingNow1!
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const Key('link_preview_add_to_queue')));
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(app.playback.snapshot.track?.videoId, 'playingNow1');
        expect(app.playback.snapshot.phase, PlaybackPhase.playing);
        expect(
          app.queue.snapshot.items.map((i) => i.track.videoId),
          contains('fastVid2222'),
        );
        expect(find.byKey(const Key('search_link_preview_card')), findsNothing);

        // C. Deleted / private YouTube link -> localized Turkish "Bu bağlantı bulunamadı" at same height.
        await tester.tap(searchField);
        await tester.enterText(
          searchField,
          'https://www.youtube.com/watch?v=deadVid9999',
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('link_preview_error')), findsOneWidget);
        expect(find.text('Bu bağlantı bulunamadı'), findsOneWidget);
        expect(
          tester
              .getSize(find.byKey(const Key('search_link_preview_card')))
              .height,
          LinkPreviewCard.cardHeight,
        );

        // Esc closes preview card.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('search_link_preview_card')), findsNothing);

        // Clicking outside also closes preview card cleanly.
        await tester.tap(searchField);
        await tester.enterText(
          searchField,
          'https://www.youtube.com/watch?v=deadVid9999',
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('search_link_preview_card')),
          findsOneWidget,
        );
        await tester.tapAt(const Offset(40, 420));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('search_link_preview_card')), findsNothing);

        // D. YouTube playlist link preview -> shows title & track count (no add-to-queue button),
        //    clicking opens PlaylistDetailScreen.
        await tester.tap(searchField);
        await tester.enterText(
          searchField,
          'https://music.youtube.com/playlist?list=PL_preview_42',
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Midnight Synthwave'), findsOneWidget);
        expect(find.text('42 şarkı'), findsOneWidget);
        expect(
          find.byKey(const Key('link_preview_add_to_queue')),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('link_preview_activate')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pumpAndSettle();
        expect(app.library.activePlaylist?.playlistId, 'PL_preview_42');
        expect(find.byKey(const Key('search_link_preview_card')), findsNothing);

        // E. Spotify playlist link preview -> shows Spotify · 28 şarkı and clicking opens Import dialog!
        await tester.tap(searchField);
        await tester.enterText(
          searchField,
          'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M',
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Late Night Coding'), findsOneWidget);
        expect(find.text('Spotify · 28 şarkı'), findsOneWidget);

        await tester.tap(find.byKey(const Key('link_preview_activate')));
        await tester.pumpAndSettle();
        expect(
          app.playlistImport.snapshot.sourcePlaylist?.title,
          'Late Night Coding',
        );
        // Close the import dialog cleanly.
        await tester.tap(find.text(AppStrings.tr.cancel));
        await tester.pumpAndSettle();

        // F. Pressing Enter on a ready YouTube track preview plays it immediately.
        await tester.tap(searchField);
        await tester.enterText(searchField, 'https://youtu.be/dQw4w9WgXcQ');
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Never Gonna Give You Up'), findsOneWidget);
        expect(find.text('Rick Astley · 3:33'), findsOneWidget);

        await tester.runAsync(() async {
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await Future<void>.delayed(const Duration(milliseconds: 40));
        });
        await tester.pumpAndSettle();
        expect(app.playback.snapshot.track?.videoId, 'dQw4w9WgXcQ');
        expect(app.playback.snapshot.phase, PlaybackPhase.playing);
        expect(find.byKey(const Key('search_link_preview_card')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('2. Long-duration (1h+) seekbar single-line layout', () {
    for (final caseData in const [
      (
        label: '1:00:27 at normal width (480px)',
        width: 480.0,
        pos: Duration(minutes: 12, seconds: 34),
        dur: Duration(hours: 1, minutes: 0, seconds: 27),
        expectedPos: '12:34',
        expectedDur: '1:00:27',
      ),
      (
        label: '1:00:27 at narrow width (240px)',
        width: 240.0,
        pos: Duration(hours: 1, minutes: 0, seconds: 27),
        dur: Duration(hours: 1, minutes: 0, seconds: 27),
        expectedPos: '1:00:27',
        expectedDur: '1:00:27',
      ),
      (
        label: '10:00:00 at normal width (480px)',
        width: 480.0,
        pos: Duration(hours: 2, minutes: 15, seconds: 9),
        dur: Duration(hours: 10, minutes: 0, seconds: 0),
        expectedPos: '2:15:09',
        expectedDur: '10:00:00',
      ),
      (
        label: '10:00:00 at narrow width (220px)',
        width: 220.0,
        pos: Duration(hours: 10, minutes: 0, seconds: 0),
        dur: Duration(hours: 10, minutes: 0, seconds: 0),
        expectedPos: '10:00:00',
        expectedDur: '10:00:00',
      ),
    ]) {
      testWidgets(
        'Compact InteractiveSeekBar renders ${caseData.label} strictly on 1 line with tabular digits and zero overflow',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.buildDarkTheme(TrackPalette.fallback),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: caseData.width,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: InteractiveSeekBar(
                            position: caseData.pos,
                            duration: caseData.dur,
                            buffered: caseData.pos,
                            accentColor: const Color(0xFF7B9CFF),
                            compact: true,
                            onSeek: (_) {},
                          ),
                        ),
                        const SizedBox(width: 4),
                        const SizedBox(
                          key: Key('seekbar_more_placeholder'),
                          width: 30,
                          height: 30,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          final textWidgets = tester
              .widgetList<Text>(find.byType(Text))
              .toList(growable: false);
          expect(textWidgets, hasLength(2));
          expect(textWidgets[0].data, caseData.expectedPos);
          expect(textWidgets[1].data, caseData.expectedDur);

          final moreRect = tester.getRect(
            find.byKey(const Key('seekbar_more_placeholder')),
          );
          for (final element in find.byType(Text).evaluate()) {
            final widget = element.widget as Text;
            expect(widget.maxLines, 1);
            expect(widget.softWrap, isFalse);
            expect(widget.style?.fontFeatures, AppTheme.tabularNums);

            final renderObj = element.renderObject! as RenderParagraph;
            expect(renderObj.didExceedMaxLines, isFalse);
            final boxes = renderObj.getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: widget.data!.length),
            );
            expect(boxes, isNotEmpty);
            expect(boxes.map((b) => b.top.round()).toSet(), hasLength(1));
            expect(
              renderObj.size.height,
              lessThanOrEqualTo((widget.style?.fontSize ?? 11.0) * 1.8),
            );
            final textRect = tester.getRect(find.byWidget(widget));
            expect(textRect.overlaps(moreRect), isFalse);
          }
        },
      );
    }
  });

  group(
    '3. Expanded NowPlayingScreen left-pane mouse wheel volume control',
    () {
      testWidgets(
        'Mouse wheel adjusts volume on left cover/backdrop (including unmute & touchpad accumulation) without affecting right panel scrolling',
        (tester) async {
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final mockHttp = MockClient((req) async {
            if (req.url.path.endsWith('/player')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              final vid = body['videoId'] as String? ?? 't0';
              return http.Response(
                jsonEncode(_playerOkPayload(vid, 'Song $vid')),
                200,
                headers: _jsonHeaders,
              );
            }
            if (req.url.host == 'example.invalid') {
              return http.Response('', 206);
            }
            return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
          });

          final engine = FakeAudioEngine();
          final app = AppState(
            uiMode: UiMode.real,
            config: AppConfig(bootstrapVisitorData: false),
            settingsStore: InMemorySettingsStore(),
            credentialStore: signedInCredentialStore(),
            httpClient: mockHttp,
            audioEngine: engine,
          );
          final queueTracks = [
            for (var i = 0; i < 20; i++)
              Track(
                videoId: 'wheel_track_$i',
                title: 'Queue Track $i',
                artists: const [ArtistRef(name: 'Queue Artist')],
                duration: const Duration(minutes: 3, seconds: 10),
              ),
          ];
          await tester.runAsync(() async {
            await app.init();
            await app.settings.setPerformanceMode(true);
            await app.playback.setVolume(0.50);
            await app.queue.loadTracks(queueTracks);
          });
          addTearDown(() => tester.runAsync(app.dispose));

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.buildDarkTheme(TrackPalette.fallback),
              home: NowPlayingScreen(
                appState: app,
                strings: AppStrings.en,
                onClose: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          final leftZone = find.byKey(
            const Key('now_playing_volume_wheel_zone'),
          );
          final rightPanel = find.byKey(const Key('now_playing_right_panel'));
          expect(leftZone, findsOneWidget);
          expect(rightPanel, findsOneWidget);

          final leftCenter = tester.getCenter(leftZone);
          final rightList = find.descendant(
            of: rightPanel,
            matching: find.byType(Scrollable),
          );
          expect(rightList, findsWidgets);
          final rightCenter = tester.getCenter(rightList.first);

          Future<void> sendWheel(Offset pos, double dy) async {
            final pointer = TestPointer(1, PointerDeviceKind.mouse);
            await tester.sendEventToBinding(pointer.hover(pos));
            await tester.sendEventToBinding(pointer.scroll(Offset(0, dy)));
            await tester.pump();
          }

          // 1. Wheel UP on left zone -> +5% (50% -> 55%) and shows % HUD.
          await sendWheel(leftCenter, -100);
          expect(app.playback.snapshot.volume, closeTo(0.55, 0.001));
          expect(find.text('55%'), findsOneWidget);

          // 2. Wheel DOWN on left zone -> -5% (55% -> 50%).
          await sendWheel(leftCenter, 100);
          expect(app.playback.snapshot.volume, closeTo(0.50, 0.001));

          // 3. Large wheel spike is capped to 1 controlled step (+5% -> 55%).
          await sendWheel(leftCenter, -480);
          expect(app.playback.snapshot.volume, closeTo(0.55, 0.001));

          // 4. Touchpad micro-deltas accumulate cleanly until threshold (40px).
          await sendWheel(leftCenter, -10);
          await sendWheel(leftCenter, -10);
          await sendWheel(leftCenter, -10);
          expect(app.playback.snapshot.volume, closeTo(0.55, 0.001));
          await sendWheel(leftCenter, -10);
          expect(app.playback.snapshot.volume, closeTo(0.60, 0.001));

          // 5. Muted (0%) + wheel UP -> unmutes and raises to 5%.
          await tester.runAsync(() => app.playback.setVolume(0.0));
          await tester.pump();
          expect(app.playback.isMuted, isTrue);
          await sendWheel(leftCenter, -100);
          expect(app.playback.isMuted, isFalse);
          expect(app.playback.snapshot.volume, closeTo(0.05, 0.001));

          // 6. Wheel on RIGHT panel -> volume does NOT change AND right list scrolls normally!
          final scrollableState = tester.state<ScrollableState>(
            rightList.first,
          );
          final beforeOffset = scrollableState.position.pixels;
          await sendWheel(rightCenter, 180);
          await tester.pump();
          expect(app.playback.snapshot.volume, closeTo(0.05, 0.001));
          expect(scrollableState.position.pixels, greaterThan(beforeOffset));

          // Let HUD timer expire cleanly before teardown.
          await tester.pump(const Duration(milliseconds: 1300));
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Bottom player bar wheel is isolated when expanded NowPlayingScreen is open in AppShell',
        (tester) async {
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final mockHttp = MockClient((req) async {
            if (req.url.path.endsWith('/player')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              final vid = body['videoId'] as String? ?? 't0';
              return http.Response(
                jsonEncode(_playerOkPayload(vid, 'Song $vid')),
                200,
                headers: _jsonHeaders,
              );
            }
            if (req.url.host == 'example.invalid') {
              return http.Response('', 206);
            }
            return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
          });

          final engine = FakeAudioEngine();
          final app = AppState(
            uiMode: UiMode.real,
            config: AppConfig(bootstrapVisitorData: false),
            settingsStore: InMemorySettingsStore(),
            credentialStore: signedInCredentialStore(),
            httpClient: mockHttp,
            audioEngine: engine,
          );
          await tester.runAsync(() async {
            await app.init();
            await app.settings.setPerformanceMode(true);
            await app.playback.setVolume(0.50);
            await app.queue.loadTracks(const [
              Track(
                videoId: 'shell_wheel_1',
                title: 'Shell Wheel Track',
                artists: [ArtistRef(name: 'Wheel Artist')],
                duration: Duration(minutes: 3),
              ),
            ]);
          });
          addTearDown(() => tester.runAsync(app.dispose));

          await tester.pumpWidget(
            ProductionApp(appState: app, enableStartupSplash: false),
          );
          await tester.pumpAndSettle();

          // Open expanded Now Playing overlay via expand button in bottom bar.
          final expandBtn = find.byTooltip(AppStrings.en.tooltipExpand);
          expect(expandBtn, findsOneWidget);
          await tester.tap(expandBtn);
          await tester.pumpAndSettle();

          final leftZone = find.byKey(
            const Key('now_playing_volume_wheel_zone'),
          );
          expect(leftZone, findsOneWidget);

          Future<void> sendWheel(Offset pos, double dy) async {
            final pointer = TestPointer(2, PointerDeviceKind.mouse);
            await tester.sendEventToBinding(pointer.hover(pos));
            await tester.sendEventToBinding(pointer.scroll(Offset(0, dy)));
            await tester.pump();
          }

          // Wheel over the bottom player bar (y = 865 in 1440x900) must NOT change volume.
          await sendWheel(const Offset(420, 865), -120);
          expect(app.playback.snapshot.volume, closeTo(0.50, 0.001));

          // Wheel over NowPlaying left stage updates volume immediately.
          await sendWheel(tester.getCenter(leftZone), -120);
          expect(app.playback.snapshot.volume, closeTo(0.55, 0.001));

          await tester.pump(const Duration(milliseconds: 1300));
          expect(tester.takeException(), isNull);
        },
      );
    },
  );
}
