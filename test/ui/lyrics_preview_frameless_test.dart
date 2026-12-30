import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/lyrics_cache_dao.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/production_app.dart';
import 'package:ytmusic_client/ui/screens/home_screen.dart';
import 'package:ytmusic_client/ui/screens/now_playing_screen.dart';
import 'package:ytmusic_client/ui/shell/queue_drawer.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/performance_backdrop.dart';
import 'package:ytmusic_client/ui/widgets/shore_backdrop.dart';

import '../helpers/fake_audio_engine.dart';

void main() {
  testWidgets(
    'Right sidebar Lyrics preview is frameless/transparent at rest, shows subtle hover wash, masks edges, and opens full lyrics at 1440x900',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;

      final db = await tester.runAsync(AppDatabase.openInMemory);
      await tester.runAsync(() async {
        await LyricsCacheDao(db!).upsert(
          LyricsDocument(
            videoId: 'preview_vid_01',
            source: LyricsSource.lrclib,
            originProvider: LyricsSource.lrclib,
            synced: true,
            lines: const [
              LyricLine(timestampMs: 0, text: 'First drifting line in space'),
              LyricLine(timestampMs: 4000, text: 'Second active synced line'),
              LyricLine(timestampMs: 9000, text: 'Third upcoming verse line'),
              LyricLine(timestampMs: 14000, text: 'Fourth fading bottom line'),
            ],
            rawLrc:
                '[00:00.00]First drifting line in space\n'
                '[00:04.00]Second active synced line\n'
                '[00:09.00]Third upcoming verse line\n'
                '[00:14.00]Fourth fading bottom line',
          ),
        );
      });

      final httpClient = MockClient((req) async {
        if (req.url.path.contains('/youtubei/v1/player')) {
          return http.Response(
            jsonEncode({
              'playabilityStatus': {'status': 'OK'},
              'streamingData': {
                'expiresInSeconds': '3600',
                'adaptiveFormats': [
                  {
                    'itag': 251,
                    'url': 'https://example.invalid/audio.webm',
                    'mimeType': 'audio/webm; codecs="opus"',
                    'bitrate': 128000,
                  },
                ],
              },
              'videoDetails': {
                'videoId': 'preview_vid_01',
                'title': 'Drifting Lines',
                'author': 'Sample Artist',
                'lengthSeconds': '180',
              },
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 200);
      });

      final app = AppState(
        uiMode: UiMode.real,
        database: db,
        audioEngine: FakeAudioEngine(),
        httpClient: httpClient,
        settingsStore: InMemorySettingsStore(),
      );
      await tester.runAsync(() async {
        await app.init();
        await app.settings.setPreference('ytmLyricsPreviewEnabled', true);
        await app.playback.play(
          const Track(
            videoId: 'preview_vid_01',
            title: 'Drifting Lines',
            artists: [ArtistRef(name: 'Sample Artist')],
            duration: Duration(minutes: 3),
          ),
          origin: QueueOrigin.home,
        );
        await app.lyrics.fetchForCurrentTrack();
      });

      var openedFullLyrics = 0;
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  width: 340,
                  height: 900,
                  child: QueueDrawerContent(
                    appState: app,
                    strings: AppStrings.en,
                    accentColor: const Color(0xFF7B9CFF),
                    onClose: () {},
                    onLyrics: () => openedFullLyrics++,
                    onOpenNowPlaying: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final surfaceFinder = find.byKey(
          const ValueKey('queue-lyrics-preview-surface'),
        );
        expect(surfaceFinder, findsOneWidget);

        // Resting state: completely frameless, transparent, zero border, zero BackdropFilter.
        final restingBox = tester.widget<AnimatedContainer>(surfaceFinder);
        final restingDeco = restingBox.decoration! as BoxDecoration;
        expect(restingDeco.color, Colors.transparent);
        expect(restingDeco.border, isNull);
        expect(restingDeco.boxShadow, isNull);
        expect(find.byType(BackdropFilter), findsNothing);

        // Soft vertical edge dissolve via ShaderMask (BlendMode.dstIn).
        final mask = tester.widget<ShaderMask>(
          find.byKey(const ValueKey('queue-lyrics-preview-mask')),
        );
        expect(mask.blendMode, BlendMode.dstIn);

        // Pointer hover reveals only a gentle ~4% white translucent wash.
        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);
        await gesture.moveTo(tester.getCenter(surfaceFinder));
        await tester.pumpAndSettle();

        final hoveredBox = tester.widget<AnimatedContainer>(surfaceFinder);
        final hoveredDeco = hoveredBox.decoration! as BoxDecoration;
        expect(hoveredDeco.color, Colors.white.withValues(alpha: 0.04));
        expect(hoveredDeco.border, isNull);

        // Moving pointer away returns cleanly to 100% transparent.
        await gesture.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        final unhoveredDeco =
            tester.widget<AnimatedContainer>(surfaceFinder).decoration!
                as BoxDecoration;
        expect(unhoveredDeco.color, Colors.transparent);

        // Clicking opens full lyrics view.
        await tester.tap(surfaceFinder);
        await tester.pumpAndSettle();
        expect(openedFullLyrics, 1);
        expect(tester.takeException(), isNull);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await app.dispose();
          await db?.close();
          httpClient.close();
        });
      }
    },
  );

  testWidgets(
    'QueueDrawer Lyrics preview runs staggered downward reveal on open, glides About the artist smoothly, collapses briskly, and unmounts when dismissed',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;

      final db = await tester.runAsync(AppDatabase.openInMemory);
      await tester.runAsync(() async {
        await LyricsCacheDao(db!).upsert(
          LyricsDocument(
            videoId: 'reveal_vid_01',
            source: LyricsSource.lrclib,
            originProvider: LyricsSource.lrclib,
            synced: true,
            lines: const [
              LyricLine(timestampMs: 0, text: 'First staggered line'),
              LyricLine(timestampMs: 4000, text: 'Second staggered line'),
              LyricLine(timestampMs: 9000, text: 'Third staggered line'),
            ],
            rawLrc:
                '[00:00.00]First staggered line\n'
                '[00:04.00]Second staggered line\n'
                '[00:09.00]Third staggered line',
          ),
        );
      });

      final httpClient = MockClient((req) async {
        if (req.url.path.contains('/youtubei/v1/player')) {
          return http.Response(
            jsonEncode({
              'playabilityStatus': {'status': 'OK'},
              'streamingData': {
                'expiresInSeconds': '3600',
                'adaptiveFormats': [
                  {
                    'itag': 251,
                    'url': 'https://example.invalid/audio.webm',
                    'mimeType': 'audio/webm; codecs="opus"',
                    'bitrate': 128000,
                  },
                ],
              },
              'videoDetails': {
                'videoId': 'reveal_vid_01',
                'title': 'Smooth Reveal',
                'author': 'Motion Artist',
                'lengthSeconds': '180',
              },
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path.contains('/youtubei/v1/browse')) {
          return http.Response(
            jsonEncode({
              'header': {
                'musicImmersiveHeaderRenderer': {
                  'title': {
                    'runs': [
                      {'text': 'Motion Artist'},
                    ],
                  },
                  'description': {
                    'runs': [
                      {'text': 'Ambient motion bio.'},
                    ],
                  },
                },
              },
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 200);
      });

      final app = AppState(
        uiMode: UiMode.real,
        database: db,
        audioEngine: FakeAudioEngine(),
        httpClient: httpClient,
        settingsStore: InMemorySettingsStore(),
      );
      await tester.runAsync(() async {
        await app.init();
        await app.settings.setPreference('ytmLyricsPreviewEnabled', false);
        await app.playback.play(
          const Track(
            videoId: 'reveal_vid_01',
            title: 'Smooth Reveal',
            artists: [ArtistRef(id: 'UC_motion_01', name: 'Motion Artist')],
            duration: Duration(minutes: 3),
          ),
          origin: QueueOrigin.home,
        );
        await app.lyrics.fetchForCurrentTrack();
      });

      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  width: 340,
                  height: 900,
                  child: QueueDrawerContent(
                    appState: app,
                    strings: AppStrings.en,
                    accentColor: const Color(0xFF7B9CFF),
                    onClose: () {},
                    onLyrics: () {},
                    onOpenNowPlaying: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final artistCard = find.byKey(
          const ValueKey('queue-about-artist-card'),
        );
        final toggleBtn = find.byKey(
          const ValueKey('queue-lyrics-preview-toggle'),
        );
        final surfaceFinder = find.byKey(
          const ValueKey('queue-lyrics-preview-surface'),
        );
        final sizeFinder = find.byKey(
          const ValueKey('queue-lyrics-preview-size'),
        );
        final headerFadeFinder = find.byKey(
          const ValueKey('queue-lyrics-preview-header-fade'),
        );
        final bodyFadeFinder = find.byKey(
          const ValueKey('queue-lyrics-preview-body-fade'),
        );

        // Starts completely collapsed: preview not mounted, About the artist at baseline Y.
        expect(surfaceFinder, findsNothing);
        expect(sizeFinder, findsNothing);
        expect(artistCard, findsOneWidget);
        final initialArtistTop = tester.getTopLeft(artistCard).dy;

        // Open via quote toggle button and sample frames at 0ms, 80ms, 160ms, 260ms.
        await tester.tap(toggleBtn);
        await tester.pump(); // 0ms
        expect(tester.takeException(), isNull);

        await tester.pump(const Duration(milliseconds: 80));
        expect(sizeFinder, findsOneWidget);
        final sizeWidget = tester.widget<SizeTransition>(sizeFinder);
        expect(sizeWidget.axis, Axis.vertical);
        expect(sizeWidget.alignment, Alignment.topCenter);
        final yAt80 = tester.getTopLeft(artistCard).dy;
        final headerAlpha80 = tester
            .widget<FadeTransition>(headerFadeFinder)
            .opacity
            .value;
        final bodyAlpha80 = tester
            .widget<FadeTransition>(bodyFadeFinder)
            .opacity
            .value;
        expect(yAt80, greaterThan(initialArtistTop));
        expect(headerAlpha80, greaterThan(bodyAlpha80));
        expect(tester.takeException(), isNull);

        await tester.pump(const Duration(milliseconds: 80)); // 160ms
        final yAt160 = tester.getTopLeft(artistCard).dy;
        expect(yAt160, greaterThanOrEqualTo(yAt80));
        expect(tester.takeException(), isNull);

        await tester.pump(const Duration(milliseconds: 100)); // 260ms
        final expandedArtistTop = tester.getTopLeft(artistCard).dy;
        expect(expandedArtistTop, greaterThanOrEqualTo(yAt160));
        expect(
          tester.widget<FadeTransition>(headerFadeFinder).opacity.value,
          closeTo(1.0, 0.01),
        );
        expect(
          tester.widget<FadeTransition>(bodyFadeFinder).opacity.value,
          closeTo(1.0, 0.01),
        );
        expect(find.byType(BackdropFilter), findsNothing);
        expect(tester.takeException(), isNull);

        // Close via quote toggle button and sample frames at 0ms, 80ms, 160ms, 260ms.
        await tester.tap(toggleBtn);
        await tester.pump(); // 0ms
        await tester.pump(const Duration(milliseconds: 80));
        final closingY80 = tester.getTopLeft(artistCard).dy;
        final closingHeaderAlpha = tester
            .widget<FadeTransition>(headerFadeFinder)
            .opacity
            .value;
        final closingBodyAlpha = tester
            .widget<FadeTransition>(bodyFadeFinder)
            .opacity
            .value;
        expect(closingY80, lessThan(expandedArtistTop));
        // Both header and body fade swiftly together during collapse (no slow 2-step fade).
        expect((closingHeaderAlpha - closingBodyAlpha).abs(), lessThan(0.05));
        expect(closingBodyAlpha, lessThan(0.35));

        await tester.pump(const Duration(milliseconds: 80)); // 160ms
        expect(tester.takeException(), isNull);

        await tester.pump(const Duration(milliseconds: 100)); // 260ms
        // Fully dismissed: preview unmounted cleanly and About the artist back at baseline Y.
        expect(surfaceFinder, findsNothing);
        expect(sizeFinder, findsNothing);
        expect(
          tester.getTopLeft(artistCard).dy,
          closeTo(initialArtistTop, 0.5),
        );

        // Reduced motion snaps cleanly in a single frame.
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(1440, 900),
              disableAnimations: true,
            ),
            child: MaterialApp(
              theme: AppTheme.buildDarkTheme(app.palette.palette),
              home: Scaffold(
                body: Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: 340,
                    height: 900,
                    child: QueueDrawerContent(
                      appState: app,
                      strings: AppStrings.en,
                      accentColor: const Color(0xFF7B9CFF),
                      onClose: () {},
                      onLyrics: () {},
                      onOpenNowPlaying: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(toggleBtn);
        await tester.pump();
        expect(surfaceFinder, findsOneWidget);
        await tester.tap(toggleBtn);
        await tester.pump();
        expect(surfaceFinder, findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await app.dispose();
          await db?.close();
          httpClient.close();
        });
      }
    },
  );

  testWidgets(
    'Desktop shell extends ShoreBackdrop / PerformanceBackdrop / ambient gradient behind transparent right sidebar at 1440x900',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;

      final db = await tester.runAsync(AppDatabase.openInMemory);
      final credStore = InMemoryCredentialStore();
      final httpClient = MockClient((_) async => http.Response('{}', 200));
      final app = AppState(
        uiMode: UiMode.real,
        database: db,
        credentialStore: credStore,
        audioEngine: FakeAudioEngine(),
        httpClient: httpClient,
        settingsStore: InMemorySettingsStore(),
      );
      await tester.runAsync(() async {
        await app.init();
        await app.settings.addAccount(
          SavedAccount(
            id: 'acct_bg_test',
            displayName: 'Backdrop Tester',
            authCredentials: 'SAPISID=test_bg_cookie',
            addedAt: DateTime.utc(2026),
          ),
        );
        await app.home.refresh();
      });

      try {
        await tester.pumpWidget(
          ProductionApp(appState: app, enableStartupSplash: false),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));

        // 1. On Home, ShoreBackdrop spans behind BOTH HomeScreen and QueueDrawerContent.
        final shoreFinder = find.byType(ShoreBackdrop);
        expect(shoreFinder, findsOneWidget);
        expect(
          find.descendant(of: shoreFinder, matching: find.byType(HomeScreen)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: shoreFinder,
            matching: find.byType(QueueDrawerContent),
          ),
          findsOneWidget,
        );

        // Right sidebar container is transparent and QueueCurtain prelayers are cleared at rest.
        final queuePanel = find.byKey(const ValueKey('desktop-queue-panel'));
        expect(queuePanel, findsOneWidget);
        final panelContainer = tester.widget<Container>(
          find
              .descendant(of: queuePanel, matching: find.byType(Container))
              .first,
        );
        final panelDeco = panelContainer.decoration! as BoxDecoration;
        expect(panelDeco.color, Colors.transparent);
        expect(find.byKey(const ValueKey('queue-layer-0')), findsNothing);
        expect(find.byKey(const ValueKey('queue-layer-1')), findsNothing);

        // 2. Switching to Explore unmounts ShoreBackdrop and shows dynamic ambient backdrop behind right sidebar.
        await tester.tap(find.text(AppStrings.en.navExplore));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(ShoreBackdrop), findsNothing);
        final ambientFinder = find.byKey(
          const ValueKey('desktop-ambient-backdrop'),
        );
        expect(ambientFinder, findsOneWidget);
        expect(
          find.descendant(
            of: ambientFinder,
            matching: find.byType(QueueDrawerContent),
          ),
          findsOneWidget,
        );

        // 3. Performance Mode on Home extends PerformanceBackdrop behind right sidebar with zero BackdropFilter.
        await tester.tap(find.text(AppStrings.en.navHome));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.runAsync(() => app.settings.setPerformanceMode(true));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final perfFinder = find.byType(PerformanceBackdrop);
        expect(perfFinder, findsOneWidget);
        expect(
          find.descendant(
            of: perfFinder,
            matching: find.byType(QueueDrawerContent),
          ),
          findsOneWidget,
        );
        expect(find.byType(BackdropFilter), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await app.dispose();
          await db?.close();
          httpClient.close();
        });
      }
    },
  );

  testWidgets(
    'Expanded LYRICS view elevates typography, removes active highlight box, hides persistent scrollbar, aligns left with compact tab bar, and lifts inactive hover brightness at 1440x900',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;

      final db = await tester.runAsync(AppDatabase.openInMemory);
      await tester.runAsync(() async {
        await LyricsCacheDao(db!).upsert(
          LyricsDocument(
            videoId: 'expanded_lyrics_01',
            source: LyricsSource.lrclib,
            originProvider: LyricsSource.lrclib,
            synced: true,
            lines: const [
              LyricLine(
                timestampMs: 0,
                text: 'Past verse fading softly behind',
              ),
              LyricLine(
                timestampMs: 5000,
                text: 'Active chorus line floating clearly over ambient waves',
              ),
              LyricLine(timestampMs: 10000, text: ''),
              LyricLine(
                timestampMs: 15000,
                text: 'Upcoming verse ready to hover and click to seek',
              ),
            ],
            rawLrc:
                '[00:00.00]Past verse fading softly behind\n'
                '[00:05.00]Active chorus line floating clearly over ambient waves\n'
                '[00:10.00]\n'
                '[00:15.00]Upcoming verse ready to hover and click to seek',
          ),
        );
      });

      final httpClient = MockClient((req) async {
        if (req.url.path.contains('/youtubei/v1/player')) {
          return http.Response(
            jsonEncode({
              'playabilityStatus': {'status': 'OK'},
              'streamingData': {
                'expiresInSeconds': '3600',
                'adaptiveFormats': [
                  {
                    'itag': 251,
                    'url': 'https://example.invalid/audio.webm',
                    'mimeType': 'audio/webm; codecs="opus"',
                    'bitrate': 128000,
                  },
                ],
              },
              'videoDetails': {
                'videoId': 'expanded_lyrics_01',
                'title': 'Open Space',
                'author': 'Ambient Studio',
                'lengthSeconds': '180',
              },
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 200);
      });

      final engine = FakeAudioEngine();
      final app = AppState(
        uiMode: UiMode.real,
        database: db,
        audioEngine: engine,
        httpClient: httpClient,
        settingsStore: InMemorySettingsStore(),
      );
      await tester.runAsync(() async {
        await app.init();
        await app.playback.play(
          const Track(
            videoId: 'expanded_lyrics_01',
            title: 'Open Space',
            artists: [ArtistRef(name: 'Ambient Studio')],
            duration: Duration(minutes: 3),
          ),
          origin: QueueOrigin.home,
        );
        await app.lyrics.fetchForCurrentTrack();
        engine.emitPosition(const Duration(seconds: 6));
        await Future<void>.delayed(Duration.zero);
        app.lyrics.refreshActiveLineInterpolated();
      });

      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: NowPlayingScreen(
                appState: app,
                strings: AppStrings.en,
                initialTab: NowPlayingTab.lyrics,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // 1. Compact tab bar preserved and flush left-aligned with the lyrics accent rail.
        final tabBarRect = tester.getRect(
          find.byKey(const Key('now_playing_tabs_sliding_tabs')),
        );
        final activeAccentFinder = find.byKey(
          const ValueKey('synced_lyric_accent_1'),
        );
        expect(activeAccentFinder, findsOneWidget);
        final accentRect = tester.getRect(activeAccentFinder);
        expect(tabBarRect.width, lessThanOrEqualTo(520.0));
        expect((accentRect.left - tabBarRect.left).abs(), lessThanOrEqualTo(2));

        // 2. Active line: 22px w700 crisp white + slim 3px accent bar, zero box fill, zero BackdropFilter.
        final activeTextFinder = find.byKey(const Key('synced_lyric_line_1'));
        final activeStyle = tester
            .widget<AnimatedDefaultTextStyle>(
              find
                  .ancestor(
                    of: activeTextFinder,
                    matching: find.byType(AnimatedDefaultTextStyle),
                  )
                  .first,
            )
            .style;
        expect(activeStyle.fontSize, 22);
        expect(activeStyle.fontWeight, FontWeight.w700);
        expect(activeStyle.height, closeTo(1.28, 0.03));
        expect(activeStyle.color, Colors.white);
        expect(accentRect.width, closeTo(3.0, 0.1));

        // No dark highlight box wrapping the active line.
        final activeHighlightAncestors = find
            .ancestor(
              of: activeTextFinder,
              matching: find.byType(AnimatedContainer),
            )
            .evaluate()
            .where((el) {
              final deco = (el.widget as AnimatedContainer).decoration;
              return deco is BoxDecoration &&
                  deco.color != null &&
                  deco.color!.a > 0;
            });
        expect(activeHighlightAncestors, isEmpty);
        expect(find.byType(BackdropFilter), findsNothing);

        // 3. Inactive lines: 18px w600 dimmed (0.40 past / 0.48 upcoming) + instrumental indicator.
        final pastStyle = tester
            .widget<AnimatedDefaultTextStyle>(
              find
                  .ancestor(
                    of: find.byKey(const Key('synced_lyric_line_0')),
                    matching: find.byType(AnimatedDefaultTextStyle),
                  )
                  .first,
            )
            .style;
        expect(pastStyle.fontSize, 18);
        expect(pastStyle.fontWeight, FontWeight.w600);
        expect(pastStyle.height, closeTo(1.28, 0.03));
        expect(pastStyle.color!.a, closeTo(0.40, 0.02));

        final upcomingFinder = find.byKey(const Key('synced_lyric_line_3'));
        final upcomingStyle = tester
            .widget<AnimatedDefaultTextStyle>(
              find
                  .ancestor(
                    of: upcomingFinder,
                    matching: find.byType(AnimatedDefaultTextStyle),
                  )
                  .first,
            )
            .style;
        expect(upcomingStyle.fontSize, 18);
        expect(upcomingStyle.color!.a, closeTo(0.48, 0.02));
        expect(
          tester
              .widget<Text>(find.byKey(const Key('synced_lyric_line_2')))
              .data,
          '• • •',
        );

        // Hovering an inactive line lifts text brightness gently with zero box fill.
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(upcomingFinder));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));
        final hoveredStyle = tester
            .widget<AnimatedDefaultTextStyle>(
              find
                  .ancestor(
                    of: upcomingFinder,
                    matching: find.byType(AnimatedDefaultTextStyle),
                  )
                  .first,
            )
            .style;
        expect(hoveredStyle.color!.a, closeTo(0.78, 0.02));

        // 4. ShaderMask edge dissolve preserved and persistent Scrollbar hidden.
        final maskFinder = find.byKey(
          const ValueKey('expanded_synced_lyrics_mask'),
        );
        expect(maskFinder, findsOneWidget);
        expect(
          tester.widget<ShaderMask>(maskFinder).blendMode,
          BlendMode.dstIn,
        );
        expect(
          find.descendant(of: maskFinder, matching: find.byType(Scrollbar)),
          findsNothing,
        );

        // 5. Clicking inactive line seeks cleanly.
        await tester.tap(upcomingFinder);
        await tester.pump();
        expect(engine.seekPositions, contains(const Duration(seconds: 15)));
        expect(tester.takeException(), isNull);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await app.dispose();
          await db?.close();
          httpClient.close();
        });
      }
    },
  );

  for (final skipAgain in [false, true]) {
    testWidgets(
      skipAgain
          ? 'QueueDrawer ignores late artist B when track C has no artist'
          : 'QueueDrawer removes stale artist metadata before the next response',
      (tester) async {
        AppDatabase? db;
        await tester.runAsync(() async {
          db = await AppDatabase.openInMemory();
        });
        final secondArtistGate = Completer<void>();

        final httpClient = MockClient((req) async {
          if (req.url.path.contains('/youtubei/v1/player')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final vid = body['videoId'] as String? ?? 'vid_a';
            return http.Response(
              jsonEncode({
                'playabilityStatus': {'status': 'OK'},
                'streamingData': {
                  'expiresInSeconds': '3600',
                  'adaptiveFormats': [
                    {
                      'itag': 251,
                      'url': 'https://rr1---sn-test.googlevideo.com/audio/$vid',
                      'mimeType': 'audio/webm; codecs="opus"',
                      'bitrate': 128000,
                    },
                  ],
                },
                'videoDetails': {
                  'videoId': vid,
                  'title': vid == 'vid_a' ? 'Song A' : 'Song B',
                  'author': vid == 'vid_a' ? 'Artist A' : 'Artist B',
                  'lengthSeconds': '180',
                },
              }),
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          if (req.url.path.contains('/youtubei/v1/browse')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final browseId = body['browseId'] as String? ?? '';
            if (browseId == 'UC_artist_b') {
              await secondArtistGate.future;
            }
            final isB = browseId == 'UC_artist_b';
            return http.Response(
              jsonEncode({
                'header': {
                  'musicImmersiveHeaderRenderer': {
                    'title': {
                      'runs': [
                        {'text': isB ? 'Artist B' : 'Artist A'},
                      ],
                    },
                    'thumbnail': {
                      'musicThumbnailRenderer': {
                        'thumbnail': {
                          'thumbnails': [
                            {
                              'url': isB
                                  ? 'https://lh3.googleusercontent.com/artist_b=w544-h544'
                                  : 'https://lh3.googleusercontent.com/artist_a=w544-h544',
                              'width': 544,
                              'height': 544,
                            },
                          ],
                        },
                      },
                    },
                    'description': {
                      'runs': [
                        {'text': isB ? 'Bio B' : 'Bio A'},
                      ],
                    },
                  },
                },
              }),
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response('{}', 200);
        });

        final app = AppState(
          uiMode: UiMode.real,
          database: db,
          audioEngine: FakeAudioEngine(),
          httpClient: httpClient,
          settingsStore: InMemorySettingsStore(),
        );
        await tester.runAsync(() async {
          await app.init();
          await app.playback.play(
            const Track(
              videoId: 'vid_a',
              title: 'Song A',
              artists: [ArtistRef(id: 'UC_artist_a', name: 'Artist A')],
              duration: Duration(minutes: 3),
            ),
            origin: QueueOrigin.home,
          );
        });

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.buildDarkTheme(app.palette.palette),
              home: Scaffold(
                body: Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: 340,
                    height: 900,
                    child: QueueDrawerContent(
                      appState: app,
                      strings: AppStrings.en,
                      accentColor: const Color(0xFF7B9CFF),
                      onClose: () {},
                      onLyrics: () {},
                      onOpenNowPlaying: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pumpAndSettle();

          final artistCard = find.byKey(
            const ValueKey('queue-about-artist-card'),
          );
          final bannerFinder = find.byKey(
            const ValueKey('queue-about-artist-banner'),
          );
          expect(artistCard, findsOneWidget);
          expect(bannerFinder, findsOneWidget);
          expect(
            find.descendant(of: artistCard, matching: find.text('Artist A')),
            findsOneWidget,
          );
          await tester.runAsync(() async {
            await app.playback.play(
              const Track(
                videoId: 'vid_b',
                title: 'Song B',
                artists: [ArtistRef(id: 'UC_artist_b', name: 'Artist B')],
                duration: Duration(minutes: 3),
              ),
              origin: QueueOrigin.home,
            );
          });
          await tester.pump();
          expect(artistCard, findsNothing);
          expect(bannerFinder, findsNothing);
          await tester.pump(const Duration(milliseconds: 30));
          expect(find.text('Artist A'), findsNothing);
          if (skipAgain) {
            await tester.runAsync(() async {
              await app.playback.play(
                const Track(videoId: 'vid_c', title: 'Song C'),
                origin: QueueOrigin.home,
              );
            });
            await tester.pump();
          }
          secondArtistGate.complete();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pumpAndSettle();

          if (skipAgain) {
            expect(app.playback.snapshot.track?.videoId, 'vid_c');
            expect(artistCard, findsNothing);
            expect(find.text('Artist B'), findsNothing);
            return;
          }
          expect(artistCard, findsOneWidget);
          expect(bannerFinder, findsOneWidget);
          expect(
            find.descendant(of: artistCard, matching: find.text('Artist B')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        } finally {
          if (!secondArtistGate.isCompleted) {
            secondArtistGate.complete();
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.runAsync(() async {
            await app.dispose();
            await db?.close();
            httpClient.close();
          });
        }
      },
    );
  }

  testWidgets(
    'QueueDrawer rapid A -> B -> C switch ignores both late Artist A and Artist B once Artist C is displayed',
    (tester) async {
      AppDatabase? db;
      await tester.runAsync(() async {
        db = await AppDatabase.openInMemory();
      });
      final gateA = Completer<void>();
      final gateB = Completer<void>();

      final httpClient = MockClient((req) async {
        if (req.url.path.contains('/youtubei/v1/player')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final vid = body['videoId'] as String? ?? 'vid_a';
          return http.Response(
            jsonEncode({
              'playabilityStatus': {'status': 'OK'},
              'streamingData': {
                'expiresInSeconds': '3600',
                'adaptiveFormats': [
                  {
                    'itag': 251,
                    'url': 'https://rr1---sn-test.googlevideo.com/audio/$vid',
                    'mimeType': 'audio/webm; codecs="opus"',
                    'bitrate': 128000,
                  },
                ],
              },
              'videoDetails': {
                'videoId': vid,
                'title': 'Song $vid',
                'lengthSeconds': '180',
              },
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path.contains('/youtubei/v1/browse')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final bid = body['browseId'] as String? ?? '';
          if (bid == 'UC_artist_a') await gateA.future;
          if (bid == 'UC_artist_b') await gateB.future;
          final name = switch (bid) {
            'UC_artist_a' => 'Artist A',
            'UC_artist_b' => 'Artist B',
            _ => 'Artist C',
          };
          return http.Response(
            jsonEncode({
              'header': {
                'musicImmersiveHeaderRenderer': {
                  'title': {
                    'runs': [
                      {'text': name},
                    ],
                  },
                  'description': {
                    'runs': [
                      {'text': '$name bio'},
                    ],
                  },
                },
              },
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 200);
      });

      final app = AppState(
        uiMode: UiMode.real,
        database: db,
        httpClient: httpClient,
        audioEngine: FakeAudioEngine(),
      );
      await tester.runAsync(app.init);
      await tester.runAsync(() async {
        await app.playback.play(
          const Track(
            videoId: 'vid_a',
            title: 'Song A',
            artists: [ArtistRef(id: 'UC_artist_a', name: 'Artist A')],
            duration: Duration(minutes: 3),
          ),
          origin: QueueOrigin.home,
        );
      });

      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  width: 340,
                  height: 900,
                  child: QueueDrawerContent(
                    appState: app,
                    strings: AppStrings.en,
                    accentColor: const Color(0xFF7B9CFF),
                    onClose: () {},
                    onLyrics: () {},
                    onOpenNowPlaying: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Rapidly switch A -> B -> C while A and B artist requests are still in flight.
        await tester.runAsync(() async {
          await app.playback.play(
            const Track(
              videoId: 'vid_b',
              title: 'Song B',
              artists: [ArtistRef(id: 'UC_artist_b', name: 'Artist B')],
              duration: Duration(minutes: 3),
            ),
            origin: QueueOrigin.home,
          );
        });
        await tester.pump();

        await tester.runAsync(() async {
          await app.playback.play(
            const Track(
              videoId: 'vid_c',
              title: 'Song C',
              artists: [ArtistRef(id: 'UC_artist_c', name: 'Artist C')],
              duration: Duration(minutes: 3),
            ),
            origin: QueueOrigin.home,
          );
        });
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pumpAndSettle();

        final artistCard = find.byKey(
          const ValueKey('queue-about-artist-card'),
        );
        expect(artistCard, findsOneWidget);
        expect(
          find.descendant(of: artistCard, matching: find.text('Artist C')),
          findsOneWidget,
        );

        // Complete late responses for A and B -> must NEVER overwrite Artist C.
        gateA.complete();
        gateB.complete();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pumpAndSettle();

        expect(
          find.descendant(of: artistCard, matching: find.text('Artist C')),
          findsOneWidget,
        );
        expect(find.text('Artist A'), findsNothing);
        expect(find.text('Artist B'), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        if (!gateA.isCompleted) gateA.complete();
        if (!gateB.isCompleted) gateB.complete();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await app.dispose();
          await db?.close();
          httpClient.close();
        });
      }
    },
  );
}
