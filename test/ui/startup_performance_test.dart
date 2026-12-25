import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/platform/windows_smtc_bridge.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/widgets/dawn_intro.dart';
import 'package:ytmusic_client/ui/widgets/startup_gate.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

// 1x1 solid opaque PNG.
final Uint8List _kOnePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/PchI7wAAAABJRU5ErkJggg==',
);

final class _GatedPngImageProvider
    extends ImageProvider<_GatedPngImageProvider> {
  const _GatedPngImageProvider(this.id, this.gate);

  final String id;
  final Future<void> gate;

  @override
  Future<_GatedPngImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_GatedPngImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _GatedPngImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(decode),
      scale: 1.0,
    );
  }

  Future<ui.Codec> _loadAsync(ImageDecoderCallback decode) async {
    await gate;
    final buffer = await ui.ImmutableBuffer.fromUint8List(_kOnePixelPng);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) =>
      other is _GatedPngImageProvider && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

MockClient _startupMockClient({
  void Function(String browseId)? onBrowseRequest,
}) => MockClient((req) async {
  if (req.url.path.endsWith('/browse')) {
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    final browseId = body['browseId'] as String? ?? '';
    onBrowseRequest?.call(browseId);
    if (browseId == 'FEmusic_liked_playlists') {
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
                          {
                            'gridRenderer': {
                              'items': [
                                {
                                  'musicTwoRowItemRenderer': {
                                    'title': {
                                      'runs': [
                                        {'text': 'Liked Music'},
                                      ],
                                    },
                                    'subtitle': {
                                      'runs': [
                                        {'text': 'Auto playlist'},
                                      ],
                                    },
                                    'navigationEndpoint': {
                                      'browseEndpoint': {'browseId': 'VLLM'},
                                    },
                                  },
                                },
                                {
                                  'musicTwoRowItemRenderer': {
                                    'title': {
                                      'runs': [
                                        {'text': 'Night Drive'},
                                      ],
                                    },
                                    'subtitle': {
                                      'runs': [
                                        {'text': 'Yusuf · 24 songs'},
                                      ],
                                    },
                                    'navigationEndpoint': {
                                      'browseEndpoint': {
                                        'browseId': 'VLPL_night_drive',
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
        }),
        200,
        headers: const {'content-type': 'application/json; charset=utf-8'},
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
                        {
                          'musicCarouselShelfRenderer': {
                            'header': {
                              'musicCarouselShelfBasicHeaderRenderer': {
                                'title': {
                                  'runs': [
                                    {'text': 'Listen again'},
                                  ],
                                },
                              },
                            },
                            'contents': [
                              {
                                'musicTwoRowItemRenderer': {
                                  'title': {
                                    'runs': [
                                      {'text': 'Startup Song'},
                                    ],
                                  },
                                  'subtitle': {
                                    'runs': [
                                      {'text': 'Startup Artist'},
                                    ],
                                  },
                                  'navigationEndpoint': {
                                    'watchEndpoint': {
                                      'videoId': 'startup_vid_1',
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
      }),
      200,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  }
  if (req.url.path.endsWith('/player')) {
    return http.Response(
      jsonEncode({
        'playabilityStatus': {'status': 'OK'},
        'videoDetails': {
          'videoId': 'startup_vid_1',
          'title': 'Startup Song',
          'lengthSeconds': '180',
        },
        'streamingData': {
          'expiresInSeconds': '21600',
          'adaptiveFormats': [
            {
              'itag': 251,
              'url': 'https://example.invalid/audio.webm',
              'mimeType': 'audio/webm; codecs="opus"',
              'bitrate': 128000,
            },
          ],
        },
      }),
      200,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  }
  if (req.url.host == 'example.invalid') {
    return http.Response('', 206);
  }
  return http.Response('{}', 200);
});

void main() {
  testWidgets(
    'StartupGate runs DawnIntro without artificial wait and calls onRevealComplete once',
    (tester) async {
      var revealCompleted = 0;

      await tester.pumpWidget(
        StartupGate(
          startup: Future<Widget>.value(const Text('home-body')),
          onRevealComplete: () => revealCompleted++,
        ),
      );

      // Frame 1 resolves Future + settles root; Frame 2 starts DawnIntro (420ms + 1150ms = 1570ms).
      await tester.pump();
      await tester.pump();
      await tester.pump();

      await tester.pump(const Duration(milliseconds: 430));
      expect(find.byType(DawnIntro), findsOneWidget);
      expect(revealCompleted, 0);

      await tester.pump(const Duration(milliseconds: 1180));
      await tester.pump();
      expect(find.byType(DawnIntro), findsNothing);
      expect(find.text('home-body'), findsOneWidget);
      expect(revealCompleted, 1);
    },
  );

  testWidgets(
    'StartupGate mounts initialRoot on Frame 1 itself before starting DawnIntro',
    (tester) async {
      var revealCompleted = 0;
      const root = Text('preloaded-home-body');

      await tester.pumpWidget(
        StartupGate(
          startup: Future<Widget>.value(root),
          initialRoot: root,
          onRevealComplete: () => revealCompleted++,
        ),
      );

      // Frame 1 already has the preloaded root mounted (no FutureBuilder wait)
      // while DawnIntro waits at clock=0 until Frame 1 settles.
      expect(find.text('preloaded-home-body'), findsOneWidget);
      expect(
        tester.widget<DawnIntro>(find.byType(DawnIntro)).startAnimation,
        isFalse,
      );

      // Frame 2 marks root settled and starts DawnIntro cleanly.
      await tester.pump();
      expect(
        tester.widget<DawnIntro>(find.byType(DawnIntro)).startAnimation,
        isTrue,
      );

      await tester.pump(const Duration(milliseconds: 430));
      expect(revealCompleted, 0);

      await tester.pump(const Duration(milliseconds: 1180));
      await tester.pump();
      expect(find.byType(DawnIntro), findsNothing);
      expect(find.text('preloaded-home-body'), findsOneWidget);
      expect(revealCompleted, 1);
    },
  );

  test('Deferred startup restores cached Home feed and all sidebar playlists on Frame 0, keeps engine & SMTC lazy, and syncs live post-splash', () async {
    final sharedStore = InMemorySettingsStore();
    final db1 = await AppDatabase.openInMemory();
    final client1 = _startupMockClient();
    final firstRun = AppState(
      uiMode: UiMode.real,
      database: db1,
      audioEngine: FakeAudioEngine(),
      httpClient: client1,
      credentialStore: signedInCredentialStore(),
      settingsStore: sharedStore,
    );

    // Session 1: populate live Home feed & sidebar playlists so local caches persist.
    try {
      await firstRun.init();
      await firstRun.home.refresh();
      await firstRun.library.refreshPlaylists();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(firstRun.library.orderedSidebarPlaylists, hasLength(2));
      expect(firstRun.home.snapshot.feed?.rows, isNotEmpty);
    } finally {
      await firstRun.dispose();
      await db1.close();
      client1.close();
    }

    // Session 2: cold restart with deferBackgroundWarmup: true.
    final browseCalls = <String>[];
    final db2 = await AppDatabase.openInMemory();
    final engine2 = FakeAudioEngine();
    final client2 = _startupMockClient(onBrowseRequest: browseCalls.add);
    final secondRun = AppState(
      uiMode: UiMode.real,
      database: db2,
      audioEngine: engine2,
      httpClient: client2,
      credentialStore: signedInCredentialStore(),
      settingsStore: sharedStore,
    );
    var smtcCreateCalls = 0;
    final smtc = WindowsSmtcBridge(
      appState: secondRun,
      createControls: (_) async {
        smtcCreateCalls++;
        throw StateError('stubbed in headless test');
      },
    );

    try {
      await secondRun.init(deferBackgroundWarmup: true);
      smtc.attachLazy();

      // Frame 0: BOTH Home feed and ALL sidebar playlists are already loaded
      // from local cache with ZERO mid-splash network requests and ZERO eager
      // audio engine or SMTC init!
      expect(browseCalls, isEmpty);
      expect(secondRun.home.snapshot.feed?.rows, isNotEmpty);
      expect(secondRun.home.isShowingCachedFeed, isTrue);
      expect(
        secondRun.library.orderedSidebarPlaylists.map((p) => p.title),
        containsAll(['Liked Music', 'Night Drive']),
      );
      expect(engine2.instanceId, 0);
      expect(smtcCreateCalls, 0);

      // Post-splash warmup silently refreshes live Home + playlists while
      // still keeping audio engine and SMTC lazy until playback.
      secondRun.triggerDeferredWarmup();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(browseCalls, contains('FEmusic_home'));
      expect(browseCalls, contains('FEmusic_liked_playlists'));
      expect(secondRun.home.isShowingCachedFeed, isFalse);
      expect(engine2.instanceId, 0);
      expect(smtcCreateCalls, 0);

      // First track playback lazily initializes both audio engine and SMTC.
      await secondRun.playback.play(
        const Track(
          videoId: 'startup_vid_1',
          title: 'Startup Song',
          artists: [ArtistRef(name: 'Startup Artist')],
          duration: Duration(minutes: 3),
        ),
        origin: QueueOrigin.home,
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(engine2.instanceId, 1);
      expect(smtcCreateCalls, 1);
    } finally {
      await smtc.dispose();
      await secondRun.dispose();
      await db2.close();
      client2.close();
    }
  });

  testWidgets(
    'TrackArtwork shares decoded bitmap with waiting sibling card on the same canonical URL',
    (tester) async {
      TrackArtwork.clearResolvedCacheForTest();
      addTearDown(TrackArtwork.clearResolvedCacheForTest);

      final smallGate = Completer<void>();
      final largeGate = Completer<void>();
      const baseUrl =
          'https://lh3.googleusercontent.com/shared_home_cover=w226-h226-l90-rj';

      ImageProvider<Object> providerFor(String url) {
        if (url.contains('=w192-h192')) {
          return _GatedPngImageProvider('small', smallGate.future);
        }
        return _GatedPngImageProvider('large', largeGate.future);
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                TrackArtwork(
                  key: const ValueKey('quick-access-art'),
                  url: baseUrl,
                  size: 60,
                  imageProviderOverride: providerFor,
                ),
                TrackArtwork(
                  key: const ValueKey('listen-again-art'),
                  url: baseUrl,
                  size: 184,
                  imageProviderOverride: providerFor,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(RawImage), findsNothing);

      smallGate.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump();
      await tester.pump();

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('quick-access-art')),
          matching: find.byType(RawImage),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('listen-again-art')),
          matching: find.byType(RawImage),
        ),
        findsOneWidget,
      );

      largeGate.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
