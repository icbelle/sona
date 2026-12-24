import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/lyrics_cache_dao.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/screens/now_playing_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';

import '../helpers/fake_audio_engine.dart';

void main() {
  Future<({AppState app, AppDatabase db, FakeAudioEngine engine})>
  createHarness({
    required String videoId,
    required LyricsDocument lyricsDoc,
    String locale = 'tr',
    bool failTranslate = false,
    Completer<void>? translateGate,
    void Function()? onTranslateRequest,
    List<String> translatedLines = const [
      'Soğuk ve karanlık, ışıkla dolu gözler',
      'Yalancının peçesi sökülüp atılamaz',
      'Gece boyunca parlayan yıldızlar',
    ],
  }) async {
    final db = await AppDatabase.openInMemory();
    await LyricsCacheDao(db).upsert(lyricsDoc);

    final httpClient = MockClient((req) async {
      if (req.url.host == 'translate.googleapis.com') {
        onTranslateRequest?.call();
        if (translateGate != null) {
          await translateGate.future;
        }
        if (failTranslate) {
          return http.Response('Too Many Requests', 429);
        }
        final q = Uri.splitQueryString(req.body)['q'] ?? '';
        final srcLines = q.split('\n');
        final segs = [
          for (var i = 0; i < srcLines.length; i++)
            [
              '${i < translatedLines.length ? translatedLines[i] : 'Çeviri $i'}${i + 1 < srcLines.length ? '\n' : ''}',
              '${srcLines[i]}${i + 1 < srcLines.length ? '\n' : ''}',
            ],
        ];
        return http.Response.bytes(
          utf8.encode(jsonEncode([segs, null, 'ja'])),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }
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
              'videoId': videoId,
              'title': 'Minor Piece',
              'author': 'ZAQ',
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
    await app.init();
    await app.settings.setLocaleCode(locale);
    await app.playback.play(
      Track(
        videoId: videoId,
        title: 'Minor Piece',
        artists: const [ArtistRef(name: 'ZAQ')],
        duration: const Duration(minutes: 3),
      ),
      origin: QueueOrigin.home,
    );
    await app.lyrics.fetchForCurrentTrack();
    engine.emitPosition(const Duration(seconds: 6));
    await Future<void>.delayed(Duration.zero);
    app.lyrics.refreshActiveLineInterpolated();
    return (app: app, db: db, engine: engine);
  }

  LyricsDocument sampleJapaneseSyncedDoc(String id) => LyricsDocument(
    videoId: id,
    source: LyricsSource.lrclib,
    originProvider: LyricsSource.lrclib,
    synced: true,
    lines: const [
      LyricLine(timestampMs: 0, text: '冷たく暗い 光を湛えた眼'),
      LyricLine(timestampMs: 5000, text: '嘘つきのヴェールは 剥ぎ取れない'),
      LyricLine(timestampMs: 10000, text: ''),
      LyricLine(timestampMs: 15000, text: '夜空に輝く 星のように'),
    ],
    rawLrc:
        '[00:00.00]冷たく暗い 光を湛えた眼\n'
        '[00:05.00]嘘つきのヴェールは 剥ぎ取れない\n'
        '[00:10.00]\n'
        '[00:15.00]夜空に輝く 星のように',
  );

  testWidgets(
    'Morphing translate button hides on same-language lyrics & non-LYRICS tabs, expands strictly leftward with zero tab-bar shift, reorders dropdown modes, renders Both/Translated/instrumental cleanly, and handles Escape & graceful dismiss',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;

      var translateCalls = 0;
      final harness = await tester.runAsync(
        () => createHarness(
          videoId: 'jp_ui_01',
          lyricsDoc: sampleJapaneseSyncedDoc('jp_ui_01'),
          locale: 'tr',
          onTranslateRequest: () => translateCalls++,
        ),
      );
      final app = harness!.app;
      final db = harness.db;

      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: NowPlayingScreen(
                appState: app,
                strings: AppStrings.ofCode(app.settings.localeCode),
                initialTab: NowPlayingTab.upNext,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));

        // 1. Hidden on UP NEXT tab.
        expect(find.byKey(const Key('lyrics_translate_trigger')), findsNothing);
        final tabBarFinder = find.byKey(
          const Key('now_playing_tabs_sliding_tabs'),
        );
        final initialTabBarRect = tester.getRect(tabBarFinder);

        // 2. Switch to LYRICS tab -> idle 36x36 circle appears to the left of tab bar.
        await tester.tap(find.text(AppStrings.tr.playerTabLyrics));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));

        final triggerFinder = find.byKey(const Key('lyrics_translate_trigger'));
        expect(triggerFinder, findsOneWidget);
        expect(
          find.ancestor(of: triggerFinder, matching: find.byType(Tooltip)),
          findsNothing,
        );
        expect(find.byType(BackdropFilter), findsNothing);

        final idleRect = tester.getRect(triggerFinder);
        expect(idleRect.width, closeTo(36.0, 0.5));
        expect(idleRect.height, closeTo(36.0, 0.5));
        expect(initialTabBarRect.left - idleRect.right, closeTo(10.0, 1.5));

        // 3. Hover -> smoothly morphs leftward; right edge stays pinned and tab bar never shifts!
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(triggerFinder));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 240));

        final hoveredRect = tester.getRect(triggerFinder);
        final hoveredTabBarRect = tester.getRect(tabBarFinder);
        expect(hoveredRect.width, greaterThan(idleRect.width + 40));
        expect(hoveredRect.right, closeTo(idleRect.right, 0.5));
        expect(hoveredRect.left, lessThan(idleRect.left - 40));
        expect(hoveredTabBarRect, equals(initialTabBarRect));
        expect(
          tester
              .widget<Text>(
                find.byKey(const Key('lyrics_translate_active_label')),
              )
              .data,
          AppStrings.tr.lyricsTranslateModeOriginal,
        );

        // 4. Click -> Overlay dropdown opens showing the OTHER 2 modes (Both, Translated).
        await tester.tap(triggerFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(
          find.byKey(const Key('lyrics_translate_dropdown')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('lyrics_translate_option_original')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('lyrics_translate_option_both')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('lyrics_translate_option_translated')),
          findsOneWidget,
        );

        // Escape closes dropdown cleanly without breaking state.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(
          find.byKey(const Key('lyrics_translate_dropdown')),
          findsNothing,
        );

        // Re-hover & open dropdown, select Both -> batched request runs once,
        // Both moves to top pill, bilingual lines render, instrumental stays single-line!
        await mouse.moveTo(tester.getCenter(triggerFinder));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        await tester.tap(triggerFinder);
        await tester.pump();
        await tester.tap(find.byKey(const Key('lyrics_translate_option_both')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));

        expect(translateCalls, 1);
        expect(
          find.byKey(const Key('lyrics_translate_dropdown')),
          findsNothing,
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const Key('lyrics_translate_active_label')),
              )
              .data,
          AppStrings.tr.lyricsTranslateModeBoth,
        );

        // Active line (index 1): primary 22px w700 + translation underneath 15px w500 @ ~0.78 alpha.
        expect(
          tester
              .widget<Text>(find.byKey(const Key('synced_lyric_line_1')))
              .data,
          '嘘つきのヴェールは 剥ぎ取れない',
        );
        final activeTransFinder = find.byKey(
          const Key('synced_lyric_translation_1'),
        );
        expect(activeTransFinder, findsOneWidget);
        expect(
          tester.widget<Text>(activeTransFinder).data,
          'Yalancının peçesi sökülüp atılamaz',
        );
        final activeTransStyle = tester
            .widget<AnimatedDefaultTextStyle>(
              find
                  .ancestor(
                    of: activeTransFinder,
                    matching: find.byType(AnimatedDefaultTextStyle),
                  )
                  .first,
            )
            .style;
        expect(activeTransStyle.fontSize, 15);
        expect(activeTransStyle.fontWeight, FontWeight.w500);
        expect(activeTransStyle.color!.a, closeTo(0.78, 0.02));

        // Inactive line translation (index 0): 14px w400 muted.
        final pastTransFinder = find.byKey(
          const Key('synced_lyric_translation_0'),
        );
        expect(pastTransFinder, findsOneWidget);
        final pastTransStyle = tester
            .widget<AnimatedDefaultTextStyle>(
              find
                  .ancestor(
                    of: pastTransFinder,
                    matching: find.byType(AnimatedDefaultTextStyle),
                  )
                  .first,
            )
            .style;
        expect(pastTransStyle.fontSize, 14);
        expect(pastTransStyle.color!.a, closeTo(0.32, 0.02));

        // Instrumental index 2 stays single-line (no duplicate translated dots).
        expect(
          tester
              .widget<Text>(find.byKey(const Key('synced_lyric_line_2')))
              .data,
          '• • •',
        );
        expect(
          find.byKey(const Key('synced_lyric_translation_2')),
          findsNothing,
        );

        // 5. Open dropdown again -> Both is now on top, so Original & Translated appear below!
        await tester.tap(triggerFinder);
        await tester.pump();
        expect(
          find.byKey(const Key('lyrics_translate_option_both')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('lyrics_translate_option_original')),
          findsOneWidget,
        );
        final translatedOpt = find.byKey(
          const Key('lyrics_translate_option_translated'),
        );
        expect(translatedOpt, findsOneWidget);

        // Moving pointer smoothly from pill into dropdown keeps menu open past the grace delay.
        await mouse.moveTo(tester.getCenter(translatedOpt));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 240));
        expect(
          find.byKey(const Key('lyrics_translate_dropdown')),
          findsOneWidget,
        );

        // Leaving both pill and dropdown closes menu and morphs back to 36x36 after ~180ms grace delay.
        await mouse.moveTo(const Offset(10, 10));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(
          find.byKey(const Key('lyrics_translate_dropdown')),
          findsNothing,
        );
        await tester.pump(const Duration(milliseconds: 240));
        expect(tester.getRect(triggerFinder).width, closeTo(36.0, 0.5));

        // Re-open & select Translated -> 0 additional HTTP calls, translated text takes primary 22px typography!
        await tester.tap(triggerFinder);
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('lyrics_translate_option_translated')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));
        expect(translateCalls, 1);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('synced_lyric_line_1')))
              .data,
          'Yalancının peçesi sökülüp atılamaz',
        );
        expect(
          find.byKey(const Key('synced_lyric_translation_1')),
          findsNothing,
        );

        // 6. Switching to RELATED hides the button completely.
        await tester.tap(find.text(AppStrings.tr.playerTabRelated));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));
        expect(find.byKey(const Key('lyrics_translate_trigger')), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await app.dispose();
          await db.close();
        });
      }
    },
  );

  testWidgets(
    'Button stays hidden on same-language Turkish lyrics and handles translation error gracefully',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;

      // Same-language Turkish lyrics with Turkish app locale -> hidden.
      final trDoc = LyricsDocument(
        videoId: 'tr_native_01',
        source: LyricsSource.lrclib,
        synced: true,
        lines: const [
          LyricLine(timestampMs: 0, text: 'Bu gece gözlerin yine uzaklarda'),
          LyricLine(
            timestampMs: 5000,
            text: 'Kalbimde bir sızı sensiz yapamıyorum',
          ),
        ],
        rawLrc:
            '[00:00.00]Bu gece gözlerin yine uzaklarda\n'
            '[00:05.00]Kalbimde bir sızı sensiz yapamıyorum',
      );

      final nativeHarness = await tester.runAsync(
        () => createHarness(
          videoId: 'tr_native_01',
          lyricsDoc: trDoc,
          locale: 'tr',
        ),
      );
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(nativeHarness!.app.palette.palette),
            home: Scaffold(
              body: NowPlayingScreen(
                appState: nativeHarness.app,
                strings: AppStrings.tr,
                initialTab: NowPlayingTab.lyrics,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(find.byKey(const Key('lyrics_translate_trigger')), findsNothing);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await nativeHarness!.app.dispose();
          await nativeHarness.db.close();
        });
      }

      // Error fallback on offline/429 reverts to Original and renders inline notice.
      final errorHarness = await tester.runAsync(
        () => createHarness(
          videoId: 'jp_err_01',
          lyricsDoc: sampleJapaneseSyncedDoc('jp_err_01'),
          locale: 'tr',
          failTranslate: true,
        ),
      );
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(errorHarness!.app.palette.palette),
            home: Scaffold(
              body: NowPlayingScreen(
                appState: errorHarness.app,
                strings: AppStrings.tr,
                initialTab: NowPlayingTab.lyrics,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));

        await tester.tap(find.byKey(const Key('lyrics_translate_trigger')));
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('lyrics_translate_option_translated')),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));

        expect(
          errorHarness.app.lyricsTranslation.snapshot.mode,
          LyricsTranslationMode.original,
        );
        expect(
          find.byKey(const Key('lyrics_translate_error_notice')),
          findsOneWidget,
        );
        expect(
          find.text(AppStrings.tr.lyricsTranslationUnavailable),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await errorHarness!.app.dispose();
          await errorHarness.db.close();
        });
      }
    },
  );

  testWidgets(
    'Shows loading indicator while translating and renders plain (unsynced) lyrics in Both and Translated modes',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;

      final gate = Completer<void>();
      final plainDoc = LyricsDocument(
        videoId: 'jp_plain_01',
        source: LyricsSource.innertube,
        synced: false,
        plainLyrics: '冷たく暗い 光を湛えた眼\n\n嘘つきのヴェールは 剥ぎ取れない',
      );
      final harness = await tester.runAsync(
        () => createHarness(
          videoId: 'jp_plain_01',
          lyricsDoc: plainDoc,
          locale: 'tr',
          translateGate: gate,
          translatedLines: const [
            'Soğuk ve karanlık, ışıkla dolu gözler',
            'Yalancının peçesi sökülüp atılamaz',
          ],
        ),
      );
      final app = harness!.app;
      final db = harness.db;

      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: NowPlayingScreen(
                appState: app,
                strings: AppStrings.tr,
                initialTab: NowPlayingTab.lyrics,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));

        // Select Both -> while request is gated, subtle 14px loading spinner replaces icon.
        await tester.tap(find.byKey(const Key('lyrics_translate_trigger')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('lyrics_translate_option_both')));
        await tester.pump();
        expect(
          find.byKey(const Key('lyrics_translate_loading')),
          findsOneWidget,
        );

        // Complete translation -> spinner disappears and bilingual plain lines render.
        gate.complete();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));

        expect(find.byKey(const Key('lyrics_translate_loading')), findsNothing);
        expect(
          tester.widget<Text>(find.byKey(const Key('plain_lyric_line_0'))).data,
          '冷たく暗い 光を湛えた眼',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('plain_lyric_translation_0')))
              .data,
          'Soğuk ve karanlık, ışıkla dolu gözler',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('plain_lyric_translation_2')))
              .data,
          'Yalancının peçesi sökülüp atılamaz',
        );

        // Switch to Translated -> primary plain lines render Turkish directly.
        await tester.tap(find.byKey(const Key('lyrics_translate_trigger')));
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('lyrics_translate_option_translated')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(
          tester.widget<Text>(find.byKey(const Key('plain_lyric_line_0'))).data,
          'Soğuk ve karanlık, ışıkla dolu gözler',
        );
        expect(
          find.byKey(const Key('plain_lyric_translation_0')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      } finally {
        if (!gate.isCompleted) gate.complete();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await app.dispose();
          await db.close();
        });
      }
    },
  );

  testWidgets(
    'Zero overflow across all 7 locales with expanded pill, open dropdown, and bilingual lyrics at 1440x900, 1024x768, and 390x844',
    (WidgetTester tester) async {
      final sizes = const [Size(1440, 900), Size(1024, 768), Size(390, 844)];

      final harness = await tester.runAsync(
        () => createHarness(
          videoId: 'jp_locale_matrix',
          lyricsDoc: sampleJapaneseSyncedDoc('jp_locale_matrix'),
          locale: 'en',
        ),
      );
      final app = harness!.app;
      final db = harness.db;

      try {
        for (final opt in AppStrings.supportedLocales) {
          final strings = AppStrings.ofCode(opt.code);
          await tester.runAsync(() async {
            await app.settings.setLocaleCode(opt.code);
            await app.lyricsTranslation.setMode(LyricsTranslationMode.both);
          });

          for (final size in sizes) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;

            await tester.pumpWidget(
              MaterialApp(
                theme: AppTheme.buildDarkTheme(app.palette.palette),
                home: Scaffold(
                  body: NowPlayingScreen(
                    key: ValueKey('${opt.code}_${size.width}'),
                    appState: app,
                    strings: strings,
                    initialTab: NowPlayingTab.lyrics,
                    onClose: () {},
                  ),
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 240));

            final trigger = find.byKey(const Key('lyrics_translate_trigger'));
            expect(trigger, findsOneWidget);

            // Open dropdown & verify zero overflow/exceptions on both desktop and compact top bar.
            await tester.tap(trigger);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 220));
            expect(
              find.byKey(const Key('lyrics_translate_dropdown')),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);

            // Close dropdown cleanly before switching size/locale.
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pump();
          }
        }
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await app.dispose();
          await db.close();
        });
      }
    },
  );
}
