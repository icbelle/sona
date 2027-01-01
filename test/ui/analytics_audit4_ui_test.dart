import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/storage/analytics_dao.dart';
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

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

Future<({AppState app, AppDatabase db, FakeAudioEngine engine})> _createApp({
  required http.Client client,
  AnalyticsDataSource? analyticsDataSource,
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
  if (analyticsDataSource != null) {
    app.analytics.attachDatabase(
      database: db,
      analyticsDao: analyticsDataSource,
      trackDao: TrackDao(db),
    );
  }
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
  bool offline = false,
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
      deviceId: 'dev_audit4',
      videoId: videoId,
      title: title,
      artistLabel: artist,
      startedAtMs: startMs,
      endedAtMs: startMs + activeMs,
      activeMs: activeMs,
      trackDurationMs: activeMs,
      outcome: outcome,
      offline: offline,
      source: AnalyticsSource.home,
      appVersion: '1.5.1',
      createdAtMs: startMs,
      updatedAtMs: startMs + activeMs,
    ),
  );
}

Widget _wrapShell({
  required AppState appState,
  required Widget child,
  double sidebarWidth = 0,
  double queueWidth = 0,
}) {
  return MaterialApp(
    theme: AppTheme.buildDarkTheme(appState.palette.palette),
    builder: (ctx, inner) => MediaQuery(
      data: MediaQuery.of(ctx).copyWith(disableAnimations: true),
      child: inner!,
    ),
    home: Scaffold(
      backgroundColor: AppColors.bg,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sidebarWidth > 0)
            SizedBox(
              width: sidebarWidth,
              child: const ColoredBox(color: AppColors.panel),
            ),
          Expanded(child: child),
          if (queueWidth > 0)
            SizedBox(
              width: queueWidth,
              child: const ColoredBox(color: AppColors.panel),
            ),
        ],
      ),
    ),
  );
}

final class _ControllableSessionsDataSource implements AnalyticsDataSource {
  _ControllableSessionsDataSource({
    required this.summary,
    this.accountId,
    this.rootNode,
  });

  final AnalyticsSummary summary;
  final String? accountId;
  final _ControllableSessionsDataSource? rootNode;
  _ControllableSessionsDataSource get root => rootNode ?? this;

  Completer<({List<ListeningSessionRecord> items, int totalCount})>?
  pendingPageCompleter;
  bool failNextPage = false;
  int pageCalls = 0;
  List<ListeningSessionRecord> defaultItems = const [];

  @override
  AnalyticsDataSource forAccount(String id) => _ControllableSessionsDataSource(
    summary: summary,
    accountId: id,
    rootNode: root,
  );

  @override
  AnalyticsDataSource forVisibleAccounts(Iterable<String> ids) =>
      _ControllableSessionsDataSource(
        summary: summary,
        accountId: null,
        rootNode: root,
      );

  @override
  Future<List<EnrichedPlayEvent>> loadAllEnrichedEvents() async => const [];

  @override
  Future<AnalyticsSummary> loadSummary({
    int? fromMs,
    int? toMs,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? topLimit,
    int dailyDays = 14,
    int recentLimit = 30,
    DateTime? now,
  }) async => root.summary;

  @override
  Future<PeriodDrillDown> loadRangeDrillDown({
    required String label,
    required DateTime fromLocal,
    required DateTime toLocal,
  }) async => PeriodDrillDown(
    label: label,
    fromLocal: fromLocal,
    toLocal: toLocal,
    totalListening: Duration.zero,
    plays: 0,
    uniqueTracks: 0,
    uniqueArtists: 0,
    tracks: const [],
    sessionsChronological: const [],
  );

  @override
  Future<PeriodDrillDown> loadHourDrillDown({
    required String label,
    required int hour,
    int? weekday,
    int? fromMs,
    int? toMs,
  }) async => PeriodDrillDown(
    label: label,
    fromLocal: DateTime(2027, 1, 1),
    toLocal: DateTime(2027, 1, 2),
    totalListening: Duration.zero,
    plays: 0,
    uniqueTracks: 0,
    uniqueArtists: 0,
    tracks: const [],
    sessionsChronological: const [],
  );

  @override
  Future<ArtistAnalyticsDetail> loadArtistDetail({
    required String artistName,
    String? artistKey,
    String? artistId,
    String? thumbnailUrl,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? customFromMs,
    int? customToMs,
  }) async => ArtistAnalyticsDetail(
    artistKey: artistKey ?? 'name:${artistName.toLowerCase()}',
    artistName: artistName,
    artistId: artistId,
    firstPlayedMs: null,
    lastPlayedMs: null,
    totalListening: const Duration(minutes: 10),
    plays: 5,
    uniqueTracks: 2,
    topTracks: const [],
    topAlbums: const [],
    timelineBuckets: const [],
    hourlyBuckets: const [],
  );

  @override
  Future<TrackAnalyticsDetail> loadTrackDetail({
    required String videoId,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? customFromMs,
    int? customToMs,
  }) async => TrackAnalyticsDetail(
    videoId: videoId,
    title: 'Track',
    artistLabel: 'Artist',
    firstPlayedMs: null,
    lastPlayedMs: null,
    totalListening: const Duration(minutes: 3),
    plays: 1,
    completedPlays: 1,
    skippedPlays: 0,
    longestConsecutiveRun: 1,
    trackDurationMs: 180000,
    recentSessions: const [],
  );

  @override
  Future<List<ListeningSessionRecord>> recentSessions({
    int limit = 30,
    int offset = 0,
    int? fromMs,
    int? toMs,
  }) async => root.defaultItems;

  @override
  Future<({List<ListeningSessionRecord> items, int totalCount})>
  filteredSessionsPage({
    required int limit,
    required int offset,
    int? fromMs,
    int? toMs,
    SessionOutcomeFilter outcomeFilter = SessionOutcomeFilter.all,
    SessionPlaybackOriginFilter originFilter = SessionPlaybackOriginFilter.all,
    String searchQuery = '',
  }) async {
    root.pageCalls++;
    if (root.failNextPage) {
      root.failNextPage = false;
      throw StateError('Simulated SQLite sessions page error');
    }
    final pending = root.pendingPageCompleter;
    if (pending != null) {
      root.pendingPageCompleter = null;
      return pending.future;
    }
    return (items: root.defaultItems, totalCount: root.defaultItems.length);
  }

  @override
  Future<int> reassignAccountId({
    required String fromAccountId,
    required String toAccountId,
  }) async => 0;

  @override
  Future<int> reassignOrphanedAccountsTo({
    required String targetAccountId,
    required Set<String> protectedAccountIds,
  }) async => 0;

  @override
  Future<void> clearAllData() async {}
}

void main() {
  group('Audit #4 §3 — Responsive Layout Across All Resolutions & Live Resize Frames', () {
    testWidgets(
      'renders cleanly with zero overflow across all 9 resolutions (1920x1080 -> 390x844) with expanded/collapsed sidebar and open/closed right queue, plus stepwise 1920->800->1920 sweep',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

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
          for (var i = 0; i < 15; i++) {
            await _seedSession(
              env!.db,
              id: 'resp_$i',
              videoId: 'v_resp_$i',
              title:
                  'Very Long Track Title That Must Never Stack Vertically Letter By Letter #$i',
              artist: 'Collaborative Artist Ensemble With Long Name $i',
              artistId: 'UC_RESP_$i',
              albumId: 'MPREb_RESP_$i',
              albumName: 'Extended Deluxe Edition Album Name Number $i',
              startedLocal: now.subtract(Duration(hours: i * 4 + 1)),
              activeMs: (180 + i * 10) * 1000,
            );
          }
          await env!.app.analytics.setTimeframe(AnalyticsTimeframe.allTime);
        });

        // 1. All 9 required resolutions with shell combinations
        final matrix = <({Size size, double sidebar, double queue})>[
          (size: const Size(1920, 1080), sidebar: 240, queue: 340),
          (size: const Size(1920, 1080), sidebar: 72, queue: 0),
          (size: const Size(1600, 900), sidebar: 240, queue: 340),
          (size: const Size(1440, 900), sidebar: 240, queue: 340),
          (size: const Size(1440, 900), sidebar: 72, queue: 0),
          (size: const Size(1366, 768), sidebar: 240, queue: 340),
          (size: const Size(1280, 720), sidebar: 240, queue: 340),
          (size: const Size(1280, 720), sidebar: 240, queue: 0),
          (size: const Size(1024, 768), sidebar: 240, queue: 340),
          (size: const Size(1024, 768), sidebar: 72, queue: 0),
          (size: const Size(900, 700), sidebar: 72, queue: 340),
          (size: const Size(800, 600), sidebar: 72, queue: 0),
          (size: const Size(390, 844), sidebar: 0, queue: 0),
        ];

        for (final cfg in matrix) {
          tester.view.physicalSize = cfg.size;
          await tester.pumpWidget(
            _wrapShell(
              appState: env!.app,
              sidebarWidth: cfg.sidebar,
              queueWidth: cfg.queue,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.tr),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason:
                'Overflow/exception at ${cfg.size} (sidebar=${cfg.sidebar}, queue=${cfg.queue})',
          );

          // Verify 1280x720 with sidebar(240)+queue(340) => center=700px (<900) stacks single column,
          // while 1280x720 with queue closed => center=1040px (>=900) lays out two columns side-by-side.
          if (cfg.size == const Size(1280, 720)) {
            final tracksRect = tester.getRect(find.byType(TopTracksRankCard));
            final artistsRect = tester.getRect(find.byType(TopArtistsRankCard));
            if (cfg.queue > 0) {
              expect(
                artistsRect.top,
                greaterThanOrEqualTo(tracksRect.bottom - 1),
                reason: '700px center pane must stack rankings vertically',
              );
            } else {
              expect(
                (artistsRect.top - tracksRect.top).abs(),
                lessThan(4),
                reason: '1040px center pane should place rankings side-by-side',
              );
            }
          }
        }

        // 2. Stepwise animated resize sweep 1920 -> 800 -> 1920 with queue open (340px) & collapsed sidebar (72px)
        final widths = <double>[
          for (double w = 1920; w >= 800; w -= 80) w,
          for (double w = 880; w <= 1920; w += 80) w,
        ];
        for (final w in widths) {
          tester.view.physicalSize = Size(w, 800);
          await tester.pumpWidget(
            _wrapShell(
              appState: env!.app,
              sidebarWidth: 72,
              queueWidth: w >= 960 ? 340 : 0,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.tr),
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Frame exception during resize sweep at width=$w',
          );
          // Verify TopTracksRankCard has readable width (never crushed to vertical letter stacking)
          final cardRect = tester.getRect(find.byType(TopTracksRankCard));
          expect(
            cardRect.width,
            greaterThanOrEqualTo(320),
            reason: 'TopTracksRankCard too narrow at width=$w',
          );
        }
      },
    );
  });

  group('Audit #4 §4 — Virtualized Full-List Modals (0, 1, 10, 241, 1000, 10000 records)', () {
    testWidgets(
      'caps main card at 10 items, handles 0/1/10/241/1000/10000 tracks with virtualization, continuous scroll, global search ranks, 3/4/5-digit ranks, sort sync, and Escape/Close/main scroll preservation',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final env = await tester.runAsync(() => _createApp(client: client));
        expect(env, isNotNull);
        addTearDown(() async {
          env!.app.dispose();
          await env.db.close();
        });

        List<TopTrack> buildTracks(int count) => [
          for (var i = 0; i < count; i++)
            TopTrack(
              videoId: 'vt_$i',
              title:
                  'Track Long Title Entry #$i With Extra Extended Subtitle Information',
              artistLabel: 'Artist Ensemble Name $i',
              albumName: 'Album Collection $i',
              activeListening: Duration(seconds: (count - i) * 5 + 30),
              plays: i + 1, // reversed vs time so Plays sort visibly reorders!
            ),
        ];

        // Verify 0, 1, 10 counts cleanly render without Show All button
        for (final n in const [0, 1, 10]) {
          final list = buildTracks(n);
          await tester.pumpWidget(
            _wrapShell(
              appState: env!.app,
              child: SingleChildScrollView(
                child: TopTracksRankCard(
                  appState: env.app,
                  tracks: list,
                  strings: AppStrings.tr,
                  accentColor: const Color(0xFFFF4D6D),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('analytics_top_tracks_show_all')),
            findsNothing,
          );
          expect(tester.takeException(), isNull);
        }

        // Verify 241, 1,000, and 10,000 records
        for (final count in const [241, 1000, 10000]) {
          final tracks = buildTracks(count);
          final mainScrollCtrl = ScrollController();
          addTearDown(mainScrollCtrl.dispose);

          await tester.pumpWidget(
            _wrapShell(
              appState: env!.app,
              child: SingleChildScrollView(
                controller: mainScrollCtrl,
                child: Column(
                  children: [
                    const SizedBox(height: 500),
                    TopTracksRankCard(
                      appState: env.app,
                      tracks: tracks,
                      strings: AppStrings.tr,
                      accentColor: const Color(0xFFFF4D6D),
                    ),
                    const SizedBox(height: 600),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Scroll main page down before opening modal
          mainScrollCtrl.jumpTo(320);
          await tester.pumpAndSettle();

          // Main card strictly caps inline items to 10 (no item #11 inline)
          expect(find.textContaining('#10 '), findsNothing);
          expect(
            find.byKey(const Key('analytics_top_tracks_show_all')),
            findsOneWidget,
          );

          // Open virtualized full-list modal
          await tester.tap(
            find.byKey(const Key('analytics_top_tracks_show_all')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('analytics_full_tracks_dialog')),
            findsOneWidget,
          );

          // Verify virtualization: never builds all 241/1000/10000 rows eagerly
          final builtList = tester.widget<ListView>(
            find.byKey(const Key('analytics_full_tracks_list')),
          );
          expect(builtList.childrenDelegate, isA<SliverChildBuilderDelegate>());

          // Continuous scroll to the very last item (no 200 cap, no Show More button!)
          final listScrollable = tester.state<ScrollableState>(
            find.descendant(
              of: find.byKey(const Key('analytics_full_tracks_list')),
              matching: find.byType(Scrollable),
            ),
          );
          listScrollable.position.jumpTo(
            listScrollable.position.maxScrollExtent,
          );
          await tester.pumpAndSettle();
          final rankInList = find.descendant(
            of: find.byKey(const Key('analytics_full_tracks_list')),
            matching: find.text('$count'),
          );
          expect(rankInList, findsOneWidget);
          expect(tester.takeException(), isNull);

          // Search across all records preserves TRUE global rank (3, 4, or 5 digits!)
          await tester.enterText(
            find.byKey(const Key('analytics_full_tracks_search')),
            '#${count - 1}',
          );
          await tester.pumpAndSettle();
          expect(rankInList, findsOneWidget);
          expect(tester.takeException(), isNull);

          // Clear search and test Time -> Plays sort sync
          await tester.enterText(
            find.byKey(const Key('analytics_full_tracks_search')),
            '',
          );
          await tester.pumpAndSettle();
          if (count == 241) {
            // Tap "Oynatma" inside modal sort control
            await tester.tap(
              find.descendant(
                of: find.byKey(const Key('analytics_full_tracks_sort')),
                matching: find.text(AppStrings.tr.statsMetricPlays),
              ),
            );
            await tester.pumpAndSettle();
            expect(env.app.analytics.topTracksSort, AnalyticsSortMetric.plays);
            // Switch back to Time so subsequent loop iterations start cleanly
            await tester.tap(
              find.descendant(
                of: find.byKey(const Key('analytics_full_tracks_sort')),
                matching: find.text(AppStrings.tr.statsMetricTime),
              ),
            );
            await tester.pumpAndSettle();
            expect(env.app.analytics.topTracksSort, AnalyticsSortMetric.time);
          }

          // Close via Escape key on 241, Close button on 1000/10000
          if (count == 241) {
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          } else {
            await tester.tap(
              find.byKey(const Key('analytics_full_tracks_close')),
            );
          }
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('analytics_full_tracks_dialog')),
            findsNothing,
          );
          // Main screen scroll position strictly preserved!
          expect(mainScrollCtrl.offset, closeTo(320, 1.0));
        }
      },
    );

    testWidgets(
      'Top Artists & Top Albums full modals support 1,000+ entries, global search ranks, and Artist Detail return preserves search, sort, and scroll position',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final ds = _ControllableSessionsDataSource(
          summary: AnalyticsSummary.empty(
            timeframe: AnalyticsTimeframe.allTime,
          ),
        );
        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final env = await tester.runAsync(
          () => _createApp(client: client, analyticsDataSource: ds),
        );
        expect(env, isNotNull);
        addTearDown(() async {
          env!.app.dispose();
          await env.db.close();
        });

        final artists1000 = [
          for (var i = 0; i < 1000; i++)
            TopArtist(
              artistKey: 'id:UC_ART_$i',
              artistId: 'UC_ART_$i',
              artistName: 'Artist Number #$i Ensemble',
              activeListening: Duration(seconds: (1000 - i) * 10),
              plays: i + 1,
              uniqueTracks: 5,
            ),
        ];
        final albums241 = [
          for (var i = 0; i < 241; i++)
            TopAlbum(
              albumKey: 'id:MPREb_$i',
              albumId: 'MPREb_$i',
              albumName: 'Very Long Album Title Number #$i Deluxe Edition',
              artistName: 'Album Artist $i',
              activeListening: Duration(seconds: (241 - i) * 15),
              plays: i + 1,
              uniqueTracksPlayed: 8,
            ),
        ];

        await tester.pumpWidget(
          _wrapShell(
            appState: env!.app,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Builder(
                    builder: (ctx) => TopArtistsRankCard(
                      appState: env.app,
                      artists: artists1000,
                      strings: AppStrings.tr,
                      accentColor: const Color(0xFFFF4D6D),
                      onInspectArtistStats: (a) => unawaited(
                        showArtistStatsDialog(
                          context: ctx,
                          appState: env.app,
                          strings: AppStrings.tr,
                          accentColor: const Color(0xFFFF4D6D),
                          detail: ArtistAnalyticsDetail(
                            artistKey: a.artistKey,
                            artistId: a.artistId,
                            artistName: a.artistName,
                            firstPlayedMs: null,
                            lastPlayedMs: null,
                            totalListening: a.activeListening,
                            plays: a.plays,
                            uniqueTracks: a.uniqueTracks,
                            topTracks: const [],
                            topAlbums: const [],
                            timelineBuckets: const [],
                            hourlyBuckets: const [],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TopAlbumsShelfCard(
                    appState: env.app,
                    albums: albums241,
                    strings: AppStrings.tr,
                    accentColor: const Color(0xFFFF4D6D),
                    onOpenAlbum: (_) {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Top Artists full modal
        await tester.tap(
          find.byKey(const Key('analytics_top_artists_show_all')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('analytics_full_artists_dialog')),
          findsOneWidget,
        );

        // Switch sort to Plays and enter search matching multiple artists so list scrolls
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('analytics_full_artists_sort')),
            matching: find.text(AppStrings.tr.statsMetricPlays),
          ),
        );
        await tester.pumpAndSettle();
        expect(env.app.analytics.topArtistsSort, AnalyticsSortMetric.plays);

        await tester.enterText(
          find.byKey(const Key('analytics_full_artists_search')),
          '#99',
        );
        await tester.pumpAndSettle();

        final artistScrollable = tester.state<ScrollableState>(
          find.descendant(
            of: find.byKey(const Key('analytics_full_artists_list')),
            matching: find.byType(Scrollable),
          ),
        );
        if (artistScrollable.position.maxScrollExtent > 40) {
          artistScrollable.position.jumpTo(40);
          await tester.pumpAndSettle();
        }
        final savedScrollOffset = artistScrollable.position.pixels;

        // Tap first visible artist's stats button INSIDE the full modal -> opens Artist Detail dialog on top!
        await tester.tap(
          find
              .descendant(
                of: find.byKey(const Key('analytics_full_artists_dialog')),
                matching: find.byTooltip(AppStrings.tr.statsArtistStatsAction),
              )
              .first,
        );
        await tester.pumpAndSettle();

        // Close Artist Detail dialog via Escape -> returns to Full Artists modal with state intact!
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('analytics_full_artists_dialog')),
          findsOneWidget,
        );
        expect(env.app.analytics.topArtistsSort, AnalyticsSortMetric.plays);
        final searchField = tester.widget<TextField>(
          find.descendant(
            of: find.byKey(const Key('analytics_full_artists_search')),
            matching: find.byType(TextField),
          ),
        );
        expect(searchField.controller?.text, '#99');
        expect(
          artistScrollable.position.pixels,
          closeTo(savedScrollOffset, 1.0),
        );

        // Close Top Artists modal
        await tester.tap(find.byKey(const Key('analytics_full_artists_close')));
        await tester.pumpAndSettle();

        // 2. Open Top Albums full modal (241 albums in responsive GridView.builder)
        await tester.tap(
          find.byKey(const Key('analytics_top_albums_show_all')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('analytics_full_albums_dialog')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('analytics_full_albums_search')),
          '#240',
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Very Long Album Title Number #240 Deluxe Edition'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('analytics_full_albums_close')));
        await tester.pumpAndSettle();
      },
    );
  });

  group(
    'Audit #4 §5 — Recent Sessions Empty, Filtered, Loading & Error States',
    () {
      testWidgets(
        'distinguishes truly empty, search-only empty, filters-only empty, and search+filters empty; clear buttons only clear targeted session filters, reset page to 0, preserve timeframe/account, and hide pagination on 0 results',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final client = MockClient((_) async => http.Response('{}', 200));
          addTearDown(client.close);
          final env = await tester.runAsync(() => _createApp(client: client));
          expect(env, isNotNull);
          addTearDown(() async {
            env!.app.dispose();
            await env.db.close();
          });

          // Case 1: Truly empty history
          await tester.runAsync(
            () =>
                env!.app.analytics.setTimeframe(AnalyticsTimeframe.last30Days),
          );
          await tester.pumpWidget(
            _wrapShell(
              appState: env!.app,
              child: SingleChildScrollView(
                child: ListenableBuilder(
                  listenable: env.app.analytics,
                  builder: (_, _) => RecentSessionsFilterCard(
                    appState: env.app,
                    strings: AppStrings.tr,
                    accentColor: const Color(0xFFFF4D6D),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('recent_sessions_empty_timeframe')),
            findsOneWidget,
          );
          expect(find.text(AppStrings.tr.noSessionsYet), findsOneWidget);
          expect(
            find.byKey(const Key('recent_sessions_pagination_bar')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('recent_sessions_clear_search_btn')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('recent_sessions_clear_filters_btn')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('recent_sessions_clear_all_btn')),
            findsNothing,
          );

          // Seed online completed sessions for "Louise"
          final now = DateTime.now();
          await tester.runAsync(() async {
            for (var i = 0; i < 15; i++) {
              await _seedSession(
                env.db,
                id: 'louise_$i',
                videoId: 'v_louise',
                title: 'Louise',
                artist: 'TV Girl',
                startedLocal: now.subtract(Duration(hours: i + 1)),
                activeMs: 195000,
                outcome: PlayEventOutcome.completed,
                offline: false,
              );
            }
            await env.app.analytics.refresh();
          });
          await tester.pumpAndSettle();
          expect(find.text('Louise'), findsWidgets);
          expect(
            find.byKey(const Key('recent_sessions_pagination_bar')),
            findsOneWidget,
          );

          // Case 2: Search-only 0 results
          await tester.runAsync(
            () =>
                env.app.analytics.setSessionSearchQuery('NonExistentTrackXYZ'),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('recent_sessions_empty_search')),
            findsOneWidget,
          );
          expect(find.text(AppStrings.tr.sessionsEmptySearch), findsOneWidget);
          expect(
            find.byKey(const Key('recent_sessions_pagination_bar')),
            findsNothing,
          );

          // Tap "Aramayı temizle" -> clears search ONLY, preserves last30Days timeframe, restores results
          await tester.tap(
            find.byKey(const Key('recent_sessions_clear_search_btn')),
          );
          await tester.pumpAndSettle();
          expect(env.app.analytics.sessionSearchQuery, isEmpty);
          expect(env.app.analytics.timeframe, AnalyticsTimeframe.last30Days);
          expect(env.app.analytics.recentSessionsPage, 0);
          expect(find.text('Louise'), findsWidgets);

          // Case 3: Filters-only 0 results (Completed + Offline when all plays are online)
          await tester.runAsync(() async {
            await env.app.analytics.setSessionOutcomeFilter(
              SessionOutcomeFilter.completed,
            );
            await env.app.analytics.setSessionOriginFilter(
              SessionPlaybackOriginFilter.offline,
            );
          });
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('recent_sessions_empty_filters')),
            findsOneWidget,
          );
          expect(find.text(AppStrings.tr.sessionsEmptyFilters), findsOneWidget);
          expect(
            find.byKey(const Key('recent_sessions_pagination_bar')),
            findsNothing,
          );

          await tester.tap(
            find.byKey(const Key('recent_sessions_clear_filters_btn')),
          );
          await tester.pumpAndSettle();
          expect(
            env.app.analytics.sessionOutcomeFilter,
            SessionOutcomeFilter.all,
          );
          expect(
            env.app.analytics.sessionOriginFilter,
            SessionPlaybackOriginFilter.all,
          );
          expect(env.app.analytics.timeframe, AnalyticsTimeframe.last30Days);
          expect(find.text('Louise'), findsWidgets);

          // Case 4: Exact QA scenario — Search ("Louise") + Completed + Offline -> 0 results
          await tester.runAsync(() async {
            await env.app.analytics.setSessionSearchQuery('Louise');
            await env.app.analytics.setSessionOutcomeFilter(
              SessionOutcomeFilter.completed,
            );
            await env.app.analytics.setSessionOriginFilter(
              SessionPlaybackOriginFilter.offline,
            );
          });
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('recent_sessions_empty_search_and_filters')),
            findsOneWidget,
          );
          expect(
            find.text(AppStrings.tr.sessionsEmptySearchAndFilters),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('recent_sessions_pagination_bar')),
            findsNothing,
          );

          await tester.tap(
            find.byKey(const Key('recent_sessions_clear_all_btn')),
          );
          await tester.pumpAndSettle();
          expect(env.app.analytics.sessionSearchQuery, isEmpty);
          expect(
            env.app.analytics.sessionOutcomeFilter,
            SessionOutcomeFilter.all,
          );
          expect(
            env.app.analytics.sessionOriginFilter,
            SessionPlaybackOriginFilter.all,
          );
          expect(env.app.analytics.timeframe, AnalyticsTimeframe.last30Days);
          expect(env.app.analytics.recentSessionsPage, 0);
          expect(find.text('Louise'), findsWidgets);
        },
      );

      testWidgets(
        'delayed search responses show loading (never flash false empty state) and session query errors show error + Retry (never false empty state)',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
          final sampleSession = ListeningSessionRecord(
            id: 's_1',
            deviceId: 'dev_1',
            videoId: 'v_1',
            title: 'Louise',
            artistLabel: 'TV Girl',
            startedAtMs: nowMs - 60000,
            endedAtMs: nowMs,
            activeMs: 60000,
            trackDurationMs: 180000,
            outcome: PlayEventOutcome.completed,
            offline: false,
            source: AnalyticsSource.home,
            appVersion: '1.5.1',
            createdAtMs: nowMs - 60000,
            updatedAtMs: nowMs,
          );

          final ds = _ControllableSessionsDataSource(
            summary: AnalyticsSummary.empty(
              timeframe: AnalyticsTimeframe.allTime,
            ),
          )..defaultItems = [sampleSession];

          final client = MockClient((_) async => http.Response('{}', 200));
          addTearDown(client.close);
          final env = await tester.runAsync(
            () => _createApp(client: client, analyticsDataSource: ds),
          );
          expect(env, isNotNull);
          addTearDown(() async {
            env!.app.dispose();
            await env.db.close();
          });

          await tester.runAsync(() => env!.app.analytics.refresh());

          await tester.pumpWidget(
            _wrapShell(
              appState: env!.app,
              child: SingleChildScrollView(
                child: ListenableBuilder(
                  listenable: env.app.analytics,
                  builder: (_, _) => RecentSessionsFilterCard(
                    appState: env.app,
                    strings: AppStrings.tr,
                    accentColor: const Color(0xFFFF4D6D),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Louise'), findsOneWidget);

          // 1. Delayed search response -> shows loading indicator, NEVER false empty state!
          final delayed =
              Completer<
                ({List<ListeningSessionRecord> items, int totalCount})
              >();
          ds.pendingPageCompleter = delayed;
          final searchFuture = env.app.analytics.setSessionSearchQuery(
            'Delayed',
          );
          await tester.pump();

          expect(
            find.byKey(const Key('recent_sessions_loading')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('recent_sessions_empty_search')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('recent_sessions_empty_timeframe')),
            findsNothing,
          );

          delayed.complete((
            items: const <ListeningSessionRecord>[],
            totalCount: 0,
          ));
          await tester.runAsync(() => searchFuture);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('recent_sessions_loading')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('recent_sessions_empty_search')),
            findsOneWidget,
          );

          // 2. Query error -> shows explicit error + Retry, NEVER false empty state!
          ds.failNextPage = true;
          await tester.runAsync(() => env.app.analytics.clearSessionSearch());
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('recent_sessions_error')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('recent_sessions_empty_timeframe')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('recent_sessions_empty_search')),
            findsNothing,
          );

          // Clicking Retry recovers cleanly!
          await tester.tap(
            find.byKey(const Key('recent_sessions_retry_button')),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('recent_sessions_error')), findsNothing);
          expect(find.text('Louise'), findsOneWidget);
        },
      );

      test('all 7 locales provide non-empty translations for all new Audit #4 strings', () {
        for (final opt in AppStrings.supportedLocales) {
          final s = AppStrings.ofCode(opt.code);
          expect(s.sessionsEmptySearch, isNotEmpty);
          expect(s.sessionsEmptyFilters, isNotEmpty);
          expect(s.sessionsEmptySearchAndFilters, isNotEmpty);
          expect(s.sessionsClearSearch, isNotEmpty);
          expect(s.sessionsClearFilters, isNotEmpty);
          expect(s.sessionsClearAllFilters, isNotEmpty);
          expect(s.sessionsLoadError, isNotEmpty);
          expect(s.statsSearchTracksHint, isNotEmpty);
          expect(s.statsSearchArtistsHint, isNotEmpty);
          expect(s.statsSearchAlbumsHint, isNotEmpty);
          expect(s.statsNoSearchMatches, isNotEmpty);
        }
      });
    },
  );
}
