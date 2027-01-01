/// SQLite analytics summary queries over `play_events` (`SCHEMA.sql` §3, `CONTRACTS.md` §4).
///
/// Ownership: `lib/core/storage/`. Aggregates run directly against `play_events`
/// (`title_snapshot` / `artist_snapshot`), never `INNER JOIN tracks`, so cross-device
/// synced events without a local `tracks` cache entry are always preserved.
library;

import 'dart:convert';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/analytics/analytics_models.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/listening_session_dao.dart';
import 'package:ytmusic_client/core/util/text_normalize.dart';

/// Repository contract implemented by [AnalyticsDao] (and controllable fakes
/// in deterministic async race-condition tests — `§5`).
abstract interface class AnalyticsDataSource {
  AnalyticsDataSource forAccount(String id);
  AnalyticsDataSource forVisibleAccounts(Iterable<String> ids);
  Future<List<EnrichedPlayEvent>> loadAllEnrichedEvents();
  Future<AnalyticsSummary> loadSummary({
    int? fromMs,
    int? toMs,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? topLimit,
    int dailyDays = 14,
    int recentLimit = 30,
    DateTime? now,
  });
  Future<PeriodDrillDown> loadRangeDrillDown({
    required String label,
    required DateTime fromLocal,
    required DateTime toLocal,
  });
  Future<PeriodDrillDown> loadHourDrillDown({
    required String label,
    required int hour,
    int? weekday,
    int? fromMs,
    int? toMs,
  });
  Future<ArtistAnalyticsDetail> loadArtistDetail({
    required String artistName,
    String? artistKey,
    String? artistId,
    String? thumbnailUrl,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? customFromMs,
    int? customToMs,
  });
  Future<TrackAnalyticsDetail> loadTrackDetail({
    required String videoId,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? customFromMs,
    int? customToMs,
  });
  Future<List<ListeningSessionRecord>> recentSessions({
    int limit = 30,
    int offset = 0,
    int? fromMs,
    int? toMs,
  });
  Future<({List<ListeningSessionRecord> items, int totalCount})>
  filteredSessionsPage({
    required int limit,
    required int offset,
    int? fromMs,
    int? toMs,
    SessionOutcomeFilter outcomeFilter = SessionOutcomeFilter.all,
    SessionPlaybackOriginFilter originFilter = SessionPlaybackOriginFilter.all,
    String searchQuery = '',
  });
  Future<int> reassignAccountId({
    required String fromAccountId,
    required String toAccountId,
  });
  Future<int> reassignOrphanedAccountsTo({
    required String targetAccountId,
    required Set<String> protectedAccountIds,
  });
  Future<void> clearAllData();
}

final class AnalyticsDao implements AnalyticsDataSource {
  AnalyticsDao(
    this._db, {
    DateTime Function()? now,
    this.accountId,
    this.visibleAccountIds,
    this.knownPlaylistTitles,
    this.knownAccountPlaylists,
  }) : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final String? accountId;
  final Set<String>? visibleAccountIds;
  final Set<String> Function()? knownPlaylistTitles;
  final ({String? accountId, Set<String> titles}) Function()?
  knownAccountPlaylists;

  Future<Map<String, Set<String>>> _resolveKnownPlaylistTitlesByAccount({
    bool readSettingsCache = true,
  }) async {
    final byAccount = <String, Set<String>>{};

    void addTitles(String accKey, Iterable<String> titles) {
      final bucket = byAccount.putIfAbsent(accKey, () => <String>{});
      for (final raw in titles) {
        final t = raw.trim();
        if (t.isNotEmpty) bucket.add(t);
      }
    }

    final liveScoped = knownAccountPlaylists?.call();
    if (liveScoped != null && liveScoped.titles.isNotEmpty) {
      final liveAcc = liveScoped.accountId?.trim() ?? '';
      if (accountId == null || liveAcc == accountId || liveAcc.isEmpty) {
        addTitles(liveAcc, liveScoped.titles);
      }
    }

    final legacyFlat = knownPlaylistTitles?.call();
    if (legacyFlat != null && legacyFlat.isNotEmpty) {
      addTitles(accountId?.trim() ?? '', legacyFlat);
    }

    if (!readSettingsCache) return byAccount;
    try {
      final rows = await _db.db.rawQuery(
        "SELECT key, value_json FROM settings WHERE key LIKE 'cachedSidebarPlaylists%' AND deleted = 0",
      );
      const prefix = 'cachedSidebarPlaylists.';
      for (final row in rows) {
        final key = (row['key'] as String?)?.trim() ?? '';
        final keyAccountId = key.startsWith(prefix)
            ? key.substring(prefix.length).trim()
            : '';
        // Strictly isolate accounts: never load Account B's cached playlists
        // when querying Account A.
        if (accountId != null &&
            keyAccountId.isNotEmpty &&
            keyAccountId != accountId) {
          continue;
        }
        final raw = row['value_json'];
        if (raw is! String || raw.isEmpty) continue;
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final parsed = <String>[];
          for (final entry in decoded) {
            if (entry is Map) {
              final t = entry['title']?.toString().trim();
              if (t != null && t.isNotEmpty) parsed.add(t);
            }
          }
          if (parsed.isNotEmpty) {
            addTitles(keyAccountId, parsed);
          }
        }
      }
    } catch (_) {
      // Never fail analytics queries if settings cache JSON is unavailable.
    }
    return byAccount;
  }

  @override
  AnalyticsDao forAccount(String id) => AnalyticsDao(
    _db,
    now: _now,
    accountId: id,
    knownPlaylistTitles: knownPlaylistTitles,
    knownAccountPlaylists: knownAccountPlaylists,
  );

  @override
  AnalyticsDao forVisibleAccounts(Iterable<String> ids) => AnalyticsDao(
    _db,
    now: _now,
    visibleAccountIds: Set<String>.unmodifiable(
      ids.where((id) => id.trim().isNotEmpty),
    ),
    knownPlaylistTitles: knownPlaylistTitles,
    knownAccountPlaylists: knownAccountPlaylists,
  );
  final DateTime Function() _now;

  static (DateTime from, DateTime to, int? fromMs, int? toMs) resolveRange({
    required AnalyticsTimeframe timeframe,
    required DateTime nowUtc,
    int? customFromMs,
    int? customToMs,
  }) {
    final ranges = AnalyticsEngine.resolveLocalRanges(
      timeframe: timeframe,
      nowLocal: nowUtc.toLocal(),
      customFromMs: customFromMs,
      customToMs: customToMs,
    );
    return (
      ranges.fromLocal.toUtc(),
      ranges.toLocal.toUtc(),
      ranges.fromMs,
      ranges.toMs,
    );
  }

  /// Loads all deduplicated `play_events` for the active account scope,
  /// LEFT-JOINed with `tracks` and `play_event_context`, plus any persisted
  /// `play_segments`.
  @override
  Future<List<EnrichedPlayEvent>> loadAllEnrichedEvents() =>
      _withHistory((events, _) => events, includePlaylists: false);

  // Keep database handles and live account callbacks in this isolate. Pass
  // only the query results to the worker, so decoding and aggregation happen
  // together without transferring a second, expanded copy of the history.
  Future<T> _withHistory<T>(
    T Function(List<EnrichedPlayEvent>, Map<String, Set<String>>) compute, {
    bool includePlaylists = true,
  }) async {
    final (whereClause, args) = _rangeWhere(tableAlias: 'e');
    final rows = await _db.db.rawQuery('''
      SELECT e.*,
             a.account_id,
             a.provider,
             c.playlist_id,
             c.playlist_title,
             c.album_id AS ctx_album_id,
             c.album_name AS ctx_album_name,
             t.title AS track_table_title,
             t.updated_at_ms AS track_updated_at_ms,
             t.artists_json AS track_artists_json,
             t.album_json AS track_album_json,
             t.thumbnails_json AS track_thumbnails_json,
             lm.album AS local_album,
             lm.album_artist AS local_album_artist,
             lm.year AS local_year,
             lm.disc_number AS local_disc_number,
             lm.track_number AS local_track_number,
             lm.is_compilation AS local_is_compilation,
             lm.musicbrainz_album_id AS local_mbid,
             lm.folder_path AS local_folder_path,
             lm.file_path AS local_file_path,
             lm.cover_path AS local_cover_path,
             COALESCE(NULLIF(e.track_duration_ms, 0), t.duration_ms, 0) AS resolved_duration_ms
      FROM play_events e
      LEFT JOIN play_event_accounts a ON a.event_id = e.id
      LEFT JOIN play_event_context c ON c.event_id = e.id
      LEFT JOIN tracks t ON t.video_id = e.video_id
      LEFT JOIN local_music_tracks lm ON lm.video_id = e.video_id
      $whereClause
      ORDER BY e.started_at_ms DESC, e.created_at_ms DESC, e.id DESC
      ''', args);

    if (rows.isEmpty) return compute(const [], const {});

    // Deduplicate strictly by event ID (guarantees zero double-counting in
    // All-Accounts view even if future joins add rows — §19).
    final seenEventIds = <String>{};
    final uniqueRows = <Map<String, Object?>>[];
    for (final row in rows) {
      final id = row['id'] as String?;
      if (id != null && seenEventIds.add(id)) {
        uniqueRows.add(row);
      }
    }

    // Batch-fetch all play_segments for loaded events in chunks of 450.
    final segments = <Map<String, Object?>>[];
    final allIds = seenEventIds.toList(growable: false);
    const chunkSize = 450;
    for (var i = 0; i < allIds.length; i += chunkSize) {
      final end = (i + chunkSize) < allIds.length
          ? (i + chunkSize)
          : allIds.length;
      final slice = allIds.sublist(i, end);
      final placeholders = List.filled(slice.length, '?').join(',');
      final segRows = await _db.db.rawQuery('''
        SELECT * FROM play_segments
        WHERE event_id IN ($placeholders)
        ORDER BY wall_start_ms ASC
        ''', slice);
      segments.addAll(segRows);
    }
    final titles = includePlaylists
        ? await _resolveKnownPlaylistTitlesByAccount()
        : const <String, Set<String>>{};
    return _processRows(uniqueRows, segments, titles, compute);
  }

  static Future<T> _processRows<T>(
    List<Map<String, Object?>> uniqueRows,
    List<Map<String, Object?>> segments,
    Map<String, Set<String>> titles,
    T Function(List<EnrichedPlayEvent>, Map<String, Set<String>>) compute,
  ) async {
    T run() => compute(_decodeHistory(uniqueRows, segments), titles);
    // Avoid worker startup overhead for a nearly empty history.
    if (uniqueRows.length < 24 && segments.length < 48) return run();
    return Isolate.run(run, debugName: 'sona-analytics');
  }

  static List<EnrichedPlayEvent> _decodeHistory(
    List<Map<String, Object?>> uniqueRows,
    List<Map<String, Object?>> segments,
  ) {
    final segmentsByEvent = <String, List<PlaySegmentRecord>>{};
    for (final sr in segments) {
      final eid = sr['event_id'] as String;
      (segmentsByEvent[eid] ??= <PlaySegmentRecord>[]).add(
        PlaySegmentRecord(
          id: sr['id'] as String,
          eventId: eid,
          wallStartMs: (sr['wall_start_ms'] as num).toInt(),
          wallEndMs: (sr['wall_end_ms'] as num).toInt(),
          positionStartMs: (sr['position_start_ms'] as num).toInt(),
          positionEndMs: (sr['position_end_ms'] as num).toInt(),
          activeMs: (sr['active_ms'] as num).toInt(),
          endReason: _parseEndReason(sr['end_reason'] as String?),
        ),
      );
    }

    return uniqueRows
        .map((row) {
          final session = ListeningSessionDao.rowToSession(row);
          final artists = _decodeArtistsJson(row['track_artists_json']);
          final trackAlbum = _decodeAlbumJson(row['track_album_json']);
          final ctxAlbumId = (row['ctx_album_id'] as String?)?.trim();
          final ctxAlbumName = (row['ctx_album_name'] as String?)?.trim();
          final localAlbum = (row['local_album'] as String?)?.trim();
          final localAlbumArtist = (row['local_album_artist'] as String?)
              ?.trim();
          final localYear = (row['local_year'] as num?)?.toInt();
          final localDisc = (row['local_disc_number'] as num?)?.toInt();
          final localTrackNo = (row['local_track_number'] as num?)?.toInt();
          final localComp =
              ((row['local_is_compilation'] as num?)?.toInt() ?? 0) != 0;
          final localMbid = (row['local_mbid'] as String?)?.trim();
          final localFilePath = (row['local_file_path'] as String?)?.trim();
          final localWatchedRoot = (row['local_folder_path'] as String?)
              ?.trim();
          final localParentDir =
              (localFilePath != null && localFilePath.isNotEmpty)
              ? p.dirname(localFilePath)
              : localWatchedRoot;
          final localCoverPath = (row['local_cover_path'] as String?)?.trim();
          return EnrichedPlayEvent(
            session: session,
            artists: artists,
            albumId: session.albumId,
            albumName: session.albumName,
            albumSource: (localAlbum != null && localAlbum.isNotEmpty)
                ? AlbumMetadataSource.localAudioTag
                : trackAlbum?.source,
            albumArtist:
                (localAlbumArtist != null && localAlbumArtist.isNotEmpty)
                ? localAlbumArtist
                : trackAlbum?.albumArtist,
            albumYear: localYear ?? trackAlbum?.year,
            discNumber: localDisc,
            trackNumber: localTrackNo,
            isCompilation: localComp || (trackAlbum?.isCompilation ?? false),
            musicBrainzAlbumId: (localMbid != null && localMbid.isNotEmpty)
                ? localMbid
                : trackAlbum?.mbid,
            thumbnailUrl: session.thumbnailUrl,
            segments: segmentsByEvent[session.id] ?? const [],
            trackTableTitle: (row['track_table_title'] as String?)?.trim(),
            trackTableAlbumId: trackAlbum?.id,
            trackTableAlbumName: trackAlbum?.name,
            trackTableAlbumSource: trackAlbum?.source,
            trackTableAlbumArtist: trackAlbum?.albumArtist,
            trackTableAlbumYear: trackAlbum?.year,
            trackTableIsCompilation: trackAlbum?.isCompilation ?? false,
            trackTableMusicBrainzAlbumId: trackAlbum?.mbid,
            contextAlbumId: (ctxAlbumId != null && ctxAlbumId.isNotEmpty)
                ? ctxAlbumId
                : null,
            contextAlbumName: (ctxAlbumName != null && ctxAlbumName.isNotEmpty)
                ? ctxAlbumName
                : null,
            trackTableUpdatedAtMs: (row['track_updated_at_ms'] as num?)
                ?.toInt(),
            localAlbumTag: (localAlbum != null && localAlbum.isNotEmpty)
                ? localAlbum
                : null,
            localFolderPath:
                (localParentDir != null && localParentDir.isNotEmpty)
                ? localParentDir
                : null,
            localWatchedRootPath:
                (localWatchedRoot != null && localWatchedRoot.isNotEmpty)
                ? localWatchedRoot
                : null,
            localCoverPath:
                (localCoverPath != null && localCoverPath.isNotEmpty)
                ? localCoverPath
                : null,
          );
        })
        .toList(growable: false);
  }

  @override
  Future<AnalyticsSummary> loadSummary({
    int? fromMs,
    int? toMs,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? topLimit,
    int dailyDays = 14,
    int recentLimit = 30,
    DateTime? now,
  }) async {
    final nowLocal = (now ?? _now()).toLocal();
    return _withHistory(
      (allEvents, playlistTitlesByAccount) => AnalyticsEngine.computeSummary(
        allHistoryEvents: allEvents,
        timeframe: timeframe,
        nowLocal: nowLocal,
        customFromMs: fromMs,
        customToMs: toMs,
        topLimit: topLimit,
        recentLimit: recentLimit,
        knownPlaylistTitlesByAccount: playlistTitlesByAccount,
      ),
    );
  }

  @override
  Future<PeriodDrillDown> loadRangeDrillDown({
    required String label,
    required DateTime fromLocal,
    required DateTime toLocal,
  }) async {
    final all = await loadAllEnrichedEvents();
    final playlistTitlesByAccount = await _resolveKnownPlaylistTitlesByAccount(
      readSettingsCache: all.isNotEmpty,
    );
    final resolver = ArtistIdentityResolver.fromEvents(all);
    return AnalyticsEngine.buildPeriodDrillDown(
      label: label,
      fromLocal: fromLocal,
      toLocal: toLocal,
      matchingEvents: all,
      resolver: resolver,
      knownPlaylistTitlesByAccount: playlistTitlesByAccount,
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
    final all = await loadAllEnrichedEvents();
    final playlistTitlesByAccount = await _resolveKnownPlaylistTitlesByAccount(
      readSettingsCache: all.isNotEmpty,
    );
    return AnalyticsEngine.buildHourDrillDown(
      label: label,
      hour: hour,
      weekday: weekday,
      fromMs: fromMs,
      toMs: toMs,
      allEvents: all,
      nowLocal: _now().toLocal(),
      knownPlaylistTitlesByAccount: playlistTitlesByAccount,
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
  }) async {
    final all = await loadAllEnrichedEvents();
    final playlistTitlesByAccount = await _resolveKnownPlaylistTitlesByAccount(
      readSettingsCache: all.isNotEmpty,
    );
    return AnalyticsEngine.buildArtistDetail(
      artistName: artistName,
      artistKey: artistKey,
      artistId: artistId,
      thumbnailUrl: thumbnailUrl,
      allEvents: all,
      timeframe: timeframe,
      nowLocal: _now().toLocal(),
      customFromMs: customFromMs,
      customToMs: customToMs,
      knownPlaylistTitlesByAccount: playlistTitlesByAccount,
    );
  }

  @override
  Future<TrackAnalyticsDetail> loadTrackDetail({
    required String videoId,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    int? customFromMs,
    int? customToMs,
  }) async {
    final all = await loadAllEnrichedEvents();
    final playlistTitlesByAccount = await _resolveKnownPlaylistTitlesByAccount(
      readSettingsCache: all.isNotEmpty,
    );
    return AnalyticsEngine.buildTrackDetail(
      videoId: videoId,
      allEvents: all,
      timeframe: timeframe,
      nowLocal: _now().toLocal(),
      customFromMs: customFromMs,
      customToMs: customToMs,
      knownPlaylistTitlesByAccount: playlistTitlesByAccount,
    );
  }

  Future<List<TopTrack>> topTracks({
    int limit = 20,
    int? fromMs,
    int? toMs,
  }) async {
    final all = await loadAllEnrichedEvents();
    final playlistTitlesByAccount = await _resolveKnownPlaylistTitlesByAccount(
      readSettingsCache: all.isNotEmpty,
    );
    final summary = AnalyticsEngine.computeSummary(
      allHistoryEvents: all,
      timeframe: (fromMs != null || toMs != null)
          ? AnalyticsTimeframe.custom
          : AnalyticsTimeframe.allTime,
      nowLocal: _now().toLocal(),
      customFromMs: fromMs,
      customToMs: toMs,
      topLimit: limit,
      knownPlaylistTitlesByAccount: playlistTitlesByAccount,
    );
    return summary.topTracks;
  }

  Future<List<TopArtist>> topArtists({
    int limit = 20,
    int? fromMs,
    int? toMs,
  }) async {
    final all = await loadAllEnrichedEvents();
    final playlistTitlesByAccount = await _resolveKnownPlaylistTitlesByAccount(
      readSettingsCache: all.isNotEmpty,
    );
    final scoped = (fromMs == null && toMs == null)
        ? all
        : all
              .where(
                (e) =>
                    (fromMs == null || e.session.startedAtMs >= fromMs) &&
                    (toMs == null || e.session.startedAtMs < toMs),
              )
              .toList(growable: false);
    final summary = AnalyticsEngine.computeSummary(
      allHistoryEvents: scoped,
      timeframe: AnalyticsTimeframe.allTime,
      nowLocal: _now().toLocal(),
      topLimit: limit,
      knownPlaylistTitlesByAccount: playlistTitlesByAccount,
    );
    return summary.topArtists;
  }

  Future<List<SourceBreakdown>> sourceBreakdown({
    int? fromMs,
    int? toMs,
  }) async {
    final (whereClause, args) = _rangeWhere(fromMs: fromMs, toMs: toMs);
    final rows = await _db.db.rawQuery('''
      SELECT
        source,
        COALESCE(SUM(active_ms), 0) AS total_ms,
        COUNT(*) AS plays
      FROM play_events
      $whereClause
      GROUP BY source
      ORDER BY total_ms DESC, plays DESC
      ''', args);

    return rows
        .map(
          (row) => SourceBreakdown(
            source: AnalyticsSource.fromDbValue(row['source'] as String?),
            activeListening: Duration(
              milliseconds: (row['total_ms'] as num?)?.toInt() ?? 0,
            ),
            plays: (row['plays'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList(growable: false);
  }

  Future<List<DailyListeningBucket>> hourlyListening({
    int? fromMs,
    int? toMs,
  }) async {
    final (clause, args) = _rangeWhere(fromMs: fromMs, toMs: toMs);
    final rows = await _db.db.rawQuery('''
      SELECT CAST(strftime('%H',started_at_ms/1000,'unixepoch','localtime') AS INTEGER) AS hour,
             COALESCE(SUM(active_ms), 0) AS duration, COUNT(*) AS plays
      FROM play_events $clause GROUP BY hour
    ''', args);
    if (rows.isEmpty) return const [];
    final hours = {for (final row in rows) (row['hour'] as num?)?.toInt(): row};
    return List.generate(
      24,
      (hour) => DailyListeningBucket(
        dayKey: '${hour.toString().padLeft(2, '0')}:00',
        dayStartUtc: DateTime.utc(1970, 1, 1, hour),
        activeListening: Duration(
          milliseconds: (hours[hour]?['duration'] as num?)?.toInt() ?? 0,
        ),
        sessions: (hours[hour]?['plays'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  Future<List<DailyListeningBucket>> dailyListening({
    int days = 14,
    int? fromMs,
    int? toMs,
    DateTime? now,
  }) async {
    var effectiveFromMs = fromMs;
    if (effectiveFromMs == null && days > 0) {
      final nowUtc = (now ?? _now()).toUtc();
      final dayEnd = DateTime.utc(
        nowUtc.year,
        nowUtc.month,
        nowUtc.day,
      ).add(const Duration(days: 1));
      effectiveFromMs = dayEnd
          .subtract(Duration(days: days))
          .millisecondsSinceEpoch;
    }

    final (whereClause, args) = _rangeWhere(
      fromMs: effectiveFromMs,
      toMs: toMs,
    );
    final rows = await _db.db.rawQuery(
      '''
      SELECT
        strftime('%Y-%m-%d', started_at_ms / 1000, 'unixepoch') AS day_key,
        COALESCE(SUM(active_ms), 0) AS total_ms,
        COUNT(*) AS sessions
      FROM play_events
      $whereClause
      GROUP BY day_key
      ORDER BY day_key DESC
      LIMIT ?
      ''',
      [...args, days > 0 ? days : 365],
    );

    return rows
        .map((row) {
          final dayKey = row['day_key'] as String;
          final parsedDay = DateTime.parse('${dayKey}T00:00:00Z');
          return DailyListeningBucket(
            dayKey: dayKey,
            dayStartUtc: parsedDay,
            activeListening: Duration(
              milliseconds: (row['total_ms'] as num?)?.toInt() ?? 0,
            ),
            sessions: (row['sessions'] as num?)?.toInt() ?? 0,
          );
        })
        .toList(growable: false);
  }

  @override
  Future<List<ListeningSessionRecord>> recentSessions({
    int limit = 30,
    int offset = 0,
    int? fromMs,
    int? toMs,
  }) async {
    final page = await filteredSessionsPage(
      limit: limit,
      offset: offset,
      fromMs: fromMs,
      toMs: toMs,
    );
    return page.items;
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
  }) async {
    return _withHistory((all, playlistTitlesByAccount) {
      if (all.isEmpty) {
        return (items: const <ListeningSessionRecord>[], totalCount: 0);
      }
      final metaResolver = TrackMetadataResolver.fromEvents(
        all,
        knownPlaylistTitlesByAccount: playlistTitlesByAccount,
      );
      final cleanQuery = searchQuery.trim();
      final matched = <ListeningSessionRecord>[];

      for (final ev in all) {
        final raw = ev.session;
        if (fromMs != null && raw.startedAtMs < fromMs) continue;
        if (toMs != null && raw.startedAtMs >= toMs) continue;
        if (!_matchesOutcomeFilter(raw, outcomeFilter)) continue;
        if (!_matchesOriginFilter(raw, originFilter)) continue;

        final resolved = metaResolver.resolveSession(raw);
        if (cleanQuery.isNotEmpty) {
          final haystack =
              '${resolved.title} ${resolved.artistLabel ?? ''} ${resolved.albumName ?? ''}';
          if (!matchesFoldedSearch(haystack, cleanQuery)) continue;
        }
        matched.add(resolved);
      }

      final safeOffset = offset.clamp(0, matched.length);
      final safeLimit = limit < 0 ? 0 : limit;
      final safeEnd = (safeOffset + safeLimit).clamp(
        safeOffset,
        matched.length,
      );
      return (
        items: List<ListeningSessionRecord>.unmodifiable(
          matched.sublist(safeOffset, safeEnd),
        ),
        totalCount: matched.length,
      );
    });
  }

  static bool _matchesOutcomeFilter(
    ListeningSessionRecord s,
    SessionOutcomeFilter filter,
  ) {
    return switch (filter) {
      SessionOutcomeFilter.all => true,
      SessionOutcomeFilter.completed => s.outcome == PlayEventOutcome.completed,
      SessionOutcomeFilter.skipped => s.outcome == PlayEventOutcome.skipped,
      SessionOutcomeFilter.abandoned =>
        (s.outcome == PlayEventOutcome.interrupted && s.activeMs > 30000) ||
            s.outcome == PlayEventOutcome.open,
      SessionOutcomeFilter.replaced => s.outcome == PlayEventOutcome.replaced,
      SessionOutcomeFilter.interrupted =>
        s.outcome == PlayEventOutcome.interrupted,
      SessionOutcomeFilter.error => s.outcome == PlayEventOutcome.error,
    };
  }

  static bool _matchesOriginFilter(
    ListeningSessionRecord s,
    SessionPlaybackOriginFilter filter,
  ) {
    return switch (filter) {
      SessionPlaybackOriginFilter.all => true,
      SessionPlaybackOriginFilter.online => !s.offline && !s.isLocalFile,
      SessionPlaybackOriginFilter.offline => s.offline && !s.isLocalFile,
      SessionPlaybackOriginFilter.local => s.isLocalFile,
    };
  }

  static ({
    String? id,
    String name,
    int? year,
    String? albumArtist,
    bool isCompilation,
    String? mbid,
    AlbumMetadataSource source,
  })?
  _decodeAlbumJson(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final name = decoded['name']?.toString().trim() ?? '';
        if (name.isEmpty) return null;
        final id = decoded['id']?.toString().trim();
        final albumArtist = decoded['albumArtist']?.toString().trim();
        final mbid = decoded['mbid']?.toString().trim();
        final year = (decoded['year'] as num?)?.toInt();
        final compilation =
            decoded['compilation'] == true || decoded['compilation'] == 1;
        final rawSrc = decoded['src']?.toString();
        final src = rawSrc != null && rawSrc.isNotEmpty
            ? AlbumMetadataSource.fromStorageKey(rawSrc)
            : (TrackMetadataResolver.sanitizeVerifiedAlbumId(id) != null
                  ? AlbumMetadataSource.verifiedYoutubeId
                  : AlbumMetadataSource.legacyUnknown);
        return (
          id: (id != null && id.isNotEmpty) ? id : null,
          name: name,
          year: year,
          albumArtist: (albumArtist != null && albumArtist.isNotEmpty)
              ? albumArtist
              : null,
          isCompilation: compilation,
          mbid: (mbid != null && mbid.isNotEmpty) ? mbid : null,
          source: src,
        );
      }
    } catch (_) {}
    return null;
  }

  Future<int> countRecentSessions({int? fromMs, int? toMs}) {
    return ListeningSessionDao(_db).countSessions(
      fromMs: fromMs,
      toMs: toMs,
      accountId: accountId,
      visibleAccountIds: visibleAccountIds,
    );
  }

  @override
  Future<int> reassignAccountId({
    required String fromAccountId,
    required String toAccountId,
  }) {
    return ListeningSessionDao(
      _db,
    ).reassignAccountId(fromAccountId: fromAccountId, toAccountId: toAccountId);
  }

  @override
  Future<int> reassignOrphanedAccountsTo({
    required String targetAccountId,
    required Set<String> protectedAccountIds,
  }) {
    return ListeningSessionDao(_db).reassignOrphanedAccountsTo(
      targetAccountId: targetAccountId,
      protectedAccountIds: protectedAccountIds,
    );
  }

  @override
  Future<void> clearAllData() {
    return ListeningSessionDao(_db).deleteAllHistory();
  }

  Future<int> computeCurrentStreakDays({DateTime? now}) async {
    final (whereClause, args) = _rangeWhere();
    final rows = await _db.db.rawQuery('''
      SELECT strftime('%Y-%m-%d', started_at_ms / 1000, 'unixepoch') AS day_key,
             COALESCE(SUM(active_ms), 0) AS total_ms
      FROM play_events
      $whereClause
      GROUP BY day_key
      HAVING total_ms > 0
      ORDER BY day_key DESC
      ''', args);
    if (rows.isEmpty) {
      return 0;
    }

    final activeDays = <DateTime>{};
    for (final row in rows) {
      final key = row['day_key'];
      if (key is String && key.isNotEmpty) {
        activeDays.add(DateTime.parse('${key}T00:00:00Z'));
      }
    }

    final nowUtc = (now ?? _now()).toUtc();
    final today = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day);
    var cursor = activeDays.contains(today)
        ? today
        : today.subtract(const Duration(days: 1));
    if (!activeDays.contains(cursor)) {
      return 0;
    }

    var streak = 0;
    while (activeDays.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static List<ArtistRef> _decodeArtistsJson(Object? raw) {
    if (raw is! String || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final out = <ArtistRef>[];
      for (final item in decoded) {
        if (item is Map) {
          final name = item['name']?.toString().trim() ?? '';
          if (name.isNotEmpty) {
            final id = item['id']?.toString().trim();
            out.add(
              ArtistRef(
                id: (id != null && id.isNotEmpty) ? id : null,
                name: name,
              ),
            );
          }
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  static SegmentEndReason _parseEndReason(String? raw) {
    for (final reason in SegmentEndReason.values) {
      if (reason.dbValue == raw) return reason;
    }
    return SegmentEndReason.shutdown;
  }

  (String whereClause, List<Object?> args) _rangeWhere({
    int? fromMs,
    int? toMs,
    String? tableAlias,
  }) {
    final prefix = tableAlias != null ? '$tableAlias.' : '';
    final filter = tableAlias != null
        ? "instr(${prefix}video_id, ':') = 0 AND ${prefix}id NOT IN "
              '(SELECT event_id FROM play_event_accounts '
              "WHERE event_id IS NOT NULL AND provider <> 'youtubeMusic')"
        : ListeningSessionDao.musicEventFilter;
    final parts = <String>[filter];
    final args = <Object?>[];
    if (accountId != null) {
      parts.add(
        '${prefix}id IN (SELECT event_id FROM play_event_accounts WHERE account_id = ? AND provider = ?)',
      );
      args.addAll([accountId, 'youtubeMusic']);
    } else if (visibleAccountIds != null && visibleAccountIds!.isNotEmpty) {
      final ids = visibleAccountIds!.toList(growable: false);
      final placeholders = List.filled(ids.length, '?').join(', ');
      parts.add(
        '(${prefix}id NOT IN (SELECT event_id FROM play_event_accounts WHERE event_id IS NOT NULL) '
        'OR ${prefix}id IN (SELECT event_id FROM play_event_accounts WHERE provider = ? AND account_id IN ($placeholders)))',
      );
      args.add('youtubeMusic');
      args.addAll(ids);
    }
    if (fromMs != null) {
      parts.add('${prefix}started_at_ms >= ?');
      args.add(fromMs);
    }
    if (toMs != null) {
      parts.add('${prefix}started_at_ms < ?');
      args.add(toMs);
    }
    return ('WHERE ${parts.join(' AND ')}', args);
  }
}
