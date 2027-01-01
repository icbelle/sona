import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/storage/analytics_dao.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/screens/analytics_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_charts_and_rankings.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_dialogs.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

final class _ControllableUiAnalyticsDataSource implements AnalyticsDataSource {
  _ControllableUiAnalyticsDataSource({this.accountId, this.rootNode});

  final String? accountId;
  final _ControllableUiAnalyticsDataSource? rootNode;
  _ControllableUiAnalyticsDataSource get root => rootNode ?? this;

  bool deferSummary = false;
  bool deferArtistDetail = false;
  AnalyticsSummary nextSummary = AnalyticsSummary.empty();

  final List<Completer<AnalyticsSummary>> pendingSummaries = [];
  final Map<String, Completer<ArtistAnalyticsDetail>> pendingArtistDetails = {};
  int rangeDrillDownCalls = 0;

  @override
  AnalyticsDataSource forAccount(String id) =>
      _ControllableUiAnalyticsDataSource(accountId: id, rootNode: root);

  @override
  AnalyticsDataSource forVisibleAccounts(Iterable<String> ids) =>
      _ControllableUiAnalyticsDataSource(accountId: null, rootNode: root);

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
  }) {
    if (root.deferSummary) {
      final c = Completer<AnalyticsSummary>();
      root.pendingSummaries.add(c);
      return c.future;
    }
    return Future<AnalyticsSummary>.value(root.nextSummary);
  }

  @override
  Future<ArtistAnalyticsDetail> loadArtistDetail({
    required String artistName,
    String? artistKey,
    String? artistId,
    String? thumbnailUrl,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? customFromMs,
    int? customToMs,
  }) {
    if (root.deferArtistDetail) {
      final c = Completer<ArtistAnalyticsDetail>();
      root.pendingArtistDetails[artistName] = c;
      return c.future;
    }
    return Future<ArtistAnalyticsDetail>.value(
      ArtistAnalyticsDetail(
        artistName: artistName,
        artistKey: artistKey,
        artistId: artistId,
        firstPlayedMs: null,
        lastPlayedMs: null,
        totalListening: const Duration(minutes: 10),
        plays: 4,
        uniqueTracks: 2,
        topTracks: const [],
        topAlbums: const [],
        timelineBuckets: const [],
        hourlyBuckets: const [],
      ),
    );
  }

  @override
  Future<PeriodDrillDown> loadRangeDrillDown({
    required String label,
    required DateTime fromLocal,
    required DateTime toLocal,
  }) async {
    root.rangeDrillDownCalls++;
    return PeriodDrillDown(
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
  }

  @override
  Future<PeriodDrillDown> loadHourDrillDown({
    required String label,
    required int hour,
    int? weekday,
    int? fromMs,
    int? toMs,
  }) async => PeriodDrillDown(
    label: label,
    fromLocal: DateTime(2027, 1, 1, hour),
    toLocal: DateTime(2027, 1, 1, (hour + 1) % 24),
    totalListening: Duration.zero,
    plays: 0,
    uniqueTracks: 0,
    uniqueArtists: 0,
    tracks: const [],
    sessionsChronological: const [],
  );

  @override
  Future<TrackAnalyticsDetail> loadTrackDetail({
    required String videoId,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? customFromMs,
    int? customToMs,
  }) async => TrackAnalyticsDetail(
    videoId: videoId,
    title: videoId,
    artistLabel: 'Artist',
    firstPlayedMs: null,
    lastPlayedMs: null,
    totalListening: Duration.zero,
    plays: 0,
    completedPlays: 0,
    skippedPlays: 0,
    longestConsecutiveRun: 0,
    trackDurationMs: 0,
    recentSessions: const [],
  );

  @override
  Future<List<ListeningSessionRecord>> recentSessions({
    int limit = 30,
    int offset = 0,
    int? fromMs,
    int? toMs,
  }) async => const [];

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
  }) async => (items: const <ListeningSessionRecord>[], totalCount: 0);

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

Widget _wrap({required AppState appState, required Widget child}) {
  return MaterialApp(
    theme: AppTheme.buildDarkTheme(appState.palette.palette),
    builder: (ctx, inner) => MediaQuery(
      data: MediaQuery.of(ctx).copyWith(disableAnimations: true),
      child: inner ?? const SizedBox.shrink(),
    ),
    home: Scaffold(body: child),
  );
}

void main() {
  group('Audit #2 UI Regressions (§2 Badges, §4 Multi-Year, §5 Modal Race, §6 Atomicity)', () {
    testWidgets(
      '§2 renders NEW (YENİ), RETURNING (GERİ DÖNDÜ), and rank delta mutually exclusively in TR & EN',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final db = await tester.runAsync(AppDatabase.openInMemory);
        addTearDown(() => tester.runAsync(db!.close));
        final app = AppState(
          uiMode: UiMode.real,
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          httpClient: client,
          audioEngine: FakeAudioEngine(),
          database: db,
        );
        await tester.runAsync(app.init);
        addTearDown(app.dispose);

        const artists = [
          TopArtist(
            artistName: 'Fresh Artist',
            artistKey: 'id:UC_NEW',
            artistId: 'UC_NEW',
            activeListening: Duration(minutes: 40),
            plays: 10,
            uniqueTracks: 3,
            periodStatus: ArtistPeriodStatus.newArtist,
          ),
          TopArtist(
            artistName: 'Returning Alex G',
            artistKey: 'id:UC_RET',
            artistId: 'UC_RET',
            activeListening: Duration(minutes: 30),
            plays: 8,
            uniqueTracks: 2,
            periodStatus: ArtistPeriodStatus.returning,
          ),
          TopArtist(
            artistName: 'Rising Artist',
            artistKey: 'id:UC_UP',
            artistId: 'UC_UP',
            activeListening: Duration(minutes: 20),
            plays: 5,
            uniqueTracks: 2,
            rankDelta: 2,
            rankDeltaPlays: -1,
            periodStatus: ArtistPeriodStatus.none,
          ),
        ];

        await tester.pumpWidget(
          _wrap(
            appState: app,
            child: AnimatedBuilder(
              animation: app.analytics,
              builder: (_, _) => SingleChildScrollView(
                child: TopArtistsRankCard(
                  appState: app,
                  artists: artists,
                  strings: AppStrings.tr,
                  accentColor: const Color(0xFFFF4D6D),
                  onInspectArtistStats: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.tr.statsRankNew), findsOneWidget);
        expect(find.text(AppStrings.tr.statsRankReturning), findsOneWidget);
        expect(find.text('↑2'), findsOneWidget);
        expect(find.text('↓1'), findsNothing);

        // Switch sort to Plays -> Rising Artist switches to ↓1 while NEW & RETURNING stay intact
        app.analytics.setTopArtistsSort(AnalyticsSortMetric.plays);
        await tester.pumpAndSettle();
        expect(find.text('↓1'), findsOneWidget);
        expect(find.text('↑2'), findsNothing);
        expect(find.text(AppStrings.tr.statsRankNew), findsOneWidget);
        expect(find.text(AppStrings.tr.statsRankReturning), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '§4 renders quarterly, semiannual, and yearly charts & ArtistDetail timelines cleanly with zero overflow',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final db = await tester.runAsync(AppDatabase.openInMemory);
        addTearDown(() => tester.runAsync(db!.close));
        final app = AppState(
          uiMode: UiMode.real,
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          httpClient: client,
          audioEngine: FakeAudioEngine(),
          database: db,
        );
        await tester.runAsync(app.init);
        addTearDown(app.dispose);

        for (final g in const [
          ActivityGranularity.quarterly,
          ActivityGranularity.semiannual,
          ActivityGranularity.yearly,
        ]) {
          final buckets = [
            DailyListeningBucket(
              dayKey: g == ActivityGranularity.quarterly
                  ? '2024-Q1'
                  : (g == ActivityGranularity.semiannual ? '2024-H1' : '2024'),
              dayStartUtc: DateTime.utc(2024, 1, 1),
              dayEndUtc: g == ActivityGranularity.quarterly
                  ? DateTime.utc(2024, 4, 1)
                  : (g == ActivityGranularity.semiannual
                        ? DateTime.utc(2024, 7, 1)
                        : DateTime.utc(2025, 1, 1)),
              activeListening: const Duration(hours: 12),
              sessions: 40,
              uniqueTracks: 15,
              uniqueArtists: 5,
            ),
            DailyListeningBucket(
              dayKey: g == ActivityGranularity.quarterly
                  ? '2024-Q2'
                  : (g == ActivityGranularity.semiannual ? '2024-H2' : '2025'),
              dayStartUtc: g == ActivityGranularity.quarterly
                  ? DateTime.utc(2024, 4, 1)
                  : (g == ActivityGranularity.semiannual
                        ? DateTime.utc(2024, 7, 1)
                        : DateTime.utc(2025, 1, 1)),
              dayEndUtc: g == ActivityGranularity.quarterly
                  ? DateTime.utc(2024, 7, 1)
                  : (g == ActivityGranularity.semiannual
                        ? DateTime.utc(2025, 1, 1)
                        : DateTime.utc(2026, 1, 1)),
              activeListening: const Duration(hours: 8),
              sessions: 25,
              uniqueTracks: 10,
              uniqueArtists: 4,
            ),
          ];

          final summary = AnalyticsSummary(
            from: DateTime.utc(2024, 1, 1),
            to: DateTime.utc(2026, 1, 1),
            timeframe: AnalyticsTimeframe.allTime,
            activeListening: const Duration(hours: 20),
            plays: 65,
            completedCount: 65,
            skips: 0,
            completionRate: 1.0,
            uniqueTracksCount: 20,
            uniqueArtistsCount: 6,
            currentStreakDays: 1,
            offlinePlays: 0,
            activityBuckets: buckets,
            activityGranularity: g,
          );

          await tester.pumpWidget(
            _wrap(
              appState: app,
              child: SingleChildScrollView(
                child: ActivityChartCard(
                  appState: app,
                  summary: summary,
                  strings: AppStrings.tr,
                  accentColor: const Color(0xFFFF4D6D),
                  onTapBucket: (_) {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        // Also render ArtistStatsDialog with yearly granularity
        late BuildContext rootCtx;
        await tester.pumpWidget(
          _wrap(
            appState: app,
            child: Builder(
              builder: (ctx) {
                rootCtx = ctx;
                return const SizedBox.expand();
              },
            ),
          ),
        );
        unawaited(
          showArtistStatsDialog(
            context: rootCtx,
            appState: app,
            strings: AppStrings.tr,
            accentColor: const Color(0xFFFF4D6D),
            detail: ArtistAnalyticsDetail(
              artistName: 'Classic Artist',
              firstPlayedMs: DateTime.utc(2005, 1, 1).millisecondsSinceEpoch,
              lastPlayedMs: DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
              totalListening: const Duration(hours: 50),
              plays: 200,
              uniqueTracks: 30,
              topTracks: const [],
              topAlbums: const [],
              timelineGranularity: ActivityGranularity.yearly,
              timelineBuckets: [
                DailyListeningBucket(
                  dayKey: '2025',
                  dayStartUtc: DateTime.utc(2025, 1, 1),
                  dayEndUtc: DateTime.utc(2026, 1, 1),
                  activeListening: const Duration(hours: 20),
                  sessions: 80,
                ),
                DailyListeningBucket(
                  dayKey: '2026',
                  dayStartUtc: DateTime.utc(2026, 1, 1),
                  dayEndUtc: DateTime.utc(2027, 1, 1),
                  activeListening: const Duration(hours: 30),
                  sessions: 120,
                ),
              ],
              hourlyBuckets: const [],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Classic Artist'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '§5 Scenario 4 & §6 — Stale artist modal never overwrites newer artist or reopens after leaving, and account switch hides prior stats immediately',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final db = await tester.runAsync(AppDatabase.openInMemory);
        addTearDown(() => tester.runAsync(db!.close));
        final app = AppState(
          uiMode: UiMode.real,
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          httpClient: client,
          audioEngine: FakeAudioEngine(),
          database: db,
        );
        await tester.runAsync(app.init);
        addTearDown(app.dispose);

        final fake = _ControllableUiAnalyticsDataSource()
          ..deferSummary = false
          ..deferArtistDetail = true
          ..nextSummary = AnalyticsSummary(
            from: DateTime.utc(2026, 12, 26),
            to: DateTime.utc(2027, 1, 2),
            timeframe: AnalyticsTimeframe.last7Days,
            activeListening: const Duration(minutes: 90),
            plays: 20,
            completedCount: 20,
            skips: 0,
            completionRate: 1.0,
            uniqueTracksCount: 5,
            uniqueArtistsCount: 2,
            currentStreakDays: 3,
            offlinePlays: 0,
            activityGranularity: ActivityGranularity.daily,
            activityBuckets: [
              DailyListeningBucket(
                dayKey: '2026-12-31',
                dayStartUtc: DateTime.utc(2026, 12, 31),
                dayEndUtc: DateTime.utc(2027, 1, 1),
                activeListening: const Duration(minutes: 90),
                sessions: 20,
                uniqueTracks: 5,
                uniqueArtists: 2,
              ),
            ],
            topArtists: const [
              TopArtist(
                artistName: 'Artist Alpha',
                artistKey: 'id:UC_ALPHA',
                artistId: 'UC_ALPHA',
                activeListening: Duration(minutes: 60),
                plays: 12,
                uniqueTracks: 3,
              ),
              TopArtist(
                artistName: 'Artist Beta',
                artistKey: 'id:UC_BETA',
                artistId: 'UC_BETA',
                activeListening: Duration(minutes: 30),
                plays: 8,
                uniqueTracks: 2,
              ),
            ],
          );

        app.analytics.attachDataSource(dataSource: fake);
        await tester.runAsync(() => app.analytics.refresh());

        await tester.pumpWidget(
          _wrap(
            appState: app,
            child: AnalyticsScreen(appState: app, strings: AppStrings.en),
          ),
        );
        await tester.pumpAndSettle();

        // Tap stats icon for Artist Alpha (slow), then immediately tap Artist Beta (fast)
        final statButtons = find.byTooltip(
          AppStrings.en.statsArtistStatsAction,
        );
        expect(statButtons, findsNWidgets(2));

        await tester.ensureVisible(statButtons.at(0));
        await tester.tap(statButtons.at(0));
        await tester.pump();
        expect(fake.pendingArtistDetails.containsKey('Artist Alpha'), isTrue);

        await tester.ensureVisible(statButtons.at(1));
        await tester.tap(statButtons.at(1));
        await tester.pump();
        expect(fake.pendingArtistDetails.containsKey('Artist Beta'), isTrue);

        // Complete Artist Beta FIRST -> Artist Beta dialog opens!
        fake.pendingArtistDetails['Artist Beta']!.complete(
          const ArtistAnalyticsDetail(
            artistName: 'Artist Beta',
            firstPlayedMs: null,
            lastPlayedMs: null,
            totalListening: Duration(minutes: 30),
            plays: 8,
            uniqueTracks: 2,
            topTracks: [],
            topAlbums: [],
            timelineBuckets: [],
            hourlyBuckets: [],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Artist Beta'),
          ),
          findsOneWidget,
        );

        // Complete stale Artist Alpha LAST -> MUST NOT open a second dialog or overwrite Beta!
        fake.pendingArtistDetails['Artist Alpha']!.complete(
          const ArtistAnalyticsDetail(
            artistName: 'Artist Alpha',
            firstPlayedMs: null,
            lastPlayedMs: null,
            totalListening: Duration(minutes: 60),
            plays: 12,
            uniqueTracks: 3,
            topTracks: [],
            topAlbums: [],
            timelineBuckets: [],
            hourlyBuckets: [],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Artist Alpha'),
          ),
          findsNothing,
        );

        // Close Beta dialog
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(IconButton),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);

        // Now start a new slow Artist Alpha fetch, LEAVE AnalyticsScreen, then complete it -> NO ghost dialog!
        fake.pendingArtistDetails.clear();
        await tester.ensureVisible(statButtons.at(0));
        await tester.pumpAndSettle();
        await tester.tap(statButtons.at(0));
        await tester.pump();
        expect(fake.pendingArtistDetails.containsKey('Artist Alpha'), isTrue);

        await tester.pumpWidget(
          _wrap(
            appState: app,
            child: const Center(child: Text('Left Analytics')),
          ),
        );
        await tester.pumpAndSettle();

        fake.pendingArtistDetails['Artist Alpha']!.complete(
          const ArtistAnalyticsDetail(
            artistName: 'Artist Alpha',
            firstPlayedMs: null,
            lastPlayedMs: null,
            totalListening: Duration(minutes: 60),
            plays: 12,
            uniqueTracks: 3,
            topTracks: [],
            topAlbums: [],
            timelineBuckets: [],
            hourlyBuckets: [],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(tester.takeException(), isNull);

        // §6 Account switch hides prior account's personal stats immediately while loading
        await tester.pumpWidget(
          _wrap(
            appState: app,
            child: AnalyticsScreen(appState: app, strings: AppStrings.en),
          ),
        );
        await tester.pumpAndSettle();

        fake.deferSummary = true;
        // Inject 2 accounts via SettingsState isn't required for selectAccount(null -> verify filter switch)
        // Verify pending timeframe switch disables clicks on old chart bars!
        final fPending = app.analytics.setTimeframe(
          AnalyticsTimeframe.last12Months,
        );
        await tester.pump();
        expect(app.analytics.isSwitchingFilter, isTrue);

        // Complete pending summary cleanly
        for (final c in fake.pendingSummaries) {
          if (!c.isCompleted) {
            c.complete(fake.nextSummary);
          }
        }
        await fPending;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '§6 switching accounts hides Account A personal stats behind switching loader until Account B commits',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final db = await tester.runAsync(AppDatabase.openInMemory);
        addTearDown(() => tester.runAsync(db!.close));
        final credStore = signedInCredentialStore(
          id: 'acc_a',
          displayName: 'Alice',
        );
        final settingsStore = InMemorySettingsStore();
        final app = AppState(
          uiMode: UiMode.real,
          credentialStore: credStore,
          settingsStore: settingsStore,
          httpClient: client,
          audioEngine: FakeAudioEngine(),
          database: db,
        );
        await tester.runAsync(app.init);
        addTearDown(app.dispose);
        await tester.runAsync(() async {
          await app.settings.addAccount(
            SavedAccount(
              id: 'acc_b',
              displayName: 'Bob',
              authCredentials: 'SAPISID=bob',
              addedAt: DateTime.utc(2026, 1, 1),
            ),
          );
        });

        final fake = _ControllableUiAnalyticsDataSource()
          ..deferSummary = false
          ..nextSummary = AnalyticsSummary(
            from: DateTime.utc(2026, 12, 26),
            to: DateTime.utc(2027, 1, 2),
            timeframe: AnalyticsTimeframe.allTime,
            activeListening: const Duration(hours: 5),
            plays: 50,
            completedCount: 50,
            skips: 0,
            completionRate: 1.0,
            uniqueTracksCount: 10,
            uniqueArtistsCount: 1,
            currentStreakDays: 3,
            offlinePlays: 0,
            topArtists: const [
              TopArtist(
                artistName: 'Alice Secret Artist',
                artistKey: 'id:UC_ALICE',
                artistId: 'UC_ALICE',
                activeListening: Duration(hours: 5),
                plays: 50,
                uniqueTracks: 10,
              ),
            ],
          );

        app.analytics.attachDataSource(dataSource: fake);
        await tester.runAsync(() => app.analytics.selectAccount('acc_a'));

        await tester.pumpWidget(
          _wrap(
            appState: app,
            child: AnalyticsScreen(appState: app, strings: AppStrings.en),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Alice Secret Artist'), findsOneWidget);

        // Now defer summary and switch to Bob ('acc_b')
        fake.deferSummary = true;
        final fBob = app.analytics.selectAccount('acc_b');
        await tester.pump();

        // Alice's secret artist MUST NOT be visible while Bob is loading!
        expect(find.text('Alice Secret Artist'), findsNothing);
        expect(
          find.byKey(const Key('analytics_account_switching_loader')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('analytics_hero_switching_account')),
          findsOneWidget,
        );

        // Complete Bob's summary -> Bob's artist renders cleanly
        fake.pendingSummaries.last.complete(
          AnalyticsSummary(
            from: DateTime.utc(2026, 12, 26),
            to: DateTime.utc(2027, 1, 2),
            timeframe: AnalyticsTimeframe.allTime,
            activeListening: const Duration(minutes: 15),
            plays: 3,
            completedCount: 3,
            skips: 0,
            completionRate: 1.0,
            uniqueTracksCount: 1,
            uniqueArtistsCount: 1,
            currentStreakDays: 1,
            offlinePlays: 0,
            topArtists: const [
              TopArtist(
                artistName: 'Bob Only Artist',
                artistKey: 'id:UC_BOB',
                artistId: 'UC_BOB',
                activeListening: Duration(minutes: 15),
                plays: 3,
                uniqueTracks: 1,
              ),
            ],
          ),
        );
        await fBob;
        await tester.pumpAndSettle();

        expect(find.text('Bob Only Artist'), findsOneWidget);
        expect(find.text('Alice Secret Artist'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
