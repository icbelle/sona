/// Data Access Object for the local `tracks` metadata cache (`SCHEMA.sql`).
///
/// Ownership: `lib/core/storage/`. Never imports Flutter UI libraries.
library;

import 'dart:convert';

import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';

final class CachedTrackEntry {
  const CachedTrackEntry({
    required this.track,
    this.loudnessDb,
    this.loudnessPerFormat = false,
    required this.firstSeenMs,
    required this.updatedAtMs,
  });

  final Track track;
  final double? loudnessDb;
  final bool loudnessPerFormat;
  final int firstSeenMs;
  final int updatedAtMs;
}

final class TrackDao {
  TrackDao(this._db, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  Future<void> upsertTrack(
    Track track, {
    double? loudnessDb,
    bool loudnessPerFormat = false,
    DateTime? now,
  }) async {
    final nowMs = (now ?? _now()).toUtc().millisecondsSinceEpoch;
    final sanitized = _sanitizeIncoming(track);

    final artistsJson = jsonEncode([
      for (final artist in sanitized.track.artists)
        {'id': artist.id, 'name': artist.name},
    ]);
    final albumJson = sanitized.track.album == null
        ? null
        : jsonEncode({
            'id': sanitized.track.album!.id,
            'name': sanitized.track.album!.name,
            'year': sanitized.track.album!.year,
            if (sanitized.track.album!.albumArtist != null &&
                sanitized.track.album!.albumArtist!.isNotEmpty)
              'albumArtist': sanitized.track.album!.albumArtist,
            if (sanitized.track.album!.isCompilation) 'compilation': true,
            if (sanitized.track.album!.musicBrainzAlbumId != null &&
                sanitized.track.album!.musicBrainzAlbumId!.isNotEmpty)
              'mbid': sanitized.track.album!.musicBrainzAlbumId,
            if (sanitized.track.album!.source !=
                AlbumMetadataSource.legacyUnknown)
              'src': sanitized.track.album!.source.storageKey,
          });
    final thumbnailsJson = jsonEncode([
      for (final thumb in sanitized.track.thumbnails)
        if (!thumb.url.startsWith('file:'))
          {'url': thumb.url, 'w': thumb.width, 'h': thumb.height},
    ]);

    await _db.db.rawInsert(
      '''
      INSERT INTO tracks (
        video_id, title, artists_json, album_json, duration_ms,
        thumbnails_json, explicit, video_type, loudness_db, loudness_per_format,
        first_seen_ms, updated_at_ms, deleted, device_id
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?)
      ON CONFLICT(video_id) DO UPDATE SET
        title = CASE
          WHEN ? = 1 AND length(trim(tracks.title)) > 0 THEN tracks.title
          ELSE excluded.title
        END,
        artists_json = CASE
          WHEN excluded.artists_json = '[]' AND tracks.artists_json != '[]' THEN tracks.artists_json
          WHEN ? = 0 AND tracks.artists_json LIKE '%"id":"UC%' THEN tracks.artists_json
          ELSE excluded.artists_json
        END,
        album_json = CASE
          WHEN excluded.album_json IS NULL THEN tracks.album_json
          WHEN ? = 0
               AND json_valid(tracks.album_json)
               AND (
                 (json_extract(tracks.album_json, '\$.id') IS NOT NULL
                  AND length(trim(CAST(json_extract(tracks.album_json, '\$.id') AS TEXT))) > 0)
                 OR json_extract(tracks.album_json, '\$.src') IN ('yt_id', 'yt_album_page', 'local_tag', 'structured_track')
                 OR (json_extract(tracks.album_json, '\$.mbid') IS NOT NULL
                     AND length(trim(CAST(json_extract(tracks.album_json, '\$.mbid') AS TEXT))) > 0)
               )
            THEN tracks.album_json
          ELSE excluded.album_json
        END,
        duration_ms = CASE
          WHEN excluded.duration_ms > 0 THEN excluded.duration_ms
          ELSE tracks.duration_ms
        END,
        thumbnails_json = CASE
          WHEN excluded.thumbnails_json != '[]' THEN excluded.thumbnails_json
          ELSE tracks.thumbnails_json
        END,
        explicit = excluded.explicit,
        video_type = COALESCE(excluded.video_type, tracks.video_type),
        loudness_db = COALESCE(excluded.loudness_db, tracks.loudness_db),
        loudness_per_format = CASE
          WHEN excluded.loudness_per_format != 0 THEN excluded.loudness_per_format
          ELSE tracks.loudness_per_format
        END,
        updated_at_ms = excluded.updated_at_ms,
        deleted = 0,
        device_id = excluded.device_id
      ''',
      [
        sanitized.track.videoId,
        sanitized.track.title,
        artistsJson,
        albumJson,
        sanitized.track.duration.inMilliseconds,
        thumbnailsJson,
        sanitized.track.explicit ? 1 : 0,
        sanitized.track.videoType,
        loudnessDb,
        loudnessPerFormat ? 1 : 0,
        nowMs,
        nowMs,
        _db.deviceId,
        sanitized.titleLowConfidence ? 1 : 0,
        sanitized.hasVerifiedArtistId ? 1 : 0,
        sanitized.hasVerifiedAlbumId ? 1 : 0,
      ],
    );
  }

  /// Sanitizes incoming track metadata before an atomic SQLite upsert:
  /// - Strips playlist/mix/radio IDs from `AlbumRef.id` and drops unknown album labels.
  /// - Strips invalid/placeholder artist IDs.
  /// - Flags low-confidence titles (empty, placeholder, videoId, or unverified
  ///   `title == artist` stub) so `ON CONFLICT DO UPDATE` preserves an existing
  ///   established title atomically without an extra SELECT round-trip.
  static ({
    Track track,
    bool titleLowConfidence,
    bool hasVerifiedArtistId,
    bool hasVerifiedAlbumId,
  })
  _sanitizeIncoming(Track incoming) {
    final cleanedArtists = [
      for (final a in incoming.artists)
        ArtistRef(
          id: ArtistIdentityResolver.sanitizeVerifiedArtistId(a.id),
          name: a.name,
        ),
    ];
    final hasVerifiedArtistId = cleanedArtists.any((a) => a.id != null);

    AlbumRef? cleanedAlbum;
    if (incoming.album != null) {
      final cleanName = ArtistIdentityResolver.cleanDisplayName(
        incoming.album!.name,
      );
      if (!ArtistIdentityResolver.isUnknownLabel(cleanName)) {
        final validId = TrackMetadataResolver.sanitizeVerifiedAlbumId(
          incoming.album!.id,
        );
        final cleanAlbumArtist = ArtistIdentityResolver.cleanDisplayName(
          incoming.album!.albumArtist ?? '',
        );
        final cleanMbid = incoming.album!.musicBrainzAlbumId?.trim();
        final effectiveSource = validId != null
            ? AlbumMetadataSource.verifiedYoutubeId
            : (incoming.album!.source != AlbumMetadataSource.legacyUnknown
                  ? incoming.album!.source
                  : (incoming.videoId.startsWith('local_')
                        ? AlbumMetadataSource.localAudioTag
                        : AlbumMetadataSource.legacyUnknown));
        cleanedAlbum = AlbumRef(
          id: validId,
          name: cleanName,
          year: incoming.album!.year,
          albumArtist: ArtistIdentityResolver.isUnknownLabel(cleanAlbumArtist)
              ? null
              : cleanAlbumArtist,
          isCompilation: incoming.album!.isCompilation,
          musicBrainzAlbumId: (cleanMbid != null && cleanMbid.isNotEmpty)
              ? cleanMbid
              : null,
          source: effectiveSource,
        );
      }
    }
    final hasVerifiedAlbumId =
        cleanedAlbum != null &&
        (cleanedAlbum.id != null || cleanedAlbum.hasTrustedSource);

    final cleanTitle = ArtistIdentityResolver.cleanDisplayName(incoming.title);
    final incomingIsInvalid = TrackMetadataResolver.isInvalidTrackTitle(
      cleanTitle,
      videoId: incoming.videoId,
    );
    final titleNorm = ArtistIdentityResolver.normalizeName(cleanTitle);
    final artistNorms = <String>{
      for (final a in cleanedArtists)
        ArtistIdentityResolver.normalizeName(a.name),
      if (incoming.artistLabel.isNotEmpty)
        ArtistIdentityResolver.normalizeName(incoming.artistLabel),
    };
    final matchesArtist =
        titleNorm.isNotEmpty && artistNorms.contains(titleNorm);
    final hasVerifiedMeta = hasVerifiedArtistId || hasVerifiedAlbumId;
    final titleLowConfidence =
        incomingIsInvalid || (matchesArtist && !hasVerifiedMeta);

    return (
      track: Track(
        videoId: incoming.videoId,
        setVideoId: incoming.setVideoId,
        title: cleanTitle.isNotEmpty ? cleanTitle : incoming.title,
        artists: List<ArtistRef>.unmodifiable(cleanedArtists),
        album: cleanedAlbum,
        duration: incoming.duration,
        thumbnails: incoming.thumbnails,
        explicit: incoming.explicit,
        videoType: incoming.videoType,
        itagHint: incoming.itagHint,
        likeStatus: incoming.likeStatus,
        pairedVideoId: incoming.pairedVideoId,
        isVideo: incoming.isVideo,
        subtitle: incoming.subtitle,
      ),
      titleLowConfidence: titleLowConfidence,
      hasVerifiedArtistId: hasVerifiedArtistId,
      hasVerifiedAlbumId: hasVerifiedAlbumId,
    );
  }

  Future<CachedTrackEntry?> findByVideoId(String videoId) async {
    final rows = await _db.db.query(
      'tracks',
      where: 'video_id = ? AND deleted = 0',
      whereArgs: [videoId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return _rowToEntry(rows.first);
  }

  Future<Map<String, CachedTrackEntry>> findByVideoIds(
    Iterable<String> videoIds,
  ) async {
    final unique = videoIds.toSet().toList(growable: false);
    if (unique.isEmpty) {
      return const {};
    }
    final placeholders = List.filled(unique.length, '?').join(',');
    final rows = await _db.db.query(
      'tracks',
      where: 'video_id IN ($placeholders) AND deleted = 0',
      whereArgs: unique,
    );
    return {
      for (final row in rows)
        if (row['video_id'] is String)
          row['video_id'] as String: _rowToEntry(row),
    };
  }

  Future<int> countTracks() async {
    final rows = await _db.db.rawQuery(
      "SELECT COUNT(*) AS cnt FROM tracks WHERE deleted = 0 AND instr(video_id, ':') = 0",
    );
    if (rows.isEmpty) return 0;
    return (rows.first['cnt'] as num?)?.toInt() ?? 0;
  }

  static CachedTrackEntry _rowToEntry(Map<String, Object?> row) {
    final artists = <ArtistRef>[];
    final rawArtists = row['artists_json'];
    if (rawArtists is String && rawArtists.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawArtists);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              final name = item['name'];
              if (name is String && name.isNotEmpty) {
                artists.add(
                  ArtistRef(
                    id: item['id'] is String ? item['id'] as String : null,
                    name: name,
                  ),
                );
              }
            }
          }
        }
      } catch (_) {}
    }

    AlbumRef? album;
    final rawAlbum = row['album_json'];
    if (rawAlbum is String && rawAlbum.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawAlbum);
        if (decoded is Map && decoded['name'] is String) {
          final rawArtist = decoded['albumArtist']?.toString().trim();
          final rawMbid = decoded['mbid']?.toString().trim();
          album = AlbumRef(
            id: decoded['id'] is String ? decoded['id'] as String : null,
            name: decoded['name'] as String,
            year: decoded['year'] is int
                ? decoded['year'] as int
                : (decoded['year'] as num?)?.toInt(),
            albumArtist: (rawArtist != null && rawArtist.isNotEmpty)
                ? rawArtist
                : null,
            isCompilation:
                decoded['compilation'] == true || decoded['compilation'] == 1,
            musicBrainzAlbumId: (rawMbid != null && rawMbid.isNotEmpty)
                ? rawMbid
                : null,
            source: AlbumMetadataSource.fromStorageKey(
              decoded['src']?.toString(),
            ),
          );
        }
      } catch (_) {}
    }

    final thumbnails = <Thumbnail>[];
    final rawThumbs = row['thumbnails_json'];
    if (rawThumbs is String && rawThumbs.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawThumbs);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map && item['url'] is String) {
              thumbnails.add(
                Thumbnail(
                  url: item['url'] as String,
                  width: (item['w'] as num?)?.toInt() ?? 0,
                  height: (item['h'] as num?)?.toInt() ?? 0,
                ),
              );
            }
          }
        }
      } catch (_) {}
    }

    final durationMs = (row['duration_ms'] as num?)?.toInt() ?? 0;
    final track = Track(
      videoId: row['video_id'] as String,
      title: row['title'] as String,
      artists: List.unmodifiable(artists),
      album: album,
      duration: Duration(milliseconds: durationMs < 0 ? 0 : durationMs),
      thumbnails: List.unmodifiable(thumbnails),
      explicit: ((row['explicit'] as num?)?.toInt() ?? 0) != 0,
      videoType: row['video_type'] as String?,
    );

    return CachedTrackEntry(
      track: track,
      loudnessDb: (row['loudness_db'] as num?)?.toDouble(),
      loudnessPerFormat:
          ((row['loudness_per_format'] as num?)?.toInt() ?? 0) != 0,
      firstSeenMs: (row['first_seen_ms'] as num?)?.toInt() ?? 0,
      updatedAtMs: (row['updated_at_ms'] as num?)?.toInt() ?? 0,
    );
  }
}
