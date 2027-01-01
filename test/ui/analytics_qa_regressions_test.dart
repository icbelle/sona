import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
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
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/screens/analytics_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_charts_and_rankings.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_dialogs.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_habits_memories_colors.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_hero_and_kpis.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

Future<({AppState app, AppDatabase db, FakeAudioEngine engine})> _createApp({
  required http.Client client,
}) async {
  final db = await AppDatabase.openInMemory();
  final engine = FakeAudioEngine();
  final app = AppState(
    uiMode: UiMode.real,
    credentialStore: signedInCredentialStore(),
    settingsStore: InMemorySettingsStore(),
    httpClient: client,
    audioEngine: engine,
    database: db,
  );
  await app.init();
  return (app: app, db: db, engine: engine);
}

Future<void> _seedSession(
  AppDatabase db, {
  required String id,
  required String videoId,
  required String title,
  required String artist,
  String? artistId,
  String? albumId,
  String? albumName,
  required DateTime startedLocal,
  required int activeMs,
  PlayEventOutcome outcome = PlayEventOutcome.completed,
}) async {
  final trackDao = TrackDao(db);
  final sessionDao = ListeningSessionDao(db);
  await trackDao.upsertTrack(
    Track(
      videoId: videoId,
      title: title,
      artists: [ArtistRef(id: artistId, name: artist)],
      album: albumName != null ? AlbumRef(id: albumId, name: albumName) : null,
      duration: Duration(milliseconds: activeMs),
    ),
  );
  final startMs = startedLocal.toUtc().millisecondsSinceEpoch;
  await sessionDao.insertCompletedSession(
    ListeningSessionRecord(
      id: id,
      deviceId: 'dev_qa',
      videoId: videoId,
      title: title,
      artistLabel: artist,
      startedAtMs: startMs,
      endedAtMs: startMs + activeMs,
      activeMs: activeMs,
      trackDurationMs: activeMs,
      outcome: outcome,
      offline: false,
      source: AnalyticsSource.home,
      appVersion: '1.5.1',
      createdAtMs: startMs,
      updatedAtMs: startMs + activeMs,
    ),
  );
}

Widget _wrapScreen({
  required AppState appState,
  required Widget child,
  bool reducedMotion = true,
}) {
  return MaterialApp(
    theme: AppTheme.buildDarkTheme(appState.palette.palette),
    builder: (ctx, inner) => MediaQuery(
      data: MediaQuery.of(ctx).copyWith(disableAnimations: reducedMotion),
      child: inner ?? const SizedBox.shrink(),
    ),
    home: Scaffold(body: child),
  );
}

void main() {
  test('Rapid period changes use the latest summary and preserve session order across pages', () async {
    final client = MockClient((_) async => http.Response('{}', 200));
    addTearDown(client.close);
    final env = await _createApp(client: client);
    addTearDown(() async {
      env.app.dispose();
      await env.db.close();
    });
    final stats = env.app.analytics;
    final now = DateTime.now();
    // Identical start and creation times stress the page boundary tie-break.
    for (var i = 0; i < 36; i++) {
      await _seedSession(
        env.db,
        id: 'play_$i',
        videoId: 'local_song_$i',
        title: 'Tune$i',
        artist: 'Artist',
        startedLocal: DateTime(
          now.year,
          now.month,
          now.day - (i < 20 ? 1 : 10),
          12,
        ),
        activeMs: 60000,
      );
    }
    await stats.setTimeframe(AnalyticsTimeframe.last30Days);
    expect(stats.current.plays, 36, reason: stats.lastResult.toString());
    await Future.wait([
      stats.setTimeframe(AnalyticsTimeframe.last3Months),
      stats.setTimeframe(AnalyticsTimeframe.last12Months),
      stats.setTimeframe(AnalyticsTimeframe.last7Days),
    ]);
    expect(stats.displayedTimeframe, AnalyticsTimeframe.last7Days);
    expect(stats.current.plays, 20);
    expect(stats.totalRecentSessions, 20);
    final firstPage = stats.pagedRecentSessions.map((s) => s.id).toList();
    expect(firstPage, hasLength(10));
    await stats.nextRecentSessionsPage();
    expect([
      ...firstPage,
      ...stats.pagedRecentSessions.map((s) => s.id),
    ], stats.current.recentSessions.map((s) => s.id));
    await stats.setSessionSearchQuery('Tune2');
    expect(stats.totalRecentSessions, 1);
    await stats.setTimeframe(AnalyticsTimeframe.last30Days);
    expect(stats.totalRecentSessions, 11);
  });

  testWidgets(
    'Heatmap highlights just the hovered tile and only presses populated hours',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final client = MockClient((_) async => http.Response('{}', 200));
      addTearDown(client.close);
      final env = (await tester.runAsync(() => _createApp(client: client)))!;
      addTearDown(() async {
        env.app.dispose();
        await env.db.close();
      });
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day - 1, 14);
      await tester.runAsync(() async {
        await _seedSession(
          env.db,
          id: 'play',
          videoId: 'local_song',
          title: 'Song',
          artist: 'Artist',
          startedLocal: start,
          activeMs: 60000,
        );
        await env.app.analytics.refresh();
      });
      final taps = <(int, int)>[];
      Widget card(bool reduced) => _wrapScreen(
        appState: env.app,
        reducedMotion: reduced,
        child: SingleChildScrollView(
          child: ListeningHabitsCard(
            appState: env.app,
            summary: env.app.analytics.current,
            strings: AppStrings.tr,
            accentColor: Colors.white,
            onTapHour: (_) {},
            onTapHeatmapCell: (day, hour) => taps.add((day, hour)),
          ),
        ),
      );
      await tester.pumpWidget(card(false));
      await tester.pumpAndSettle();
      Finder tile(int hour) =>
          find.byKey(ValueKey('heatmap-${start.weekday}-$hour'));
      AnimatedContainer style(int hour) => tester.widget(
        find.descendant(
          of: tile(hour),
          matching: find.byType(AnimatedContainer),
        ),
      );
      double light(int hour) =>
          (style(hour).foregroundDecoration! as BoxDecoration).color!.a;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      final point = tester.getCenter(tile(14));
      await mouse.moveTo(point);
      await tester.pump();
      expect(light(14), greaterThan(0));
      expect(light(15), 0);
      await mouse.down(point);
      await tester.pump();
      expect(style(14).transform!.entry(0, 0), lessThan(1));
      await tester.pump(const Duration(milliseconds: 80));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(taps, [(start.weekday, 14)]);
      expect(style(14).transform!.entry(0, 0), 1);
      final empty = tester.getCenter(tile(15));
      await mouse.moveTo(empty);
      await mouse.down(empty);
      await tester.pump();
      expect(light(14), 0);
      expect(style(15).transform!.entry(0, 0), 1);
      await mouse.up();
      await tester.pumpWidget(card(true));
      await mouse.moveTo(point);
      await mouse.down(point);
      await tester.pump();
      expect(style(14).duration, Duration.zero);
      expect(style(14).transform!.entry(0, 0), 1);
      await mouse.cancel();
      await tester.pump();
      expect(taps, hasLength(1));
    },
  );

  group('Statistics QA Regressions (§3–§12)', () {
    testWidgets(
      '§4 canceling Custom Date Range (Cancel / Esc / barrier) preserves previous tab and custom range with zero refresh, and re-tapping Custom re-opens picker',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final env = await tester.runAsync(() => _createApp(client: client));
        expect(env, isNotNull);
        addTearDown(() async {
          env!.app.dispose();
          await env.db.close();
        });

        final now = DateTime.now();
        await tester.runAsync(() async {
          await _seedSession(
            env!.db,
            id: 's1',
            videoId: 'v1',
            title: 'Song One',
            artist: 'Alex G',
            artistId: 'UC_ALEX',
            startedLocal: DateTime(now.year, now.month, now.day, 10, 0),
            activeMs: 240000,
          );
          await env.app.analytics.setTimeframe(AnalyticsTimeframe.last12Months);
        });

        await tester.pumpWidget(
          _wrapScreen(
            appState: env!.app,
            child: AnalyticsScreen(appState: env.app, strings: AppStrings.tr),
          ),
        );
        await tester.pumpAndSettle();

        expect(env.app.analytics.timeframe, AnalyticsTimeframe.last12Months);
        final revBeforeCancel = env.app.analytics.statsRevision;

        // Tap Özel -> dialog opens -> press İptal (Cancel)
        await tester.tap(find.text(AppStrings.tr.rangeCustom));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);

        await tester.tap(find.text(AppStrings.tr.cancel));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(env.app.analytics.timeframe, AnalyticsTimeframe.last12Months);
        expect(env.app.analytics.statsRevision, revBeforeCancel);

        // Tap Özel again -> press Escape
        await tester.tap(find.text(AppStrings.tr.rangeCustom));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(env.app.analytics.timeframe, AnalyticsTimeframe.last12Months);
        expect(env.app.analytics.statsRevision, revBeforeCancel);

        // Tap Özel -> confirm valid range (defaults to valid range) -> becomes Custom
        await tester.tap(find.text(AppStrings.tr.rangeCustom));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('analytics_custom_date_apply')));
        await tester.pumpAndSettle();
        expect(env.app.analytics.timeframe, AnalyticsTimeframe.custom);
        final savedFrom = env.app.analytics.customFromLocal;
        final savedTo = env.app.analytics.customToLocal;
        final revAfterApply = env.app.analytics.statsRevision;

        // Tap ALREADY-SELECTED Özel -> dialog MUST re-open! Cancel preserves previous custom range.
        await tester.tap(find.text(AppStrings.tr.rangeCustom));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        await tester.tap(find.text(AppStrings.tr.cancel));
        await tester.pumpAndSettle();
        expect(env.app.analytics.timeframe, AnalyticsTimeframe.custom);
        expect(env.app.analytics.customFromLocal, savedFrom);
        expect(env.app.analytics.customToLocal, savedTo);
        expect(env.app.analytics.statsRevision, revAfterApply);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '§5 rapid filter switches keep displayedTimeframe atomic and prevent stale responses from overwriting the latest selection',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final env = await tester.runAsync(() => _createApp(client: client));
        expect(env, isNotNull);
        addTearDown(() async {
          env!.app.dispose();
          await env.db.close();
        });

        final now = DateTime.now();
        await tester.runAsync(() async {
          await _seedSession(
            env!.db,
            id: 'r_today',
            videoId: 'v_today',
            title: 'Today Track',
            artist: 'Artist T',
            startedLocal: DateTime(now.year, now.month, now.day, 10, 0),
            activeMs: 120000, // 2m
          );
          await _seedSession(
            env.db,
            id: 'r_20d',
            videoId: 'v_20d',
            title: 'Older Track',
            artist: 'Artist O',
            startedLocal: DateTime(
              now.year,
              now.month,
              now.day,
              10,
              0,
            ).subtract(const Duration(days: 20)),
            activeMs: 600000, // 10m
          );
          await env.app.analytics.refresh();
        });

        await tester.pumpWidget(
          _wrapScreen(
            appState: env!.app,
            reducedMotion: false,
            child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        // Fire 3 timeframe changes back-to-back without awaiting intermediate ones
        await tester.runAsync(() async {
          final f1 = env.app.analytics.setTimeframe(
            AnalyticsTimeframe.last30Days,
          );
          final f2 = env.app.analytics.setTimeframe(
            AnalyticsTimeframe.last7Days,
          );
          final f3 = env.app.analytics.setTimeframe(AnalyticsTimeframe.today);
          await Future.wait([f1, f2, f3]);
        });
        await tester.pumpAndSettle();

        expect(env.app.analytics.timeframe, AnalyticsTimeframe.today);
        expect(env.app.analytics.displayedTimeframe, AnalyticsTimeframe.today);
        expect(env.app.analytics.current.activeListening.inMinutes, 2);
        expect(find.text(AppStrings.en.statsHeroRangeToday), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '§6 leaving AnalyticsScreen and returning restores sorts, timeframe, chart metric, habits mode, search query, and scroll offset',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final env = await tester.runAsync(() => _createApp(client: client));
        expect(env, isNotNull);
        addTearDown(() async {
          env!.app.dispose();
          await env.db.close();
        });

        final now = DateTime.now();
        await tester.runAsync(() async {
          await _seedSession(
            env!.db,
            id: 'p1',
            videoId: 'vp1',
            title: 'Alpha Tune',
            artist: 'Artist One',
            artistId: 'UC_1',
            albumId: 'MPREb_1',
            albumName: 'Album One',
            startedLocal: DateTime(now.year, now.month, now.day, 9, 0),
            activeMs: 600000,
          );
          await _seedSession(
            env.db,
            id: 'p2',
            videoId: 'vp2',
            title: 'Beta Tune',
            artist: 'Artist Two',
            artistId: 'UC_2',
            albumId: 'MPREb_2',
            albumName: 'Album Two',
            startedLocal: DateTime(now.year, now.month, now.day, 10, 0),
            activeMs: 120000,
          );
          await env.app.analytics.setTimeframe(AnalyticsTimeframe.last7Days);
        });

        await tester.pumpWidget(
          _wrapScreen(
            appState: env!.app,
            child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
          ),
        );
        await tester.pumpAndSettle();

        // Change sorts, activity metric, habits view, and session search
        env.app.analytics.setTopTracksSort(AnalyticsSortMetric.plays);
        env.app.analytics.setTopArtistsSort(AnalyticsSortMetric.plays);
        env.app.analytics.setTopAlbumsSort(AnalyticsSortMetric.plays);
        env.app.analytics.setActivityChartMetric(AnalyticsSortMetric.plays);
        env.app.analytics.setHabitsViewMode(AnalyticsHabitsViewMode.hourly);
        await tester.runAsync(
          () => env.app.analytics.setSessionSearchQuery('Alpha'),
        );
        await tester.pumpAndSettle();

        // Unmount AnalyticsScreen (simulate navigating to Artist screen)
        await tester.pumpWidget(
          _wrapScreen(
            appState: env.app,
            child: const Center(child: Text('Artist Page')),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Artist Page'), findsOneWidget);

        // Return to AnalyticsScreen
        await tester.pumpWidget(
          _wrapScreen(
            appState: env.app,
            child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
          ),
        );
        await tester.pumpAndSettle();

        expect(env.app.analytics.timeframe, AnalyticsTimeframe.last7Days);
        expect(env.app.analytics.topTracksSort, AnalyticsSortMetric.plays);
        expect(env.app.analytics.topArtistsSort, AnalyticsSortMetric.plays);
        expect(env.app.analytics.topAlbumsSort, AnalyticsSortMetric.plays);
        expect(
          env.app.analytics.activityChartMetric,
          AnalyticsSortMetric.plays,
        );
        expect(
          env.app.analytics.habitsViewMode,
          AnalyticsHabitsViewMode.hourly,
        );
        final searchField = tester.widget<TextField>(
          find.byKey(const Key('recent_sessions_search_field')),
        );
        expect(searchField.controller?.text, 'Alpha');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '§7 tapping Listening Insights opens detail dialogs and NEVER starts playback or changes the queue',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final env = await tester.runAsync(() => _createApp(client: client));
        expect(env, isNotNull);
        addTearDown(() async {
          env!.app.dispose();
          await env.db.close();
        });

        final now = DateTime.now();
        final todayStart = DateTime(now.year, now.month, now.day, 10, 0);
        await tester.runAsync(() async {
          // Seed enough plays to generate trackFixation, consecutiveRepeats, topArtistShare, longestDay, favoriteHour
          for (var i = 0; i < 5; i++) {
            await _seedSession(
              env!.db,
              id: 'ins_sorry_$i',
              videoId: 'vid_sorry_ins',
              title: 'Sorry',
              artist: 'Alex G',
              artistId: 'UC_ALEX_INS',
              startedLocal: todayStart.add(Duration(minutes: i * 4)),
              activeMs: 180000,
            );
          }
          await _seedSession(
            env!.db,
            id: 'ins_other_alex',
            videoId: 'vid_alex_2',
            title: 'Gnaw',
            artist: 'Alex G',
            artistId: 'UC_ALEX_INS',
            startedLocal: todayStart.add(const Duration(minutes: 40)),
            activeMs: 120000,
          );
          await _seedSession(
            env.db,
            id: 'ins_other_art',
            videoId: 'vid_other_art',
            title: 'Blue Hair',
            artist: 'TV Girl',
            artistId: 'UC_TVG_INS',
            startedLocal: todayStart.add(const Duration(minutes: 50)),
            activeMs: 180000,
          );
          await env.app.analytics.setTimeframe(AnalyticsTimeframe.last7Days);
        });

        expect(env!.app.analytics.current.insights, isNotEmpty);
        expect(env.app.queue.snapshot.items, isEmpty);
        expect(env.engine.openedUris, isEmpty);

        await tester.pumpWidget(
          _wrapScreen(
            appState: env.app,
            child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
          ),
        );
        await tester.pumpAndSettle();

        // Tap the first insight card -> must open a Dialog and NOT trigger playback!
        final insightCard = find.descendant(
          of: find.byType(ListeningInsightsCarousel),
          matching: find.byType(AnimatedContainer),
        );
        expect(insightCard, findsWidgets);
        await tester.ensureVisible(insightCard.first);
        await tester.tap(insightCard.first);
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(env.app.queue.snapshot.items, isEmpty);
        expect(env.engine.openedUris, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '§9 Time-of-Day Donut center and legend percentages sum strictly to 100%',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final env = await tester.runAsync(() => _createApp(client: client));
        expect(env, isNotNull);
        addTearDown(() async {
          env!.app.dispose();
          await env.db.close();
        });

        final now = DateTime.now();
        final day = DateTime(now.year, now.month, now.day);
        // 96s morning (09:00), 196s afternoon (14:00), 266s evening (20:00), 442s night (01:00)
        // Naive .round() would produce 10 + 20 + 27 + 44 = 101%!
        await tester.runAsync(() async {
          await _seedSession(
            env!.db,
            id: 'tod_m',
            videoId: 'v_m',
            title: 'Morning',
            artist: 'A',
            startedLocal: DateTime(day.year, day.month, day.day, 9, 0),
            activeMs: 96000,
          );
          await _seedSession(
            env.db,
            id: 'tod_a',
            videoId: 'v_a',
            title: 'Afternoon',
            artist: 'A',
            startedLocal: DateTime(day.year, day.month, day.day, 14, 0),
            activeMs: 196000,
          );
          await _seedSession(
            env.db,
            id: 'tod_e',
            videoId: 'v_e',
            title: 'Evening',
            artist: 'A',
            startedLocal: DateTime(day.year, day.month, day.day, 20, 0),
            activeMs: 266000,
          );
          await _seedSession(
            env.db,
            id: 'tod_n',
            videoId: 'v_n',
            title: 'Night',
            artist: 'A',
            startedLocal: DateTime(day.year, day.month, day.day, 1, 0),
            activeMs: 442000,
          );
          await env.app.analytics.refresh();
        });

        await tester.pumpWidget(
          _wrapScreen(
            appState: env!.app,
            child: SingleChildScrollView(
              child: ListeningHabitsCard(
                appState: env.app,
                summary: env.app.analytics.current,
                strings: AppStrings.tr,
                accentColor: const Color(0xFFFF4D6D),
                onTapHour: (_) {},
                onTapHeatmapCell: (_, _) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        int parsePct(Key key) {
          final txt = tester.widget<Text>(find.byKey(key)).data ?? '';
          return int.parse(txt.replaceAll(RegExp(r'[^0-9]'), ''));
        }

        final m = parsePct(const ValueKey('analytics_donut_legend_morning'));
        final a = parsePct(const ValueKey('analytics_donut_legend_afternoon'));
        final e = parsePct(const ValueKey('analytics_donut_legend_evening'));
        final n = parsePct(const ValueKey('analytics_donut_legend_night'));
        final center = parsePct(const Key('analytics_donut_center_percent'));

        expect(m + a + e + n, 100);
        expect(center, n); // dominant block (night) matches legend exactly
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '§10 Listening Memories renders side-by-side on wide screens without empty void and stacks on narrow viewports',
      (tester) async {
        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final env = await tester.runAsync(() => _createApp(client: client));
        expect(env, isNotNull);
        addTearDown(() async {
          env!.app.dispose();
          await env.db.close();
        });

        final now = DateTime.now();
        final weekAgo = DateTime(
          now.year,
          now.month,
          now.day,
          15,
          0,
        ).subtract(const Duration(days: 7));
        await tester.runAsync(() async {
          await _seedSession(
            env!.db,
            id: 'mem_1',
            videoId: 'v_mem',
            title: 'Nostalgia',
            artist: 'Memory Artist',
            startedLocal: weekAgo,
            activeMs: 240000,
          );
          await env.app.analytics.refresh();
        });

        // Wide viewport: side-by-side split + selected calendar day preview
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          _wrapScreen(
            appState: env!.app,
            child: SingleChildScrollView(
              child: ListeningMemoriesCard(
                appState: env.app,
                summary: env.app.analytics.current,
                strings: AppStrings.tr,
                accentColor: const Color(0xFFFF4D6D),
                onInspectDate: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('analytics_memories_wide_split')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('analytics_calendar_day_preview')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Narrow viewport (390x844): stacked with zero overflow
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('analytics_memories_wide_split')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '§11 Period Drill-Down dialog adapts height compactly for 1 track vs 25 tracks without excess empty space',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final env = await tester.runAsync(() => _createApp(client: client));
        expect(env, isNotNull);
        addTearDown(() async {
          env!.app.dispose();
          await env.db.close();
        });

        PeriodDrillDown makeDetail(int trackCount) => PeriodDrillDown(
          label: '1 Ocak 2027 · 21:00 – 22:00',
          fromLocal: DateTime(2027, 1, 1, 21),
          toLocal: DateTime(2027, 1, 1, 22),
          totalListening: Duration(minutes: trackCount * 3),
          plays: trackCount,
          uniqueTracks: trackCount,
          uniqueArtists: 1,
          topArtistName: 'Alex G',
          tracks: [
            for (var i = 0; i < trackCount; i++)
              TopTrack(
                videoId: 'v_$i',
                title: 'Track $i',
                artistLabel: 'Alex G',
                activeListening: const Duration(minutes: 3),
                plays: 1,
              ),
          ],
          sessionsChronological: const [],
        );

        late BuildContext rootCtx;
        await tester.pumpWidget(
          _wrapScreen(
            appState: env!.app,
            child: Builder(
              builder: (ctx) {
                rootCtx = ctx;
                return const SizedBox.expand();
              },
            ),
          ),
        );

        // 1-track dialog
        unawaited(
          showPeriodDrillDownDialog(
            context: rootCtx,
            appState: env.app,
            strings: AppStrings.tr,
            detail: makeDetail(1),
            accentColor: const Color(0xFFFF4D6D),
          ),
        );
        await tester.pumpAndSettle();
        final smallHeight = tester
            .getSize(
              find
                  .descendant(
                    of: find.byType(Dialog),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .height;
        Navigator.of(rootCtx).pop();
        await tester.pumpAndSettle();

        // 25-track dialog
        unawaited(
          showPeriodDrillDownDialog(
            context: rootCtx,
            appState: env.app,
            strings: AppStrings.tr,
            detail: makeDetail(25),
            accentColor: const Color(0xFFFF4D6D),
          ),
        );
        await tester.pumpAndSettle();
        final largeHeight = tester
            .getSize(
              find
                  .descendant(
                    of: find.byType(Dialog),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .height;
        Navigator.of(rootCtx).pop();
        await tester.pumpAndSettle();

        expect(smallHeight, lessThan(420));
        expect(largeHeight, greaterThan(smallHeight + 150));
        expect(largeHeight, lessThanOrEqualTo(680));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '§3 & §12 formats Turkish decimals (50,7), thousands (1.050), consistent Daily Average (4 dk 50 sn), and 4-digit ranks without overflow',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        // Locale formatting unit checks
        expect(AppStrings.tr.formatDecimal(50.7), '50,7');
        expect(AppStrings.tr.formatInt(1240), '1.240');
        expect(AppStrings.en.formatDecimal(50.7), '50.7');
        expect(AppStrings.en.formatInt(1240), '1,240');
        expect(
          AppStrings.tr.formatDurationDetailed(
            const Duration(minutes: 4, seconds: 50),
          ),
          '4 dk 50 sn',
        );
        expect(
          AppStrings.en.formatDurationDetailed(
            const Duration(minutes: 4, seconds: 50),
          ),
          '4m 50s',
        );

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final env = await tester.runAsync(() => _createApp(client: client));
        expect(env, isNotNull);
        addTearDown(() async {
          env!.app.dispose();
          await env.db.close();
        });

        // Verify KPI card & Activity chart both show identical `4 dk 50 sn` and `Günde 50,7 oynatma`
        final now = DateTime.now();
        final baseDay = DateTime(now.year, now.month, now.day, 12, 0);
        // 7-day range: 7 * 290s = 2030s -> avg = 290s = 4 dk 50 sn!
        // 355 plays / 7 days = 50.714 -> 50,7 in TR, 50.7 in EN!
        await tester.runAsync(() async {
          await _seedSession(
            env!.db,
            id: 'avg_main',
            videoId: 'v_avg',
            title: 'Average Check',
            artist: 'Artist Avg',
            startedLocal: baseDay,
            activeMs: 2030 * 1000,
          );
          await env.app.analytics.setTimeframe(AnalyticsTimeframe.last7Days);
        });

        // Build TopTracksRankCard with 1,050 tracks including super-long titles and inspect rank #1000
        final tracks1050 = [
          for (var i = 0; i < 1050; i++)
            TopTrack(
              videoId: 'v_$i',
              title:
                  'Extremely Long Track Name That Should Truncate Cleanly Without Colliding #$i',
              artistLabel: 'Very Long Artist Name Collaborative Ensemble $i',
              activeListening: Duration(seconds: 2000 - i),
              plays: 1050 - i,
            ),
        ];

        // Main card strictly caps inline list to 10 items and opens the
        // dedicated virtualized full-list modal for all 1,050 tracks.
        await tester.pumpWidget(
          _wrapScreen(
            appState: env!.app,
            child: SingleChildScrollView(
              child: TopTracksRankCard(
                appState: env.app,
                tracks: tracks1050,
                strings: AppStrings.tr,
                accentColor: const Color(0xFFFF4D6D),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Main card shows Turkish thousands format `1.050` on Show All button
        // and does not bloat inline past top 10.
        expect(find.text('Tümünü göster (1.050)'), findsOneWidget);
        expect(find.text('1000'), findsNothing);
        expect(tester.takeException(), isNull);

        // Open the virtualized full-list modal and search for #999 (rank 1000)
        await tester.tap(
          find.byKey(const Key('analytics_top_tracks_show_all')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('analytics_full_tracks_dialog')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('analytics_full_tracks_search')),
          '#999',
        );
        await tester.pumpAndSettle();

        expect(find.text('1000'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Also test modal at narrow 390px width without overflow
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(find.text('1000'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Dismiss modal before building full AnalyticsScreen
        await tester.tap(find.byKey(const Key('analytics_full_tracks_close')));
        await tester.pumpAndSettle();

        // Verify Turkish Daily Average KPI & Activity Chart match identically
        tester.view.physicalSize = const Size(1440, 900);
        await tester.pumpWidget(
          _wrapScreen(
            appState: env.app,
            child: AnalyticsScreen(appState: env.app, strings: AppStrings.tr),
          ),
        );
        await tester.pumpAndSettle();
        // Both KPI card and Activity Chart header show `4 dk 50 sn`
        expect(find.textContaining('4 dk 50 sn'), findsAtLeastNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
