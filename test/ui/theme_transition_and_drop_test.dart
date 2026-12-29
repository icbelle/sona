import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/playlist_cover_store.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/production_app.dart';
import 'package:ytmusic_client/ui/screens/playlist_detail_screen.dart';
import 'package:ytmusic_client/ui/screens/settings_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/file_drop_zone.dart';
import 'package:ytmusic_client/ui/widgets/library_motion.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/performance_backdrop.dart';
import 'package:ytmusic_client/ui/widgets/playlist_editor.dart';
import 'package:ytmusic_client/ui/widgets/profile_avatar.dart';
import 'package:ytmusic_client/ui/widgets/resonance_backdrop.dart';

import '../helpers/fake_audio_engine.dart';

Future<AppState> _createSignedInApp(WidgetTester tester) async {
  final app = AppState(
    uiMode: UiMode.real,
    credentialStore: InMemoryCredentialStore(),
    httpClient: MockClient((_) async => http.Response('{}', 200)),
    audioEngine: FakeAudioEngine(),
    settingsStore: InMemorySettingsStore(),
  );
  await tester.runAsync(() async {
    await app.init();
    await app.settings.addAccount(
      SavedAccount(
        id: 'acct_drop_theme',
        displayName: 'Tester',
        authCredentials: 'SAPISID=test_cookie',
        addedAt: DateTime.utc(2026),
      ),
    );
  });
  addTearDown(() => tester.runAsync(app.dispose));
  return app;
}

final class _LoopbackHttpOverrides extends HttpOverrides {}

List<int> _makeAnimatedGifBytes() {
  final anim = img.Image(width: 6, height: 6);
  img.fill(anim, color: img.ColorRgb8(240, 60, 90));
  final frame2 = img.Image(width: 6, height: 6);
  img.fill(frame2, color: img.ColorRgb8(40, 180, 255));
  anim.addFrame(frame2);
  return img.encodeGif(anim);
}

void main() {
  group('Smooth zero-lag theme transitions', () {
    testWidgets(
      'AnimatedAmbientGradient smoothly interpolates colors without rebuilding child and stops at 0 FPS',
      (WidgetTester tester) async {
        var childBuilds = 0;
        final child = Builder(
          builder: (_) {
            childBuilds++;
            return const SizedBox.expand();
          },
        );

        const startColors = [
          Color(0xFFFF0000),
          Color(0xFF200000),
          Colors.black,
        ];
        const endColors = [Color(0xFF00AAFF), Color(0xFF001830), Colors.black];

        await tester.pumpWidget(
          MaterialApp(
            home: AnimatedAmbientGradient(
              key: const Key('grad-test'),
              center: Alignment.center,
              radius: 1.2,
              colors: startColors,
              child: child,
            ),
          ),
        );
        expect(childBuilds, 1);

        final state =
            tester.state(find.byKey(const Key('grad-test'))) as dynamic;
        expect(state.debugIsAnimating, isFalse);
        expect(state.debugCurrentColors[0], startColors[0]);

        await tester.pumpWidget(
          MaterialApp(
            home: AnimatedAmbientGradient(
              key: const Key('grad-test'),
              center: Alignment.center,
              radius: 1.2,
              colors: endColors,
              child: child,
            ),
          ),
        );
        // Same child widget instance passed through unchanged — zero child rebuild churn during animation ticks.
        expect(state.debugIsAnimating, isTrue);

        await tester.pump(const Duration(milliseconds: 325));
        final midColor = (state.debugCurrentColors as List<Color>).first;
        expect(midColor, isNot(equals(startColors[0])));
        expect(midColor, isNot(equals(endColors[0])));

        await tester.pump(const Duration(milliseconds: 500));
        expect(state.debugIsAnimating, isFalse);
        expect(state.debugCurrentColors[0], endColors[0]);
        // Passing the same child instance skips child rebuilds both across the
        // palette update and across every animation frame.
        expect(childBuilds, 1);
      },
    );

    testWidgets(
      'Switching static theme colors smoothly transitions desktop ambient backdrop while keeping root theme animation zero',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final app = await _createSignedInApp(tester);

        await tester.pumpWidget(
          ProductionApp(appState: app, enableStartupSplash: false),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Navigate to Settings where AnimatedAmbientGradient backs the workspace.
        await tester.tap(find.text(AppStrings.en.navSettings));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final backdropFinder = find.byKey(
          const ValueKey('desktop-ambient-backdrop'),
        );
        expect(backdropFinder, findsOneWidget);
        final backdropState = tester.state(backdropFinder) as dynamic;

        await tester.runAsync(() async {
          await app.settings.setThemeColorMode(ThemeColorMode.staticColor);
          await app.settings.setStaticThemeColor('crimson');
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        final crimsonStart =
            (backdropState.debugCurrentColors as List<Color>).first;

        await tester.runAsync(() => app.settings.setStaticThemeColor('cyan'));
        await tester.pump();
        expect(backdropState.debugIsAnimating, isTrue);

        await tester.pump(const Duration(milliseconds: 300));
        final mid = (backdropState.debugCurrentColors as List<Color>).first;
        expect(mid, isNot(equals(crimsonStart)));

        await tester.pump(const Duration(milliseconds: 600));
        expect(backdropState.debugIsAnimating, isFalse);
        final cyanEnd = (backdropState.debugCurrentColors as List<Color>).first;
        expect(cyanEnd, isNot(equals(crimsonStart)));
        expect(cyanEnd, isNot(equals(mid)));

        // Root MaterialApp themeAnimationDuration remains Duration.zero (no ThemeData.lerp lag).
        expect(
          tester
              .widget<MaterialApp>(find.byType(MaterialApp))
              .themeAnimationDuration,
          AppTheme.rootThemeAnimationDuration,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'Paused ResonanceBackdrop blends palette smoothly instead of snapping while keeping wave motion paused',
      (WidgetTester tester) async {
        ResonanceBackdrop.resetPersistedStateForTest();
        addTearDown(ResonanceBackdrop.resetPersistedStateForTest);

        final p1 = buildStaticThemePalette(staticThemeColorById('crimson'));
        final p2 = buildStaticThemePalette(staticThemeColorById('cyan'));

        await tester.pumpWidget(
          MaterialApp(
            home: ResonanceBackdrop(
              key: const Key('res-paused'),
              palette: p1,
              isPlaying: false,
              hasTrack: true,
              child: const SizedBox.expand(),
            ),
          ),
        );

        final state =
            tester.state(find.byKey(const Key('res-paused'))) as dynamic;
        expect(state.debugCanTick, isFalse);
        final initialVibrant = state.debugCurrentVibrantColor as Color;

        await tester.pumpWidget(
          MaterialApp(
            home: ResonanceBackdrop(
              key: const Key('res-paused'),
              palette: p2,
              isPlaying: false,
              hasTrack: true,
              child: const SizedBox.expand(),
            ),
          ),
        );
        // Must NOT snap immediately to p2 when paused; starts at p1 and lerps.
        expect(state.debugCanTick, isFalse);
        expect(state.debugCurrentVibrantColor, equals(initialVibrant));

        state.debugStepColorLerpForTest(1.0);
        final mid = state.debugCurrentVibrantColor as Color;
        expect(mid, isNot(equals(initialVibrant)));
        expect(mid, isNot(equals(Color(p2.vibrantArgb))));

        state.debugStepColorLerpForTest(1.0);
        expect(state.debugCurrentVibrantColor, equals(Color(p2.vibrantArgb)));
      },
    );
  });

  group('Image & GIF drag-and-drop pipeline', () {
    test('unwrapDroppedImageUrl unwraps Google imgres and Bing mediaurl links', () {
      const google =
          'https://www.google.com/imgres?imgurl=https%3A%2F%2Fmedia.tenor.com%2Fabc%2Fdance.gif&imgrefurl=https%3A%2F%2Ftenor.com';
      expect(
        unwrapDroppedImageUrl(google),
        'https://media.tenor.com/abc/dance.gif',
      );
      const bing =
          'https://www.bing.com/images/search?mediaurl=https%3A%2F%2Fcdn.example.com%2Fpic.png&view=detailV2';
      expect(unwrapDroppedImageUrl(bing), 'https://cdn.example.com/pic.png');
      expect(isSupportedCoverDropCandidate('http://example.com/a.gif'), isTrue);
      expect(
        isSupportedCoverDropCandidate(
          'DATA:IMAGE/GIF;BASE64,R0lGODlhAQABAIAAAAUEBAAAACwAAAAAAQABAAACAkQBADs=',
        ),
        isTrue,
      );
    });

    test('downloadDroppedCoverToTemp sends browser User-Agent, retries 403 with Referer, and follows HTML og:image GIF', () async {
      final gifBytes = _makeAnimatedGifBytes();
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      final baseUrl = 'http://127.0.0.1:${server.port}';
      server.listen((HttpRequest req) async {
        final ua = req.headers.value(HttpHeaders.userAgentHeader) ?? '';
        if (ua.startsWith('Dart/')) {
          req.response.statusCode = HttpStatus.forbidden;
          await req.response.close();
          return;
        }
        if (req.uri.path == '/hotlink.gif') {
          final referer = req.headers.value(HttpHeaders.refererHeader);
          if (referer == null || !referer.startsWith(baseUrl)) {
            req.response.statusCode = HttpStatus.forbidden;
            await req.response.close();
            return;
          }
          req.response.statusCode = HttpStatus.ok;
          req.response.headers.contentType = ContentType('image', 'gif');
          req.response.add(gifBytes);
          await req.response.close();
          return;
        }
        if (req.uri.path == '/share-page') {
          req.response.statusCode = HttpStatus.ok;
          req.response.headers.contentType = ContentType.html;
          req.response.write(
            '<!doctype html><html><head>'
            '<meta property="og:image" content="$baseUrl/hotlink.gif">'
            '</head><body>Tenor share page</body></html>',
          );
          await req.response.close();
          return;
        }
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      });

      await HttpOverrides.runWithHttpOverrides(() async {
        // 1. Direct hotlink-protected GIF succeeds via browser UA + Referer retry.
        final directPath = await downloadDroppedCoverToTemp(
          '$baseUrl/hotlink.gif',
        );
        expect(directPath.endsWith('.gif'), isTrue);
        expect(await File(directPath).readAsBytes(), equals(gifBytes));

        // 2. Dropping a Tenor/Giphy-style HTML share page follows og:image to the GIF.
        final pagePath = await downloadDroppedCoverToTemp(
          '$baseUrl/share-page',
        );
        expect(pagePath.endsWith('.gif'), isTrue);
        expect(await File(pagePath).readAsBytes(), equals(gifBytes));
      }, _LoopbackHttpOverrides());
    });

    test('ProfileAvatarStore persists animated GIFs losslessly and discards superseded files', () async {
      final dir = await Directory.systemTemp.createTemp('sona_avatar_store');
      addTearDown(() => dir.delete(recursive: true));

      final gifBytes = _makeAnimatedGifBytes();
      final src = File.fromUri(dir.uri.resolve('avatar.gif'));
      await src.writeAsBytes(gifBytes);

      final store = ProfileAvatarStore('acct_1', root: dir.path);
      final saved = await store.importFile(src.uri.toString());
      expect(saved.endsWith('.gif'), isTrue);
      await src.delete();
      expect(await File(saved).readAsBytes(), equals(gifBytes));

      await store.discard(saved);
      expect(await File(saved).exists(), isFalse);
    });

    testWidgets(
      'Settings Profile card accepts dragged animated GIF and updates custom profile avatar',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final dir = Directory.systemTemp.createTempSync('sona_profile_drop');
        addTearDown(() => dir.deleteSync(recursive: true));
        final gifFile = File.fromUri(dir.uri.resolve('me.gif'));
        gifFile.writeAsBytesSync(_makeAnimatedGifBytes());

        final app = await _createSignedInApp(tester);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SettingsScreen(appState: app, strings: AppStrings.en),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final surface = find.byKey(const Key('settings-profile-drop-surface'));
        expect(surface, findsOneWidget);
        final center = tester.getCenter(surface);

        NativeFileDropDispatcher.debugDispatchDragEnter(center, [gifFile.path]);
        await tester.pump();
        expect(find.text(AppStrings.en.dropCoverHint), findsOneWidget);

        await tester.runAsync(() async {
          NativeFileDropDispatcher.debugDispatchDrop(center, [gifFile.path]);
          final deadline = DateTime.now().add(const Duration(seconds: 4));
          while (app.settings.customAvatarPath == null &&
              DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
        });
        await tester.pumpAndSettle();

        expect(app.settings.customAvatarPath, isNotNull);
        expect(app.settings.customAvatarPath!.endsWith('.gif'), isTrue);
        expect(find.byType(ProfileAvatar), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PlaylistDetail hero cover accepts GIF drops directly and modal editor takes precedence when open',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final dir = Directory.systemTemp.createTempSync('sona_pl_detail_drop');
        addTearDown(() => dir.deleteSync(recursive: true));
        final gifFile = File.fromUri(dir.uri.resolve('playlist.gif'));
        gifFile.writeAsBytesSync(_makeAnimatedGifBytes());

        final app = await _createSignedInApp(tester);

        const pl = LibraryPlaylist(
          browseId: 'VL_TEST_MANAGEABLE',
          title: 'My Drop Mix',
          subtitle: 'Yusuf',
          isEditable: true,
        );
        app.library.openPlaylist(pl);

        final toasts = AppToastController();
        addTearDown(toasts.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: AppToastHost(
              controller: toasts,
              child: Scaffold(
                body: Builder(
                  builder: (context) => Stack(
                    children: [
                      PlaylistDetailScreen(
                        appState: app,
                        strings: AppStrings.en,
                        filterQuery: '',
                      ),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: TextButton(
                          key: const Key('open-modal-editor'),
                          onPressed: () => showPlaylistEditor(
                            context,
                            AppStrings.en,
                            title: pl.title,
                          ),
                          child: const Text('Modal'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final coverSurface = find.byKey(
          Key('playlist-detail-cover-surface-${pl.playlistId}'),
        );
        expect(coverSurface, findsOneWidget);
        final coverCenter = tester.getCenter(coverSurface);

        // 1. Direct drop onto manageable playlist hero cover persists GIF cover.
        NativeFileDropDispatcher.debugDispatchDragEnter(coverCenter, [
          gifFile.path,
        ]);
        await tester.pump();
        expect(find.text(AppStrings.en.dropCoverHint), findsOneWidget);

        await tester.runAsync(() async {
          NativeFileDropDispatcher.debugDispatchDrop(coverCenter, [
            gifFile.path,
          ]);
          final deadline = DateTime.now().add(const Duration(seconds: 4));
          while (app.settings.playlistCover(pl.playlistId) == null &&
              DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
        });
        await tester.pumpAndSettle();
        final savedCover = app.settings.playlistCover(pl.playlistId);
        expect(savedCover, isNotNull);
        expect(savedCover!.endsWith('.gif'), isTrue);

        // 2. When modal PlaylistEditor is open above PlaylistDetailScreen,
        //    hovering only highlights the modal zone and never the background cover.
        await tester.tap(find.byKey(const Key('open-modal-editor')));
        await tester.pumpAndSettle();

        NativeFileDropDispatcher.debugDispatchDragEnter(coverCenter, [
          gifFile.path,
        ]);
        await tester.pump();
        // Only one dropCoverHint (inside the modal dialog), not two!
        expect(find.text(AppStrings.en.dropCoverHint), findsOneWidget);

        NativeFileDropDispatcher.debugDispatchDragLeave();
        await tester.pump();
        toasts.dismissAll();
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Always-on cover art sidebar & collapsed narrow rail', () {
    testWidgets(
      'Sidebar cover art is always active, Settings hides sidebar layout toggle, and collapsing or narrowing window shows compact cover-art rail without extra utility icons',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockHttp = MockClient((req) async {
          if (req.url.path.contains('/browse')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            if (body['browseId'] == 'FEmusic_liked_playlists') {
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
                                              'browseEndpoint': {
                                                'browseId': 'VLLM',
                                              },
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
                                                {'text': 'Yusuf · 12 songs'},
                                              ],
                                            },
                                            'navigationEndpoint': {
                                              'browseEndpoint': {
                                                'browseId': 'VLPL_NIGHT',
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
                headers: const {'content-type': 'application/json'},
              );
            }
          }
          return http.Response('{}', 200);
        });
        final app = AppState(
          uiMode: UiMode.real,
          credentialStore: InMemoryCredentialStore(),
          httpClient: mockHttp,
          audioEngine: FakeAudioEngine(),
          settingsStore: InMemorySettingsStore(),
        );
        await tester.runAsync(() async {
          await app.init();
          await app.settings.addAccount(
            SavedAccount(
              id: 'acct_sidebar_rail',
              displayName: 'Tester',
              authCredentials: 'SAPISID=test_cookie',
              addedAt: DateTime.utc(2026),
            ),
          );
          await app.library.refreshPlaylists();
        });
        addTearDown(() => tester.runAsync(app.dispose));

        await tester.pumpWidget(
          ProductionApp(appState: app, enableStartupSplash: false),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // 1. Cover art layout is always enabled (even without toggling Settings).
        expect(
          app.settings.sidebarPlaylistLayout,
          SidebarPlaylistLayout.artwork,
        );
        expect(app.settings.showSidebarPlaylistArtwork, isTrue);
        expect(
          find.byKey(const Key('sidebar_playlist_art_PL_NIGHT')),
          findsOneWidget,
        );

        // Settings does not expose the removed Sidebar playlist layout row.
        await tester.tap(find.text(AppStrings.en.navSettings));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          find.byKey(const Key('settings_sidebar_playlist_layout')),
          findsNothing,
        );

        // 2. Collapsing sidebar at 1440x900 switches to 72px cover-art rail.
        await tester.tap(find.byTooltip(AppStrings.en.toggleSidebarTooltip));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const Key('compact-sidebar-playlists')),
          findsOneWidget,
        );
        expect(find.text(AppStrings.en.newPlaylist), findsNothing);
        expect(
          find.byKey(const Key('sidebar_playlist_art_LM')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('sidebar_playlist_art_PL_NIGHT')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Tapping a cover tile in the collapsed rail opens that playlist.
        await tester.tap(
          find.byKey(const Key('compact_sidebar_playlist_PL_NIGHT')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(app.library.activePlaylist?.playlistId, 'PL_NIGHT');

        // Re-expand sidebar at 1440x900.
        await tester.tap(find.byTooltip(AppStrings.en.toggleSidebarTooltip));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const Key('compact-sidebar-playlists')),
          findsNothing,
        );

        // 3. Narrowing window to half-screen 960x720 auto-collapses into compact cover-art rail.
        tester.view.physicalSize = const Size(960, 720);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const Key('compact-sidebar-playlists')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('sidebar_playlist_art_LM')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('sidebar_playlist_art_PL_NIGHT')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // 4. Shrinking further to 768x720 (half-screen @ 125% DPI) keeps compact cover-art rail.
        tester.view.physicalSize = const Size(768, 720);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const Key('compact-sidebar-playlists')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('sidebar_playlist_art_PL_NIGHT')),
          findsOneWidget,
        );
        expect(find.byType(NavigationBar), findsNothing);
        expect(tester.takeException(), isNull);

        // 5. Mobile 390x844 still shows bottom NavigationBar cleanly.
        tester.view.physicalSize = const Size(390, 844);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'Left sidebar SelectionRail preserves state and animates smoothly across Home <-> Explore <-> Settings switches',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final app = await _createSignedInApp(tester);
        await tester.pumpWidget(
          ProductionApp(appState: app, enableStartupSplash: false),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final railFinder = find.byType(SelectionRail);
        expect(railFinder, findsOneWidget);
        final dynamic railState = tester.state(railFinder);
        final homeRect = railState.debugCurrentRect as Rect;

        // 1. Home -> Explore (backdrop swaps ShoreBackdrop -> AnimatedAmbientGradient):
        // SelectionRail state must survive and spring-slide downward.
        await tester.tap(find.text(AppStrings.en.navExplore));
        await tester.pump();
        expect(identical(tester.state(railFinder), railState), isTrue);
        expect(railState.debugIsAnimating, isTrue);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final midToExplore = railState.debugCurrentRect as Rect;
        await tester.pump(const Duration(milliseconds: 500));
        final exploreRect = railState.debugCurrentRect as Rect;
        expect(exploreRect.top, greaterThan(homeRect.top));
        expect(midToExplore.top, greaterThan(homeRect.top));
        expect(midToExplore.top, lessThan(exploreRect.top));

        // 2. Explore -> Settings: spring-slides downward across nav groups.
        await tester.tap(find.text(AppStrings.en.navSettings));
        await tester.pump();
        expect(identical(tester.state(railFinder), railState), isTrue);
        expect(railState.debugIsAnimating, isTrue);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final midToSettings = railState.debugCurrentRect as Rect;
        await tester.pump(const Duration(milliseconds: 500));
        final settingsRect = railState.debugCurrentRect as Rect;
        expect(settingsRect.top, greaterThan(exploreRect.top));
        expect(midToSettings.top, greaterThan(exploreRect.top));
        expect(midToSettings.top, lessThan(settingsRect.top));

        // 3. Settings -> Home (backdrop swaps back to ShoreBackdrop):
        // SelectionRail state still survives and spring-slides back up to Home.
        await tester.tap(find.text(AppStrings.en.navHome));
        await tester.pump();
        expect(identical(tester.state(railFinder), railState), isTrue);
        expect(railState.debugIsAnimating, isTrue);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final midToHome = railState.debugCurrentRect as Rect;
        await tester.pump(const Duration(milliseconds: 500));
        final backHomeRect = railState.debugCurrentRect as Rect;
        expect(backHomeRect.top, closeTo(homeRect.top, 0.5));
        expect(midToHome.top, lessThan(settingsRect.top));
        expect(midToHome.top, greaterThan(homeRect.top));

        // 4. Performance Mode still snaps cleanly without running spring frames.
        await tester.runAsync(() => app.settings.setPerformanceMode(true));
        await tester.pump();
        await tester.tap(find.text(AppStrings.en.navLibrary));
        await tester.pump();
        expect(railState.debugIsAnimating, isFalse);

        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}
