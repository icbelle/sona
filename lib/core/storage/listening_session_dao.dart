/// Data Access Object for append-only `play_events` and `play_segments` (`SCHEMA.sql`).
///
/// Ownership: `lib/core/storage/`. Never imports Flutter UI libraries.
library;

import 'dart:convert';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/analytics/analytics_models.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/util/text_normalize.dart';

final class ListeningSessionDao {
  ListeningSessionDao(this._db);

  final AppDatabase _db;

  // Old databases may contain URI-based media or events from other services.
  // Preserve unassigned YouTube history, including events copied by sync.
  static const musicEventFilter =
      "instr(video_id, ':') = 0 AND id NOT IN "
      '(SELECT event_id FROM play_event_accounts '
      "WHERE event_id IS NOT NULL AND provider <> 'youtubeMusic')";

  Future<void> insertOpenEvent(ListeningSessionRecord event) =>
      _db.transaction((txn) => _insertEvent(txn, event));

  Future<void> _insertEvent(
    Transaction txn,
    ListeningSessionRecord event,
  ) async {
    await txn.insert('play_events', {
      'id': event.id,
      'video_id': event.videoId,
      'title_snapshot': event.title,
      'artist_snapshot': event.artistLabel,
      'started_at_ms': event.startedAtMs,
      'ended_at_ms': event.endedAtMs,
      'active_ms': event.activeMs,
      'track_duration_ms': event.trackDurationMs,
      'source': event.source.name,
      'offline': event.offline ? 1 : 0,
      'outcome': event.outcome.name,
      'device_id': event.deviceId,
      'app_version': event.appVersion,
      'created_at_ms': event.createdAtMs,
      'updated_at_ms': event.updatedAtMs,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    if (event.accountId != null && event.provider != null) {
      await txn.insert('play_event_accounts', {
        'event_id': event.id,
        'account_id': event.accountId,
        'provider': event.provider,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    if ((event.playlistId != null && event.playlistId!.isNotEmpty) ||
        (event.playlistTitle != null && event.playlistTitle!.isNotEmpty) ||
        (event.albumId != null && event.albumId!.isNotEmpty) ||
        (event.albumName != null && event.albumName!.isNotEmpty)) {
      await txn.insert('play_event_context', {
        'event_id': event.id,
        'playlist_id': event.playlistId,
        'playlist_title': event.playlistTitle,
        'album_id': event.albumId,
        'album_name': event.albumName,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> checkpointEvent({
    required String eventId,
    required int activeMs,
    required int updatedAtMs,
    int? trackDurationMs,
    List<PlaySegmentRecord> newSegments = const [],
  }) async {
    await _db.transaction((txn) async {
      await txn.rawUpdate(
        '''
        UPDATE play_events
        SET active_ms = ?,
            track_duration_ms = COALESCE(?, track_duration_ms),
            updated_at_ms = CASE
              WHEN ? > updated_at_ms THEN ?
              ELSE updated_at_ms
            END,
            synced_at_ms = NULL
        WHERE id = ?
        ''',
        [activeMs, trackDurationMs, updatedAtMs, updatedAtMs, eventId],
      );
      for (final seg in newSegments) {
        await _insertSegmentTxn(txn, seg);
      }
    });
  }

  Future<void> finalizeEvent({
    required String eventId,
    required int endedAtMs,
    required int activeMs,
    required PlayEventOutcome outcome,
    required int updatedAtMs,
    int? trackDurationMs,
    List<PlaySegmentRecord> finalSegments = const [],
  }) async {
    await _db.transaction((txn) async {
      await txn.rawUpdate(
        '''
        UPDATE play_events
        SET ended_at_ms = ?,
            active_ms = ?,
            track_duration_ms = COALESCE(?, track_duration_ms),
            outcome = ?,
            updated_at_ms = CASE
              WHEN ? > updated_at_ms THEN ?
              ELSE updated_at_ms + 1
            END,
            synced_at_ms = NULL
        WHERE id = ?
        ''',
        [
          endedAtMs,
          activeMs,
          trackDurationMs,
          outcome.name,
          updatedAtMs,
          updatedAtMs,
          eventId,
        ],
      );
      for (final seg in finalSegments) {
        await _insertSegmentTxn(txn, seg);
      }
    });
  }

  Future<void> insertCompletedSession(
    ListeningSessionRecord session, {
    List<PlaySegmentRecord> segments = const [],
  }) async {
    await _db.transaction((txn) async {
      await _insertEvent(txn, session);
      for (final seg in segments) {
        await _insertSegmentTxn(txn, seg);
      }
    });
  }

  Future<void> deleteEvent(String eventId) async {
    await _db.transaction((txn) async {
      await txn.delete(
        'play_segments',
        where: 'event_id = ?',
        whereArgs: [eventId],
      );
      await txn.delete(
        'play_event_accounts',
        where: 'event_id = ?',
        whereArgs: [eventId],
      );
      await txn.delete(
        'play_event_context',
        where: 'event_id = ?',
        whereArgs: [eventId],
      );
      await txn.delete('play_events', where: 'id = ?', whereArgs: [eventId]);
    });
  }

  Future<void> deleteAllHistory() async {
    await _db.transaction((txn) async {
      await txn.delete('play_segments');
      await txn.delete('play_event_accounts');
      await txn.delete('play_event_context');
      await txn.delete('play_events');
    });
  }

  Future<ListeningSessionRecord?> findById(String eventId) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT e.*,
             a.account_id,
             a.provider,
             c.playlist_id,
             c.playlist_title,
             c.album_id AS ctx_album_id,
             c.album_name AS ctx_album_name,
             t.album_json AS track_album_json,
             t.thumbnails_json AS track_thumbnails_json,
             COALESCE(NULLIF(e.track_duration_ms, 0), t.duration_ms, 0) AS resolved_duration_ms
      FROM play_events e
      LEFT JOIN play_event_accounts a ON a.event_id = e.id
      LEFT JOIN play_event_context c ON c.event_id = e.id
      LEFT JOIN tracks t ON t.video_id = e.video_id
      WHERE e.id = ?
      LIMIT 1
      ''',
      [eventId],
    );
    if (rows.isEmpty) {
      return null;
    }
    return rowToSession(rows.first);
  }

  Future<List<ListeningSessionRecord>> findRecentSessions({
    int limit = 30,
    int offset = 0,
    int? fromMs,
    int? toMs,
    String? accountId,
    Set<String>? visibleAccountIds,
  }) async {
    final whereParts = <String>[
      "instr(e.video_id, ':') = 0",
      "(a.provider IS NULL OR a.provider = 'youtubeMusic')",
    ];
    final args = <Object?>[];
    if (accountId != null) {
      whereParts.add('a.account_id = ? AND a.provider = ?');
      args.addAll([accountId, 'youtubeMusic']);
    } else if (visibleAccountIds != null && visibleAccountIds.isNotEmpty) {
      final ids = visibleAccountIds.toList(growable: false);
      final placeholders = List.filled(ids.length, '?').join(', ');
      whereParts.add(
        "(a.account_id IS NULL OR (a.provider = 'youtubeMusic' AND a.account_id IN ($placeholders)))",
      );
      args.addAll(ids);
    }
    if (fromMs != null) {
      whereParts.add('e.started_at_ms >= ?');
      args.add(fromMs);
    }
    if (toMs != null) {
      whereParts.add('e.started_at_ms < ?');
      args.add(toMs);
    }
    final whereClause = 'WHERE ${whereParts.join(' AND ')}';
    final safeLimit = limit < 0 ? 0 : limit;
    final safeOffset = offset < 0 ? 0 : offset;
    args.addAll([safeLimit, safeOffset]);

    final rows = await _db.db.rawQuery('''
      SELECT e.*,
             a.account_id,
             a.provider,
             c.playlist_id,
             c.playlist_title,
             c.album_id AS ctx_album_id,
             c.album_name AS ctx_album_name,
             t.album_json AS track_album_json,
             t.thumbnails_json AS track_thumbnails_json,
             COALESCE(NULLIF(e.track_duration_ms, 0), t.duration_ms, 0) AS resolved_duration_ms
      FROM play_events e
      LEFT JOIN play_event_accounts a ON a.event_id = e.id
      LEFT JOIN play_event_context c ON c.event_id = e.id
      LEFT JOIN tracks t ON t.video_id = e.video_id
      $whereClause
      ORDER BY e.started_at_ms DESC, e.created_at_ms DESC
      LIMIT ? OFFSET ?
      ''', args);
    return rows.map(rowToSession).toList(growable: false);
  }

  /// Queries sessions matching [outcomeFilter], [originFilter], and optional
  /// diacritic-insensitive [searchQuery] (title, artist, or album) and returns
  /// both the page slice and total matching count.
  Future<({List<ListeningSessionRecord> items, int totalCount})>
  findFilteredSessionsPage({
    required int limit,
    required int offset,
    int? fromMs,
    int? toMs,
    String? accountId,
    Set<String>? visibleAccountIds,
    SessionOutcomeFilter outcomeFilter = SessionOutcomeFilter.all,
    SessionPlaybackOriginFilter originFilter = SessionPlaybackOriginFilter.all,
    String searchQuery = '',
  }) async {
    final whereParts = <String>[
      "instr(e.video_id, ':') = 0",
      "(a.provider IS NULL OR a.provider = 'youtubeMusic')",
    ];
    final args = <Object?>[];
    if (accountId != null) {
      whereParts.add('a.account_id = ? AND a.provider = ?');
      args.addAll([accountId, 'youtubeMusic']);
    } else if (visibleAccountIds != null && visibleAccountIds.isNotEmpty) {
      final ids = visibleAccountIds.toList(growable: false);
      final placeholders = List.filled(ids.length, '?').join(', ');
      whereParts.add(
        "(a.account_id IS NULL OR (a.provider = 'youtubeMusic' AND a.account_id IN ($placeholders)))",
      );
      args.addAll(ids);
    }
    if (fromMs != null) {
      whereParts.add('e.started_at_ms >= ?');
      args.add(fromMs);
    }
    if (toMs != null) {
      whereParts.add('e.started_at_ms < ?');
      args.add(toMs);
    }
    switch (outcomeFilter) {
      case SessionOutcomeFilter.all:
        break;
      case SessionOutcomeFilter.completed:
        whereParts.add("e.outcome = 'completed'");
      case SessionOutcomeFilter.skipped:
        whereParts.add("e.outcome = 'skipped'");
      case SessionOutcomeFilter.abandoned:
        whereParts.add(
          "(e.outcome = 'interrupted' AND e.active_ms > 30000) OR e.outcome = 'open'",
        );
      case SessionOutcomeFilter.replaced:
        whereParts.add("e.outcome = 'replaced'");
      case SessionOutcomeFilter.interrupted:
        whereParts.add("e.outcome = 'interrupted'");
      case SessionOutcomeFilter.error:
        whereParts.add("e.outcome = 'error'");
    }
    switch (originFilter) {
      case SessionPlaybackOriginFilter.all:
        break;
      case SessionPlaybackOriginFilter.online:
        whereParts.add("e.offline = 0 AND e.video_id NOT LIKE 'local_%'");
      case SessionPlaybackOriginFilter.offline:
        whereParts.add("e.offline != 0 AND e.video_id NOT LIKE 'local_%'");
      case SessionPlaybackOriginFilter.local:
        whereParts.add("e.video_id LIKE 'local_%'");
    }

    final whereClause = 'WHERE ${whereParts.join(' AND ')}';
    final cleanQuery = searchQuery.trim();
    if (cleanQuery.isEmpty) {
      final countRows = await _db.db.rawQuery('''
        SELECT COUNT(*) AS total
        FROM play_events e
        LEFT JOIN play_event_accounts a ON a.event_id = e.id
        $whereClause
        ''', args);
      final total = (countRows.first['total'] as num?)?.toInt() ?? 0;
      final safeLimit = limit < 0 ? 0 : limit;
      final safeOffset = offset < 0 ? 0 : offset;
      final rows = await _db.db.rawQuery(
        '''
        SELECT e.*,
               a.account_id,
               a.provider,
               c.playlist_id,
               c.playlist_title,
               c.album_id AS ctx_album_id,
               c.album_name AS ctx_album_name,
               t.album_json AS track_album_json,
               t.thumbnails_json AS track_thumbnails_json,
               COALESCE(NULLIF(e.track_duration_ms, 0), t.duration_ms, 0) AS resolved_duration_ms
        FROM play_events e
        LEFT JOIN play_event_accounts a ON a.event_id = e.id
        LEFT JOIN play_event_context c ON c.event_id = e.id
        LEFT JOIN tracks t ON t.video_id = e.video_id
        $whereClause
        ORDER BY e.started_at_ms DESC, e.created_at_ms DESC
        LIMIT ? OFFSET ?
        ''',
        [...args, safeLimit, safeOffset],
      );
      return (
        items: rows.map(rowToSession).toList(growable: false),
        totalCount: total,
      );
    }

    // Diacritic/Turkish-aware in-Dart search across title, artist, and album.
    final rows = await _db.db.rawQuery('''
      SELECT e.*,
             a.account_id,
             a.provider,
             c.playlist_id,
             c.playlist_title,
             c.album_id AS ctx_album_id,
             c.album_name AS ctx_album_name,
             t.album_json AS track_album_json,
             t.thumbnails_json AS track_thumbnails_json,
             COALESCE(NULLIF(e.track_duration_ms, 0), t.duration_ms, 0) AS resolved_duration_ms
      FROM play_events e
      LEFT JOIN play_event_accounts a ON a.event_id = e.id
      LEFT JOIN play_event_context c ON c.event_id = e.id
      LEFT JOIN tracks t ON t.video_id = e.video_id
      $whereClause
      ORDER BY e.started_at_ms DESC, e.created_at_ms DESC
      ''', args);
    final matched = <ListeningSessionRecord>[];
    for (final row in rows) {
      final session = rowToSession(row);
      final haystack =
          '${session.title} ${session.artistLabel ?? ''} ${session.albumName ?? ''}';
      if (matchesFoldedSearch(haystack, cleanQuery)) {
        matched.add(session);
      }
    }
    final safeOffset = offset.clamp(0, matched.length);
    final safeEnd = (safeOffset + (limit < 0 ? 0 : limit)).clamp(
      safeOffset,
      matched.length,
    );
    return (
      items: List<ListeningSessionRecord>.unmodifiable(
        matched.sublist(safeOffset, safeEnd),
      ),
      totalCount: matched.length,
    );
  }

  Future<int> countSessions({
    int? fromMs,
    int? toMs,
    String? accountId,
    Set<String>? visibleAccountIds,
  }) async {
    final whereParts = <String>[
      "instr(e.video_id, ':') = 0",
      "(a.provider IS NULL OR a.provider = 'youtubeMusic')",
    ];
    final args = <Object?>[];
    if (accountId != null) {
      whereParts.add('a.account_id = ? AND a.provider = ?');
      args.addAll([accountId, 'youtubeMusic']);
    } else if (visibleAccountIds != null && visibleAccountIds.isNotEmpty) {
      final ids = visibleAccountIds.toList(growable: false);
      final placeholders = List.filled(ids.length, '?').join(', ');
      whereParts.add(
        "(a.account_id IS NULL OR (a.provider = 'youtubeMusic' AND a.account_id IN ($placeholders)))",
      );
      args.addAll(ids);
    }
    if (fromMs != null) {
      whereParts.add('e.started_at_ms >= ?');
      args.add(fromMs);
    }
    if (toMs != null) {
      whereParts.add('e.started_at_ms < ?');
      args.add(toMs);
    }
    final whereClause = 'WHERE ${whereParts.join(' AND ')}';
    final rows = await _db.db.rawQuery('''
      SELECT COUNT(*) AS total
      FROM play_events e
      LEFT JOIN play_event_accounts a ON a.event_id = e.id
      $whereClause
      ''', args);
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  /// Reassigns persisted `play_event_accounts` rows from [fromAccountId] to
  /// [toAccountId] (for example when a provisional sign-in resolves to a
  /// remembered canonical account ID).
  Future<int> reassignAccountId({
    required String fromAccountId,
    required String toAccountId,
  }) {
    final from = fromAccountId.trim();
    final to = toAccountId.trim();
    if (from.isEmpty || to.isEmpty || from == to) {
      return Future<int>.value(0);
    }
    return _db.db.rawUpdate(
      'UPDATE play_event_accounts SET account_id = ? '
      "WHERE provider = 'youtubeMusic' AND account_id = ?",
      [to, from],
    );
  }

  /// Reassigns orphaned legacy `play_event_accounts` rows (those whose
  /// `account_id` is not in [protectedAccountIds]) to [targetAccountId].
  Future<int> reassignOrphanedAccountsTo({
    required String targetAccountId,
    required Set<String> protectedAccountIds,
  }) {
    final target = targetAccountId.trim();
    if (target.isEmpty) return Future<int>.value(0);
    final protectedList = {
      target,
      ...protectedAccountIds,
    }.where((id) => id.trim().isNotEmpty).toList(growable: false);
    final placeholders = List.filled(protectedList.length, '?').join(', ');
    return _db.db.rawUpdate(
      'UPDATE play_event_accounts SET account_id = ? '
      "WHERE provider = 'youtubeMusic' AND account_id NOT IN ($placeholders)",
      [target, ...protectedList],
    );
  }

  Future<List<PlaySegmentRecord>> findSegmentsForEvent(String eventId) async {
    final rows = await _db.db.query(
      'play_segments',
      where: 'event_id = ?',
      whereArgs: [eventId],
      orderBy: 'wall_start_ms ASC',
    );
    return rows
        .map(
          (row) => PlaySegmentRecord(
            id: row['id'] as String,
            eventId: row['event_id'] as String,
            wallStartMs: (row['wall_start_ms'] as num).toInt(),
            wallEndMs: (row['wall_end_ms'] as num).toInt(),
            positionStartMs: (row['position_start_ms'] as num).toInt(),
            positionEndMs: (row['position_end_ms'] as num).toInt(),
            activeMs: (row['active_ms'] as num).toInt(),
            endReason: _parseEndReason(row['end_reason'] as String?),
          ),
        )
        .toList(growable: false);
  }

  static ListeningSessionRecord rowToSession(Map<String, Object?> row) {
    final resolvedDuration =
        (row['resolved_duration_ms'] as num?)?.toInt() ??
        (row['track_duration_ms'] as num?)?.toInt() ??
        0;
    final videoId = row['video_id'] as String;
    final isLocalFile = videoId.startsWith('local_');
    final playlistTitle = (row['playlist_title'] as String?)?.trim();
    final ctxAlbumId = TrackMetadataResolver.sanitizeVerifiedAlbumId(
      row['ctx_album_id'] as String?,
    );
    final ctxAlbumNameRaw = ArtistIdentityResolver.cleanDisplayName(
      (row['ctx_album_name'] as String?) ?? '',
    );
    final ctxAlbumName = ArtistIdentityResolver.isUnknownLabel(ctxAlbumNameRaw)
        ? null
        : ctxAlbumNameRaw;

    final localAlbumRaw = ArtistIdentityResolver.cleanDisplayName(
      (row['local_album'] as String?) ?? '',
    );
    final localAlbumName = ArtistIdentityResolver.isUnknownLabel(localAlbumRaw)
        ? null
        : localAlbumRaw;

    String? trackAlbumId;
    String? trackAlbumName;
    var trackAlbumTrusted = false;
    if (row['track_album_json'] is String) {
      try {
        final decoded = jsonDecode(row['track_album_json'] as String);
        if (decoded is Map) {
          final name = ArtistIdentityResolver.cleanDisplayName(
            decoded['name']?.toString() ?? '',
          );
          if (!ArtistIdentityResolver.isUnknownLabel(name)) {
            trackAlbumName = name;
            trackAlbumId = TrackMetadataResolver.sanitizeVerifiedAlbumId(
              decoded['id']?.toString(),
            );
            final src = decoded['src']?.toString();
            final mbid = decoded['mbid']?.toString().trim() ?? '';
            final aa = decoded['albumArtist']?.toString().trim() ?? '';
            trackAlbumTrusted =
                trackAlbumId != null ||
                mbid.isNotEmpty ||
                aa.isNotEmpty ||
                decoded['compilation'] == true ||
                decoded['compilation'] == 1 ||
                src == 'yt_id' ||
                src == 'yt_album_page' ||
                src == 'local_tag' ||
                src == 'structured_track';
          }
        }
      } catch (_) {}
    }

    // Priority: verified album ID (from tracks or context) > trusted local/tag
    // album > unverified track album > context album (only when not matching
    // playlistTitle for untrusted non-local tracks).
    String? albumId;
    String? albumName;
    if (trackAlbumId != null && trackAlbumName != null) {
      albumId = trackAlbumId;
      albumName = trackAlbumName;
    } else if (ctxAlbumId != null && ctxAlbumName != null) {
      albumId = ctxAlbumId;
      albumName = ctxAlbumName;
    } else if (localAlbumName != null) {
      albumName = localAlbumName;
    } else if (trackAlbumTrusted && trackAlbumName != null) {
      albumName = trackAlbumName;
    } else {
      final ctxMatchesPlaylist =
          !isLocalFile &&
          ctxAlbumName != null &&
          playlistTitle != null &&
          playlistTitle.isNotEmpty &&
          ArtistIdentityResolver.normalizeName(ctxAlbumName) ==
              ArtistIdentityResolver.normalizeName(playlistTitle);
      if (trackAlbumName != null) {
        albumName = trackAlbumName;
      } else if (ctxAlbumName != null && !ctxMatchesPlaylist) {
        albumName = ctxAlbumName;
      }
    }
    String? thumbUrl;
    if (row['track_thumbnails_json'] is String) {
      try {
        final decoded = jsonDecode(row['track_thumbnails_json'] as String);
        if (decoded is List && decoded.isNotEmpty) {
          var bestW = -1;
          for (final item in decoded) {
            if (item is Map && item['url'] is String) {
              final url = (item['url'] as String).trim();
              final w = (item['w'] as num?)?.toInt() ?? 0;
              if (url.isNotEmpty && w >= bestW) {
                bestW = w;
                thumbUrl = url;
              }
            }
          }
        }
      } catch (_) {}
    }
    return ListeningSessionRecord(
      id: row['id'] as String,
      accountId: row['account_id'] as String?,
      provider: row['provider'] as String?,
      videoId: row['video_id'] as String,
      title: row['title_snapshot'] as String,
      artistLabel: row['artist_snapshot'] as String?,
      albumId: albumId,
      albumName: albumName,
      playlistId: row['playlist_id'] as String?,
      playlistTitle: row['playlist_title'] as String?,
      thumbnailUrl: thumbUrl,
      startedAtMs: (row['started_at_ms'] as num).toInt(),
      endedAtMs: (row['ended_at_ms'] as num?)?.toInt(),
      activeMs: (row['active_ms'] as num?)?.toInt() ?? 0,
      trackDurationMs: resolvedDuration,
      source: AnalyticsSource.fromDbValue(row['source'] as String?),
      offline: ((row['offline'] as num?)?.toInt() ?? 0) != 0,
      outcome: PlayEventOutcome.fromDbValue(row['outcome'] as String?),
      deviceId: row['device_id'] as String,
      appVersion: row['app_version'] as String,
      createdAtMs: (row['created_at_ms'] as num).toInt(),
      updatedAtMs: (row['updated_at_ms'] as num).toInt(),
    );
  }

  static Future<void> _insertSegmentTxn(
    Transaction txn,
    PlaySegmentRecord seg,
  ) async {
    await txn.insert('play_segments', {
      'id': seg.id,
      'event_id': seg.eventId,
      'wall_start_ms': seg.wallStartMs,
      'wall_end_ms': seg.wallEndMs,
      'position_start_ms': seg.positionStartMs,
      'position_end_ms': seg.positionEndMs,
      'active_ms': seg.activeMs,
      'end_reason': seg.endReason.dbValue,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static SegmentEndReason _parseEndReason(String? raw) {
    for (final reason in SegmentEndReason.values) {
      if (reason.dbValue == raw) {
        return reason;
      }
    }
    return SegmentEndReason.shutdown;
  }
}
