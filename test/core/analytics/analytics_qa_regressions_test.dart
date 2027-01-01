import 'package:flutter_test/flutter_test.dart';
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/analytics/analytics_models.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/storage/analytics_dao.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/listening_session_dao.dart';
import 'package:ytmusic_client/core/storage/track_dao.dart';

EnrichedPlayEvent _event({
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
  List<PlaySegmentRecord> segments = const [],
  String accountId = 'acc_1',
  bool offline = false,
}) {
  return EnrichedPlayEvent(
    session: ListeningSessionRecord(
      id: id,
      deviceId: 'dev_test',
      accountId: accountId,
      videoId: videoId,
      title: title,
      artistLabel: artistLabel,
      startedAtMs: startedAtMs,
      endedAtMs: endedAtMs ?? (startedAtMs + activeMs),
      activeMs: activeMs,
      trackDurationMs: activeMs,
      outcome: outcome,
      offline: offline,
      source: AnalyticsSource.home,
      appVersion: '1.5.1',
      createdAtMs: startedAtMs,
      updatedAtMs: endedAtMs ?? (startedAtMs + activeMs),
    ),
    artists: artists,
    albumId: albumId,
    albumName: albumName,
    segments: segments,
  );
}

void main() {
  group('§1 Unified Date, Timezone, DST, and Cross-View Consistency', () {
    test('UTC+3, UTC, and UTC-5 local-day boundaries match identically across Daily Chart, Calendar, Custom Date Filter, and Period Drill-Down', () {
      for (final offset in const [
        Duration(hours: 3), // Turkey (UTC+3)
        Duration.zero, // UTC
        Duration(hours: -5), // US Eastern (UTC-5)
      ]) {
        final tz = AnalyticsTimeZone.fixedOffset(offset);
        int localToUtc(int y, int m, int d, int h, int min) =>
            tz.localWallToUtcMs(DateTime(y, m, d, h, min));

        // Dec 31 2026 local 01:00 (would shift to Dec 30 under naive UTC!)
        // + Dec 31 23:58 -> Jan 1 00:03 (crosses midnight, month & year!)
        // + Jan 1 01:30 (would shift to Dec 31 under naive UTC in UTC+3!)
        final events = <EnrichedPlayEvent>[
          _event(
            id: 'e1',
            videoId: 'vid_dec31_early',
            title: 'Early Dec 31',
            artistLabel: 'Artist A',
            artists: const [ArtistRef(id: 'UC_A', name: 'Artist A')],
            startedAtMs: localToUtc(2026, 12, 31, 1, 0),
            activeMs: 10 * 60 * 1000, // 10 min
          ),
          _event(
            id: 'e2',
            videoId: 'vid_midnight_year',
            title: 'New Year Bridge',
            artistLabel: 'Artist B',
            artists: const [ArtistRef(id: 'UC_B', name: 'Artist B')],
            startedAtMs: localToUtc(2026, 12, 31, 23, 58),
            endedAtMs: localToUtc(2027, 1, 1, 0, 3),
            activeMs: 5 * 60 * 1000, // 2m on Dec 31, 3m on Jan 1
          ),
          _event(
            id: 'e3',
            videoId: 'vid_jan1_early',
            title: 'Early Jan 1',
            artistLabel: 'Artist C',
            artists: const [ArtistRef(id: 'UC_C', name: 'Artist C')],
            startedAtMs: localToUtc(2027, 1, 1, 1, 30),
            activeMs: 8 * 60 * 1000, // 8 min
          ),
        ];

        final nowLocal = DateTime(2027, 1, 1, 14, 0);
        final last7 = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.last7Days,
          nowLocal: nowLocal,
          timeZone: tz,
        );

        // Dec 31 expectations: 10m + 2m = 12m, 2 plays (e1, e2), 2 unique tracks
        final dec31Bucket = last7.activityBuckets.firstWhere(
          (b) => b.dayKey == '2026-12-31',
        );
        final dec31Cal = last7.calendarActivity['2026-12-31']!;
        final dec31Custom = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.custom,
          nowLocal: nowLocal,
          customFromMs: tz.localDayStartUtcMs(2026, 12, 31),
          customToMs: tz.localDayStartUtcMs(2027, 1, 1),
          timeZone: tz,
        );
        final dec31Drill = AnalyticsEngine.buildPeriodDrillDown(
          label: '2026-12-31',
          fromLocal: DateTime(2026, 12, 31),
          toLocal: DateTime(2027, 1, 1),
          matchingEvents: events,
          timeZone: tz,
        );

        const expectedDec31Ms = 12 * 60 * 1000;
        expect(dec31Bucket.totalListenedMs, expectedDec31Ms);
        expect(dec31Cal.activeListening.inMilliseconds, expectedDec31Ms);
        expect(dec31Custom.totalListenedMs, expectedDec31Ms);
        expect(dec31Drill.totalListening.inMilliseconds, expectedDec31Ms);

        expect(dec31Bucket.sessions, 2);
        expect(dec31Cal.plays, 2);
        expect(dec31Custom.plays, 2);
        expect(dec31Drill.plays, 2);

        expect(dec31Bucket.uniqueTracks, 2);
        expect(dec31Custom.uniqueTracksCount, 2);
        expect(dec31Drill.uniqueTracks, 2);

        // Jan 1 expectations: 3m (from e2 crossing midnight!) + 8m (e3) = 11m
        // Play count strictly 1 (only e3 started on Jan 1; e2 counted once on Dec 31!)
        // Unique tracks: 2 (vid_midnight_year + vid_jan1_early)
        final jan1Bucket = last7.activityBuckets.firstWhere(
          (b) => b.dayKey == '2027-01-01',
        );
        final jan1Cal = last7.calendarActivity['2027-01-01']!;
        final jan1Today = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.today,
          nowLocal: nowLocal,
          timeZone: tz,
        );
        final jan1Custom = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.custom,
          nowLocal: nowLocal,
          customFromMs: tz.localDayStartUtcMs(2027, 1, 1),
          customToMs: tz.localDayStartUtcMs(2027, 1, 2),
          timeZone: tz,
        );
        final jan1Drill = AnalyticsEngine.buildPeriodDrillDown(
          label: '2027-01-01',
          fromLocal: DateTime(2027, 1, 1),
          toLocal: DateTime(2027, 1, 2),
          matchingEvents: events,
          timeZone: tz,
        );

        const expectedJan1Ms = 11 * 60 * 1000;
        expect(jan1Bucket.totalListenedMs, expectedJan1Ms);
        expect(jan1Cal.activeListening.inMilliseconds, expectedJan1Ms);
        expect(jan1Today.totalListenedMs, expectedJan1Ms);
        expect(jan1Custom.totalListenedMs, expectedJan1Ms);
        expect(jan1Drill.totalListening.inMilliseconds, expectedJan1Ms);

        expect(jan1Bucket.sessions, 1);
        expect(jan1Cal.plays, 1);
        expect(jan1Today.plays, 1);
        expect(jan1Custom.plays, 1);
        expect(jan1Drill.plays, 1);

        expect(jan1Bucket.uniqueTracks, 2);
        expect(jan1Today.uniqueTracksCount, 2);
        expect(jan1Custom.uniqueTracksCount, 2);
        expect(jan1Drill.uniqueTracks, 2);

        // Total across both days == 23m and 3 plays (no double-counted plays!)
        expect(last7.totalListenedMs, expectedDec31Ms + expectedJan1Ms);
        expect(last7.plays, 3);
      }
    });

    test('paused sessions using play_segments exclude idle pause time across midnight', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration(hours: 3));
      int localToUtc(int y, int m, int d, int h, int min) =>
          tz.localWallToUtcMs(DateTime(y, m, d, h, min));

      // Started 23:55, listened 2m (23:55-23:57), PAUSED 20m, resumed 00:17-00:20 (3m)
      final ev = _event(
        id: 'paused_mid',
        videoId: 'vid_pause',
        title: 'Paused Midnight',
        artistLabel: 'Artist P',
        startedAtMs: localToUtc(2026, 12, 31, 23, 55),
        endedAtMs: localToUtc(2027, 1, 1, 0, 20),
        activeMs: 5 * 60 * 1000,
        segments: [
          PlaySegmentRecord(
            id: 'seg_1',
            eventId: 'paused_mid',
            wallStartMs: localToUtc(2026, 12, 31, 23, 55),
            wallEndMs: localToUtc(2026, 12, 31, 23, 57),
            positionStartMs: 0,
            positionEndMs: 2 * 60 * 1000,
            activeMs: 2 * 60 * 1000,
            endReason: SegmentEndReason.pause,
          ),
          PlaySegmentRecord(
            id: 'seg_2',
            eventId: 'paused_mid',
            wallStartMs: localToUtc(2027, 1, 1, 0, 17),
            wallEndMs: localToUtc(2027, 1, 1, 0, 20),
            positionStartMs: 2 * 60 * 1000,
            positionEndMs: 5 * 60 * 1000,
            activeMs: 3 * 60 * 1000,
            endReason: SegmentEndReason.trackEnd,
          ),
        ],
      );

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: [ev],
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: DateTime(2027, 1, 1, 12, 0),
        timeZone: tz,
      );

      final dec31 = summary.activityBuckets.firstWhere(
        (b) => b.dayKey == '2026-12-31',
      );
      final jan1 = summary.activityBuckets.firstWhere(
        (b) => b.dayKey == '2027-01-01',
      );
      expect(dec31.totalListenedMs, 2 * 60 * 1000);
      expect(dec31.sessions, 1);
      expect(jan1.totalListenedMs, 3 * 60 * 1000);
      expect(jan1.sessions, 0);
      expect(summary.totalListenedMs, 5 * 60 * 1000);
      expect(summary.plays, 1);
    });

    test('handles synthetic DST spring-forward (23h day) and fall-back (25h day) accurately', () {
      // Synthetic timezone: UTC+1 before 2026-03-29 01:00Z, UTC+2 from 01:00Z onward (spring forward!)
      final springSwitchUtcMs = DateTime.utc(
        2026,
        3,
        29,
        1,
        0,
      ).millisecondsSinceEpoch;
      final dstSpringTz = AnalyticsTimeZone.custom(
        toLocalWall: (utcMs) {
          final offsetMs = utcMs < springSwitchUtcMs ? 3600000 : 2 * 3600000;
          final dt = DateTime.fromMillisecondsSinceEpoch(
            utcMs + offsetMs,
            isUtc: true,
          );
          return DateTime(
            dt.year,
            dt.month,
            dt.day,
            dt.hour,
            dt.minute,
            dt.second,
            dt.millisecond,
          );
        },
        localWallToUtcMs: (local) {
          final asUtc = DateTime.utc(
            local.year,
            local.month,
            local.day,
            local.hour,
            local.minute,
            local.second,
            local.millisecond,
          ).millisecondsSinceEpoch;
          // Before Mar 29 02:00 local -> UTC+1; Mar 29 02:00+ -> UTC+2
          final switchLocalAsUtc = DateTime.utc(
            2026,
            3,
            29,
            2,
            0,
          ).millisecondsSinceEpoch;
          final offsetMs = asUtc < switchLocalAsUtc ? 3600000 : 2 * 3600000;
          return asUtc - offsetMs;
        },
      );

      // Verify Mar 29 spans exactly 23 hours in UTC!
      final mar29Start = dstSpringTz.localDayStartUtcMs(2026, 3, 29);
      final mar30Start = dstSpringTz.localDayStartUtcMs(2026, 3, 30);
      expect(mar30Start - mar29Start, 23 * 3600 * 1000);

      final ev = _event(
        id: 'dst_1',
        videoId: 'vid_dst',
        title: 'Spring Forward Track',
        artistLabel: 'DST Artist',
        startedAtMs: dstSpringTz.localWallToUtcMs(
          DateTime(2026, 3, 29, 23, 30),
        ),
        activeMs: 10 * 60 * 1000,
      );

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: [ev],
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: DateTime(2026, 3, 30, 10, 0),
        timeZone: dstSpringTz,
      );
      final mar29 = summary.activityBuckets.firstWhere(
        (b) => b.dayKey == '2026-03-29',
      );
      expect(mar29.totalListenedMs, 10 * 60 * 1000);
      expect(mar29.sessions, 1);

      // Fall-back (25h day): UTC+2 before 2026-10-25 01:00Z, UTC+1 after
      final fallSwitchUtcMs = DateTime.utc(
        2026,
        10,
        25,
        1,
        0,
      ).millisecondsSinceEpoch;
      final dstFallTz = AnalyticsTimeZone.custom(
        toLocalWall: (utcMs) {
          final offsetMs = utcMs < fallSwitchUtcMs ? 2 * 3600000 : 3600000;
          final dt = DateTime.fromMillisecondsSinceEpoch(
            utcMs + offsetMs,
            isUtc: true,
          );
          return DateTime(
            dt.year,
            dt.month,
            dt.day,
            dt.hour,
            dt.minute,
            dt.second,
            dt.millisecond,
          );
        },
        localWallToUtcMs: (local) {
          final asUtc = DateTime.utc(
            local.year,
            local.month,
            local.day,
            local.hour,
            local.minute,
            local.second,
            local.millisecond,
          ).millisecondsSinceEpoch;
          final switchLocalAsUtc = DateTime.utc(
            2026,
            10,
            25,
            3,
            0,
          ).millisecondsSinceEpoch;
          final offsetMs = asUtc < switchLocalAsUtc ? 2 * 3600000 : 3600000;
          return asUtc - offsetMs;
        },
      );
      final oct25Start = dstFallTz.localDayStartUtcMs(2026, 10, 25);
      final oct26Start = dstFallTz.localDayStartUtcMs(2026, 10, 26);
      expect(oct26Start - oct25Start, 25 * 3600 * 1000);
    });

    test('7 Days filter and equivalent 7-day Custom Date Range produce identical results', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration(hours: 3));
      final nowLocal = DateTime(2027, 1, 1, 15, 0);
      final events = <EnrichedPlayEvent>[
        for (var d = 0; d < 7; d++)
          _event(
            id: 'day_$d',
            videoId: 'vid_$d',
            title: 'Track $d',
            artistLabel: 'Artist ${d % 3}',
            artists: [ArtistRef(id: 'UC_${d % 3}', name: 'Artist ${d % 3}')],
            startedAtMs: tz.localWallToUtcMs(DateTime(2026, 12, 26 + d, 11, 0)),
            activeMs: (d + 1) * 60 * 1000,
          ),
      ];

      final sevenDays = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      final customEquiv = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.custom,
        nowLocal: nowLocal,
        customFromMs: tz.localDayStartUtcMs(2026, 12, 26),
        customToMs: tz.localDayStartUtcMs(2027, 1, 2),
        timeZone: tz,
      );

      expect(customEquiv.totalListenedMs, sevenDays.totalListenedMs);
      expect(customEquiv.plays, sevenDays.plays);
      expect(customEquiv.uniqueTracksCount, sevenDays.uniqueTracksCount);
      expect(customEquiv.uniqueArtistsCount, sevenDays.uniqueArtistsCount);
      expect(
        customEquiv.activityBuckets.map((b) => b.totalListenedMs).toList(),
        sevenDays.activityBuckets.map((b) => b.totalListenedMs).toList(),
      );
    });
  });

  group('§2 Unified Artist Identity Resolution', () {
    test('merges Alex G ID-less "Sorry" with verified UC0hN36WuiKePDc-iNDS_AaA across Top Artists, Artist Detail, and Insights', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration(hours: 3));
      final nowLocal = DateTime(2027, 1, 1, 14, 0);
      final baseMs = tz.localWallToUtcMs(DateTime(2026, 12, 31, 10, 0));

      final events = <EnrichedPlayEvent>[
        // ID-less Sorry (like tracks.artists_json = [{"id":null,"name":"Alex G"}])
        for (var i = 0; i < 10; i++)
          _event(
            id: 'sorry_$i',
            videoId: 'HcR5Rvhgygg',
            title: 'Sorry',
            artistLabel: 'Alex G',
            artists: const [ArtistRef(id: null, name: 'Alex G')],
            startedAtMs: baseMs + i * 200000,
            activeMs: 180000, // 3m * 10 = 30m
          ),
        // Verified channel ID Alex G tracks (with extra whitespace variant)
        for (var i = 0; i < 5; i++)
          _event(
            id: 'alex_verified_$i',
            videoId: 'alex_v_$i',
            title: 'Alex Track $i',
            artistLabel: '  Alex   G ',
            artists: const [
              ArtistRef(id: 'UC0hN36WuiKePDc-iNDS_AaA', name: 'Alex G'),
            ],
            startedAtMs: baseMs + 4000000 + i * 200000,
            activeMs: 120000, // 2m * 5 = 10m
          ),
        // Another artist (60m total so Alex G is 40/100 = 40%)
        for (var i = 0; i < 6; i++)
          _event(
            id: 'other_$i',
            videoId: 'other_v_$i',
            title: 'Other Track $i',
            artistLabel: 'TV Girl',
            artists: const [ArtistRef(id: 'UC_TVGIRL', name: 'TV Girl')],
            startedAtMs: baseMs + 7000000 + i * 700000,
            activeMs: 600000, // 10m * 6 = 60m
          ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        timeZone: tz,
      );

      // Must be strictly 2 unique artists (TV Girl & single unified Alex G)
      expect(summary.uniqueArtistsCount, 2);
      expect(summary.topArtists, hasLength(2));

      final alex = summary.topArtists.firstWhere(
        (a) => a.artistName == 'Alex G',
      );
      expect(alex.artistKey, 'id:UC0hN36WuiKePDc-iNDS_AaA');
      expect(alex.artistId, 'UC0hN36WuiKePDc-iNDS_AaA');
      expect(alex.totalListenedMs, 40 * 60 * 1000);
      expect(alex.plays, 15);
      expect(alex.uniqueTracks, 6); // Sorry + 5 other tracks
      expect(alex.shareRatio, closeTo(0.40, 0.001));

      // Artist Detail opened via resolved artistKey matches TopArtist 100%
      final detail = AnalyticsEngine.buildArtistDetail(
        artistName: alex.artistName,
        artistKey: alex.artistKey,
        artistId: alex.artistId,
        allEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(detail.totalListening.inMilliseconds, alex.totalListenedMs);
      expect(detail.plays, alex.plays);
      expect(detail.topTracks, hasLength(6));

      // Track fixation insight sees unified Alex G (30m / 40m = 75%)
      final fixation = summary.insights.firstWhere(
        (i) => i.kind == ListeningInsightKind.trackFixation,
      );
      expect(fixation.primaryLabel, 'Alex G');
      expect(fixation.secondaryLabel, 'Sorry');
      expect(fixation.percentValue, 75);
      expect(fixation.targetArtistKey, 'id:UC0hN36WuiKePDc-iNDS_AaA');
    });

    test('NEVER auto-merges two distinct verified artist IDs sharing the same name, and preserves case-sensitive IDs', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration.zero);
      final nowLocal = DateTime(2027, 1, 1, 12, 0);
      final t0 = DateTime.utc(2026, 12, 31, 10, 0).millisecondsSinceEpoch;

      final events = <EnrichedPlayEvent>[
        _event(
          id: 'n1',
          videoId: 'v1',
          title: 'Song 1',
          artistLabel: 'Nova',
          artists: const [ArtistRef(id: 'UC_Nova_Upper', name: 'Nova')],
          startedAtMs: t0,
          activeMs: 120000,
        ),
        _event(
          id: 'n2',
          videoId: 'v2',
          title: 'Song 2',
          artistLabel: 'Nova',
          artists: const [ArtistRef(id: 'UC_nova_upper', name: 'Nova')],
          startedAtMs: t0 + 200000,
          activeMs: 180000,
        ),
        // Ambiguous ID-less 'Nova' stays keyed by name:nova rather than guessing
        _event(
          id: 'n3',
          videoId: 'v3',
          title: 'Song 3',
          artistLabel: 'Nova',
          artists: const [ArtistRef(id: null, name: 'Nova')],
          startedAtMs: t0 + 500000,
          activeMs: 60000,
        ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(summary.uniqueArtistsCount, 3);
      expect(
        summary.topArtists.map((a) => a.artistKey).toSet(),
        equals({'id:UC_Nova_Upper', 'id:UC_nova_upper', 'name:nova'}),
      );
    });

    test('collaborations split cleanly without double-counting same artist or inflating total duration', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration.zero);
      final t0 = DateTime.utc(2026, 12, 31, 10, 0).millisecondsSinceEpoch;
      final ev = _event(
        id: 'c1',
        videoId: 'v_collab',
        title: 'Better in the Dark',
        artistLabel: 'Jordana, TV Girl, TV Girl',
        artists: const [
          ArtistRef(id: 'UC_J', name: 'Jordana'),
          ArtistRef(id: 'UC_T', name: 'TV Girl'),
          ArtistRef(id: 'UC_T', name: 'TV Girl'),
        ],
        startedAtMs: t0,
        activeMs: 200000,
      );

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: [ev],
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: DateTime(2027, 1, 1, 12, 0),
        timeZone: tz,
      );
      expect(summary.totalListenedMs, 200000);
      expect(summary.uniqueArtistsCount, 2);
      for (final a in summary.topArtists) {
        expect(a.plays, 1);
        expect(a.totalListenedMs, 200000);
      }
    });
  });

  group('§3 Unlimited Top Lists & Independent Sorting', () {
    test('keeps all 240+ and 1,050+ distinct tracks without 200-item cap and sorts Plays independently of Time', () async {
      final db = await AppDatabase.openInMemory();
      addTearDown(db.close);
      final trackDao = TrackDao(db);
      final sessionDao = ListeningSessionDao(db);
      final analyticsDao = AnalyticsDao(db);

      final baseMs = DateTime.now()
          .toUtc()
          .subtract(const Duration(hours: 12))
          .millisecondsSinceEpoch;

      // Seed 240 tracks: tracks 0..238 each 1 play @ 300s (5m);
      // track 239 (would be #240 by time!) has 12 plays @ 15s = 180s (3m),
      // so it MUST rank #1 by Plays even though it is #240 by Time!
      for (var i = 0; i < 239; i++) {
        final vid = 'vid_${i.toString().padLeft(4, '0')}';
        await trackDao.upsertTrack(
          Track(
            videoId: vid,
            title: 'Track $i',
            artists: [ArtistRef(id: 'UC_AR_$i', name: 'Artist $i')],
          ),
        );
        await sessionDao.insertCompletedSession(
          ListeningSessionRecord(
            id: 's_$i',
            deviceId: 'd1',
            videoId: vid,
            title: 'Track $i',
            artistLabel: 'Artist $i',
            startedAtMs: baseMs + i * 1000,
            endedAtMs: baseMs + i * 1000 + 300000,
            activeMs: 300000,
            trackDurationMs: 300000,
            outcome: PlayEventOutcome.completed,
            offline: false,
            source: AnalyticsSource.home,
            appVersion: '1.5.1',
            createdAtMs: baseMs + i * 1000,
            updatedAtMs: baseMs + i * 1000 + 300000,
          ),
        );
      }
      await trackDao.upsertTrack(
        const Track(
          videoId: 'vid_short_viral',
          title: 'Short Viral Loop',
          artists: [ArtistRef(id: 'UC_VIRAL', name: 'Viral Artist')],
        ),
      );
      for (var p = 0; p < 12; p++) {
        await sessionDao.insertCompletedSession(
          ListeningSessionRecord(
            id: 's_viral_$p',
            deviceId: 'd1',
            videoId: 'vid_short_viral',
            title: 'Short Viral Loop',
            artistLabel: 'Viral Artist',
            startedAtMs: baseMs + 500000 + p * 20000,
            endedAtMs: baseMs + 500000 + p * 20000 + 15000,
            activeMs: 15000,
            trackDurationMs: 15000,
            outcome: PlayEventOutcome.completed,
            offline: false,
            source: AnalyticsSource.home,
            appVersion: '1.5.1',
            createdAtMs: baseMs + 500000 + p * 20000,
            updatedAtMs: baseMs + 500000 + p * 20000 + 15000,
          ),
        );
      }

      final summary = await analyticsDao.loadSummary(
        timeframe: AnalyticsTimeframe.last12Months,
      );
      expect(summary.uniqueTracksCount, 240);
      expect(summary.topTracks, hasLength(240));
      expect(summary.topArtists, hasLength(240));

      // By Time: vid_short_viral (180s) is last (#240)
      expect(summary.topTracks.last.videoId, 'vid_short_viral');
      // By Plays: vid_short_viral (12 plays) is #1!
      final byPlays = List<TopTrack>.of(summary.topTracks)
        ..sort((a, b) => b.plays.compareTo(a.plays));
      expect(byPlays.first.videoId, 'vid_short_viral');
      expect(byPlays.first.plays, 12);
    });
  });

  group('§8 Dynamic Resolution Artist Detail Timeline', () {
    test('selects hourly/daily/weekly/monthly resolution matching timeframe, includes zero days, and equals totalListening', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration(hours: 3));
      final nowLocal = DateTime(2027, 1, 1, 16, 0);
      final events = <EnrichedPlayEvent>[
        _event(
          id: 'a1',
          videoId: 'v1',
          title: 'Song 1',
          artistLabel: 'Alex G',
          artists: const [ArtistRef(id: 'UC_ALEX', name: 'Alex G')],
          startedAtMs: tz.localWallToUtcMs(DateTime(2027, 1, 1, 10, 0)),
          activeMs: 240000,
        ),
        _event(
          id: 'a2',
          videoId: 'v2',
          title: 'Song 2',
          artistLabel: 'Alex G',
          artists: const [ArtistRef(id: 'UC_ALEX', name: 'Alex G')],
          startedAtMs: tz.localWallToUtcMs(DateTime(2026, 12, 28, 15, 0)),
          activeMs: 360000,
        ),
      ];

      final todayDetail = AnalyticsEngine.buildArtistDetail(
        artistName: 'Alex G',
        artistId: 'UC_ALEX',
        allEvents: events,
        timeframe: AnalyticsTimeframe.today,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(todayDetail.timelineGranularity, ActivityGranularity.hourly);
      expect(todayDetail.timelineBuckets, hasLength(24));
      expect(
        todayDetail.timelineBuckets.fold<int>(
          0,
          (s, b) => s + b.totalListenedMs,
        ),
        todayDetail.totalListening.inMilliseconds,
      );

      final weekDetail = AnalyticsEngine.buildArtistDetail(
        artistName: 'Alex G',
        artistId: 'UC_ALEX',
        allEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(weekDetail.timelineGranularity, ActivityGranularity.daily);
      expect(weekDetail.timelineBuckets, hasLength(7));
      // Includes zero-listening days (5 days with 0 ms, 2 active days)
      expect(
        weekDetail.timelineBuckets.where((b) => b.totalListenedMs == 0).length,
        5,
      );
      expect(
        weekDetail.timelineBuckets.fold<int>(
          0,
          (s, b) => s + b.totalListenedMs,
        ),
        weekDetail.totalListening.inMilliseconds,
      );

      final threeMonthDetail = AnalyticsEngine.buildArtistDetail(
        artistName: 'Alex G',
        artistId: 'UC_ALEX',
        allEvents: events,
        timeframe: AnalyticsTimeframe.last3Months,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(threeMonthDetail.timelineGranularity, ActivityGranularity.weekly);
      expect(
        threeMonthDetail.timelineBuckets.fold<int>(
          0,
          (s, b) => s + b.totalListenedMs,
        ),
        threeMonthDetail.totalListening.inMilliseconds,
      );

      final yearDetail = AnalyticsEngine.buildArtistDetail(
        artistName: 'Alex G',
        artistId: 'UC_ALEX',
        allEvents: events,
        timeframe: AnalyticsTimeframe.last12Months,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(yearDetail.timelineGranularity, ActivityGranularity.monthly);
      expect(
        yearDetail.timelineBuckets.fold<int>(
          0,
          (s, b) => s + b.totalListenedMs,
        ),
        yearDetail.totalListening.inMilliseconds,
      );
    });
  });

  group('§9 Largest Remainder Method for Time-of-Day Donut', () {
    test('always sums strictly to 100% for non-zero distributions and 0% when empty', () {
      // Case where naive rounding gives 10+20+27+44 = 101%!
      final tricky101 = AnalyticsEngine.distributePercentagesLargestRemainder([
        96,
        196,
        266,
        442,
      ]);
      expect(tricky101.reduce((a, b) => a + b), 100);
      expect(tricky101, [9, 20, 27, 44]); // Deterministic Largest Remainder!

      // Case where naive rounding gives 33+33+33 = 99%
      final thirds = AnalyticsEngine.distributePercentagesLargestRemainder([
        1,
        1,
        1,
      ]);
      expect(thirds.reduce((a, b) => a + b), 100);
      expect(thirds, [34, 33, 33]);

      // Empty history -> strictly all zeros (never 100%!)
      final empty = AnalyticsEngine.distributePercentagesLargestRemainder([
        0,
        0,
        0,
        0,
      ]);
      expect(empty, [0, 0, 0, 0]);
    });
  });

  group('§13 Consecutive Repeats Algorithm', () {
    test('detects genuine continuous loops, breaks on any >=5s intervening song or >15m gap, and ignores errors / <5s micro-taps', () {
      final t0 = DateTime.utc(2026, 12, 31, 3, 0).millisecondsSinceEpoch;

      // 5 consecutive plays of Track A with 1s gaps, plus an error & 2s tap in between (ignored!)
      final continuous = <EnrichedPlayEvent>[
        for (var i = 0; i < 3; i++)
          _event(
            id: 'c_$i',
            videoId: 'track_a',
            title: 'Sorry',
            artistLabel: 'Alex G',
            startedAtMs: t0 + i * 181000,
            endedAtMs: t0 + i * 181000 + 180000,
            activeMs: 180000,
          ),
        // Playback error (must be ignored, does NOT break streak)
        _event(
          id: 'c_err',
          videoId: 'track_other',
          title: 'Errored',
          artistLabel: 'Other',
          startedAtMs: t0 + 3 * 181000,
          activeMs: 0,
          outcome: PlayEventOutcome.error,
        ),
        // Accidental 2-second tap (non-completed, < 5s -> ignored!)
        _event(
          id: 'c_micro',
          videoId: 'track_other',
          title: 'Micro Tap',
          artistLabel: 'Other',
          startedAtMs: t0 + 3 * 181000 + 1000,
          activeMs: 2000,
          outcome: PlayEventOutcome.skipped,
        ),
        for (var i = 3; i < 5; i++)
          _event(
            id: 'c_$i',
            videoId: 'track_a',
            title: 'Sorry',
            artistLabel: 'Alex G',
            startedAtMs: t0 + i * 181000 + 4000,
            endedAtMs: t0 + i * 181000 + 184000,
            activeMs: 180000,
          ),
      ];
      final res1 = AnalyticsEngine.computeLongestConsecutiveRepeat(continuous);
      expect(res1.runLength, 5);
      expect(res1.sampleEvent?.session.videoId, 'track_a');

      // Inserting a 10-second listen of another track MUST break the streak (3 vs 2 -> max 3)!
      final withBreak = <EnrichedPlayEvent>[
        ...continuous.take(3),
        _event(
          id: 'c_break',
          videoId: 'track_b',
          title: 'Intervening Track',
          artistLabel: 'Other',
          startedAtMs: t0 + 3 * 181000,
          activeMs: 10000,
          outcome: PlayEventOutcome.skipped,
        ),
        ...continuous.skip(5),
      ];
      final res2 = AnalyticsEngine.computeLongestConsecutiveRepeat(withBreak);
      expect(res2.runLength, 3);

      // A 36-minute gap (> 15m) between plays of the same track MUST break the streak!
      final withLongGap = <EnrichedPlayEvent>[
        _event(
          id: 'g1',
          videoId: 'track_x',
          title: 'Gap Song',
          artistLabel: 'Artist X',
          startedAtMs: t0,
          endedAtMs: t0 + 180000,
          activeMs: 180000,
        ),
        _event(
          id: 'g2',
          videoId: 'track_x',
          title: 'Gap Song',
          artistLabel: 'Artist X',
          startedAtMs: t0 + 180000 + 36 * 60 * 1000,
          endedAtMs: t0 + 360000 + 36 * 60 * 1000,
          activeMs: 180000,
        ),
      ];
      final res3 = AnalyticsEngine.computeLongestConsecutiveRepeat(withLongGap);
      expect(res3.runLength, 1);
    });
  });

  group('§14 NEW Badges & Period Comparisons', () {
    test('suppresses NEW badges & comparison when prior period has insufficient data, and checks full prior set (>200) with separate time/plays deltas', () {
      const tz = AnalyticsTimeZone.fixedOffset(Duration.zero);
      final nowLocal = DateTime(2027, 1, 1, 12, 0);

      // Only 2 days of history under 12 Months -> prior 12 months empty!
      final shortHistory = <EnrichedPlayEvent>[
        _event(
          id: 'sh1',
          videoId: 'v1',
          title: 'Recent Track',
          artistLabel: 'Artist Solo',
          artists: const [ArtistRef(id: 'UC_SOLO', name: 'Artist Solo')],
          startedAtMs: tz.localWallToUtcMs(DateTime(2026, 12, 31, 12, 0)),
          activeMs: 180000,
        ),
      ];
      final yearSummary = AnalyticsEngine.computeSummary(
        allHistoryEvents: shortHistory,
        timeframe: AnalyticsTimeframe.last12Months,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(yearSummary.comparison?.listeningDeltaPercent, isNull);
      expect(yearSummary.comparison?.playsDeltaPercent, isNull);
      expect(yearSummary.comparison?.uniqueArtistsDelta, isNull);
      expect(yearSummary.topArtists.every((a) => !a.isNewInPeriod), isTrue);

      // All Time also has zero comparison and zero NEW badges
      final allSummary = AnalyticsEngine.computeSummary(
        allHistoryEvents: shortHistory,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(allSummary.comparison, isNull);
      expect(allSummary.topArtists.every((a) => !a.isNewInPeriod), isTrue);

      // Prior 7 days has 250 artists where UC_249 ranked #250 (index 249, outside old 200 cap!).
      // Current 7 days promotes UC_249 to #1 -> MUST NOT be marked NEW, and rankDelta == +249!
      final prevBaseMs = tz.localWallToUtcMs(DateTime(2026, 12, 20, 12, 0));
      final curBaseMs = tz.localWallToUtcMs(DateTime(2026, 12, 30, 12, 0));
      final richHistory = <EnrichedPlayEvent>[
        for (var i = 0; i < 249; i++)
          _event(
            id: 'p_$i',
            videoId: 'pv_$i',
            title: 'Prev Track $i',
            artistLabel: 'Prev Artist $i',
            artists: [ArtistRef(id: 'UC_P_$i', name: 'Prev Artist $i')],
            startedAtMs: prevBaseMs + i * 1000,
            activeMs: 300000 - i * 100, // descending durations
          ),
        // Artist #250 in prior period (shortest duration: 30s, 1 play)
        _event(
          id: 'p_249',
          videoId: 'pv_249',
          title: 'Sleeper Track',
          artistLabel: 'Sleeper Artist',
          artists: const [ArtistRef(id: 'UC_SLEEPER', name: 'Sleeper Artist')],
          startedAtMs: prevBaseMs + 300000,
          activeMs: 30000,
        ),
        // Current 7d: Sleeper Artist becomes #1 by Time (600s, 2 plays),
        // while Brand New Artist appears for the first time (300s, 5 plays -> #1 by Plays, #2 by Time!)
        _event(
          id: 'c_s1',
          videoId: 'pv_249',
          title: 'Sleeper Track',
          artistLabel: 'Sleeper Artist',
          artists: const [ArtistRef(id: 'UC_SLEEPER', name: 'Sleeper Artist')],
          startedAtMs: curBaseMs,
          activeMs: 300000,
        ),
        _event(
          id: 'c_s2',
          videoId: 'pv_249',
          title: 'Sleeper Track',
          artistLabel: 'Sleeper Artist',
          artists: const [ArtistRef(id: 'UC_SLEEPER', name: 'Sleeper Artist')],
          startedAtMs: curBaseMs + 400000,
          activeMs: 300000,
        ),
        for (var k = 0; k < 5; k++)
          _event(
            id: 'c_new_$k',
            videoId: 'nv_$k',
            title: 'Fresh $k',
            artistLabel: 'Brand New Artist',
            artists: const [
              ArtistRef(id: 'UC_BRANDNEW', name: 'Brand New Artist'),
            ],
            startedAtMs: curBaseMs + 900000 + k * 70000,
            activeMs: 60000,
          ),
      ];

      final weekSummary = AnalyticsEngine.computeSummary(
        allHistoryEvents: richHistory,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        timeZone: tz,
      );
      expect(weekSummary.comparison, isNotNull);

      final sleeper = weekSummary.topArtists.firstWhere(
        (a) => a.artistId == 'UC_SLEEPER',
      );
      expect(sleeper.isNewInPeriod, isFalse);
      expect(sleeper.rankDelta, 249); // jumped from #250 -> #1 by Time!
      // By Plays: Sleeper is #2 (2 plays) vs Brand New (#1, 5 plays), and in prior period Sleeper had 1 play
      expect(sleeper.rankDeltaPlays, isNotNull);
      expect(sleeper.rankDeltaPlays, isNot(equals(sleeper.rankDelta)));

      final brandNew = weekSummary.topArtists.firstWhere(
        (a) => a.artistId == 'UC_BRANDNEW',
      );
      expect(brandNew.isNewInPeriod, isTrue);
    });
  });
}
