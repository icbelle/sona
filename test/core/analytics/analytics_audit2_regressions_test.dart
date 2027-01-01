import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/analytics/analytics_models.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/innertube/saved_account.dart';
import 'package:ytmusic_client/core/palette/palette_models.dart';
import 'package:ytmusic_client/core/storage/analytics_dao.dart';
import 'package:ytmusic_client/state/analytics_state.dart';
import 'package:ytmusic_client/state/commands.dart';

EnrichedPlayEvent _ev({
  required String id,
  required String videoId,
  required String title,
  required String artistLabel,
  List<ArtistRef> artists = const [],
  String? albumId,
  String? albumName,
  required int startedAtMs,
  int? endedAtMs,
  required int activeMs,
  PlayEventOutcome outcome = PlayEventOutcome.completed,
  String accountId = 'acc_a',
}) {
  return EnrichedPlayEvent(
    session: ListeningSessionRecord(
      id: id,
      deviceId: 'dev_test',
      accountId: accountId,
      provider: 'youtubeMusic',
      videoId: videoId,
      title: title,
      artistLabel: artistLabel,
      startedAtMs: startedAtMs,
      endedAtMs: endedAtMs ?? (startedAtMs + activeMs),
      activeMs: activeMs,
      trackDurationMs: activeMs,
      outcome: outcome,
      offline: false,
      source: AnalyticsSource.home,
      appVersion: '1.6.0',
      createdAtMs: startedAtMs,
      updatedAtMs: endedAtMs ?? (startedAtMs + activeMs),
    ),
    artists: artists,
    albumId: albumId,
    albumName: albumName,
  );
}

final class _SummaryRequest {
  _SummaryRequest({
    required this.accountId,
    required this.timeframe,
    required this.fromMs,
    required this.toMs,
  });

  final String? accountId;
  final AnalyticsTimeframe timeframe;
  final int? fromMs;
  final int? toMs;
  final Completer<AnalyticsSummary> completer = Completer<AnalyticsSummary>();
}

final class _SessionsPageRequest {
  _SessionsPageRequest({
    required this.accountId,
    required this.offset,
    required this.fromMs,
    required this.toMs,
    required this.outcomeFilter,
    required this.originFilter,
    required this.searchQuery,
  });

  final String? accountId;
  final int offset;
  final int? fromMs;
  final int? toMs;
  final SessionOutcomeFilter outcomeFilter;
  final SessionPlaybackOriginFilter originFilter;
  final String searchQuery;
  final Completer<({List<ListeningSessionRecord> items, int totalCount})>
  completer =
      Completer<({List<ListeningSessionRecord> items, int totalCount})>();
}

final class _HourDrillDownCall {
  _HourDrillDownCall({
    required this.accountId,
    required this.hour,
    required this.fromMs,
    required this.toMs,
  });

  final String? accountId;
  final int hour;
  final int? fromMs;
  final int? toMs;
}

/// Deterministic `Completer`-controlled [AnalyticsDataSource] for proving
/// exact out-of-order async race behavior without `Future.delayed`.
final class _FakeCompleterAnalyticsDataSource implements AnalyticsDataSource {
  _FakeCompleterAnalyticsDataSource({this.accountId, this.rootNode});

  final String? accountId;
  final _FakeCompleterAnalyticsDataSource? rootNode;

  _FakeCompleterAnalyticsDataSource get root => rootNode ?? this;

  bool deferSummary = true;
  bool deferSessionsPage = false;

  final List<_SummaryRequest> summaryRequests = [];
  final List<_SessionsPageRequest> sessionPageRequests = [];
  final List<_HourDrillDownCall> hourDrillDownCalls = [];

  @override
  AnalyticsDataSource forAccount(String id) =>
      _FakeCompleterAnalyticsDataSource(accountId: id, rootNode: root);

  @override
  AnalyticsDataSource forVisibleAccounts(Iterable<String> ids) =>
      _FakeCompleterAnalyticsDataSource(accountId: null, rootNode: root);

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
    final req = _SummaryRequest(
      accountId: accountId,
      timeframe: timeframe,
      fromMs: fromMs,
      toMs: toMs,
    );
    root.summaryRequests.add(req);
    if (!root.deferSummary) {
      req.completer.complete(AnalyticsSummary.empty(timeframe: timeframe));
    }
    return req.completer.future;
  }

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
  }) {
    final req = _SessionsPageRequest(
      accountId: accountId,
      offset: offset,
      fromMs: fromMs,
      toMs: toMs,
      outcomeFilter: outcomeFilter,
      originFilter: originFilter,
      searchQuery: searchQuery,
    );
    root.sessionPageRequests.add(req);
    if (!root.deferSessionsPage) {
      req.completer.complete((
        items: const <ListeningSessionRecord>[],
        totalCount: 0,
      ));
    }
    return req.completer.future;
  }

  @override
  Future<List<ListeningSessionRecord>> recentSessions({
    int limit = 30,
    int offset = 0,
    int? fromMs,
    int? toMs,
  }) async => const [];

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
  }) async {
    root.hourDrillDownCalls.add(
      _HourDrillDownCall(
        accountId: accountId,
        hour: hour,
        fromMs: fromMs,
        toMs: toMs,
      ),
    );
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
  Future<ArtistAnalyticsDetail> loadArtistDetail({
    required String artistName,
    String? artistKey,
    String? artistId,
    String? thumbnailUrl,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? customFromMs,
    int? customToMs,
  }) async => ArtistAnalyticsDetail(
    artistName: artistName,
    artistKey: artistKey,
    artistId: artistId,
    firstPlayedMs: null,
    lastPlayedMs: null,
    totalListening: Duration.zero,
    plays: 0,
    uniqueTracks: 0,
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

AnalyticsSummary _summaryWithDuration({
  required AnalyticsTimeframe timeframe,
  required int minutes,
  int plays = 1,
  String? topTrackVideoId,
  String? topTrackThumb,
}) {
  final epoch = DateTime.utc(2027, 1, 1);
  return AnalyticsSummary(
    from: epoch,
    to: epoch.add(const Duration(days: 1)),
    timeframe: timeframe,
    activeListening: Duration(minutes: minutes),
    plays: plays,
    completedCount: plays,
    skips: 0,
    completionRate: 1.0,
    uniqueTracksCount: topTrackVideoId != null ? 1 : 0,
    uniqueArtistsCount: topTrackVideoId != null ? 1 : 0,
    currentStreakDays: 1,
    offlinePlays: 0,
    topTracks: topTrackVideoId == null
        ? const []
        : [
            TopTrack(
              videoId: topTrackVideoId,
              title: 'Track $topTrackVideoId',
              artistLabel: 'Artist',
              activeListening: Duration(minutes: minutes),
              plays: plays,
              thumbnailUrl: topTrackThumb,
            ),
          ],
  );
}

void main() {
  group('§1 Clamped Weekly, Monthly & Multi-Year Bucket Boundaries', () {
    test('weekly buckets clamp partial first & last weeks strictly to selected custom range and match PeriodDrillDown', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration(hours: 3));
      int at(int y, int m, int d, [int h = 12]) =>
          tz.localWallToUtcMs(DateTime(y, m, d, h));

      // Selected custom range: Wed Nov 18 2026 .. Tue Feb 9 2027 (84 days -> weekly!)
      final fromMs = tz.localDayStartUtcMs(2026, 11, 18);
      final toMs = tz.localDayStartUtcMs(2027, 2, 10);

      final events = <EnrichedPlayEvent>[
        // OUTSIDE BEFORE: Mon Nov 16 (same calendar week as Nov 18!)
        _ev(
          id: 'out_before',
          videoId: 'v_out_before',
          title: 'Before Range',
          artistLabel: 'Out Artist',
          artists: const [ArtistRef(id: 'UC_OUT1', name: 'Out Artist')],
          startedAtMs: at(2026, 11, 16),
          activeMs: 600000,
        ),
        // INSIDE FIRST PARTIAL WEEK: Wed Nov 18 & Sat Nov 21
        _ev(
          id: 'in_first_1',
          videoId: 'v_in_1',
          title: 'First Partial 1',
          artistLabel: 'In Artist',
          artists: const [ArtistRef(id: 'UC_IN1', name: 'In Artist')],
          startedAtMs: at(2026, 11, 18),
          activeMs: 180000,
        ),
        _ev(
          id: 'in_first_2',
          videoId: 'v_in_2',
          title: 'First Partial 2',
          artistLabel: 'In Artist 2',
          artists: const [ArtistRef(id: 'UC_IN2', name: 'In Artist 2')],
          startedAtMs: at(2026, 11, 21),
          activeMs: 240000,
        ),
        // INSIDE YEAR BOUNDARY: Dec 31 2026 & Jan 1 2027
        _ev(
          id: 'in_nye',
          videoId: 'v_nye',
          title: 'NYE Track',
          artistLabel: 'In Artist',
          artists: const [ArtistRef(id: 'UC_IN1', name: 'In Artist')],
          startedAtMs: at(2026, 12, 31, 23),
          activeMs: 300000,
        ),
        // INSIDE LAST PARTIAL WEEK: Mon Feb 8 & Tue Feb 9
        _ev(
          id: 'in_last',
          videoId: 'v_last',
          title: 'Last Partial',
          artistLabel: 'In Artist',
          artists: const [ArtistRef(id: 'UC_IN1', name: 'In Artist')],
          startedAtMs: at(2027, 2, 9),
          activeMs: 120000,
        ),
        // OUTSIDE AFTER: Wed Feb 10 (same calendar week as Feb 9!)
        _ev(
          id: 'out_after',
          videoId: 'v_out_after',
          title: 'After Range',
          artistLabel: 'Out Artist 2',
          artists: const [ArtistRef(id: 'UC_OUT2', name: 'Out Artist 2')],
          startedAtMs: at(2027, 2, 10),
          activeMs: 900000,
        ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.custom,
        nowLocal: DateTime(2027, 2, 15, 14),
        customFromMs: fromMs,
        customToMs: toMs,
        timeZone: tz,
      );

      expect(summary.activityGranularity, ActivityGranularity.weekly);
      final first = summary.activityBuckets.first;
      final last = summary.activityBuckets.last;

      // First bucket MUST start strictly on Nov 18 (NOT Monday Nov 16!)
      expect(first.dayStartUtc.millisecondsSinceEpoch, fromMs);
      expect(
        first.dayEndUtc!.millisecondsSinceEpoch,
        tz.localDayStartUtcMs(2026, 11, 23),
      );
      // Last bucket MUST end strictly on Feb 10 (NOT Monday Feb 15!)
      expect(
        last.dayStartUtc.millisecondsSinceEpoch,
        tz.localDayStartUtcMs(2027, 2, 8),
      );
      expect(last.dayEndUtc!.millisecondsSinceEpoch, toMs);

      // Sum of all buckets == summary totalListening & plays
      expect(
        summary.activityBuckets.fold<int>(0, (s, b) => s + b.totalListenedMs),
        summary.totalListenedMs,
      );
      expect(
        summary.activityBuckets.fold<int>(0, (s, b) => s + b.sessions),
        summary.plays,
      );

      // Drilling down into first & last clamped buckets matches bucket stats
      // identically and NEVER includes out_before or out_after!
      for (final bucket in [first, last]) {
        final drill = AnalyticsEngine.buildPeriodDrillDown(
          label: bucket.dayKey,
          fromLocal: tz.toLocalWall(bucket.dayStartUtc.millisecondsSinceEpoch),
          toLocal: tz.toLocalWall(bucket.dayEndUtc!.millisecondsSinceEpoch),
          matchingEvents: events,
          timeZone: tz,
        );
        expect(drill.totalListening, bucket.activeListening);
        expect(drill.plays, bucket.sessions);
        expect(drill.uniqueTracks, bucket.uniqueTracks);
        expect(drill.uniqueArtists, bucket.uniqueArtists);
        expect(
          drill.tracks.any(
            (t) => t.videoId == 'v_out_before' || t.videoId == 'v_out_after',
          ),
          isFalse,
        );
      }

      // Artist Detail timeline also clamps strictly to [fromMs, toMs)
      final artistDetail = AnalyticsEngine.buildArtistDetail(
        artistName: 'In Artist',
        artistId: 'UC_IN1',
        allEvents: events,
        timeframe: AnalyticsTimeframe.custom,
        nowLocal: DateTime(2027, 2, 15, 14),
        customFromMs: fromMs,
        customToMs: toMs,
        timeZone: tz,
      );
      expect(
        artistDetail.timelineBuckets.first.dayStartUtc.millisecondsSinceEpoch,
        fromMs,
      );
      expect(
        artistDetail.timelineBuckets.last.dayEndUtc!.millisecondsSinceEpoch,
        toMs,
      );
      expect(
        artistDetail.timelineBuckets.fold<int>(
          0,
          (s, b) => s + b.totalListenedMs,
        ),
        artistDetail.totalListening.inMilliseconds,
      );
    });

    test('monthly buckets (custom mid-month to mid-month, 3 Months, and 12 Months) strictly clamp first & last bars across year change', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration(hours: 3));
      int at(int y, int m, int d) => tz.localWallToUtcMs(DateTime(y, m, d, 12));

      // Custom range: Nov 15 2025 .. Jul 20 2026 (> 180 days -> monthly!)
      final fromMs = tz.localDayStartUtcMs(2025, 11, 15);
      final toMs = tz.localDayStartUtcMs(2026, 7, 21);

      final events = <EnrichedPlayEvent>[
        // OUTSIDE BEFORE: Nov 14 2025 (same month as Nov 15!)
        _ev(
          id: 'm_out_before',
          videoId: 'v_m_out_before',
          title: 'Nov 14 Outside',
          artistLabel: 'A',
          startedAtMs: at(2025, 11, 14),
          activeMs: 500000,
        ),
        // INSIDE FIRST PARTIAL MONTH: Nov 20 2025
        _ev(
          id: 'm_in_first',
          videoId: 'v_m_in_first',
          title: 'Nov 20 Inside',
          artistLabel: 'A',
          startedAtMs: at(2025, 11, 20),
          activeMs: 200000,
        ),
        // INSIDE LAST PARTIAL MONTH: Jul 10 2026
        _ev(
          id: 'm_in_last',
          videoId: 'v_m_in_last',
          title: 'Jul 10 Inside',
          artistLabel: 'A',
          startedAtMs: at(2026, 7, 10),
          activeMs: 150000,
        ),
        // OUTSIDE AFTER: Jul 21 2026 (same month as Jul 20!)
        _ev(
          id: 'm_out_after',
          videoId: 'v_m_out_after',
          title: 'Jul 21 Outside',
          artistLabel: 'A',
          startedAtMs: at(2026, 7, 21),
          activeMs: 400000,
        ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.custom,
        nowLocal: DateTime(2026, 8, 1, 12),
        customFromMs: fromMs,
        customToMs: toMs,
        timeZone: tz,
      );

      expect(summary.activityGranularity, ActivityGranularity.monthly);
      expect(
        summary.activityBuckets.first.dayStartUtc.millisecondsSinceEpoch,
        fromMs,
      );
      expect(
        summary.activityBuckets.last.dayEndUtc!.millisecondsSinceEpoch,
        toMs,
      );

      final firstDrill = AnalyticsEngine.buildPeriodDrillDown(
        label: 'Nov 2025',
        fromLocal: tz.toLocalWall(
          summary.activityBuckets.first.dayStartUtc.millisecondsSinceEpoch,
        ),
        toLocal: tz.toLocalWall(
          summary.activityBuckets.first.dayEndUtc!.millisecondsSinceEpoch,
        ),
        matchingEvents: events,
        timeZone: tz,
      );
      expect(firstDrill.totalListening.inMilliseconds, 200000);
      expect(firstDrill.plays, 1);

      final lastDrill = AnalyticsEngine.buildPeriodDrillDown(
        label: 'Jul 2026',
        fromLocal: tz.toLocalWall(
          summary.activityBuckets.last.dayStartUtc.millisecondsSinceEpoch,
        ),
        toLocal: tz.toLocalWall(
          summary.activityBuckets.last.dayEndUtc!.millisecondsSinceEpoch,
        ),
        matchingEvents: events,
        timeZone: tz,
      );
      expect(lastDrill.totalListening.inMilliseconds, 150000);
      expect(lastDrill.plays, 1);

      // Also verify 3 Months and 12 Months clamp their boundary buckets!
      final now12m = DateTime(2026, 7, 20, 14);
      final summary12m = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last12Months,
        nowLocal: now12m,
        timeZone: tz,
      );
      expect(summary12m.activityGranularity, ActivityGranularity.monthly);
      expect(
        summary12m.activityBuckets.last.dayEndUtc!.millisecondsSinceEpoch,
        tz.localDayStartUtcMs(2026, 7, 21),
      );
      final last12mDrill = AnalyticsEngine.buildPeriodDrillDown(
        label: 'Jul 2026',
        fromLocal: tz.toLocalWall(
          summary12m.activityBuckets.last.dayStartUtc.millisecondsSinceEpoch,
        ),
        toLocal: tz.toLocalWall(
          summary12m.activityBuckets.last.dayEndUtc!.millisecondsSinceEpoch,
        ),
        matchingEvents: events,
        timeZone: tz,
      );
      expect(
        last12mDrill.tracks.any((t) => t.videoId == 'v_m_out_after'),
        isFalse,
      );

      final summary3m = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last3Months,
        nowLocal: now12m,
        timeZone: tz,
      );
      expect(summary3m.activityGranularity, ActivityGranularity.weekly);
      expect(
        summary3m.activityBuckets.last.dayEndUtc!.millisecondsSinceEpoch,
        tz.localDayStartUtcMs(2026, 7, 21),
      );
    });
  });

  group('§2 NEW vs RETURNING Classification & Sufficient Prior Coverage', () {
    test('distinguishes NEW (first time ever), RETURNING (older history, absent in prev), and rank movement mutually exclusively', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration(hours: 3));
      int at(int y, int m, int d, [int h = 12]) =>
          tz.localWallToUtcMs(DateTime(y, m, d, h));
      final nowLocal = DateTime(2027, 1, 1, 14);

      final events = <EnrichedPlayEvent>[
        // 3 MONTHS AGO (Oct 1 2026): Alex G (ID-less Sorry!) + Steady Artist
        _ev(
          id: 'old_alex',
          videoId: 'HcR5Rvhgygg',
          title: 'Sorry',
          artistLabel: 'Alex G',
          artists: const [ArtistRef(id: null, name: 'Alex G')],
          startedAtMs: at(2026, 10, 1),
          activeMs: 240000,
        ),
        // PREVIOUS 7 DAYS (Dec 19..25): Steady Artist (#1 by time, 5m, 1 play)
        // and Climber Artist (#2 by time, 2m, 4 plays -> #1 by plays)
        // (Alex G NOT listened in prev 7 days!)
        _ev(
          id: 'prev_steady',
          videoId: 'v_steady',
          title: 'Steady Song',
          artistLabel: 'Steady Artist',
          artists: const [ArtistRef(id: 'UC_STEADY', name: 'Steady Artist')],
          startedAtMs: at(2026, 12, 20),
          activeMs: 300000,
        ),
        for (var i = 0; i < 4; i++)
          _ev(
            id: 'prev_climber_$i',
            videoId: 'v_climber',
            title: 'Climber Song',
            artistLabel: 'Climber Artist',
            artists: const [
              ArtistRef(id: 'UC_CLIMBER', name: 'Climber Artist'),
            ],
            startedAtMs: at(2026, 12, 22, 10 + i),
            activeMs: 30000,
          ),
        // CURRENT 7 DAYS (Dec 26..Jan 1):
        // 1) Climber Artist -> #1 by Time (6m, 2 plays -> moved UP +1 by Time, DOWN -1 by Plays!)
        _ev(
          id: 'cur_climber_1',
          videoId: 'v_climber',
          title: 'Climber Song',
          artistLabel: 'Climber Artist',
          artists: const [ArtistRef(id: 'UC_CLIMBER', name: 'Climber Artist')],
          startedAtMs: at(2026, 12, 28, 12),
          activeMs: 180000,
        ),
        _ev(
          id: 'cur_climber_2',
          videoId: 'v_climber',
          title: 'Climber Song',
          artistLabel: 'Climber Artist',
          artists: const [ArtistRef(id: 'UC_CLIMBER', name: 'Climber Artist')],
          startedAtMs: at(2026, 12, 29, 12),
          activeMs: 180000,
        ),
        // 2) Alex G (verified ID -> unified with old ID-less Sorry!) -> RETURNING!
        _ev(
          id: 'cur_alex',
          videoId: 'v_alex_new',
          title: 'Gnaw',
          artistLabel: 'Alex G',
          artists: const [
            ArtistRef(id: 'UC0hN36WuiKePDc-iNDS_AaA', name: 'Alex G'),
          ],
          startedAtMs: at(2026, 12, 30, 14),
          activeMs: 300000,
        ),
        // 3) Brand New Discovery (never heard before anywhere!) -> NEW!
        for (var i = 0; i < 3; i++)
          _ev(
            id: 'cur_new_$i',
            videoId: 'v_fresh_$i',
            title: 'Fresh $i',
            artistLabel: 'Brand New Artist',
            artists: const [
              ArtistRef(id: 'UC_FRESH', name: 'Brand New Artist'),
            ],
            startedAtMs: at(2026, 12, 31, 10 + i),
            activeMs: 60000,
          ),
        // 4) Steady Artist -> #4 by Time (moved DOWN -3 by Time!)
        _ev(
          id: 'cur_steady',
          videoId: 'v_steady',
          title: 'Steady Song',
          artistLabel: 'Steady Artist',
          artists: const [ArtistRef(id: 'UC_STEADY', name: 'Steady Artist')],
          startedAtMs: at(2027, 1, 1, 10),
          activeMs: 120000,
        ),
      ];

      final week = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        timeZone: tz,
      );

      final alex = week.topArtists.firstWhere(
        (a) => a.artistId == 'UC0hN36WuiKePDc-iNDS_AaA',
      );
      expect(alex.periodStatus, ArtistPeriodStatus.returning);
      expect(alex.isReturningInPeriod, isTrue);
      expect(alex.isNewInPeriod, isFalse);
      expect(alex.rankDelta, isNull);
      expect(alex.rankDeltaPlays, isNull);

      final fresh = week.topArtists.firstWhere((a) => a.artistId == 'UC_FRESH');
      expect(fresh.periodStatus, ArtistPeriodStatus.newArtist);
      expect(fresh.isNewInPeriod, isTrue);
      expect(fresh.isReturningInPeriod, isFalse);
      expect(fresh.rankDelta, isNull);
      expect(fresh.rankDeltaPlays, isNull);

      final climber = week.topArtists.firstWhere(
        (a) => a.artistId == 'UC_CLIMBER',
      );
      expect(climber.periodStatus, ArtistPeriodStatus.none);
      expect(climber.isNewInPeriod, isFalse);
      expect(climber.isReturningInPeriod, isFalse);
      expect(climber.rankDelta, 1); // #2 -> #1 by Time
      expect(climber.rankDeltaPlays, -1); // #1 -> #2 by Plays (Fresh has 3)

      // All Time never displays NEW, RETURNING, or comparison
      final all = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(all.comparison, isNull);
      expect(
        all.topArtists.every(
          (a) =>
              a.periodStatus == ArtistPeriodStatus.none &&
              a.rankDelta == null &&
              a.rankDeltaPlays == null,
        ),
        isTrue,
      );
    });

    test('rejects single stray 10s play in prior 12-month window so comparisons and badges stay suppressed', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration(hours: 3));
      int at(int y, int m, int d) => tz.localWallToUtcMs(DateTime(y, m, d, 12));
      final nowLocal = DateTime(2027, 1, 1, 14);

      final events = <EnrichedPlayEvent>[
        // One single stray 10-second play 12 months ago -> insufficient baseline!
        _ev(
          id: 'stray',
          videoId: 'v_stray',
          title: 'Stray Tap',
          artistLabel: 'Stray Artist',
          artists: const [ArtistRef(id: 'UC_STRAY', name: 'Stray Artist')],
          startedAtMs: at(2025, 12, 30),
          activeMs: 10000,
        ),
        _ev(
          id: 'recent_1',
          videoId: 'v_recent',
          title: 'Recent Hit',
          artistLabel: 'Recent Artist',
          artists: const [ArtistRef(id: 'UC_RECENT', name: 'Recent Artist')],
          startedAtMs: at(2026, 12, 30),
          activeMs: 300000,
        ),
      ];

      final year = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last12Months,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(year.comparison?.listeningDeltaPercent, isNull);
      expect(year.comparison?.playsDeltaPercent, isNull);
      expect(
        year.topArtists.every((a) => a.periodStatus == ArtistPeriodStatus.none),
        isTrue,
      );
    });

    test('quiet vacation week (0 plays last week with 3 months prior history) suppresses % deltas but still classifies NEW vs RETURNING', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration(hours: 3));
      int at(int y, int m, int d) => tz.localWallToUtcMs(DateTime(y, m, d, 12));
      final nowLocal = DateTime(2027, 1, 1, 14);

      final events = <EnrichedPlayEvent>[
        // 3 months ago: genuine established listening history
        for (var i = 0; i < 4; i++)
          _ev(
            id: 'oct_$i',
            videoId: 'v_oct_$i',
            title: 'Oct Track $i',
            artistLabel: 'Old Favorite',
            artists: const [ArtistRef(id: 'UC_OLDFAV', name: 'Old Favorite')],
            startedAtMs: at(2026, 10, 1 + i),
            activeMs: 180000,
          ),
        // Last week (Dec 19..25): ZERO listens (vacation!)
        // This week (Dec 26..Jan 1): Old Favorite returns + Brand New discovered
        _ev(
          id: 'cur_ret',
          videoId: 'v_oct_0',
          title: 'Oct Track 0',
          artistLabel: 'Old Favorite',
          artists: const [ArtistRef(id: 'UC_OLDFAV', name: 'Old Favorite')],
          startedAtMs: at(2026, 12, 30),
          activeMs: 180000,
        ),
        _ev(
          id: 'cur_new',
          videoId: 'v_brand_new',
          title: 'New Track',
          artistLabel: 'Brand New',
          artists: const [ArtistRef(id: 'UC_NEW', name: 'Brand New')],
          startedAtMs: at(2026, 12, 31),
          activeMs: 180000,
        ),
      ];

      final week = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      // No bogus +% comparison when previous week had 0 plays
      expect(week.comparison?.listeningDeltaPercent, isNull);
      final oldFav = week.topArtists.firstWhere(
        (a) => a.artistId == 'UC_OLDFAV',
      );
      final brandNew = week.topArtists.firstWhere(
        (a) => a.artistId == 'UC_NEW',
      );
      expect(oldFav.isReturningInPeriod, isTrue);
      expect(brandNew.isNewInPeriod, isTrue);
    });
  });

  group('§3 Artist Name Preservation & Verified Metadata Resolution', () {
    test('preserves comma/ampersand artist names (Tyler, The Creator; Earth, Wind & Fire) without splitting while resolving real collaborations, apostrophes, and invalid IDs', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration.zero);
      final t0 = DateTime.utc(2026, 12, 31, 10).millisecondsSinceEpoch;

      final events = <EnrichedPlayEvent>[
        // ID-less structured "Tyler, The Creator"
        _ev(
          id: 't1',
          videoId: 'v_tyler',
          title: 'See You Again',
          artistLabel: 'Tyler, The Creator',
          artists: const [ArtistRef(id: null, name: 'Tyler, The Creator')],
          startedAtMs: t0,
          activeMs: 180000,
        ),
        // ID-less structured "Earth, Wind & Fire"
        _ev(
          id: 't2',
          videoId: 'v_ewf',
          title: 'September',
          artistLabel: 'Earth, Wind & Fire',
          artists: const [ArtistRef(id: null, name: 'Earth, Wind & Fire')],
          startedAtMs: t0 + 200000,
          activeMs: 210000,
        ),
        // Unstructured legacy snapshot "Portugal. The Man" & "Cigarettes After Sex"
        _ev(
          id: 't3',
          videoId: 'v_ptm',
          title: 'Feel It Still',
          artistLabel: 'Portugal. The Man',
          startedAtMs: t0 + 500000,
          activeMs: 160000,
        ),
        // Structured collaboration (2 objects) -> Jordana + TV Girl
        _ev(
          id: 't4',
          videoId: 'v_collab',
          title: 'Better in the Dark',
          artistLabel: 'Jordana, TV Girl',
          artists: const [
            ArtistRef(id: 'UC_JORDANA', name: 'Jordana'),
            ArtistRef(id: 'UC_TVGIRL', name: 'TV Girl'),
          ],
          startedAtMs: t0 + 700000,
          activeMs: 180000,
        ),
        // Legacy unstructured "Jordana, TV Girl" (backed by known metadata -> splits cleanly!)
        _ev(
          id: 't5',
          videoId: 'v_collab_legacy',
          title: 'Summer’s Over',
          artistLabel: 'Jordana, TV Girl',
          startedAtMs: t0 + 900000,
          activeMs: 120000,
        ),
        // Curly vs straight apostrophe + placeholder/non-artist IDs rejected!
        _ev(
          id: 't6',
          videoId: 'v_apos1',
          title: 'Apostrophe 1',
          artistLabel: 'Guns N’ Roses',
          artists: const [ArtistRef(id: 'local_fake', name: 'Guns N’ Roses')],
          startedAtMs: t0 + 1100000,
          activeMs: 100000,
        ),
        _ev(
          id: 't7',
          videoId: 'v_apos2',
          title: 'Apostrophe 2',
          artistLabel: "Guns N' Roses",
          artists: const [ArtistRef(id: 'VLPL_bad_id', name: "Guns N' Roses")],
          startedAtMs: t0 + 1300000,
          activeMs: 100000,
        ),
        // Alex G (ID-less Sorry + verified channel ID) still unifies cleanly!
        _ev(
          id: 't8',
          videoId: 'HcR5Rvhgygg',
          title: 'Sorry',
          artistLabel: 'Alex G',
          artists: const [ArtistRef(id: null, name: 'Alex G')],
          startedAtMs: t0 + 1500000,
          activeMs: 180000,
        ),
        _ev(
          id: 't9',
          videoId: 'v_alex_2',
          title: 'Sarah',
          artistLabel: 'Alex G',
          artists: const [
            ArtistRef(id: 'UC0hN36WuiKePDc-iNDS_AaA', name: 'Alex G'),
          ],
          startedAtMs: t0 + 1700000,
          activeMs: 120000,
        ),
        // Same name with 2 distinct valid verified IDs stay separate
        _ev(
          id: 't10',
          videoId: 'v_echo1',
          title: 'Echo 1',
          artistLabel: 'Echo',
          artists: const [ArtistRef(id: 'UC_ECHO_1', name: 'Echo')],
          startedAtMs: t0 + 1900000,
          activeMs: 100000,
        ),
        _ev(
          id: 't11',
          videoId: 'v_echo2',
          title: 'Echo 2',
          artistLabel: 'Echo',
          artists: const [ArtistRef(id: 'UC_ECHO_2', name: 'Echo')],
          startedAtMs: t0 + 2100000,
          activeMs: 100000,
        ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: DateTime(2027, 1, 1, 12),
        timeZone: tz,
      );

      final names = summary.topArtists.map((a) => a.artistName).toList();
      expect(names, contains('Tyler, The Creator'));
      expect(names, isNot(contains('Tyler')));
      expect(names, isNot(contains('The Creator')));

      expect(names, contains('Earth, Wind & Fire'));
      expect(names, isNot(contains('Earth')));
      expect(names, isNot(contains('Wind & Fire')));

      expect(names, contains('Portugal. The Man'));
      expect(names, isNot(contains('Jordana, TV Girl')));

      final jordana = summary.topArtists.firstWhere(
        (a) => a.artistId == 'UC_JORDANA',
      );
      final tvGirl = summary.topArtists.firstWhere(
        (a) => a.artistId == 'UC_TVGIRL',
      );
      expect(jordana.plays, 2);
      expect(jordana.totalListenedMs, 300000);
      expect(tvGirl.plays, 2);
      expect(tvGirl.totalListenedMs, 300000);

      // Guns N' Roses variants unified cleanly & rejected fake IDs (`local_`, `VLPL_`)
      final gnr = summary.topArtists.where(
        (a) => a.artistName.toLowerCase().contains('guns'),
      );
      expect(gnr, hasLength(1));
      expect(gnr.single.artistId, isNull);
      expect(gnr.single.plays, 2);

      // Alex G unified
      final alexList = summary.topArtists.where(
        (a) => a.artistName == 'Alex G',
      );
      expect(alexList, hasLength(1));
      expect(alexList.single.artistId, 'UC0hN36WuiKePDc-iNDS_AaA');
      expect(alexList.single.plays, 2);

      // Two distinct Echo verified IDs stay strictly separate
      final echos = summary.topArtists.where((a) => a.artistName == 'Echo');
      expect(echos, hasLength(2));
    });
  });

  group('§4 Multi-Year Dynamic Granularity (No 60-Month Truncation)', () {
    test('scales dynamically across 5y, 5y1m, 10y, 15y, and 25y preserving first/last listens, zero intermediate buckets, and exact totals', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration.zero);
      int at(int y, int m, int d) => tz.localWallToUtcMs(DateTime(y, m, d, 12));
      final nowLocal = DateTime(2027, 1, 1, 12);

      // 1) Exact 5 years (Jan 2022 .. Dec 2026 = 60 months) -> monthly
      final ev5y = [
        _ev(
          id: 'y5_first',
          videoId: 'v1',
          title: 'Start 5y',
          artistLabel: 'Long Artist',
          artists: const [ArtistRef(id: 'UC_LONG', name: 'Long Artist')],
          startedAtMs: at(2022, 1, 15),
          activeMs: 180000,
        ),
        _ev(
          id: 'y5_last',
          videoId: 'v2',
          title: 'End 5y',
          artistLabel: 'Long Artist',
          artists: const [ArtistRef(id: 'UC_LONG', name: 'Long Artist')],
          startedAtMs: at(2026, 12, 20),
          activeMs: 240000,
        ),
      ];
      final s5y = AnalyticsEngine.computeSummary(
        allHistoryEvents: ev5y,
        timeframe: AnalyticsTimeframe.custom,
        nowLocal: nowLocal,
        customFromMs: tz.localDayStartUtcMs(2022, 1, 1),
        customToMs: tz.localDayStartUtcMs(2027, 1, 1),
        timeZone: tz,
      );
      expect(s5y.activityGranularity, ActivityGranularity.monthly);
      expect(s5y.activityBuckets, hasLength(60));
      expect(s5y.activityBuckets.first.totalListenedMs, 180000);
      expect(s5y.activityBuckets.last.totalListenedMs, 240000);
      expect(
        s5y.activityBuckets.fold<int>(0, (s, b) => s + b.totalListenedMs),
        s5y.totalListenedMs,
      );

      // 2) 5 years 1 month (61 months: Jan 2022 .. Jan 2027) -> quarterly (NEVER drops latest!)
      final ev5y1m = [
        ...ev5y,
        _ev(
          id: 'y5_latest',
          videoId: 'v3',
          title: 'Latest 2027',
          artistLabel: 'Long Artist',
          artists: const [ArtistRef(id: 'UC_LONG', name: 'Long Artist')],
          startedAtMs: at(2027, 1, 1),
          activeMs: 300000,
        ),
      ];
      final s5y1m = AnalyticsEngine.computeSummary(
        allHistoryEvents: ev5y1m,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(s5y1m.activityGranularity, ActivityGranularity.quarterly);
      expect(s5y1m.activityBuckets.first.dayKey, '2022-Q1');
      expect(s5y1m.activityBuckets.last.dayKey, '2027-Q1');
      expect(s5y1m.activityBuckets.last.totalListenedMs, 300000);
      expect(
        s5y1m.activityBuckets.fold<int>(0, (s, b) => s + b.totalListenedMs),
        s5y1m.totalListenedMs,
      );

      // 3) 10-year history (2017 .. 2027) -> quarterly with intermediate zero buckets
      final ev10y = [
        _ev(
          id: 'y10_first',
          videoId: 'v10_1',
          title: '2017 Start',
          artistLabel: 'Long Artist',
          artists: const [ArtistRef(id: 'UC_LONG', name: 'Long Artist')],
          startedAtMs: at(2017, 2, 10),
          activeMs: 120000,
        ),
        _ev(
          id: 'y10_last',
          videoId: 'v10_2',
          title: '2027 End',
          artistLabel: 'Long Artist',
          artists: const [ArtistRef(id: 'UC_LONG', name: 'Long Artist')],
          startedAtMs: at(2027, 1, 1),
          activeMs: 180000,
        ),
      ];
      final s10y = AnalyticsEngine.computeSummary(
        allHistoryEvents: ev10y,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(s10y.activityGranularity, ActivityGranularity.quarterly);
      expect(
        s10y.activityBuckets.where((b) => b.totalListenedMs == 0).length,
        greaterThan(30),
      );
      expect(
        s10y.activityBuckets.fold<int>(0, (s, b) => s + b.totalListenedMs),
        s10y.totalListenedMs,
      );

      // 4) 15-year history (2012 .. 2027) -> semiannual
      final ev15y = [
        _ev(
          id: 'y15_first',
          videoId: 'v15_1',
          title: '2012 Start',
          artistLabel: 'Long Artist',
          startedAtMs: at(2012, 3, 10),
          activeMs: 120000,
        ),
        _ev(
          id: 'y15_last',
          videoId: 'v15_2',
          title: '2027 End',
          artistLabel: 'Long Artist',
          startedAtMs: at(2027, 1, 1),
          activeMs: 180000,
        ),
      ];
      final s15y = AnalyticsEngine.computeSummary(
        allHistoryEvents: ev15y,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(s15y.activityGranularity, ActivityGranularity.semiannual);
      expect(
        s15y.activityBuckets.fold<int>(0, (s, b) => s + b.totalListenedMs),
        s15y.totalListenedMs,
      );

      // 5) 25-year history (2002 .. 2027) -> yearly (both summary & ArtistDetail!)
      final ev25y = [
        _ev(
          id: 'y25_first',
          videoId: 'v25_1',
          title: '2002 Origin',
          artistLabel: 'Long Artist',
          artists: const [ArtistRef(id: 'UC_LONG', name: 'Long Artist')],
          startedAtMs: at(2002, 5, 1),
          activeMs: 150000,
        ),
        _ev(
          id: 'y25_last',
          videoId: 'v25_2',
          title: '2027 Now',
          artistLabel: 'Long Artist',
          artists: const [ArtistRef(id: 'UC_LONG', name: 'Long Artist')],
          startedAtMs: at(2027, 1, 1),
          activeMs: 250000,
        ),
      ];
      final s25y = AnalyticsEngine.computeSummary(
        allHistoryEvents: ev25y,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(s25y.activityGranularity, ActivityGranularity.yearly);
      expect(s25y.activityBuckets, hasLength(26)); // 2002..2027 inclusive
      expect(s25y.activityBuckets.first.dayKey, '2002');
      expect(s25y.activityBuckets.first.totalListenedMs, 150000);
      expect(s25y.activityBuckets.last.dayKey, '2027');
      expect(s25y.activityBuckets.last.totalListenedMs, 250000);
      expect(
        s25y.activityBuckets.where((b) => b.totalListenedMs == 0).length,
        24,
      );
      expect(
        s25y.activityBuckets.fold<int>(0, (s, b) => s + b.totalListenedMs),
        s25y.totalListenedMs,
      );

      final artist25y = AnalyticsEngine.buildArtistDetail(
        artistName: 'Long Artist',
        artistId: 'UC_LONG',
        allEvents: ev25y,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(artist25y.timelineGranularity, ActivityGranularity.yearly);
      expect(artist25y.timelineBuckets, hasLength(26));
      expect(
        artist25y.timelineBuckets.fold<int>(0, (s, b) => s + b.totalListenedMs),
        artist25y.totalListening.inMilliseconds,
      );
    });
  });

  group('§5 & §6 Deterministic Completer Async Race Conditions', () {
    SavedAccount makeAccount(String id, String name) => SavedAccount(
      id: id,
      displayName: name,
      addedAt: DateTime.utc(2026, 1, 1),
    );

    test('Scenario 1 — Reverse-order timeframe completion (12m -> 30d -> 7d, completing 7d -> 30d -> 12m)', () async {
      final fake = _FakeCompleterAnalyticsDataSource();
      final state = AnalyticsState(now: () => DateTime.utc(2027, 1, 1, 12));
      addTearDown(state.dispose);
      state.attachDataSource(dataSource: fake);

      final f12m = state.setTimeframe(AnalyticsTimeframe.last12Months);
      await Future<void>.delayed(Duration.zero);
      final f30d = state.setTimeframe(AnalyticsTimeframe.last30Days);
      await Future<void>.delayed(Duration.zero);
      final f7d = state.setTimeframe(AnalyticsTimeframe.last7Days);
      await Future<void>.delayed(Duration.zero);

      expect(fake.summaryRequests, hasLength(3));
      expect(
        fake.summaryRequests[0].timeframe,
        AnalyticsTimeframe.last12Months,
      );
      expect(fake.summaryRequests[1].timeframe, AnalyticsTimeframe.last30Days);
      expect(fake.summaryRequests[2].timeframe, AnalyticsTimeframe.last7Days);

      // Complete 7d FIRST
      fake.summaryRequests[2].completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.last7Days,
          minutes: 7,
        ),
      );
      await f7d;
      expect(state.displayedTimeframe, AnalyticsTimeframe.last7Days);
      expect(state.current.activeListening.inMinutes, 7);
      expect(state.loading, isFalse);

      var notificationsAfterLatest = 0;
      state.addListener(() => notificationsAfterLatest++);

      // Complete 30d SECOND -> MUST be ignored!
      fake.summaryRequests[1].completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.last30Days,
          minutes: 30,
        ),
      );
      await f30d;
      expect(state.displayedTimeframe, AnalyticsTimeframe.last7Days);
      expect(state.current.activeListening.inMinutes, 7);

      // Complete 12m LAST -> MUST be ignored!
      fake.summaryRequests[0].completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.last12Months,
          minutes: 120,
        ),
      );
      await f12m;
      expect(state.displayedTimeframe, AnalyticsTimeframe.last7Days);
      expect(state.current.activeListening.inMinutes, 7);
      expect(notificationsAfterLatest, 0);
    });

    test('Scenario 2 & §6 — Account A (12m) -> Account B (7d), A finishes last without leaking any stats onto B', () async {
      final fake = _FakeCompleterAnalyticsDataSource();
      final accounts = [
        makeAccount('acc_a', 'Alice'),
        makeAccount('acc_b', 'Bob'),
      ];
      final state = AnalyticsState(
        now: () => DateTime.utc(2027, 1, 1, 12),
        getAccounts: () => accounts,
        getActiveAccount: () => accounts.first,
      );
      addTearDown(state.dispose);
      state.attachDataSource(dataSource: fake);

      // First commit Account A with 500m
      final fInit = state.selectAccount('acc_a');
      await Future<void>.delayed(Duration.zero);
      fake.summaryRequests.last.completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.allTime,
          minutes: 500,
        ),
      );
      await fInit;
      expect(state.current.activeListening.inMinutes, 500);
      expect(state.displayedAccountId, 'acc_a');

      // Start slow 12m query on Account A
      final fA12m = state.setTimeframe(AnalyticsTimeframe.last12Months);
      await Future<void>.delayed(Duration.zero);
      final reqA12m = fake.summaryRequests.last;
      expect(reqA12m.accountId, 'acc_a');

      // Switch to Account B BEFORE A finishes -> switching guard hides A cleanly!
      final fSwitchB = state.selectAccount('acc_b');
      expect(state.isSwitchingAccount, isTrue);
      expect(state.selectedAccountId, 'acc_b');
      expect(state.displayedAccountId, 'acc_a');

      // Select 7d on Account B
      final fB7d = state.setTimeframe(AnalyticsTimeframe.last7Days);
      await Future<void>.delayed(Duration.zero);
      final reqB7d = fake.summaryRequests.last;
      expect(reqB7d.accountId, 'acc_b');
      expect(reqB7d.timeframe, AnalyticsTimeframe.last7Days);

      // Complete B 7d first
      reqB7d.completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.last7Days,
          minutes: 42,
        ),
      );
      await fB7d;
      expect(state.isSwitchingAccount, isFalse);
      expect(state.displayedAccountId, 'acc_b');
      expect(state.displayedTimeframe, AnalyticsTimeframe.last7Days);
      expect(state.current.activeListening.inMinutes, 42);

      // Complete stale Account A 12m & Account B intermediate request LAST
      reqA12m.completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.last12Months,
          minutes: 999,
        ),
      );
      for (final r in fake.summaryRequests) {
        if (!r.completer.isCompleted) {
          r.completer.complete(
            _summaryWithDuration(timeframe: r.timeframe, minutes: 777),
          );
        }
      }
      await Future.wait([fA12m, fSwitchB]);

      expect(state.displayedAccountId, 'acc_b');
      expect(state.displayedTimeframe, AnalyticsTimeframe.last7Days);
      expect(state.current.activeListening.inMinutes, 42);
    });

    test('Scenario 3 — Stale query throwing an error after newer query succeeded never corrupts data, error state, or loading', () async {
      final fake = _FakeCompleterAnalyticsDataSource();
      final state = AnalyticsState(now: () => DateTime.utc(2027, 1, 1, 12));
      addTearDown(state.dispose);
      state.attachDataSource(dataSource: fake);

      final f1 = state.setTimeframe(AnalyticsTimeframe.last12Months);
      await Future<void>.delayed(Duration.zero);
      final f2 = state.setTimeframe(AnalyticsTimeframe.last7Days);
      await Future<void>.delayed(Duration.zero);

      // Query 2 succeeds first
      fake.summaryRequests[1].completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.last7Days,
          minutes: 15,
        ),
      );
      await f2;
      expect(state.current.activeListening.inMinutes, 15);
      expect(state.loading, isFalse);
      expect(state.lastResult, isA<CommandSuccess<AnalyticsSummary>>());

      var extraNotifications = 0;
      state.addListener(() => extraNotifications++);

      // Query 1 fails LATER
      fake.summaryRequests[0].completer.completeError(
        StateError('Delayed SQLite failure'),
      );
      await f1;

      expect(state.current.activeListening.inMinutes, 15);
      expect(state.displayedTimeframe, AnalyticsTimeframe.last7Days);
      expect(state.loading, isFalse);
      expect(state.lastResult, isA<CommandSuccess<AnalyticsSummary>>());
      expect(extraNotifications, 0);
    });

    test('Scenario 5 — Recent Sessions out-of-order search, filter, and page vs timeframe switch always keep latest selection', () async {
      final fake = _FakeCompleterAnalyticsDataSource()
        ..deferSummary = false
        ..deferSessionsPage = true;
      final state = AnalyticsState(now: () => DateTime.utc(2027, 1, 1, 12));
      addTearDown(state.dispose);
      state.attachDataSource(dataSource: fake);

      ListeningSessionRecord makeSess(String id, String title) =>
          ListeningSessionRecord(
            id: id,
            deviceId: 'd1',
            videoId: 'v_$id',
            title: title,
            artistLabel: 'Artist',
            startedAtMs: 1000,
            endedAtMs: 61000,
            activeMs: 60000,
            trackDurationMs: 60000,
            outcome: PlayEventOutcome.completed,
            offline: false,
            source: AnalyticsSource.home,
            appVersion: '1.6.0',
            createdAtMs: 1000,
            updatedAtMs: 61000,
          );

      // Rapid search: 'alpha' then 'beta'; complete 'beta' first, 'alpha' last
      final fAlpha = state.setSessionSearchQuery('alpha');
      final fBeta = state.setSessionSearchQuery('beta');
      await Future<void>.delayed(Duration.zero);
      expect(fake.sessionPageRequests, hasLength(2));

      fake.sessionPageRequests[1].completer.complete((
        items: [makeSess('b1', 'Beta Song')],
        totalCount: 1,
      ));
      await fBeta;
      expect(state.pagedRecentSessions.single.title, 'Beta Song');
      expect(state.totalRecentSessions, 1);

      // Stale 'alpha' finishes late -> MUST NOT overwrite 'beta'!
      fake.sessionPageRequests[0].completer.complete((
        items: [makeSess('a1', 'Alpha Song'), makeSess('a2', 'Alpha 2')],
        totalCount: 25,
      ));
      await fAlpha;
      expect(state.pagedRecentSessions.single.title, 'Beta Song');
      expect(state.totalRecentSessions, 1);
      expect(state.loadingSessionsPage, isFalse);

      // Rapid filter + page request while timeframe switches!
      fake.sessionPageRequests.clear();
      final fFilter1 = state.setSessionOutcomeFilter(
        SessionOutcomeFilter.skipped,
      );
      final fFilter2 = state.setSessionOriginFilter(
        SessionPlaybackOriginFilter.offline,
      );
      final fTfSwitch = state.setTimeframe(AnalyticsTimeframe.last7Days);
      await Future<void>.delayed(Duration.zero);

      // Complete the latest timeframe switch's session page FIRST
      final latestPageReq = fake.sessionPageRequests.last;
      latestPageReq.completer.complete((
        items: [makeSess('w1', 'Week Offline Skipped')],
        totalCount: 1,
      ));
      await fTfSwitch;
      expect(state.pagedRecentSessions.single.title, 'Week Offline Skipped');
      expect(state.recentSessionsPage, 0);

      // Now complete earlier filter requests late -> MUST NOT overwrite!
      for (final r in fake.sessionPageRequests) {
        if (!r.completer.isCompleted) {
          r.completer.complete((
            items: [makeSess('old', 'Stale Result')],
            totalCount: 99,
          ));
        }
      }
      await Future.wait([fFilter1, fFilter2]);
      expect(state.pagedRecentSessions.single.title, 'Week Offline Skipped');
      expect(state.totalRecentSessions, 1);
    });

    test('Scenario 6 — Stale hero/cover palette extraction from previous timeframe NEVER overwrites newer timeframe palette', () async {
      final fake = _FakeCompleterAnalyticsDataSource()..deferSummary = false;
      final paletteCompleters = <String, Completer<TrackPalette>>{};
      final state = AnalyticsState(now: () => DateTime.utc(2027, 1, 1, 12));
      addTearDown(state.dispose);
      state.attachDataSource(
        dataSource: fake,
        extractPaletteForUrl: (url) => paletteCompleters
            .putIfAbsent(url, Completer<TrackPalette>.new)
            .future,
      );

      const palA = TrackPalette(
        dominantArgb: 0xFF112233,
        vibrantArgb: 0xFFAA1111,
        mutedArgb: 0xFF443333,
        darkSurfaceArgb: 0xFF0A0F14,
        lightAccentArgb: 0xFFFF8888,
        onDarkSurfaceArgb: 0xFFFFFFFF,
        onDarkContrastRatio: 12.0,
        isFallback: false,
      );
      const palB = TrackPalette(
        dominantArgb: 0xFF334455,
        vibrantArgb: 0xFF11AA44,
        mutedArgb: 0xFF334433,
        darkSurfaceArgb: 0xFF101814,
        lightAccentArgb: 0xFF88FFAA,
        onDarkSurfaceArgb: 0xFFFFFFFF,
        onDarkContrastRatio: 12.0,
        isFallback: false,
      );

      // Load Period A (12m) with cover A (palette extraction stays pending!)
      fake.deferSummary = true;
      final fA = state.setTimeframe(AnalyticsTimeframe.last12Months);
      await Future<void>.delayed(Duration.zero);
      fake.summaryRequests.last.completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.last12Months,
          minutes: 100,
          topTrackVideoId: 'vidA',
          topTrackThumb: 'https://img.example/coverA.jpg',
        ),
      );
      await fA;
      await Future<void>.delayed(Duration.zero);
      expect(
        paletteCompleters.containsKey('https://img.example/coverA.jpg'),
        isTrue,
      );

      // Switch to Period B (7d) with cover B
      final fB = state.setTimeframe(AnalyticsTimeframe.last7Days);
      await Future<void>.delayed(Duration.zero);
      fake.summaryRequests.last.completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.last7Days,
          minutes: 20,
          topTrackVideoId: 'vidB',
          topTrackThumb: 'https://img.example/coverB.jpg',
        ),
      );
      await fB;
      await Future<void>.delayed(Duration.zero);
      expect(
        paletteCompleters.containsKey('https://img.example/coverB.jpg'),
        isTrue,
      );

      // Complete Period B's palette FIRST -> heroPalette becomes palB
      paletteCompleters['https://img.example/coverB.jpg']!.complete(palB);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(state.heroPalette?.vibrantArgb, palB.vibrantArgb);

      // Complete stale Period A's palette LAST -> MUST NOT overwrite palB!
      paletteCompleters['https://img.example/coverA.jpg']!.complete(palA);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(state.heroPalette?.vibrantArgb, palB.vibrantArgb);
    });

    test('§6 loadHourDrillDown uses committed displayed range bounds even while a new filter is pending', () async {
      final fake = _FakeCompleterAnalyticsDataSource();
      final fixedNow = DateTime.utc(2027, 1, 1, 12);
      final state = AnalyticsState(now: () => fixedNow);
      addTearDown(state.dispose);
      state.attachDataSource(dataSource: fake);

      // Commit 7 Days first
      final f7d = state.setTimeframe(AnalyticsTimeframe.last7Days);
      await Future<void>.delayed(Duration.zero);
      fake.summaryRequests.last.completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.last7Days,
          minutes: 10,
        ),
      );
      await f7d;
      final (
        _,
        _,
        expected7dFromMs,
        expected7dToMs,
      ) = AnalyticsDao.resolveRange(
        timeframe: AnalyticsTimeframe.last7Days,
        nowUtc: fixedNow,
      );

      // Start switching to 12 Months (remains pending!)
      final f12m = state.setTimeframe(AnalyticsTimeframe.last12Months);
      await Future<void>.delayed(Duration.zero);
      expect(state.timeframe, AnalyticsTimeframe.last12Months);
      expect(state.displayedTimeframe, AnalyticsTimeframe.last7Days);

      // Calling loadHourDrillDown MUST still query the committed 7d bounds!
      await state.loadHourDrillDown(label: '10:00', hour: 10);
      expect(fake.hourDrillDownCalls.last.fromMs, expected7dFromMs);
      expect(fake.hourDrillDownCalls.last.toMs, expected7dToMs);

      // Cleanly complete pending 12m request
      fake.summaryRequests.last.completer.complete(
        _summaryWithDuration(
          timeframe: AnalyticsTimeframe.last12Months,
          minutes: 200,
        ),
      );
      await f12m;
    });
  });
}
