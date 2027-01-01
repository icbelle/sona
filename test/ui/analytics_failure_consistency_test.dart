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
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/screens/analytics_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

final class _SummaryRequest {
  _SummaryRequest({
    required this.accountId,
    required this.timeframe,
    required this.fromMs,
    required this.toMs,
    required this.completer,
  });

  final String? accountId;
  final AnalyticsTimeframe timeframe;
  final int? fromMs;
  final int? toMs;
  final Completer<AnalyticsSummary> completer;
}

final class _ControllableFailureAnalyticsDataSource
    implements AnalyticsDataSource {
  _ControllableFailureAnalyticsDataSource({this.accountId, this.rootNode});

  final String? accountId;
  final _ControllableFailureAnalyticsDataSource? rootNode;
  _ControllableFailureAnalyticsDataSource get root => rootNode ?? this;

  bool deferSummary = true;
  AnalyticsSummary Function({
    required String? accountId,
    required AnalyticsTimeframe timeframe,
    required int? fromMs,
    required int? toMs,
  })?
  immediateResolver;

  final List<_SummaryRequest> summaryRequests = [];
  int artistDetailCalls = 0;
  int rangeDrillDownCalls = 0;
  int hourDrillDownCalls = 0;
  int trackDetailCalls = 0;

  @override
  AnalyticsDataSource forAccount(String id) =>
      _ControllableFailureAnalyticsDataSource(accountId: id, rootNode: root);

  @override
  AnalyticsDataSource forVisibleAccounts(Iterable<String> ids) =>
      _ControllableFailureAnalyticsDataSource(accountId: null, rootNode: root);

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
    final c = Completer<AnalyticsSummary>();
    root.summaryRequests.add(
      _SummaryRequest(
        accountId: accountId,
        timeframe: timeframe,
        fromMs: fromMs,
        toMs: toMs,
        completer: c,
      ),
    );
    if (!root.deferSummary) {
      final resolved =
          root.immediateResolver?.call(
            accountId: accountId,
            timeframe: timeframe,
            fromMs: fromMs,
            toMs: toMs,
          ) ??
          AnalyticsSummary.empty(timeframe: timeframe);
      c.complete(resolved);
    }
    return c.future;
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
  }) async {
    root.artistDetailCalls++;
    return ArtistAnalyticsDetail(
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
  }) async {
    root.hourDrillDownCalls++;
    return PeriodDrillDown(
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
  }

  @override
  Future<TrackAnalyticsDetail> loadTrackDetail({
    required String videoId,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? customFromMs,
    int? customToMs,
  }) async {
    root.trackDetailCalls++;
    return TrackAnalyticsDetail(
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
  }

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

AnalyticsSummary _richSummary({
  required AnalyticsTimeframe timeframe,
  required String artistName,
  required String trackTitle,
  required String albumName,
  required Duration activeListening,
  required int plays,
  String? thumbnailUrl,
}) {
  return AnalyticsSummary(
    from: DateTime.utc(2026, 12, 1),
    to: DateTime.utc(2027, 1, 2),
    timeframe: timeframe,
    activeListening: activeListening,
    plays: plays,
    completedCount: plays,
    skips: 0,
    completionRate: 1.0,
    uniqueTracksCount: 5,
    uniqueArtistsCount: 2,
    currentStreakDays: 4,
    offlinePlays: 0,
    activityGranularity: ActivityGranularity.daily,
    activityBuckets: [
      DailyListeningBucket(
        dayKey: '2026-12-31',
        dayStartUtc: DateTime.utc(2026, 12, 31),
        dayEndUtc: DateTime.utc(2027, 1, 1),
        activeListening: activeListening,
        sessions: plays,
        uniqueTracks: 5,
        uniqueArtists: 2,
      ),
    ],
    topTracks: [
      TopTrack(
        videoId: 'vid_${trackTitle.hashCode.abs()}',
        title: trackTitle,
        artistLabel: artistName,
        activeListening: activeListening,
        plays: plays,
        thumbnailUrl: thumbnailUrl,
      ),
    ],
    topArtists: [
      TopArtist(
        artistName: artistName,
        artistKey: 'id:UC_${artistName.hashCode.abs()}',
        artistId: 'UC_${artistName.hashCode.abs()}',
        activeListening: activeListening,
        plays: plays,
        uniqueTracks: 5,
      ),
    ],
    topAlbums: [
      TopAlbum(
        albumKey: 'alb_${albumName.hashCode.abs()}',
        albumName: albumName,
        artistName: artistName,
        activeListening: activeListening,
        plays: plays,
        uniqueTracksPlayed: 5,
        thumbnailUrl: thumbnailUrl,
      ),
    ],
    insights: [
      ListeningInsight(
        id: 'insight_${artistName.hashCode.abs()}',
        kind: ListeningInsightKind.topArtistShare,
        primaryLabel: artistName,
        percentValue: 82,
        targetArtistName: artistName,
      ),
    ],
  );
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

Future<
  ({
    AppState app,
    InMemorySettingsStore settingsStore,
    _ControllableFailureAnalyticsDataSource fake,
  })
>
_setupApp(
  WidgetTester tester, {
  List<SavedAccount> extraAccounts = const [],
  Future<TrackPalette> Function(String url)? extractPaletteForUrl,
}) async {
  final client = MockClient((_) async => http.Response('{}', 200));
  addTearDown(client.close);
  final db = await tester.runAsync(AppDatabase.openInMemory);
  addTearDown(() => tester.runAsync(db!.close));
  final credStore = signedInCredentialStore(id: 'acc_a', displayName: 'Alice');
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
  for (final acc in extraAccounts) {
    await tester.runAsync(() => app.settings.addAccount(acc));
  }
  final fake = _ControllableFailureAnalyticsDataSource();
  app.analytics.attachDataSource(
    dataSource: fake,
    extractPaletteForUrl: extractPaletteForUrl,
  );
  return (app: app, settingsStore: settingsStore, fake: fake);
}

void main() {
  group(
    'Audit #3 — Latest-Query Failure Consistency & Unified Load Status',
    () {
      testWidgets(
        'Test 1 — Account switch failure never leaks previous account stats, palette, or drill-downs and shows clean localized error',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          const alicePalette = TrackPalette(
            dominantArgb: 0xFF551122,
            vibrantArgb: 0xFFCC2244,
            mutedArgb: 0xFF442233,
            darkSurfaceArgb: 0xFF1A090E,
            lightAccentArgb: 0xFFFF8899,
            onDarkSurfaceArgb: 0xFFFFFFFF,
            onDarkContrastRatio: 12.0,
            isFallback: false,
          );

          final env = await _setupApp(
            tester,
            extraAccounts: [
              SavedAccount(
                id: 'acc_b',
                displayName: 'Bob',
                authCredentials: 'SAPISID=bob',
                addedAt: DateTime.utc(2026, 1, 2),
              ),
              SavedAccount(
                id: 'acc_c',
                displayName: 'Charlie',
                authCredentials: 'SAPISID=charlie',
                addedAt: DateTime.utc(2026, 1, 3),
              ),
            ],
            extractPaletteForUrl: (_) async => alicePalette,
          );

          final aliceSummary = _richSummary(
            timeframe: AnalyticsTimeframe.allTime,
            artistName: 'Alice Secret Artist',
            trackTitle: 'Alice Private Track',
            albumName: 'Alice Private Album',
            activeListening: const Duration(hours: 5, minutes: 12),
            plays: 50,
            thumbnailUrl: 'https://img.example/alice.jpg',
          );

          env.fake.deferSummary = false;
          env.fake.immediateResolver = ({
            required accountId,
            required timeframe,
            fromMs,
            toMs,
          }) => aliceSummary;
          await tester.runAsync(() => env.app.analytics.selectAccount('acc_a'));

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Alice Secret Artist'), findsWidgets);
          expect(find.text('Alice Private Track'), findsOneWidget);
          expect(
            find.byKey(const Key('analytics_hero_duration')),
            findsOneWidget,
          );
          expect(env.app.analytics.heroPalette?.vibrantArgb, 0xFFCC2244);

          // Switch to Bob ('acc_b') and fail Bob's query with raw SQL error
          env.fake.deferSummary = true;
          final fBob = env.app.analytics.selectAccount('acc_b');
          await tester.pump();
          expect(find.text('Alice Secret Artist'), findsNothing);
          expect(
            find.byKey(const Key('analytics_account_switching_loader')),
            findsOneWidget,
          );

          env.fake.summaryRequests.last.completer.completeError(
            StateError('SQLITE_CORRUPT: raw secret sql internals'),
          );
          await fBob;
          await tester.pumpAndSettle();

          // Independent failing scenario #1 assertions:
          expect(env.app.analytics.selectedAccountId, 'acc_b');
          expect(env.app.analytics.displayedAccountId, 'acc_a');
          expect(env.app.analytics.isSwitchingAccount, isFalse);
          expect(env.app.analytics.loading, isFalse);
          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.error);
          expect(env.app.analytics.hasError, isTrue);
          expect(env.app.analytics.heroPalette, isNull);

          // ZERO Alice personal stats anywhere on screen!
          expect(find.text('Alice Secret Artist'), findsNothing);
          expect(find.text('Alice Private Track'), findsNothing);
          expect(find.text('Alice Private Album'), findsNothing);
          expect(
            find.byKey(const Key('analytics_hero_duration')),
            findsNothing,
          );
          expect(find.byKey(const Key('recent_sessions_card')), findsNothing);
          expect(find.textContaining('SQLITE_CORRUPT'), findsNothing);

          // Clean localized error panel + Retry button visible!
          expect(find.byKey(const Key('analytics_error_card')), findsOneWidget);
          expect(find.text(AppStrings.en.statsLoadErrorTitle), findsOneWidget);
          expect(
            find.text(AppStrings.en.statsLoadErrorAccountBody),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('analytics_error_retry_button')),
            findsOneWidget,
          );

          // Drill-down methods refuse to run while in error state
          expect(
            await env.app.analytics.loadArtistDetail(
              artistName: 'Alice Secret Artist',
            ),
            isNull,
          );
          expect(
            await env.app.analytics.loadRangeDrillDown(
              label: 'Day',
              fromLocal: DateTime(2026, 12, 31),
              toLocal: DateTime(2027, 1, 1),
            ),
            isNull,
          );
          expect(
            await env.app.analytics.loadHourDrillDown(label: '12:00', hour: 12),
            isNull,
          );
          expect(
            await env.app.analytics.loadTrackDetail(videoId: 'v1'),
            isNull,
          );
          expect(env.fake.artistDetailCalls, 0);
          expect(env.fake.rangeDrillDownCalls, 0);
          expect(env.fake.hourDrillDownCalls, 0);
          expect(env.fake.trackDetailCalls, 0);

          // User can switch directly from error screen to Charlie ('acc_c')
          final charlieSummary = _richSummary(
            timeframe: AnalyticsTimeframe.allTime,
            artistName: 'Charlie Fresh Artist',
            trackTitle: 'Charlie Song',
            albumName: 'Charlie Album',
            activeListening: const Duration(minutes: 45),
            plays: 9,
          );
          final fCharlie = env.app.analytics.selectAccount('acc_c');
          await tester.pump();
          env.fake.summaryRequests.last.completer.complete(charlieSummary);
          await fCharlie;
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);
          expect(env.app.analytics.displayedAccountId, 'acc_c');
          expect(find.byKey(const Key('analytics_error_card')), findsNothing);
          expect(find.text('Charlie Fresh Artist'), findsWidgets);
          expect(find.text('Alice Secret Artist'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Test 2 — Successful retry after account switch failure renders strictly Account B data',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(
            tester,
            extraAccounts: [
              SavedAccount(
                id: 'acc_b',
                displayName: 'Bob',
                authCredentials: 'SAPISID=bob',
                addedAt: DateTime.utc(2026, 1, 2),
              ),
            ],
          );

          final aliceSummary = _richSummary(
            timeframe: AnalyticsTimeframe.allTime,
            artistName: 'Alice Secret Artist',
            trackTitle: 'Alice Song',
            albumName: 'Alice Album',
            activeListening: const Duration(hours: 3),
            plays: 25,
          );
          env.fake.deferSummary = false;
          env.fake.immediateResolver = ({
            required accountId,
            required timeframe,
            fromMs,
            toMs,
          }) => aliceSummary;
          await tester.runAsync(() => env.app.analytics.selectAccount('acc_a'));

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pumpAndSettle();

          // Fail Bob first
          env.fake.deferSummary = true;
          final fBob = env.app.analytics.selectAccount('acc_b');
          await tester.pump();
          env.fake.summaryRequests.last.completer.completeError(
            Exception('Transient DB lock'),
          );
          await fBob;
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('analytics_error_card')), findsOneWidget);

          // Tap Retry button
          final countBeforeRetry = env.fake.summaryRequests.length;
          await tester.tap(
            find.byKey(const Key('analytics_error_retry_button')),
          );
          await tester.pump();
          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.retrying);
          expect(env.fake.summaryRequests.length, countBeforeRetry + 1);
          expect(env.fake.summaryRequests.last.accountId, 'acc_b');
          expect(find.text('Alice Secret Artist'), findsNothing);

          // Succeed second query with Bob's data
          env.fake.summaryRequests.last.completer.complete(
            _richSummary(
              timeframe: AnalyticsTimeframe.allTime,
              artistName: 'Bob Verified Artist',
              trackTitle: 'Bob Verified Song',
              albumName: 'Bob Album',
              activeListening: const Duration(minutes: 25),
              plays: 6,
            ),
          );
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);
          expect(env.app.analytics.displayedAccountId, 'acc_b');
          expect(find.byKey(const Key('analytics_error_card')), findsNothing);
          expect(find.text('Bob Verified Artist'), findsWidgets);
          expect(find.text('Alice Secret Artist'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Test 3 — Timeframe failure hides previous period stats, never persists failed choice, and allows safe cached return',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(tester);

          final allTimeSummary = _richSummary(
            timeframe: AnalyticsTimeframe.allTime,
            artistName: 'AllTime Legend Artist',
            trackTitle: 'AllTime Anthem',
            albumName: 'AllTime LP',
            activeListening: const Duration(hours: 12),
            plays: 140,
          );
          env.fake.deferSummary = false;
          env.fake.immediateResolver = ({
            required accountId,
            required timeframe,
            fromMs,
            toMs,
          }) => allTimeSummary;
          await tester.runAsync(
            () => env.app.analytics.setTimeframe(AnalyticsTimeframe.allTime),
          );

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('AllTime Legend Artist'), findsWidgets);

          // Select 7 Days -> fail query
          env.fake.deferSummary = true;
          final tabs = find.byKey(
            const Key('analytics_timeframe_sliding_tabs'),
          );
          await tester.tap(
            find.descendant(
              of: tabs,
              matching: find.text(AppStrings.en.range7d),
            ),
          );
          await tester.pump();
          expect(
            env.fake.summaryRequests.last.timeframe,
            AnalyticsTimeframe.last7Days,
          );

          env.fake.summaryRequests.last.completer.completeError(
            StateError('7d aggregation failed'),
          );
          await tester.pumpAndSettle();

          // Independent failing scenario #2 assertions:
          expect(env.app.analytics.timeframe, AnalyticsTimeframe.last7Days);
          expect(
            env.app.analytics.displayedTimeframe,
            AnalyticsTimeframe.allTime,
          );
          expect(env.app.analytics.loading, isFalse);
          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.error);
          expect(find.text('AllTime Legend Artist'), findsNothing);
          expect(find.text('AllTime Anthem'), findsNothing);
          expect(
            find.byKey(const Key('analytics_hero_duration')),
            findsNothing,
          );
          expect(find.byKey(const Key('analytics_error_card')), findsOneWidget);
          expect(
            find.text(AppStrings.en.statsLoadErrorPeriodBody),
            findsOneWidget,
          );

          // Failed timeframe MUST NOT be persisted to SettingsStore!
          final stored = await tester.runAsync(env.settingsStore.readAll);
          expect(stored?['analyticsSavedTimeframe'], 'allTime');

          // Switching back to previously succeeded All Time safely reuses valid cache
          final reqCountBeforeReturn = env.fake.summaryRequests.length;
          await tester.tap(
            find.descendant(
              of: tabs,
              matching: find.text(AppStrings.en.rangeAll),
            ),
          );
          await tester.pumpAndSettle();
          expect(env.fake.summaryRequests.length, reqCountBeforeReturn);
          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);
          expect(
            env.app.analytics.displayedTimeframe,
            AnalyticsTimeframe.allTime,
          );
          expect(find.byKey(const Key('analytics_error_card')), findsNothing);
          expect(find.text('AllTime Legend Artist'), findsWidgets);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Test 4 — Re-tapping failed timeframe tab launches a fresh query and recovers cleanly',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(tester);
          env.fake.deferSummary = false;
          env.fake.immediateResolver =
              ({required accountId, required timeframe, fromMs, toMs}) =>
                  _richSummary(
                    timeframe: timeframe,
                    artistName: 'Initial AllTime Artist',
                    trackTitle: 'Initial Song',
                    albumName: 'Initial Album',
                    activeListening: const Duration(hours: 2),
                    plays: 20,
                  );
          await tester.runAsync(() => env.app.analytics.refresh());

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pumpAndSettle();

          final tabs = find.byKey(
            const Key('analytics_timeframe_sliding_tabs'),
          );
          final sevenDaysTab = find.descendant(
            of: tabs,
            matching: find.text(AppStrings.en.range7d),
          );

          // First tap on 7 Days -> FAILS
          env.fake.deferSummary = true;
          await tester.tap(sevenDaysTab);
          await tester.pump();
          final failedReqIndex = env.fake.summaryRequests.length - 1;
          env.fake.summaryRequests[failedReqIndex].completer.completeError(
            Exception('Network/DB blip'),
          );
          await tester.pumpAndSettle();
          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.error);
          expect(env.app.analytics.timeframe, AnalyticsTimeframe.last7Days);

          // Re-tap the SAME already-selected 7 Days tab -> MUST launch a brand new query!
          final countBeforeRetap = env.fake.summaryRequests.length;
          await tester.tap(sevenDaysTab);
          await tester.pump();
          expect(env.fake.summaryRequests.length, countBeforeRetap + 1);
          expect(
            env.fake.summaryRequests.last.timeframe,
            AnalyticsTimeframe.last7Days,
          );
          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.retrying);

          // Complete the re-tap query successfully
          env.fake.summaryRequests.last.completer.complete(
            _richSummary(
              timeframe: AnalyticsTimeframe.last7Days,
              artistName: 'Seven Day Recovered Artist',
              trackTitle: 'Seven Day Hit',
              albumName: 'Seven Day EP',
              activeListening: const Duration(minutes: 48),
              plays: 11,
            ),
          );
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);
          expect(
            env.app.analytics.displayedTimeframe,
            AnalyticsTimeframe.last7Days,
          );
          expect(find.byKey(const Key('analytics_error_card')), findsNothing);
          expect(find.text('Seven Day Recovered Artist'), findsWidgets);

          // Now that last7Days succeeded, preference IS persisted
          final stored = await tester.runAsync(env.settingsStore.readAll);
          expect(stored?['analyticsSavedTimeframe'], 'last7Days');
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Test 5 — Stale 12m query failing late never disrupts newer succeeded 7d stats',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(tester);
          env.fake.deferSummary = false;
          await tester.runAsync(() => env.app.analytics.refresh());

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pumpAndSettle();

          env.fake.deferSummary = true;
          final f12m = env.app.analytics.setTimeframe(
            AnalyticsTimeframe.last12Months,
          );
          await tester.pump();
          final req12m = env.fake.summaryRequests.last;

          final f7d = env.app.analytics.setTimeframe(
            AnalyticsTimeframe.last7Days,
          );
          await tester.pump();
          final req7d = env.fake.summaryRequests.last;

          // 7d succeeds FIRST
          req7d.completer.complete(
            _richSummary(
              timeframe: AnalyticsTimeframe.last7Days,
              artistName: 'Week Winner Artist',
              trackTitle: 'Week Track',
              albumName: 'Week Album',
              activeListening: const Duration(minutes: 33),
              plays: 8,
            ),
          );
          await f7d;
          await tester.pumpAndSettle();
          expect(find.text('Week Winner Artist'), findsWidgets);
          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);

          // Stale 12m fails LATER -> MUST be completely ignored
          req12m.completer.completeError(StateError('Stale 12m failure'));
          await f12m;
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);
          expect(
            env.app.analytics.displayedTimeframe,
            AnalyticsTimeframe.last7Days,
          );
          expect(find.byKey(const Key('analytics_error_card')), findsNothing);
          expect(find.text('Week Winner Artist'), findsWidgets);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Test 6 — Stale Account A query succeeding late never clears Account B error screen or leaks Account A back',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(
            tester,
            extraAccounts: [
              SavedAccount(
                id: 'acc_b',
                displayName: 'Bob',
                authCredentials: 'SAPISID=bob',
                addedAt: DateTime.utc(2026, 1, 2),
              ),
            ],
          );

          // Render screen while all requests are deferred
          env.fake.deferSummary = true;
          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pump();

          // Start delayed Account A query
          final fAlice = env.app.analytics.selectAccount('acc_a');
          await tester.pump();
          final reqAlice = env.fake.summaryRequests.last;
          expect(reqAlice.accountId, 'acc_a');

          // Switch to Account B BEFORE Account A completes
          final fBob = env.app.analytics.selectAccount('acc_b');
          await tester.pump();
          final reqBob = env.fake.summaryRequests.last;
          expect(reqBob.accountId, 'acc_b');

          // Fail Account B -> error screen shown
          reqBob.completer.completeError(Exception('Bob load failed'));
          await fBob;
          await tester.pumpAndSettle();
          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.error);
          expect(env.app.analytics.selectedAccountId, 'acc_b');
          expect(find.byKey(const Key('analytics_error_card')), findsOneWidget);

          // Now complete stale Account A query SUCCESSFULLY -> MUST NOT dismiss B's error or show Alice!
          reqAlice.completer.complete(
            _richSummary(
              timeframe: AnalyticsTimeframe.allTime,
              artistName: 'Alice Late Ghost Artist',
              trackTitle: 'Alice Ghost Song',
              albumName: 'Alice Ghost Album',
              activeListening: const Duration(hours: 4),
              plays: 40,
            ),
          );
          await fAlice;
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.error);
          expect(env.app.analytics.selectedAccountId, 'acc_b');
          expect(find.byKey(const Key('analytics_error_card')), findsOneWidget);
          expect(find.text('Alice Late Ghost Artist'), findsNothing);
          expect(find.text('Alice Ghost Song'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Test 7 — Truly empty account enters empty status cleanly and never shows error screen',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(tester);
          env.fake.deferSummary = false;
          env.fake.immediateResolver = ({
            required accountId,
            required timeframe,
            fromMs,
            toMs,
          }) => AnalyticsSummary.empty(timeframe: timeframe);
          await tester.runAsync(() => env.app.analytics.selectAccount('acc_a'));

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.empty);
          expect(env.app.analytics.isEmpty, isTrue);
          expect(env.app.analytics.hasError, isFalse);
          expect(find.byKey(const Key('analytics_error_card')), findsNothing);
          expect(
            find.byKey(const Key('analytics_hero_duration')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Test 8 — Custom date range failure preserves exact start/end dates across Retry',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(tester);
          env.fake.deferSummary = false;
          await tester.runAsync(() => env.app.analytics.refresh());

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pumpAndSettle();

          final startDay = DateTime(2026, 11, 15);
          final endDay = DateTime(2026, 12, 20);
          final expectedFromMs = AnalyticsEngine.localDayStart(startDay)
              .toUtc()
              .millisecondsSinceEpoch;
          final expectedToMs = AnalyticsEngine.addLocalDays(
            AnalyticsEngine.localDayStart(endDay),
            1,
          ).toUtc().millisecondsSinceEpoch;

          env.fake.deferSummary = true;
          final fCustom = env.app.analytics.setCustomDateRange(
            startLocalDay: startDay,
            endLocalDay: endDay,
          );
          await tester.pump();
          final req1 = env.fake.summaryRequests.last;
          expect(req1.timeframe, AnalyticsTimeframe.custom);
          expect(req1.fromMs, expectedFromMs);
          expect(req1.toMs, expectedToMs);

          // Fail custom range query
          req1.completer.completeError(Exception('Custom query failed'));
          await fCustom;
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.error);
          expect(env.app.analytics.timeframe, AnalyticsTimeframe.custom);
          expect(env.app.analytics.customFromLocal, startDay);
          expect(env.app.analytics.customToLocal?.year, endDay.year);
          expect(env.app.analytics.customToLocal?.month, endDay.month);
          expect(env.app.analytics.customToLocal?.day, endDay.day);
          expect(find.byKey(const Key('analytics_error_card')), findsOneWidget);

          // Failed custom range must NOT be saved in SettingsStore
          final storedBeforeRetry = await tester.runAsync(
            env.settingsStore.readAll,
          );
          expect(
            storedBeforeRetry?['analyticsSavedTimeframe'],
            isNot('custom'),
          );

          // Tap Retry -> MUST reuse exact same start/end bounds!
          await tester.tap(
            find.byKey(const Key('analytics_error_retry_button')),
          );
          await tester.pump();
          final req2 = env.fake.summaryRequests.last;
          expect(req2.timeframe, AnalyticsTimeframe.custom);
          expect(req2.fromMs, expectedFromMs);
          expect(req2.toMs, expectedToMs);

          req2.completer.complete(
            _richSummary(
              timeframe: AnalyticsTimeframe.custom,
              artistName: 'Custom Range Artist',
              trackTitle: 'Custom Song',
              albumName: 'Custom Album',
              activeListening: const Duration(hours: 1, minutes: 30),
              plays: 18,
            ),
          );
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);
          expect(
            env.app.analytics.displayedTimeframe,
            AnalyticsTimeframe.custom,
          );
          expect(find.text('Custom Range Artist'), findsWidgets);
          final storedAfterRetry = await tester.runAsync(
            env.settingsStore.readAll,
          );
          expect(storedAfterRetry?['analyticsSavedTimeframe'], 'custom');
          expect(
            storedAfterRetry?['analyticsSavedCustomFromMs'],
            expectedFromMs,
          );
          expect(storedAfterRetry?['analyticsSavedCustomToMs'], expectedToMs);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Test 9 — Rapid repeated Retry triggers deduplicate into a single query and render final success',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(tester);
          env.fake.deferSummary = false;
          await tester.runAsync(() => env.app.analytics.refresh());

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pumpAndSettle();

          // Trigger a failed 30d query
          env.fake.deferSummary = true;
          final fFail = env.app.analytics.setTimeframe(
            AnalyticsTimeframe.last30Days,
          );
          await tester.pump();
          env.fake.summaryRequests.last.completer.completeError(
            Exception('Temporary failure'),
          );
          await fFail;
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('analytics_error_card')), findsOneWidget);

          // Fire 4 rapid retries before the first resolves (button tap + 3 direct calls)
          final countBefore = env.fake.summaryRequests.length;
          await tester.tap(
            find.byKey(const Key('analytics_error_retry_button')),
          );
          final r2 = env.app.analytics.retry();
          final r3 = env.app.analytics.retry();
          final r4 = env.app.analytics.retry();
          await tester.pump();

          // Strictly ONE new query should have been launched!
          expect(env.fake.summaryRequests.length, countBefore + 1);
          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.retrying);

          env.fake.summaryRequests.last.completer.complete(
            _richSummary(
              timeframe: AnalyticsTimeframe.last30Days,
              artistName: 'Deduplicated Retry Artist',
              trackTitle: 'Retry Song',
              albumName: 'Retry Album',
              activeListening: const Duration(minutes: 55),
              plays: 14,
            ),
          );
          await Future.wait([r2, r3, r4]);
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);
          expect(find.byKey(const Key('analytics_error_card')), findsNothing);
          expect(find.text('Deduplicated Retry Artist'), findsWidgets);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Test 10 — Combined account + timeframe change (A 12m -> B 7d fails -> Retry succeeds) shows strictly B 7d data',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(
            tester,
            extraAccounts: [
              SavedAccount(
                id: 'acc_b',
                displayName: 'Bob',
                authCredentials: 'SAPISID=bob',
                addedAt: DateTime.utc(2026, 1, 2),
              ),
            ],
          );

          final alice12m = _richSummary(
            timeframe: AnalyticsTimeframe.last12Months,
            artistName: 'Alice Year Artist',
            trackTitle: 'Alice Year Track',
            albumName: 'Alice Year Album',
            activeListening: const Duration(hours: 10),
            plays: 120,
          );
          env.fake.deferSummary = false;
          env.fake.immediateResolver = ({
            required accountId,
            required timeframe,
            fromMs,
            toMs,
          }) => alice12m;
          await tester.runAsync(() async {
            await env.app.analytics.selectAccount('acc_a');
            await env.app.analytics.setTimeframe(
              AnalyticsTimeframe.last12Months,
            );
          });

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Alice Year Artist'), findsWidgets);

          // Switch to Bob AND select 7 Days together
          env.fake.deferSummary = true;
          final fSwitchB = env.app.analytics.selectAccount('acc_b');
          final fB7d = env.app.analytics.setTimeframe(
            AnalyticsTimeframe.last7Days,
          );
          await tester.pump();

          final reqB7d = env.fake.summaryRequests.last;
          expect(reqB7d.accountId, 'acc_b');
          expect(reqB7d.timeframe, AnalyticsTimeframe.last7Days);

          // Fail B 7d query
          reqB7d.completer.completeError(Exception('Bob 7d failed'));
          await fB7d;
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.error);
          expect(env.app.analytics.selectedAccountId, 'acc_b');
          expect(env.app.analytics.timeframe, AnalyticsTimeframe.last7Days);
          expect(find.text('Alice Year Artist'), findsNothing);
          expect(find.text('Alice Year Track'), findsNothing);
          expect(find.byKey(const Key('analytics_error_card')), findsOneWidget);

          // Retry -> verify request targets strictly Bob + 7 Days
          await tester.tap(
            find.byKey(const Key('analytics_error_retry_button')),
          );
          await tester.pump();
          final retryReq = env.fake.summaryRequests.last;
          expect(retryReq.accountId, 'acc_b');
          expect(retryReq.timeframe, AnalyticsTimeframe.last7Days);

          retryReq.completer.complete(
            _richSummary(
              timeframe: AnalyticsTimeframe.last7Days,
              artistName: 'Bob Week Artist',
              trackTitle: 'Bob Week Track',
              albumName: 'Bob Week Album',
              activeListening: const Duration(minutes: 35),
              plays: 7,
            ),
          );
          await tester.pumpAndSettle();

          // Also complete any earlier stale intermediate acc_b 12m request cleanly
          for (final r in env.fake.summaryRequests) {
            if (!r.completer.isCompleted) {
              r.completer.complete(alice12m);
            }
          }
          await fSwitchB;
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);
          expect(env.app.analytics.displayedAccountId, 'acc_b');
          expect(
            env.app.analytics.displayedTimeframe,
            AnalyticsTimeframe.last7Days,
          );
          expect(find.byKey(const Key('analytics_error_card')), findsNothing);
          expect(find.text('Bob Week Artist'), findsWidgets);
          expect(find.text('Bob Week Track'), findsOneWidget);
          expect(find.text(AppStrings.en.statsHeroRange7d), findsOneWidget);
          expect(find.text('Alice Year Artist'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Secondary palette errors never break stats, leaving screen cancels pending UI safely, and all 7 locales render error card without overflow',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(
            tester,
            extractPaletteForUrl: (_) =>
                Future<TrackPalette>.error(Exception('Cover decode error')),
          );

          // Secondary palette extraction error MUST NOT trigger error status
          env.fake.deferSummary = false;
          env.fake.immediateResolver =
              ({required accountId, required timeframe, fromMs, toMs}) =>
                  _richSummary(
                    timeframe: timeframe,
                    artistName: 'Resilient Artist',
                    trackTitle: 'Resilient Track',
                    albumName: 'Resilient Album',
                    activeListening: const Duration(minutes: 40),
                    plays: 9,
                    thumbnailUrl: 'https://img.example/broken.jpg',
                  );
          await tester.runAsync(() => env.app.analytics.refresh());

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.en),
            ),
          );
          await tester.pumpAndSettle();

          expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);
          expect(find.byKey(const Key('analytics_error_card')), findsNothing);
          expect(find.text('Resilient Artist'), findsWidgets);

          // Trigger error state and verify all 7 locales render error card cleanly at 390x844
          env.fake.deferSummary = true;
          final fErr = env.app.analytics.setTimeframe(
            AnalyticsTimeframe.last7Days,
          );
          await tester.pump();
          env.fake.summaryRequests.last.completer.completeError(
            Exception('Failed'),
          );
          await fErr;

          for (final locale in const [
            AppStrings.en,
            AppStrings.tr,
            AppStrings.es,
            AppStrings.de,
            AppStrings.pt,
            AppStrings.fr,
            AppStrings.ru,
          ]) {
            await tester.pumpWidget(
              _wrap(
                appState: env.app,
                child: AnalyticsScreen(appState: env.app, strings: locale),
              ),
            );
            await tester.pump();
            // Keep our forced error state (ignore post-frame refresh for layout check)
            if (env.fake.summaryRequests.isNotEmpty &&
                !env.fake.summaryRequests.last.completer.isCompleted) {
              env.fake.summaryRequests.last.completer.completeError(
                Exception('Layout check error'),
              );
              await tester.pumpAndSettle();
            }
            expect(
              find.byKey(const Key('analytics_error_card')),
              findsOneWidget,
            );
            expect(find.text(locale.statsLoadErrorTitle), findsOneWidget);
            expect(find.text(locale.retry), findsOneWidget);
            expect(tester.takeException(), isNull);
          }

          // Leave AnalyticsScreen while a query is pending -> failing later emits no dialogs or errors
          final fPending = env.app.analytics.setTimeframe(
            AnalyticsTimeframe.last30Days,
          );
          await tester.pump();
          final pendingReq = env.fake.summaryRequests.last;

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: const Center(child: Text('Home Screen')),
            ),
          );
          await tester.pumpAndSettle();

          pendingReq.completer.completeError(
            Exception('Late error after leave'),
          );
          await fPending;
          await tester.pumpAndSettle();
          expect(find.byType(Dialog), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'All 7 timeframes (Today, 7d, 30d, 3m, 12m, All Time, Custom) isolate errors and recover cleanly on retry',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          final env = await _setupApp(tester);
          env.fake.deferSummary = false;
          env.fake.immediateResolver =
              ({required accountId, required timeframe, fromMs, toMs}) =>
                  _richSummary(
                    timeframe: timeframe,
                    artistName: 'Baseline Safe Artist',
                    trackTitle: 'Baseline Track',
                    albumName: 'Baseline Album',
                    activeListening: const Duration(hours: 2),
                    plays: 20,
                  );
          await tester.runAsync(() => env.app.analytics.refresh());

          await tester.pumpWidget(
            _wrap(
              appState: env.app,
              child: AnalyticsScreen(appState: env.app, strings: AppStrings.tr),
            ),
          );
          await tester.pumpAndSettle();

          for (final tf in const [
            AnalyticsTimeframe.allTime,
            AnalyticsTimeframe.today,
            AnalyticsTimeframe.last7Days,
            AnalyticsTimeframe.last30Days,
            AnalyticsTimeframe.last3Months,
            AnalyticsTimeframe.last12Months,
            AnalyticsTimeframe.custom,
          ]) {
            env.fake.deferSummary = true;
            final Future<CommandResult> pending;
            if (tf == AnalyticsTimeframe.custom) {
              pending = env.app.analytics.setCustomDateRange(
                startLocalDay: DateTime(2026, 12, 1),
                endLocalDay: DateTime(2026, 12, 15),
              );
            } else if (tf == env.app.analytics.timeframe) {
              pending = env.app.analytics.refresh();
            } else {
              pending = env.app.analytics.setTimeframe(tf);
            }
            await tester.pump();
            env.fake.summaryRequests.last.completer.completeError(
              Exception('Fail ${tf.name}'),
            );
            await pending;
            await tester.pumpAndSettle();

            expect(env.app.analytics.timeframe, tf);
            expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.error);
            expect(
              find.byKey(const Key('analytics_error_card')),
              findsOneWidget,
            );
            expect(find.text('İstatistikler yüklenemedi'), findsOneWidget);
            expect(find.text('Baseline Safe Artist'), findsNothing);

            // Retry recovers cleanly for this timeframe
            await tester.tap(
              find.byKey(const Key('analytics_error_retry_button')),
            );
            await tester.pump();
            env.fake.summaryRequests.last.completer.complete(
              _richSummary(
                timeframe: tf,
                artistName: 'Recovered ${tf.name} Artist',
                trackTitle: 'Track ${tf.name}',
                albumName: 'Album ${tf.name}',
                activeListening: const Duration(minutes: 20),
                plays: 4,
              ),
            );
            await tester.pumpAndSettle();

            expect(env.app.analytics.loadStatus, AnalyticsLoadStatus.success);
            expect(env.app.analytics.displayedTimeframe, tf);
            expect(find.byKey(const Key('analytics_error_card')), findsNothing);
            expect(find.text('Recovered ${tf.name} Artist'), findsWidgets);
          }
          expect(tester.takeException(), isNull);
        },
      );
    },
  );
}
