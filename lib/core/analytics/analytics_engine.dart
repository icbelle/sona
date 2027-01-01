/// Pure-Dart analytics aggregation, unified timezone/DST-safe windowing,
/// midnight/multi-hour attribution, canonical artist identity resolution,
/// insights, memories, heatmap, and drill-down computation engine
/// (`§1`–`§14`, `§19`).
///
/// Ownership: `lib/core/analytics/`. Pure Dart; zero Flutter/SQLite imports so
/// heavy computations can run safely in background isolates or deterministic
/// multi-timezone unit tests.
library;

import 'dart:math' as math;

import 'package:ytmusic_client/core/analytics/analytics_models.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/local_music/local_music_models.dart';

/// Enriched raw session row joined with optional cached `tracks` metadata,
/// `local_music_tracks` tags, and `play_segments` wall-clock intervals.
final class EnrichedPlayEvent {
  const EnrichedPlayEvent({
    required this.session,
    this.artists = const [],
    this.albumId,
    this.albumName,
    this.albumSource,
    this.albumArtist,
    this.albumYear,
    this.discNumber,
    this.trackNumber,
    this.isCompilation = false,
    this.musicBrainzAlbumId,
    this.thumbnailUrl,
    this.segments = const [],
    this.trackTableTitle,
    this.trackTableAlbumId,
    this.trackTableAlbumName,
    this.trackTableAlbumSource,
    this.trackTableAlbumArtist,
    this.trackTableAlbumYear,
    this.trackTableIsCompilation = false,
    this.trackTableMusicBrainzAlbumId,
    this.contextAlbumId,
    this.contextAlbumName,
    this.trackTableUpdatedAtMs,
    this.localAlbumTag,
    this.localFolderPath,
    this.localWatchedRootPath,
    this.localCoverPath,
  });

  final ListeningSessionRecord session;
  final List<ArtistRef> artists;
  final String? albumId;
  final String? albumName;
  final AlbumMetadataSource? albumSource;
  final String? albumArtist;
  final int? albumYear;
  final int? discNumber;
  final int? trackNumber;
  final bool isCompilation;
  final String? musicBrainzAlbumId;
  final String? thumbnailUrl;
  final List<PlaySegmentRecord> segments;
  final String? trackTableTitle;
  final String? trackTableAlbumId;
  final String? trackTableAlbumName;
  final AlbumMetadataSource? trackTableAlbumSource;
  final String? trackTableAlbumArtist;
  final int? trackTableAlbumYear;
  final bool trackTableIsCompilation;
  final String? trackTableMusicBrainzAlbumId;
  final String? contextAlbumId;
  final String? contextAlbumName;
  final int? trackTableUpdatedAtMs;
  final String? localAlbumTag;
  final String? localFolderPath;
  final String? localWatchedRootPath;
  final String? localCoverPath;
}

/// Canonical resolved album metadata returned by [TrackMetadataResolver].
final class ResolvedAlbumIdentity {
  const ResolvedAlbumIdentity({
    required this.key,
    this.albumId,
    required this.name,
    required this.artistName,
    this.artistId,
  });

  final String key;
  final String? albumId;
  final String name;
  final String artistName;
  final String? artistId;
}

/// Shared local-library album group built using the exact same provenance and
/// multi-artist grouping rules as [TrackMetadataResolver].
final class LocalMusicAlbumGroup {
  const LocalMusicAlbumGroup({
    required this.albumKey,
    required this.albumName,
    required this.artistName,
    this.artistId,
    this.coverPath,
    this.year,
    required this.tracks,
    this.isUntaggedFallback = false,
  });

  final String albumKey;
  final String albumName;
  final String artistName;
  final String? artistId;
  final String? coverPath;
  final int? year;
  final List<LocalMusicTrack> tracks;
  final bool isUntaggedFallback;
}

/// Order-independent, provenance-aware track & album metadata resolver shared
/// across Statistics, Local Music Library, Album Details, Recent Sessions,
/// drill-downs, memories, insights, and playback/playlist actions.
///
/// Album Provenance Trust Hierarchy (highest -> lowest):
/// 1. Verified YouTube Music album ID (`MPREb_...`).
/// 2. Verified real Album / Single / EP browse page (`verifiedAlbumPage`).
/// 3. Local audio file original tags (`localAudioTag` / `local_music_tracks`).
/// 4. Trusted structured track metadata (`structuredTrackMeta`) / MusicBrainz ID.
/// 5. Verified historical album metadata for the same `videoId`.
/// 6. Multi-signal corroborated album metadata (`albumArtist`, `isCompilation`,
///    `year`, `discNumber`/`trackNumber`, embedded artwork, local folder).
/// 7. Ambiguous legacy metadata — ONLY Tier 7 is filtered against same-account
///    playlist titles, session `playlistTitle`, or auto-playlist patterns.
///
/// Multi-artist grouping guarantees:
/// - Artist count NEVER causes an album to be rejected (supports 1, 2, 3, 10,
///   50, 100+ artist soundtracks, compilations, OSTs, and collaborations).
/// - Tracks with shared identity or strong corroborating signals (album ID,
///   MusicBrainz Album ID, compilation / Various Artists, album artist,
///   dedicated local album folder including `Disc 1`/`Disc 2`, embedded cover
///   hash, shared album cover URL, or overlapping collab credits) group into
///   ONE canonical album.
/// - Independent same-named albums by different artists (`Greatest Hits`) and
///   distinct editions (`Standard` vs `Deluxe`) stay strictly separate.
final class TrackMetadataResolver {
  TrackMetadataResolver._({
    required this._titleByVideoId,
    required this._albumByVideoId,
  });

  static const Set<String> _invalidTitlePlaceholders = {
    'unknown',
    'unknown track',
    'unknown song',
    'unknown title',
    'untitled',
    'bilinmeyen şarkı',
    'bilinmeyen parça',
    'null',
    'undefined',
    'n/a',
    'loading',
    'loading...',
  };

  static const Set<String> _placeholderAlbumIds = {
    'null',
    'undefined',
    'unknown',
    'none',
    'n/a',
    'local',
  };

  static const Set<String> _variousArtistsNormLabels = {
    'various artists',
    'various artist',
    'various',
    'va',
    'v.a.',
    'v.a',
    'v/a',
    'çeşitli sanatçılar',
    'cesitli sanatcilar',
    'diverse interpreten',
    'artistes divers',
    'artistas varios',
    'vários artistas',
    'varios artistas',
    'разные исполнители',
  };

  static final RegExp _discSubfolderRegex = RegExp(
    r'^(?:disc|disk|cd|side|vol\.?|volume)\s*(?:\d{1,2}|[a-z])$',
    caseSensitive: false,
  );

  static final RegExp _googleImageSizeSuffixRegex = RegExp(
    r'=[whs]\d+[^/]*$',
    caseSensitive: false,
  );

  static final RegExp _suspiciousAutoPlaylistAlbumRegex = RegExp(
    r'^(?:\d{4}\s+recap|liked\s+music|beğenilen\s+müzikler|my\s+supermix|discover\s+mix|archive\s+mix|replay\s+mix|new\s+release\s+mix|chill\s+(?:super)?mix|workout\s+(?:super)?mix|focus\s+(?:super)?mix|energy\s+(?:super)?mix|party\s+(?:super)?mix|commute\s+(?:super)?mix|fall\s+asleep|presenting\s+.+|.+\s+uploads)$',
    caseSensitive: false,
  );

  final Map<String, String> _titleByVideoId;
  final Map<String, ResolvedAlbumIdentity> _albumByVideoId;

  /// Validates whether [rawId] is a genuine album browse/entity identifier,
  /// strictly rejecting playlist/radio/channel/local IDs and placeholders.
  static String? sanitizeVerifiedAlbumId(String? rawId) {
    final trimmed = rawId?.trim();
    if (trimmed == null || trimmed.length < 3) return null;
    if (trimmed.contains(RegExp(r'\s'))) return null;
    final lower = trimmed.toLowerCase();
    if (_placeholderAlbumIds.contains(lower)) return null;
    if (lower.startsWith('local_') ||
        trimmed.startsWith('VL') ||
        trimmed.startsWith('PL') ||
        trimmed.startsWith('RD') ||
        trimmed.startsWith('FE') ||
        trimmed == 'LM' ||
        trimmed.startsWith('UU') ||
        trimmed.startsWith('LL') ||
        trimmed.startsWith('WL') ||
        trimmed.startsWith('UC') ||
        trimmed.startsWith('MPLA') ||
        trimmed.startsWith('MPAD')) {
      return null;
    }
    return trimmed;
  }

  /// Validates and canonicalizes a MusicBrainz Album ID (or similar UUID/ID).
  static String? sanitizeMusicBrainzAlbumId(String? rawId) {
    final trimmed = rawId?.trim();
    if (trimmed == null || trimmed.length < 4) return null;
    if (trimmed.contains(RegExp(r'\s'))) return null;
    final lower = trimmed.toLowerCase();
    if (_placeholderAlbumIds.contains(lower)) return null;
    return lower;
  }

  /// Returns `true` when [raw] represents a Various Artists / compilation label.
  static bool isVariousArtistsLabel(String? raw) {
    final norm = ArtistIdentityResolver.normalizeName(raw ?? '');
    return norm.isNotEmpty && _variousArtistsNormLabels.contains(norm);
  }

  /// Normalizes a filesystem directory path for internal grouping ONLY
  /// (never used as a user-visible album title!). Collapses multi-disc child
  /// folders (`Disc 1`, `Disc 2`, `CD 1`, `Side A`, etc.) to their parent.
  static ({String normalized, String leafName, bool collapsedDiscSubdir})?
  normalizeLocalAlbumFolder(String? rawFolder) {
    if (rawFolder == null) return null;
    var norm = rawFolder.trim().replaceAll('\\', '/');
    while (norm.length > 1 && norm.endsWith('/')) {
      norm = norm.substring(0, norm.length - 1);
    }
    if (norm.isEmpty) return null;
    var collapsed = false;
    final parts = norm.split('/').where((seg) => seg.isNotEmpty).toList();
    if (parts.length >= 2 && _discSubfolderRegex.hasMatch(parts.last.trim())) {
      parts.removeLast();
      collapsed = true;
    }
    if (parts.isEmpty) return null;
    final hasLeadingSlash = norm.startsWith('/');
    final joined = (hasLeadingSlash ? '/' : '') + parts.join('/');
    return (
      normalized: joined.toLowerCase(),
      leafName: parts.last.trim(),
      collapsedDiscSubdir: collapsed,
    );
  }

  static String? _normalizePlainPath(String? rawPath) {
    if (rawPath == null) return null;
    var norm = rawPath.trim().replaceAll('\\', '/');
    while (norm.length > 1 && norm.endsWith('/')) {
      norm = norm.substring(0, norm.length - 1);
    }
    if (norm.isEmpty) return null;
    return norm.toLowerCase();
  }

  /// Extracts a canonical shared album artwork key (never per-video `ytimg`
  /// thumbnails and never URLs tied to a single `videoId`).
  static String? extractSharedArtworkUrl(String? rawUrl, String videoId) {
    final trimmed = rawUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('file:')) return null;
    if (lower.contains('i.ytimg.com') ||
        lower.contains('img.youtube.com') ||
        lower.contains('yt3.ggpht.com')) {
      return null;
    }
    final vid = videoId.trim().toLowerCase();
    if (vid.length >= 4 && lower.contains(vid)) {
      return null;
    }
    final qIdx = trimmed.indexOf('?');
    var canonical = qIdx >= 0 ? trimmed.substring(0, qIdx) : trimmed;
    if (canonical.toLowerCase().contains('googleusercontent.com')) {
      canonical = canonical.replaceFirst(_googleImageSizeSuffixRegex, '');
    }
    return canonical.toLowerCase();
  }

  /// Extracts a normalized local cover path from either an explicit
  /// [localCoverPath] or a `file://` [thumbnailUrl].
  static String? extractLocalCoverPath(
    String? localCoverPath,
    String? thumbnailUrl,
  ) {
    final direct = _normalizePlainPath(localCoverPath);
    if (direct != null) return direct;
    final thumb = thumbnailUrl?.trim();
    if (thumb != null && thumb.toLowerCase().startsWith('file://')) {
      try {
        return _normalizePlainPath(Uri.parse(thumb).toFilePath());
      } catch (_) {
        return _normalizePlainPath(thumb);
      }
    }
    return null;
  }

  /// Returns `true` when [raw] is empty, a generic placeholder, or equals
  /// [videoId]. Does NOT reject based on artist-name equality alone.
  static bool isInvalidTrackTitle(String? raw, {String? videoId}) {
    final clean = ArtistIdentityResolver.cleanDisplayName(raw ?? '');
    if (clean.isEmpty) return true;
    final norm = ArtistIdentityResolver.normalizeName(clean);
    if (_invalidTitlePlaceholders.contains(norm)) return true;
    final vid = videoId?.trim();
    if (vid != null &&
        vid.isNotEmpty &&
        clean.toLowerCase() == vid.toLowerCase()) {
      return true;
    }
    return false;
  }

  factory TrackMetadataResolver.fromEvents(
    Iterable<EnrichedPlayEvent> events, {
    Set<String> knownPlaylistTitles = const {},
    Map<String, Set<String>> knownPlaylistTitlesByAccount = const {},
    ArtistIdentityResolver? artistResolver,
  }) {
    final eventList = events.toList(growable: false);
    final effectiveArtistResolver =
        artistResolver ?? ArtistIdentityResolver.fromEvents(eventList);

    // 1. Collect known playlist titles strictly scoped by accountId so one
    //    account's playlists NEVER affect another account's album resolution.
    final flatPlaylistNorms = <String>{
      for (final p in knownPlaylistTitles)
        if (ArtistIdentityResolver.normalizeName(p).isNotEmpty)
          ArtistIdentityResolver.normalizeName(p),
    };
    final playlistNormsByAccount = <String, Set<String>>{};
    for (final entry in knownPlaylistTitlesByAccount.entries) {
      final accKey = entry.key.trim();
      final set = playlistNormsByAccount.putIfAbsent(accKey, () => <String>{});
      for (final p in entry.value) {
        final norm = ArtistIdentityResolver.normalizeName(p);
        if (norm.isNotEmpty) set.add(norm);
      }
    }
    if (flatPlaylistNorms.isNotEmpty) {
      playlistNormsByAccount
          .putIfAbsent('', () => <String>{})
          .addAll(flatPlaylistNorms);
    }

    // Track per-account session playlist titles separately from global title
    // disambiguation (`confirmedPlaylistNorms`).
    final sessionPlaylistNormsByAccount = <String, Set<String>>{};
    final playlistTitleVideoIds = <String, Set<String>>{};
    final playlistTitlesWithExplicitId = <String>{};
    for (final ev in eventList) {
      final pt = ArtistIdentityResolver.normalizeName(
        ev.session.playlistTitle ?? '',
      );
      if (pt.isNotEmpty) {
        final accKey = ev.session.accountId?.trim() ?? '';
        (sessionPlaylistNormsByAccount[accKey] ??= <String>{}).add(pt);
        (playlistTitleVideoIds[pt] ??= <String>{}).add(ev.session.videoId);
        if (ev.session.playlistId != null &&
            ev.session.playlistId!.trim().isNotEmpty) {
          playlistTitlesWithExplicitId.add(pt);
        }
      }
    }

    final allAccountPlaylistNorms = <String>{
      ...flatPlaylistNorms,
      for (final s in playlistNormsByAccount.values) ...s,
    };
    final confirmedPlaylistNorms = <String>{
      ...allAccountPlaylistNorms,
      ...playlistTitlesWithExplicitId,
      for (final e in playlistTitleVideoIds.entries)
        if (e.value.length >= 2) e.key,
    };

    // Named non-empty accounts present in `playlistNormsByAccount`.
    final namedPlaylistAccounts = playlistNormsByAccount.keys
        .where((k) => k.isNotEmpty)
        .toList(growable: false);

    // Helper: returns playlist titles strictly applicable to [accountId] for
    // Tier-7 ambiguous legacy metadata ONLY.
    Set<String> tier7PlaylistsForAccount(String? accountId) {
      final accKey = accountId?.trim() ?? '';
      final out = <String>{...flatPlaylistNorms};
      if (accKey.isNotEmpty) {
        final accSet = playlistNormsByAccount[accKey];
        if (accSet != null) out.addAll(accSet);
        final sessSet = sessionPlaylistNormsByAccount[accKey];
        if (sessSet != null) out.addAll(sessSet);
      } else {
        final unscoped = playlistNormsByAccount[''];
        if (unscoped != null) out.addAll(unscoped);
        final unscopedSess = sessionPlaylistNormsByAccount[''];
        if (unscopedSess != null) out.addAll(unscopedSess);
        // Single-account legacy DB compatibility: when unassigned pre-account
        // events exist alongside exactly ONE cached account's sidebar cache,
        // apply that single account's playlist titles to Tier-7 legacy rows.
        if (namedPlaylistAccounts.length == 1) {
          final single = playlistNormsByAccount[namedPlaylistAccounts.single];
          if (single != null) out.addAll(single);
        }
      }
      return out;
    }

    // 2. Group events by videoId.
    final byVideo = <String, List<EnrichedPlayEvent>>{};
    for (final ev in eventList) {
      (byVideo[ev.session.videoId] ??= <EnrichedPlayEvent>[]).add(ev);
    }

    // 3. Pass 1: deterministically resolve each videoId's canonical title and
    //    provenance-verified album candidate independently of input order.
    final resolvedTitles = <String, String>{};
    final perVideoAlbums = <String, _ResolvedVideoAlbum>{};

    final sortedVideoIds = byVideo.keys.toList()..sort();
    for (final videoId in sortedVideoIds) {
      final group = byVideo[videoId]!;
      resolvedTitles[videoId] = _resolveTitleForGroup(
        videoId: videoId,
        group: group,
        artistResolver: effectiveArtistResolver,
        confirmedPlaylistNorms: confirmedPlaylistNorms,
      );
      final resolvedAlbum = _resolveAlbumForGroup(
        videoId: videoId,
        group: group,
        artistResolver: effectiveArtistResolver,
        tier7PlaylistsForAccount: tier7PlaylistsForAccount,
      );
      if (resolvedAlbum != null) {
        perVideoAlbums[videoId] = resolvedAlbum;
      }
    }

    // 4. Pass 2: group multi-artist albums across all resolved videoIds using
    //    deterministic, order-independent shared-identity & corroboration rules.
    final resolvedAlbums = _groupResolvedAlbums(
      perVideoAlbums: perVideoAlbums,
      artistResolver: effectiveArtistResolver,
    );

    return TrackMetadataResolver._(
      titleByVideoId: resolvedTitles,
      albumByVideoId: resolvedAlbums,
    );
  }

  /// Groups [tracks] from the Local Music Library into canonical albums using
  /// the exact same provenance & multi-artist grouping rules as Statistics.
  ///
  /// Files with no album tag are NEVER assigned their parent folder name as an
  /// album title; when [untitledAlbumLabel] is non-empty they are placed in a
  /// single clearly marked fallback bucket (`isUntaggedFallback: true`) so
  /// users can still browse and play untagged files in Library -> Albums.
  static List<LocalMusicAlbumGroup> groupLocalMusicAlbums(
    Iterable<LocalMusicTrack> tracks, {
    String untitledAlbumLabel = '',
  }) {
    final trackList = tracks.toList(growable: false);
    if (trackList.isEmpty) return const [];

    final taggedTracks = <LocalMusicTrack>[];
    final untaggedTracks = <LocalMusicTrack>[];
    for (final t in trackList) {
      final cleanAlbum = ArtistIdentityResolver.cleanDisplayName(t.album ?? '');
      if (ArtistIdentityResolver.isUnknownLabel(cleanAlbum)) {
        untaggedTracks.add(t);
      } else {
        taggedTracks.add(t);
      }
    }

    final syntheticEvents = <EnrichedPlayEvent>[];
    final trackByVideoId = <String, LocalMusicTrack>{};
    for (final t in taggedTracks) {
      trackByVideoId[t.videoId] = t;
      final parentDir = _parentDirectoryOf(t.filePath) ?? t.folderPath;
      final artistText = t.artist?.trim() ?? '';
      syntheticEvents.add(
        EnrichedPlayEvent(
          session: ListeningSessionRecord(
            id: 'local_grp_${t.videoId}',
            deviceId: 'local',
            videoId: t.videoId,
            title: t.title,
            artistLabel: artistText.isEmpty ? null : artistText,
            albumName: t.album,
            startedAtMs: t.addedAtMs,
            activeMs: 0,
            trackDurationMs: t.durationMs,
            outcome: PlayEventOutcome.completed,
            offline: true,
            source: AnalyticsSource.download,
            appVersion: '',
            createdAtMs: t.addedAtMs,
            updatedAtMs: t.addedAtMs,
          ),
          artists: artistText.isEmpty
              ? const []
              : [ArtistRef(name: artistText)],
          albumName: t.album,
          albumSource: AlbumMetadataSource.localAudioTag,
          albumArtist: t.albumArtist,
          albumYear: t.year,
          discNumber: t.discNumber,
          trackNumber: t.trackNumber,
          isCompilation: t.isCompilation,
          musicBrainzAlbumId: t.musicBrainzAlbumId,
          localAlbumTag: t.album,
          localFolderPath: parentDir,
          localWatchedRootPath: t.folderPath,
          localCoverPath: t.coverPath,
        ),
      );
    }

    final resolver = TrackMetadataResolver.fromEvents(syntheticEvents);
    final grouped =
        <String, ({ResolvedAlbumIdentity id, List<LocalMusicTrack> tracks})>{};
    for (final ev in syntheticEvents) {
      final resolved = resolver.resolveAlbum(ev);
      final lt = trackByVideoId[ev.session.videoId]!;
      if (resolved == null) {
        untaggedTracks.add(lt);
        continue;
      }
      final bucket = grouped.putIfAbsent(
        resolved.key,
        () => (id: resolved, tracks: <LocalMusicTrack>[]),
      );
      bucket.tracks.add(lt);
    }

    int compareLocalTrackOrder(LocalMusicTrack a, LocalMusicTrack b) {
      final dA = a.discNumber ?? 9999;
      final dB = b.discNumber ?? 9999;
      if (dA != dB) return dA.compareTo(dB);
      final tA = a.trackNumber ?? 9999;
      final tB = b.trackNumber ?? 9999;
      if (tA != tB) return tA.compareTo(tB);
      final titleCmp = ArtistIdentityResolver.normalizeName(a.title)
          .compareTo(ArtistIdentityResolver.normalizeName(b.title));
      if (titleCmp != 0) return titleCmp;
      return a.videoId.compareTo(b.videoId);
    }

    final result = <LocalMusicAlbumGroup>[];
    for (final entry in grouped.values) {
      final sortedTracks = List<LocalMusicTrack>.of(entry.tracks)
        ..sort(compareLocalTrackOrder);
      String? cover;
      int? year;
      for (final t in sortedTracks) {
        if (cover == null && t.coverPath != null && t.coverPath!.isNotEmpty) {
          cover = t.coverPath;
        }
        if (year == null && t.year != null) {
          year = t.year;
        }
      }
      result.add(
        LocalMusicAlbumGroup(
          albumKey: entry.id.key,
          albumName: entry.id.name,
          artistName: entry.id.artistName,
          artistId: entry.id.artistId,
          coverPath: cover,
          year: year,
          tracks: List<LocalMusicTrack>.unmodifiable(sortedTracks),
        ),
      );
    }

    result.sort((a, b) {
      final nameCmp = ArtistIdentityResolver.normalizeName(a.albumName)
          .compareTo(ArtistIdentityResolver.normalizeName(b.albumName));
      if (nameCmp != 0) return nameCmp;
      return ArtistIdentityResolver.normalizeName(a.artistName)
          .compareTo(ArtistIdentityResolver.normalizeName(b.artistName));
    });

    if (untaggedTracks.isNotEmpty && untitledAlbumLabel.trim().isNotEmpty) {
      final sortedUntagged = List<LocalMusicTrack>.of(untaggedTracks)
        ..sort(compareLocalTrackOrder);
      String? cover;
      for (final t in sortedUntagged) {
        if (t.coverPath != null && t.coverPath!.isNotEmpty) {
          cover = t.coverPath;
          break;
        }
      }
      result.add(
        LocalMusicAlbumGroup(
          albumKey: '__untagged__',
          albumName: untitledAlbumLabel.trim(),
          artistName: '',
          coverPath: cover,
          tracks: List<LocalMusicTrack>.unmodifiable(sortedUntagged),
          isUntaggedFallback: true,
        ),
      );
    }

    return List<LocalMusicAlbumGroup>.unmodifiable(result);
  }

  static String? _parentDirectoryOf(String filePath) {
    final norm = filePath.trim().replaceAll('\\', '/');
    final idx = norm.lastIndexOf('/');
    if (idx <= 0) return null;
    return norm.substring(0, idx);
  }

  static String _resolveTitleForGroup({
    required String videoId,
    required List<EnrichedPlayEvent> group,
    required ArtistIdentityResolver artistResolver,
    required Set<String> confirmedPlaylistNorms,
  }) {
    final artistNorms = <String>{};
    final sessionPlaylistNorms = <String>{};
    final candidates = <String, _TitleCandidateAcc>{};
    String? trackTableTitle;
    int? trackTableUpdatedAtMs;
    var hasVerifiedTrackMeta = false;
    var latestSessionMs = 0;

    for (final ev in group) {
      final s = ev.session;
      if (s.startedAtMs > latestSessionMs) latestSessionMs = s.startedAtMs;

      for (final c in artistResolver.resolveEvent(ev)) {
        if (!ArtistIdentityResolver.isUnknownLabel(c.name)) {
          artistNorms.add(ArtistIdentityResolver.normalizeName(c.name));
        }
        if (c.artistId != null) hasVerifiedTrackMeta = true;
      }
      for (final a in ev.artists) {
        if (ArtistIdentityResolver.sanitizeVerifiedArtistId(a.id) != null) {
          hasVerifiedTrackMeta = true;
        }
        final normA = ArtistIdentityResolver.normalizeName(a.name);
        if (normA.isNotEmpty) artistNorms.add(normA);
      }
      if (sanitizeVerifiedAlbumId(ev.trackTableAlbumId) != null ||
          sanitizeVerifiedAlbumId(ev.albumId) != null) {
        hasVerifiedTrackMeta = true;
      }
      final rawSnapArtist = ArtistIdentityResolver.normalizeName(
        s.artistLabel ?? '',
      );
      if (rawSnapArtist.isNotEmpty) artistNorms.add(rawSnapArtist);

      final plNorm = ArtistIdentityResolver.normalizeName(
        s.playlistTitle ?? '',
      );
      if (plNorm.isNotEmpty) sessionPlaylistNorms.add(plNorm);

      // Capture track-table title (prefer newest trackTableUpdatedAtMs cleanly)
      final rawTableTitle = ArtistIdentityResolver.cleanDisplayName(
        ev.trackTableTitle ?? '',
      );
      if (!isInvalidTrackTitle(rawTableTitle, videoId: videoId)) {
        final upd = ev.trackTableUpdatedAtMs ?? 0;
        if (trackTableTitle == null ||
            upd > (trackTableUpdatedAtMs ?? -1) ||
            (upd == (trackTableUpdatedAtMs ?? -1) &&
                rawTableTitle.compareTo(trackTableTitle) < 0)) {
          trackTableTitle = rawTableTitle;
          trackTableUpdatedAtMs = ev.trackTableUpdatedAtMs;
        }
      }

      final cleanTitle = ArtistIdentityResolver.cleanDisplayName(s.title);
      if (isInvalidTrackTitle(cleanTitle, videoId: videoId)) continue;
      final norm = ArtistIdentityResolver.normalizeName(cleanTitle);
      final acc = candidates.putIfAbsent(norm, () => _TitleCandidateAcc(norm));
      final activeMs = math.max(0, s.activeMs);
      final isMeaningful =
          s.outcome == PlayEventOutcome.completed || activeMs >= 30000;
      final double sessionWeight;
      if (isMeaningful) {
        sessionWeight = 10.0 + math.min(activeMs, 600000) / 60000.0;
      } else if (activeMs >= 10000) {
        sessionWeight = 4.0 + activeMs / 60000.0;
      } else {
        sessionWeight = 1.0 + activeMs / 60000.0;
      }
      acc.addSession(
        display: cleanTitle,
        weight: sessionWeight,
        activeMs: activeMs,
        meaningful: isMeaningful,
        startedAtMs: s.startedAtMs,
      );
    }

    // Check if track-table title is present (even if no session used it yet,
    // e.g. a genuine official YouTube Music title update!)
    if (trackTableTitle != null) {
      final norm = ArtistIdentityResolver.normalizeName(trackTableTitle);
      final acc = candidates.putIfAbsent(norm, () => _TitleCandidateAcc(norm));
      acc.fromTrackTable = true;
      acc.recordDisplay(
        trackTableTitle,
        timestampMs: trackTableUpdatedAtMs ?? latestSessionMs,
        isVerifiedTrackTable: hasVerifiedTrackMeta,
      );
    }

    if (candidates.isEmpty) {
      // Fall back deterministically to any non-empty raw session title or videoId
      final rawFallbacks =
          group
              .map(
                (e) => ArtistIdentityResolver.cleanDisplayName(e.session.title),
              )
              .where((t) => t.isNotEmpty)
              .toList()
            ..sort();
      return rawFallbacks.isNotEmpty ? rawFallbacks.first : videoId;
    }

    // Determine whether a candidate collides with artist name or a known
    // playlist name. Note: a playlist title stored in `play_event_context`
    // could occasionally be the track's own title from a radio/buggy context
    // (as happened in `Sorry`), so ONLY treat a title as playlist-suspicious
    // when it matches a library playlist OR appears on another videoId as well.
    bool isSuspicious(String norm) {
      if (artistNorms.contains(norm)) return true;
      if (confirmedPlaylistNorms.contains(norm) &&
          !candidates[norm]!.hasStrongStandaloneHistory) {
        return true;
      }
      return false;
    }

    final hasNonSuspicious = candidates.keys.any((k) => !isSuspicious(k));

    // Verified official track-table title update rule:
    // If `tracks.title` is backed by verified catalog metadata (verified
    // artist ID or verified album ID), is NOT suspicious (does NOT equal the
    // artist name or a playlist name), and is at least as recent as the latest
    // session (`trackTableUpdatedAtMs >= latestSessionMs`) — honor it!
    if (trackTableTitle != null && hasVerifiedTrackMeta) {
      final tableNorm = ArtistIdentityResolver.normalizeName(trackTableTitle);
      final tableSuspicious = isSuspicious(tableNorm);
      final tableIsCurrentOrNewer =
          trackTableUpdatedAtMs != null &&
          trackTableUpdatedAtMs >= latestSessionMs;
      if (!tableSuspicious && tableIsCurrentOrNewer) {
        final acc = candidates[tableNorm]!;
        return acc.bestDisplay();
      }
    }

    _TitleCandidateAcc? winner;
    double winnerScore = -1.0;

    final sortedKeys = candidates.keys.toList()..sort();
    for (final norm in sortedKeys) {
      final acc = candidates[norm]!;
      var score = acc.weight;
      final suspicious = isSuspicious(norm);
      if (acc.fromTrackTable && !suspicious) {
        score += hasVerifiedTrackMeta ? 18.0 : 6.0;
      }
      if (hasNonSuspicious && suspicious) {
        score *= 0.05;
      }

      if (winner == null) {
        winner = acc;
        winnerScore = score;
        continue;
      }
      final diff = score - winnerScore;
      if (diff > 1e-6) {
        winner = acc;
        winnerScore = score;
      } else if (diff.abs() <= 1e-6) {
        // Strict deterministic tie-breakers independent of input order
        if (acc.meaningfulCount != winner.meaningfulCount) {
          if (acc.meaningfulCount > winner.meaningfulCount) {
            winner = acc;
            winnerScore = score;
          }
        } else if (acc.sessionCount != winner.sessionCount) {
          if (acc.sessionCount > winner.sessionCount) {
            winner = acc;
            winnerScore = score;
          }
        } else if (acc.totalActiveMs != winner.totalActiveMs) {
          if (acc.totalActiveMs > winner.totalActiveMs) {
            winner = acc;
            winnerScore = score;
          }
        } else if (acc.latestMs != winner.latestMs) {
          if (acc.latestMs > winner.latestMs) {
            winner = acc;
            winnerScore = score;
          }
        }
      }
    }

    return winner!.bestDisplay();
  }

  static _ResolvedVideoAlbum? _resolveAlbumForGroup({
    required String videoId,
    required List<EnrichedPlayEvent> group,
    required ArtistIdentityResolver artistResolver,
    required Set<String> Function(String? accountId) tier7PlaylistsForAccount,
  }) {
    final candidates = <String, _AlbumCandidateAcc>{};

    // Deterministic primary artist + full artist credit set for this videoId.
    final primaryVotes = <String, ({ResolvedArtistCredit credit, int count})>{};
    final allArtistKeys = <String>{};
    final folderVotes =
        <
          String,
          ({
            String normalized,
            String leafName,
            bool collapsedDiscSubdir,
            String? watchedRoot,
            int count,
          })
        >{};
    final localCoverVotes = <String, int>{};
    final sharedArtVotes = <String, int>{};

    // Track whether any event for this videoId is a local audio file.
    var isLocalVideo = isLocalTrackVideoId(videoId);

    for (final ev in group) {
      final s = ev.session;
      if (s.isLocalFile) {
        isLocalVideo = true;
      }
      final credits = artistResolver.resolveEvent(ev);
      final pCredit = credits.first;
      final prevP = primaryVotes[pCredit.key];
      primaryVotes[pCredit.key] = (
        credit: prevP?.credit ?? pCredit,
        count: (prevP?.count ?? 0) + 1,
      );
      for (final c in credits) {
        if (!ArtistIdentityResolver.isUnknownLabel(c.name)) {
          allArtistKeys.add(c.key);
        }
      }

      final folderInfo = normalizeLocalAlbumFolder(ev.localFolderPath);
      if (folderInfo != null) {
        final prevF = folderVotes[folderInfo.normalized];
        folderVotes[folderInfo.normalized] = (
          normalized: folderInfo.normalized,
          leafName: folderInfo.leafName,
          collapsedDiscSubdir:
              (prevF?.collapsedDiscSubdir ?? false) ||
              folderInfo.collapsedDiscSubdir,
          watchedRoot:
              prevF?.watchedRoot ??
              _normalizePlainPath(ev.localWatchedRootPath),
          count: (prevF?.count ?? 0) + 1,
        );
      }

      final localCov = extractLocalCoverPath(
        ev.localCoverPath,
        ev.thumbnailUrl,
      );
      if (localCov != null) {
        localCoverVotes[localCov] = (localCoverVotes[localCov] ?? 0) + 1;
      }

      final sharedArt = extractSharedArtworkUrl(ev.thumbnailUrl, videoId);
      if (sharedArt != null) {
        sharedArtVotes[sharedArt] = (sharedArtVotes[sharedArt] ?? 0) + 1;
      }
    }

    ResolvedArtistCredit pickPrimaryArtist() {
      ResolvedArtistCredit? best;
      var bestCount = -1;
      final keys = primaryVotes.keys.toList()..sort();
      for (final k in keys) {
        final v = primaryVotes[k]!;
        final isUnk = ArtistIdentityResolver.isUnknownLabel(v.credit.name);
        final bestIsUnk =
            best == null || ArtistIdentityResolver.isUnknownLabel(best.name);
        if (best == null ||
            (!isUnk && bestIsUnk) ||
            (isUnk == bestIsUnk && v.count > bestCount)) {
          best = v.credit;
          bestCount = v.count;
        }
      }
      return best ??
          const ResolvedArtistCredit(
            key: 'name:unknown artist',
            name: 'Unknown artist',
          );
    }

    ({
      String normalized,
      String leafName,
      bool collapsedDiscSubdir,
      String? watchedRoot,
    })?
    pickBestFolder() {
      if (folderVotes.isEmpty) return null;
      final keys = folderVotes.keys.toList()..sort();
      var best = folderVotes[keys.first]!;
      for (final k in keys.skip(1)) {
        final v = folderVotes[k]!;
        if (v.count > best.count) best = v;
      }
      return (
        normalized: best.normalized,
        leafName: best.leafName,
        collapsedDiscSubdir: best.collapsedDiscSubdir,
        watchedRoot: best.watchedRoot,
      );
    }

    String? pickMostFrequent(Map<String, int> counts) {
      if (counts.isEmpty) return null;
      final keys = counts.keys.toList()..sort();
      var bestKey = keys.first;
      var bestCount = counts[bestKey]!;
      for (final k in keys.skip(1)) {
        final c = counts[k]!;
        if (c > bestCount) {
          bestKey = k;
          bestCount = c;
        }
      }
      return bestKey;
    }

    void consider({
      required String? rawId,
      required String? rawName,
      required AlbumMetadataSource source,
      required String? rawAlbumArtist,
      required int? rawYear,
      required int? rawDiscNumber,
      required int? rawTrackNumber,
      required bool rawIsCompilation,
      required String? rawMbid,
      required bool hasLocalFolderOrCover,
      required bool fromLocalTagSource,
      required bool allowLocalInference,
      required double weight,
      required int timestampMs,
      required String? accountId,
      required String? sessionPlaylistTitle,
    }) {
      final cleanName = ArtistIdentityResolver.cleanDisplayName(rawName ?? '');
      if (ArtistIdentityResolver.isUnknownLabel(cleanName)) return;

      final validId = sanitizeVerifiedAlbumId(rawId);
      final validMbid = sanitizeMusicBrainzAlbumId(rawMbid);
      final cleanAlbumArtist = ArtistIdentityResolver.cleanDisplayName(
        rawAlbumArtist ?? '',
      );
      final effectiveAlbumArtist =
          ArtistIdentityResolver.isUnknownLabel(cleanAlbumArtist)
          ? null
          : cleanAlbumArtist;
      final isVaArtist = isVariousArtistsLabel(effectiveAlbumArtist);
      final effectiveComp = rawIsCompilation || isVaArtist;
      final validYear = (rawYear != null && rawYear >= 1900 && rawYear <= 2100)
          ? rawYear
          : null;
      final hasCorroboratingSignals =
          effectiveAlbumArtist != null ||
          effectiveComp ||
          validYear != null ||
          (rawDiscNumber != null && rawDiscNumber > 0) ||
          (rawTrackNumber != null && rawTrackNumber > 0) ||
          hasLocalFolderOrCover;

      // Determine provenance trust tier (1 = strongest, 7 = legacy ambiguous).
      final int tier;
      if (validId != null) {
        tier = 1;
      } else if (source == AlbumMetadataSource.verifiedAlbumPage) {
        tier = 2;
      } else if (source == AlbumMetadataSource.localAudioTag ||
          fromLocalTagSource ||
          (allowLocalInference &&
              isLocalVideo &&
              source != AlbumMetadataSource.playlistContext)) {
        tier = 3;
      } else if (source == AlbumMetadataSource.structuredTrackMeta ||
          validMbid != null) {
        tier = 4;
      } else if (source != AlbumMetadataSource.playlistContext &&
          hasCorroboratingSignals) {
        tier = 6;
      } else {
        tier = 7;
      }

      final normName = ArtistIdentityResolver.normalizeName(cleanName);

      // ONLY Tier 7 (unverified, uncorroborated legacy/playlist-context rows)
      // may be filtered by same-account playlist names or auto-playlist rules.
      if (tier >= 7) {
        if (source == AlbumMetadataSource.playlistContext) return;
        if (_suspiciousAutoPlaylistAlbumRegex.hasMatch(cleanName)) return;
        final sessionPlNorm = ArtistIdentityResolver.normalizeName(
          sessionPlaylistTitle ?? '',
        );
        if (sessionPlNorm.isNotEmpty && normName == sessionPlNorm) return;
        final accPlaylists = tier7PlaylistsForAccount(accountId);
        if (accPlaylists.contains(normName)) return;
      }

      final candKey = validId != null
          ? 'id:$validId'
          : (validMbid != null ? 'mbid:$validMbid' : 'name:$normName');
      final acc = candidates.putIfAbsent(
        candKey,
        () => _AlbumCandidateAcc(
          key: candKey,
          albumId: validId,
          normName: normName,
        ),
      );
      acc.add(
        display: cleanName,
        tier: tier,
        weight: weight,
        timestampMs: timestampMs,
        albumArtist: effectiveAlbumArtist,
        year: validYear,
        isCompilation: effectiveComp,
        musicBrainzAlbumId: validMbid,
      );
    }

    for (final ev in group) {
      final s = ev.session;
      final activeWeight =
          1.0 + math.min(math.max(0, s.activeMs), 600000) / 60000.0;
      final hasLocalSignal =
          (ev.localFolderPath != null &&
              ev.localFolderPath!.trim().isNotEmpty) ||
          extractLocalCoverPath(ev.localCoverPath, ev.thumbnailUrl) != null;

      // Local audio file tag from `local_music_tracks` (Tier 3)
      if (ev.localAlbumTag != null && ev.localAlbumTag!.trim().isNotEmpty) {
        consider(
          rawId: null,
          rawName: ev.localAlbumTag,
          source: AlbumMetadataSource.localAudioTag,
          rawAlbumArtist: ev.albumArtist ?? ev.trackTableAlbumArtist,
          rawYear: ev.albumYear ?? ev.trackTableAlbumYear,
          rawDiscNumber: ev.discNumber,
          rawTrackNumber: ev.trackNumber,
          rawIsCompilation: ev.isCompilation || ev.trackTableIsCompilation,
          rawMbid: ev.musicBrainzAlbumId ?? ev.trackTableMusicBrainzAlbumId,
          hasLocalFolderOrCover: hasLocalSignal,
          fromLocalTagSource: true,
          allowLocalInference: true,
          weight: 22.0 + activeWeight,
          timestampMs: s.startedAtMs,
          accountId: s.accountId,
          sessionPlaylistTitle: s.playlistTitle,
        );
      }

      // `tracks.album_json`
      consider(
        rawId: ev.trackTableAlbumId,
        rawName: ev.trackTableAlbumName,
        source: ev.trackTableAlbumSource ?? AlbumMetadataSource.legacyUnknown,
        rawAlbumArtist: ev.trackTableAlbumArtist ?? ev.albumArtist,
        rawYear: ev.trackTableAlbumYear ?? ev.albumYear,
        rawDiscNumber: ev.discNumber,
        rawTrackNumber: ev.trackNumber,
        rawIsCompilation: ev.trackTableIsCompilation || ev.isCompilation,
        rawMbid: ev.trackTableMusicBrainzAlbumId ?? ev.musicBrainzAlbumId,
        hasLocalFolderOrCover: hasLocalSignal,
        fromLocalTagSource:
            ev.trackTableAlbumSource == AlbumMetadataSource.localAudioTag,
        allowLocalInference: true,
        weight: 20.0 + activeWeight,
        timestampMs: ev.trackTableUpdatedAtMs ?? s.startedAtMs,
        accountId: s.accountId,
        sessionPlaylistTitle: s.playlistTitle,
      );

      // Explicit `play_event_context` album (NEVER infer local audio tag solely
      // from `isLocalVideo` so a legacy context string never pollutes an
      // untagged local file!)
      consider(
        rawId: ev.contextAlbumId,
        rawName: ev.contextAlbumName,
        source: AlbumMetadataSource.legacyUnknown,
        rawAlbumArtist: ev.albumArtist,
        rawYear: ev.albumYear,
        rawDiscNumber: ev.discNumber,
        rawTrackNumber: ev.trackNumber,
        rawIsCompilation: ev.isCompilation,
        rawMbid: ev.musicBrainzAlbumId,
        hasLocalFolderOrCover: hasLocalSignal,
        fromLocalTagSource: false,
        allowLocalInference: false,
        weight: 8.0 + activeWeight,
        timestampMs: s.startedAtMs,
        accountId: s.accountId,
        sessionPlaylistTitle: s.playlistTitle,
      );

      // Direct EnrichedPlayEvent fields (also used by in-memory tests)
      consider(
        rawId: ev.albumId,
        rawName: ev.albumName,
        source: ev.albumSource ?? AlbumMetadataSource.legacyUnknown,
        rawAlbumArtist: ev.albumArtist,
        rawYear: ev.albumYear,
        rawDiscNumber: ev.discNumber,
        rawTrackNumber: ev.trackNumber,
        rawIsCompilation: ev.isCompilation,
        rawMbid: ev.musicBrainzAlbumId,
        hasLocalFolderOrCover: hasLocalSignal,
        fromLocalTagSource: ev.albumSource == AlbumMetadataSource.localAudioTag,
        allowLocalInference: true,
        weight: 12.0 + activeWeight,
        timestampMs: s.startedAtMs,
        accountId: s.accountId,
        sessionPlaylistTitle: s.playlistTitle,
      );

      // Session record fallback
      consider(
        rawId: s.albumId,
        rawName: s.albumName,
        source: ev.albumSource ?? AlbumMetadataSource.legacyUnknown,
        rawAlbumArtist: ev.albumArtist,
        rawYear: ev.albumYear,
        rawDiscNumber: ev.discNumber,
        rawTrackNumber: ev.trackNumber,
        rawIsCompilation: ev.isCompilation,
        rawMbid: ev.musicBrainzAlbumId,
        hasLocalFolderOrCover: hasLocalSignal,
        fromLocalTagSource: false,
        allowLocalInference: true,
        weight: 6.0 + activeWeight,
        timestampMs: s.startedAtMs,
        accountId: s.accountId,
        sessionPlaylistTitle: s.playlistTitle,
      );
    }

    if (candidates.isEmpty) return null;

    // Pick best candidate strictly by highest trust tier (lowest tier int),
    // then highest weight, then latest timestamp, then key (100% deterministic).
    _AlbumCandidateAcc? best;
    final keys = candidates.keys.toList()..sort();
    for (final k in keys) {
      final cand = candidates[k]!;
      if (best == null ||
          cand.bestTier < best.bestTier ||
          (cand.bestTier == best.bestTier &&
              cand.weight > best.weight + 1e-6) ||
          (cand.bestTier == best.bestTier &&
              (cand.weight - best.weight).abs() <= 1e-6 &&
              cand.latestMs > best.latestMs)) {
        best = cand;
      }
    }
    if (best == null) return null;

    final bestName = best.bestDisplay();
    final normName = ArtistIdentityResolver.normalizeName(bestName);
    final bestAlbumArtist = best.bestAlbumArtist();
    final isVa = isVariousArtistsLabel(bestAlbumArtist);
    final folder = pickBestFolder();

    return _ResolvedVideoAlbum(
      videoId: videoId,
      albumId: best.albumId,
      name: bestName,
      normName: normName,
      trustTier: best.bestTier,
      albumArtist: bestAlbumArtist,
      isVariousArtists: isVa,
      isCompilation: best.isCompilation || isVa,
      musicBrainzAlbumId: best.bestMbid(),
      year: best.bestYear(),
      localFolderNormalized: folder?.normalized,
      localFolderLeaf: folder?.leafName,
      collapsedDiscSubdir: folder?.collapsedDiscSubdir ?? false,
      localWatchedRootNormalized: folder?.watchedRoot,
      localCoverPath: pickMostFrequent(localCoverVotes),
      sharedArtworkUrl: pickMostFrequent(sharedArtVotes),
      primaryArtist: pickPrimaryArtist(),
      allArtistKeys: Set<String>.unmodifiable(allArtistKeys),
    );
  }

  /// Pass 2: order-independent multi-artist album grouping across all resolved
  /// `videoId`s. Never drops albums due to artist count; merges multi-artist
  /// albums when shared identity or corroborating signals exist while keeping
  /// independent same-named albums (`Greatest Hits`) and editions strictly apart.
  static Map<String, ResolvedAlbumIdentity> _groupResolvedAlbums({
    required Map<String, _ResolvedVideoAlbum> perVideoAlbums,
    required ArtistIdentityResolver artistResolver,
  }) {
    if (perVideoAlbums.isEmpty) return const {};

    // Determine which local folders contain strictly ONE album name so flat
    // mixed folders (e.g. `C:\Music\Downloads` containing many different albums)
    // never cause unrelated albums to merge.
    final folderAlbumNames = <String, Set<String>>{};
    for (final v in perVideoAlbums.values) {
      final f = v.localFolderNormalized;
      if (f != null) {
        (folderAlbumNames[f] ??= <String>{}).add(v.normName);
      }
    }

    String? strongFolderFor(_ResolvedVideoAlbum v) {
      final f = v.localFolderNormalized;
      if (f == null) return null;
      final albumsInFolder = folderAlbumNames[f];
      if (albumsInFolder == null || albumsInFolder.length != 1) return null;
      if (v.collapsedDiscSubdir) return f;
      final watched = v.localWatchedRootNormalized;
      if (watched == null || watched != f) return f;
      // Watched root itself: treat as a dedicated album folder only when the
      // folder name matches the album name (user added the album folder directly).
      final leafNorm = ArtistIdentityResolver.normalizeName(
        v.localFolderLeaf ?? '',
      );
      if (leafNorm.isNotEmpty && leafNorm == v.normName) return f;
      return null;
    }

    // Group videos into coarse buckets:
    // 1. Videos with an explicit verified `albumId` unify strictly by `albumId`.
    // 2. Videos with an explicit `musicBrainzAlbumId` unify strictly by `mbid`.
    // 3. Remaining videos are evaluated within their normalized `normName` bucket
    //    (preserving Standard vs Deluxe separation naturally!).
    final sortedIds = perVideoAlbums.keys.toList()..sort();
    final idxByVid = <String, int>{
      for (var i = 0; i < sortedIds.length; i++) sortedIds[i]: i,
    };
    final items = [for (final id in sortedIds) perVideoAlbums[id]!];
    final strongFolders = [for (final v in items) strongFolderFor(v)];
    final explicitAlbumArtistKeys = <String?>[
      for (final v in items)
        (v.albumArtist != null && !v.isVariousArtists)
            ? artistResolver.resolveCanonicalKey(artistName: v.albumArtist!)
            : null,
    ];

    // Conflict-checked Union-Find where merges are applied in deterministic
    // priority order so output is 100% independent of input ordering.
    final parent = List<int>.generate(items.length, (i) => i);
    final compAlbumId = <String?>[for (final v in items) v.albumId];
    final compMbid = <String?>[for (final v in items) v.musicBrainzAlbumId];
    final compExplicitAa = List<String?>.of(explicitAlbumArtistKeys);

    int find(int x) {
      var r = x;
      while (parent[r] != r) {
        r = parent[r];
      }
      var cur = x;
      while (parent[cur] != r) {
        final next = parent[cur];
        parent[cur] = r;
        cur = next;
      }
      return r;
    }

    void tryUnion(int a, int b) {
      final ra = find(a);
      final rb = find(b);
      if (ra == rb) return;

      // Guard against merging conflicting explicit identities!
      final idA = compAlbumId[ra];
      final idB = compAlbumId[rb];
      if (idA != null && idB != null && idA != idB) return;

      final mbA = compMbid[ra];
      final mbB = compMbid[rb];
      if (mbA != null && mbB != null && mbA != mbB) return;

      final aaA = compExplicitAa[ra];
      final aaB = compExplicitAa[rb];
      if (aaA != null && aaB != null && aaA != aaB) return;

      // Deterministic root: lower sorted index wins.
      final root = ra < rb ? ra : rb;
      final child = ra < rb ? rb : ra;
      parent[child] = root;
      compAlbumId[root] = idA ?? idB;
      compMbid[root] = mbA ?? mbB;
      compExplicitAa[root] = aaA ?? aaB;
    }

    void linkBuckets(Map<String, List<int>> buckets) {
      final keys = buckets.keys.toList()..sort();
      for (final k in keys) {
        final list = buckets[k]!;
        if (list.length < 2) continue;
        final anchor = list.first;
        for (var i = 1; i < list.length; i++) {
          tryUnion(anchor, list[i]);
        }
      }
    }

    // Priority 1: identical verified YouTube albumId
    final byAlbumId = <String, List<int>>{};
    for (var i = 0; i < items.length; i++) {
      final id = items[i].albumId;
      if (id != null) (byAlbumId[id] ??= <int>[]).add(i);
    }
    linkBuckets(byAlbumId);

    // Priority 2: identical MusicBrainz Album ID
    final byMbid = <String, List<int>>{};
    for (var i = 0; i < items.length; i++) {
      final mbid = items[i].musicBrainzAlbumId;
      if (mbid != null) (byMbid[mbid] ??= <int>[]).add(i);
    }
    linkBuckets(byMbid);

    // Remaining corroboration rules operate strictly within identical normName
    // so distinct albums / editions (`Album` vs `Album (Deluxe)`) never merge.
    final byNormName = <String, List<int>>{};
    for (var i = 0; i < items.length; i++) {
      (byNormName[items[i].normName] ??= <int>[]).add(i);
    }

    // Partition before matching covers, credits or album artists. Those signals
    // are often reused by several editions of a compilation. Keep verified ID
    // components together even if their tracks disagree on year or folder.
    Iterable<List<int>> editionBuckets(List<int> tracks) sync* {
      if (tracks.length < 2 || !tracks.any((i) => items[i].isCompilation)) {
        yield tracks;
        return;
      }
      final folders = <int, String>{};
      final years = <int, int>{};
      for (final i in tracks) {
        final root = find(i);
        final folder = strongFolders[i];
        final year = items[i].year;
        if (folder != null) folders[root] ??= folder;
        if (year != null) years[root] ??= year;
      }
      // Incomplete tags alone do not imply a separate edition.
      if (folders.values.toSet().length <= 1 &&
          years.values.toSet().length <= 1) {
        yield tracks;
        return;
      }
      // Fill a missing tag only when the other tag has a single match.
      // Ambiguous tracks must never bridge two different editions.
      final yearsByFolder = <String?, Set<int>>{};
      final foldersByYear = <int?, Set<String>>{};
      for (final i in tracks) {
        final root = find(i);
        final folder = folders[root];
        final year = years[root];
        if (year != null) (yearsByFolder[folder] ??= {}).add(year);
        if (folder != null) (foldersByYear[year] ??= {}).add(folder);
      }
      final editions = <(String?, int?), List<int>>{};
      for (final i in tracks) {
        final root = find(i);
        final folder =
            folders[root] ?? foldersByYear[years[root]]?.singleOrNull;
        final year = years[root] ?? yearsByFolder[folder]?.singleOrNull;
        (editions[(folder, year)] ??= []).add(i);
      }
      yield* editions.values;
    }

    for (final bucket in byNormName.values.expand(editionBuckets)) {
      if (bucket.length < 2) continue;

      // Priority 3: shared explicit non-VA albumArtist (also unites tracks on
      // the same album whose primaryArtist equals that albumArtist and whose
      // albumArtist tag is omitted).
      final byOwnerArtist = <String, List<int>>{};
      for (final i in bucket) {
        final aaKey = explicitAlbumArtistKeys[i];
        if (aaKey != null) {
          (byOwnerArtist[aaKey] ??= <int>[]).add(i);
        } else if (!items[i].isCompilation &&
            !ArtistIdentityResolver.isUnknownLabel(
              items[i].primaryArtist.name,
            )) {
          (byOwnerArtist[items[i].primaryArtist.key] ??= <int>[]).add(i);
        }
      }
      linkBuckets(byOwnerArtist);

      // Priority 4: compilation / Various Artists tracks within one edition.
      final compIndices = <int>[
        for (final i in bucket)
          if (items[i].isCompilation) i,
      ];
      if (compIndices.length >= 2) {
        final anchor = compIndices.first;
        for (var j = 1; j < compIndices.length; j++) {
          tryUnion(anchor, compIndices[j]);
        }
      }

      // Priority 5: dedicated local album folder (including collapsed Disc 1/2)
      final byFolder = <String, List<int>>{};
      for (final i in bucket) {
        final f = strongFolders[i];
        if (f != null) (byFolder[f] ??= <int>[]).add(i);
      }
      linkBuckets(byFolder);

      // Priority 6: shared embedded cover hash (`localCoverPath`)
      final byLocalCover = <String, List<int>>{};
      for (final i in bucket) {
        final c = items[i].localCoverPath;
        if (c != null) (byLocalCover[c] ??= <int>[]).add(i);
      }
      linkBuckets(byLocalCover);

      // Priority 7: shared non-video album artwork URL (`lh3.googleusercontent` etc.)
      final bySharedArt = <String, List<int>>{};
      for (final i in bucket) {
        final a = items[i].sharedArtworkUrl;
        if (a != null) (bySharedArt[a] ??= <int>[]).add(i);
      }
      linkBuckets(bySharedArt);

      // Priority 8: overlapping non-unknown track artist credits (e.g. Track 1
      // by `A & B`, Track 2 by `B & A` on a joint collaboration album).
      final byArtistCredit = <String, List<int>>{};
      for (final i in bucket) {
        for (final ak in items[i].allArtistKeys) {
          (byArtistCredit[ak] ??= <int>[]).add(i);
        }
      }
      linkBuckets(byArtistCredit);
    }

    // Collect connected components and compute canonical key & display labels.
    final components = <int, List<int>>{};
    for (var i = 0; i < items.length; i++) {
      (components[find(i)] ??= <int>[]).add(i);
    }

    final resolved = <String, ResolvedAlbumIdentity>{};
    for (final memberIndices in components.values) {
      // Members are already in sorted videoId order -> 100% deterministic!
      final first = items[memberIndices.first];
      String? groupAlbumId;
      String? groupMbid;
      String? groupFolder;
      int? groupYear;
      String? groupLocalCover;
      String? groupSharedArt;
      var anyCompilation = false;

      final nameVotes = <String, ({int tier, int count})>{};
      final albumArtistVotes = <String, int>{};
      final distinctPrimaryArtists = <String, ResolvedArtistCredit>{};
      final explicitAaKeys = <String>{};

      for (final idx in memberIndices) {
        final v = items[idx];
        groupAlbumId ??= v.albumId;
        groupMbid ??= v.musicBrainzAlbumId;
        groupFolder ??= strongFolders[idx];
        groupYear ??= v.year;
        groupLocalCover ??= v.localCoverPath;
        groupSharedArt ??= v.sharedArtworkUrl;
        if (v.isCompilation) anyCompilation = true;

        final prevName = nameVotes[v.name];
        nameVotes[v.name] = (
          tier: prevName == null
              ? v.trustTier
              : math.min(prevName.tier, v.trustTier),
          count: (prevName?.count ?? 0) + 1,
        );

        if (v.albumArtist != null && !v.isVariousArtists) {
          albumArtistVotes[v.albumArtist!] =
              (albumArtistVotes[v.albumArtist!] ?? 0) + 1;
          final key = explicitAlbumArtistKeys[idx];
          if (key != null) explicitAaKeys.add(key);
        }
        if (!ArtistIdentityResolver.isUnknownLabel(v.primaryArtist.name)) {
          distinctPrimaryArtists.putIfAbsent(
            v.primaryArtist.key,
            () => v.primaryArtist,
          );
        }
      }

      // Canonical album display name (highest trust tier, then frequency, then alpha).
      String canonicalName = first.name;
      ({int tier, int count})? bestNameStats;
      final sortedNames = nameVotes.keys.toList()..sort();
      for (final n in sortedNames) {
        final st = nameVotes[n]!;
        if (bestNameStats == null ||
            st.tier < bestNameStats.tier ||
            (st.tier == bestNameStats.tier && st.count > bestNameStats.count)) {
          canonicalName = n;
          bestNameStats = st;
        }
      }
      final canonicalNormName = ArtistIdentityResolver.normalizeName(
        canonicalName,
      );

      // Canonical album display artist (`albumArtist` vs `Various Artists` vs single artist).
      String canonicalArtistName;
      String? canonicalArtistId;
      if (albumArtistVotes.isNotEmpty && explicitAaKeys.length == 1) {
        final sortedAa = albumArtistVotes.keys.toList()..sort();
        var bestAa = sortedAa.first;
        var bestAaCount = albumArtistVotes[bestAa]!;
        for (final aa in sortedAa.skip(1)) {
          if (albumArtistVotes[aa]! > bestAaCount) {
            bestAa = aa;
            bestAaCount = albumArtistVotes[aa]!;
          }
        }
        final canonicalAaKey = explicitAaKeys.single;
        canonicalArtistName = bestAa;
        canonicalArtistId = canonicalAaKey.startsWith('id:')
            ? canonicalAaKey.substring(3)
            : null;
      } else if (anyCompilation || distinctPrimaryArtists.length >= 2) {
        canonicalArtistName = 'Various Artists';
        canonicalArtistId = null;
      } else if (distinctPrimaryArtists.length == 1) {
        final sole = distinctPrimaryArtists.values.single;
        canonicalArtistName = sole.name;
        canonicalArtistId = sole.artistId;
      } else {
        canonicalArtistName = first.primaryArtist.name;
        canonicalArtistId = first.primaryArtist.artistId;
      }

      // Canonical stable album grouping key.
      final String canonicalKey;
      if (groupAlbumId != null) {
        canonicalKey = 'id:$groupAlbumId';
      } else if (groupMbid != null) {
        canonicalKey = 'mbid:$groupMbid';
      } else if (anyCompilation) {
        // Consumers group by this key again, so it must distinguish editions
        // even when they share a name and an explicit album artist.
        canonicalKey =
            'comp:$canonicalNormName|${explicitAaKeys.singleOrNull ?? ''}'
            '|${groupYear ?? ''}|${groupFolder ?? ''}';
      } else if (explicitAaKeys.length == 1) {
        canonicalKey = 'alb:$canonicalNormName|${explicitAaKeys.single}';
      } else if (groupFolder != null && distinctPrimaryArtists.length >= 2) {
        canonicalKey = 'dir:$canonicalNormName|$groupFolder';
      } else if (groupLocalCover != null &&
          distinctPrimaryArtists.length >= 2) {
        canonicalKey = 'cov:$canonicalNormName|$groupLocalCover';
      } else if (groupSharedArt != null && distinctPrimaryArtists.length >= 2) {
        canonicalKey = 'art:$canonicalNormName|$groupSharedArt';
      } else if (distinctPrimaryArtists.length == 1) {
        canonicalKey =
            'name:$canonicalNormName|${distinctPrimaryArtists.keys.single}';
      } else if (distinctPrimaryArtists.isNotEmpty) {
        final keys = distinctPrimaryArtists.keys.toList()..sort();
        canonicalKey = 'grp:$canonicalNormName|${keys.join(",")}';
      } else {
        canonicalKey = 'name:$canonicalNormName|${first.primaryArtist.key}';
      }

      final identity = ResolvedAlbumIdentity(
        key: canonicalKey,
        albumId: groupAlbumId,
        name: canonicalName,
        artistName: canonicalArtistName,
        artistId: canonicalArtistId,
      );
      for (final idx in memberIndices) {
        resolved[items[idx].videoId] = identity;
      }
    }

    assert(resolved.length == idxByVid.length);
    return resolved;
  }

  /// Returns the canonical display title for [videoId].
  String resolveTitle(String videoId, {String? fallback}) {
    final resolved = _titleByVideoId[videoId];
    if (resolved != null && resolved.isNotEmpty) return resolved;
    final cleanFallback = ArtistIdentityResolver.cleanDisplayName(
      fallback ?? '',
    );
    return cleanFallback.isNotEmpty ? cleanFallback : videoId;
  }

  /// Returns the canonical album identity for [event], or `null` if no
  /// trustworthy album metadata exists.
  ResolvedAlbumIdentity? resolveAlbum(EnrichedPlayEvent event) {
    return _albumByVideoId[event.session.videoId];
  }

  /// Returns a copy of [session] whose `title`, `albumId`, and `albumName`
  /// reflect the canonical resolved metadata (preserving `playlistId`,
  /// `playlistTitle`, `activeMs`, timestamps, and outcome intact).
  ListeningSessionRecord resolveSession(ListeningSessionRecord session) {
    final resolvedTitle = resolveTitle(
      session.videoId,
      fallback: session.title,
    );
    final album = _albumByVideoId[session.videoId];
    return session.copyWith(
      title: resolvedTitle,
      albumId: album?.albumId,
      clearAlbumId: album?.albumId == null,
      albumName: album?.name,
      clearAlbumName: album == null,
    );
  }
}

final class _TitleCandidateAcc {
  _TitleCandidateAcc(this.normKey);

  final String normKey;
  double weight = 0.0;
  int sessionCount = 0;
  int meaningfulCount = 0;
  int totalActiveMs = 0;
  int latestMs = 0;
  bool fromTrackTable = false;
  final Map<String, ({int count, int latestMs, bool verified})> _displays = {};

  bool get hasStrongStandaloneHistory =>
      meaningfulCount >= 3 || totalActiveMs >= 180000;

  void addSession({
    required String display,
    required double weight,
    required int activeMs,
    required bool meaningful,
    required int startedAtMs,
  }) {
    this.weight += weight;
    sessionCount++;
    if (meaningful) meaningfulCount++;
    totalActiveMs += activeMs;
    if (startedAtMs > latestMs) latestMs = startedAtMs;
    recordDisplay(display, timestampMs: startedAtMs);
  }

  void recordDisplay(
    String display, {
    required int timestampMs,
    bool isVerifiedTrackTable = false,
  }) {
    final prev = _displays[display];
    _displays[display] = (
      count: (prev?.count ?? 0) + (isVerifiedTrackTable ? 2 : 1),
      latestMs: math.max(prev?.latestMs ?? 0, timestampMs),
      verified: (prev?.verified ?? false) || isVerifiedTrackTable,
    );
  }

  String bestDisplay() {
    String? best;
    ({int count, int latestMs, bool verified})? bestStats;
    final keys = _displays.keys.toList()..sort();
    for (final k in keys) {
      final st = _displays[k]!;
      if (best == null ||
          st.count > bestStats!.count ||
          (st.count == bestStats.count && st.verified && !bestStats.verified) ||
          (st.count == bestStats.count &&
              st.verified == bestStats.verified &&
              st.latestMs > bestStats.latestMs)) {
        best = k;
        bestStats = st;
      }
    }
    return best ?? normKey;
  }
}

final class _AlbumCandidateAcc {
  _AlbumCandidateAcc({
    required this.key,
    required this.albumId,
    required this.normName,
  });

  final String key;
  final String? albumId;
  final String normName;
  int bestTier = 7;
  double weight = 0.0;
  int latestMs = 0;
  bool isCompilation = false;
  final Map<String, ({int count, int latestMs})> _displays = {};
  final Map<String, int> _albumArtists = {};
  final Map<int, int> _years = {};
  final Map<String, int> _mbids = {};

  void add({
    required String display,
    required int tier,
    required double weight,
    required int timestampMs,
    String? albumArtist,
    int? year,
    bool isCompilation = false,
    String? musicBrainzAlbumId,
  }) {
    if (tier < bestTier) bestTier = tier;
    this.weight += weight;
    if (timestampMs > latestMs) latestMs = timestampMs;
    if (isCompilation) this.isCompilation = true;
    final prev = _displays[display];
    _displays[display] = (
      count: (prev?.count ?? 0) + 1,
      latestMs: math.max(prev?.latestMs ?? 0, timestampMs),
    );
    if (albumArtist != null && albumArtist.isNotEmpty) {
      _albumArtists[albumArtist] = (_albumArtists[albumArtist] ?? 0) + 1;
    }
    if (year != null) {
      _years[year] = (_years[year] ?? 0) + 1;
    }
    if (musicBrainzAlbumId != null && musicBrainzAlbumId.isNotEmpty) {
      _mbids[musicBrainzAlbumId] = (_mbids[musicBrainzAlbumId] ?? 0) + 1;
    }
  }

  String bestDisplay() {
    String? best;
    ({int count, int latestMs})? bestStats;
    final keys = _displays.keys.toList()..sort();
    for (final k in keys) {
      final st = _displays[k]!;
      if (best == null ||
          st.count > bestStats!.count ||
          (st.count == bestStats.count && st.latestMs > bestStats.latestMs)) {
        best = k;
        bestStats = st;
      }
    }
    return best ?? key;
  }

  String? bestAlbumArtist() {
    if (_albumArtists.isEmpty) return null;
    final keys = _albumArtists.keys.toList()..sort();
    var best = keys.first;
    var bestCount = _albumArtists[best]!;
    for (final k in keys.skip(1)) {
      if (_albumArtists[k]! > bestCount) {
        best = k;
        bestCount = _albumArtists[k]!;
      }
    }
    return best;
  }

  int? bestYear() {
    if (_years.isEmpty) return null;
    final keys = _years.keys.toList()..sort();
    var best = keys.first;
    var bestCount = _years[best]!;
    for (final k in keys.skip(1)) {
      if (_years[k]! > bestCount) {
        best = k;
        bestCount = _years[k]!;
      }
    }
    return best;
  }

  String? bestMbid() {
    if (_mbids.isEmpty) return null;
    final keys = _mbids.keys.toList()..sort();
    var best = keys.first;
    var bestCount = _mbids[best]!;
    for (final k in keys.skip(1)) {
      if (_mbids[k]! > bestCount) {
        best = k;
        bestCount = _mbids[k]!;
      }
    }
    return best;
  }
}

final class _ResolvedVideoAlbum {
  const _ResolvedVideoAlbum({
    required this.videoId,
    required this.albumId,
    required this.name,
    required this.normName,
    required this.trustTier,
    required this.albumArtist,
    required this.isVariousArtists,
    required this.isCompilation,
    required this.musicBrainzAlbumId,
    required this.year,
    required this.localFolderNormalized,
    required this.localFolderLeaf,
    required this.collapsedDiscSubdir,
    required this.localWatchedRootNormalized,
    required this.localCoverPath,
    required this.sharedArtworkUrl,
    required this.primaryArtist,
    required this.allArtistKeys,
  });

  final String videoId;
  final String? albumId;
  final String name;
  final String normName;
  final int trustTier;
  final String? albumArtist;
  final bool isVariousArtists;
  final bool isCompilation;
  final String? musicBrainzAlbumId;
  final int? year;
  final String? localFolderNormalized;
  final String? localFolderLeaf;
  final bool collapsedDiscSubdir;
  final String? localWatchedRootNormalized;
  final String? localCoverPath;
  final String? sharedArtworkUrl;
  final ResolvedArtistCredit primaryArtist;
  final Set<String> allArtistKeys;
}

/// Canonical resolved artist credit produced by [ArtistIdentityResolver].
final class ResolvedArtistCredit {
  const ResolvedArtistCredit({
    required this.key,
    required this.name,
    this.artistId,
  });

  final String key;
  final String name;
  final String? artistId;
}

/// Pluggable local-wall-clock <-> UTC-epoch-ms converter.
///
/// Production uses [AnalyticsTimeZone.system], which delegates to the host OS
/// timezone (including DST rules). Tests can inject [AnalyticsTimeZone.fixedOffset]
/// (e.g. UTC+3, UTC, UTC-5) or [AnalyticsTimeZone.custom] (synthetic DST spring-
/// forward / fall-back transitions) for deterministic verification across zones.
final class AnalyticsTimeZone {
  const AnalyticsTimeZone.system()
    : _fixedOffset = null,
      _toLocalWall = null,
      _localWallToUtcMs = null;

  const AnalyticsTimeZone.fixedOffset(Duration offset)
    : _fixedOffset = offset,
      _toLocalWall = null,
      _localWallToUtcMs = null;

  const AnalyticsTimeZone.custom({
    required DateTime Function(int utcMs) this._toLocalWall,
    required int Function(DateTime localWall) this._localWallToUtcMs,
  }) : _fixedOffset = null;

  final Duration? _fixedOffset;
  final DateTime Function(int utcMs)? _toLocalWall;
  final int Function(DateTime localWall)? _localWallToUtcMs;

  /// Converts a UTC epoch millisecond timestamp into a wall-clock [DateTime]
  /// whose `(year, month, day, hour, minute, second, millisecond)` components
  /// represent the user's local calendar time.
  DateTime toLocalWall(int utcMs) {
    final custom = _toLocalWall;
    if (custom != null) return custom(utcMs);
    final fixed = _fixedOffset?.inMilliseconds;
    if (fixed != null) {
      final shifted = DateTime.fromMillisecondsSinceEpoch(
        utcMs + fixed,
        isUtc: true,
      );
      return DateTime(
        shifted.year,
        shifted.month,
        shifted.day,
        shifted.hour,
        shifted.minute,
        shifted.second,
        shifted.millisecond,
      );
    }
    return DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true).toLocal();
  }

  /// Converts a local wall-clock [DateTime] `(y, m, d, h, min, sec, ms)` into
  /// its UTC epoch millisecond instant.
  int localWallToUtcMs(DateTime localWall) {
    final custom = _localWallToUtcMs;
    if (custom != null) return custom(localWall);
    final fixed = _fixedOffset?.inMilliseconds;
    if (fixed != null) {
      final utcEquivalent = DateTime.utc(
        localWall.year,
        localWall.month,
        localWall.day,
        localWall.hour,
        localWall.minute,
        localWall.second,
        localWall.millisecond,
      );
      return utcEquivalent.millisecondsSinceEpoch - fixed;
    }
    return DateTime(
      localWall.year,
      localWall.month,
      localWall.day,
      localWall.hour,
      localWall.minute,
      localWall.second,
      localWall.millisecond,
    ).toUtc().millisecondsSinceEpoch;
  }

  /// UTC [DateTime] corresponding to a local calendar boundary.
  DateTime localWallToUtc(DateTime localWall) =>
      DateTime.fromMillisecondsSinceEpoch(
        localWallToUtcMs(localWall),
        isUtc: true,
      );

  /// Local calendar midnight `[y, m, d, 00:00:00]` converted to UTC epoch ms.
  /// Passing `dayOffset` uses Dart's calendar-day normalization so DST 23h/25h
  /// days land strictly on local midnight.
  int localDayStartUtcMs(int year, int month, int day) {
    final normalized = DateTime.utc(year, month, day);
    return localWallToUtcMs(
      DateTime(normalized.year, normalized.month, normalized.day),
    );
  }
}

/// Unified, case-sensitive artist identity resolver shared across every
/// statistics view (`§2`).
///
/// Rules:
/// 1. When a valid non-empty artist ID exists, it is the primary canonical key
///    (`id:<exactCaseId>` — YouTube channel IDs are case-sensitive).
/// 2. When a record lacks an artist ID, if across the user's metadata there is
///    **exactly one** verified artist ID for that normalized name (and no
///    conflicting verified IDs), the ID-less record unifies with that canonical
///    artist ID.
/// 3. If two or more distinct verified IDs share the same name, they are NEVER
///    auto-merged; ID-less records remain keyed by normalized name.
/// 4. Collaboration strings are split into distinct credits and deduplicated
///    per session so one session is never credited twice to the same artist.
final class ArtistIdentityResolver {
  ArtistIdentityResolver._({
    required this._nameToVerifiedIds,
    required this._displayNameById,
    required this._displayNameByNormName,
    required this._knownWholeArtistNames,
  });

  /// Explicit, unambiguous collaboration separators ONLY (never `,` or `&` so
  /// real artist names like "Tyler, The Creator" or "Earth, Wind & Fire" are
  /// NEVER mangled!).
  static final RegExp _explicitCollabSplitRegex = RegExp(
    r'\s*(?:\s+feat\.?\s+|\s+ft\.?\s+|\s+featuring\s+|\s*•\s*|\s*;\s*|\s+×\s+)',
    caseSensitive: false,
  );
  static final RegExp _zeroWidthRegex = RegExp(r'[\u200B-\u200D\uFEFF]');
  static final RegExp _spaceLikeRegex = RegExp(r'[\s\u00A0\u202F\u2009]+');
  static final RegExp _apostropheRegex = RegExp('[\u2018\u2019\u02BC\u2032`´]');

  static const Set<String> _placeholderIds = {
    'null',
    'undefined',
    'unknown',
    'none',
    'n/a',
    'local',
  };

  final Map<String, Set<String>> _nameToVerifiedIds;
  final Map<String, String> _displayNameById;
  final Map<String, String> _displayNameByNormName;
  final Set<String> _knownWholeArtistNames;

  /// Validates whether [rawId] is a trustworthy artist/channel identifier
  /// (rejecting placeholders, local file IDs, and playlist/album browse IDs).
  static String? sanitizeVerifiedArtistId(String? rawId) {
    final trimmed = rawId?.trim();
    if (trimmed == null || trimmed.length < 3) return null;
    if (trimmed.contains(RegExp(r'\s'))) return null;
    final lower = trimmed.toLowerCase();
    if (_placeholderIds.contains(lower)) return null;
    if (lower.startsWith('local_') ||
        trimmed.startsWith('VL') ||
        trimmed.startsWith('PL') ||
        trimmed.startsWith('RD') ||
        trimmed.startsWith('OLAK') ||
        trimmed.startsWith('MPREb_') ||
        trimmed.startsWith('FEmusic_') ||
        trimmed.startsWith('MPAD')) {
      return null;
    }
    return trimmed;
  }

  static String cleanDisplayName(String raw) => raw
      .replaceAll(_zeroWidthRegex, '')
      .replaceAll(_spaceLikeRegex, ' ')
      .trim();

  static String normalizeName(String raw) =>
      cleanDisplayName(raw)
          .replaceAll(_apostropheRegex, "'")
          .replaceAll('\u0130', 'i')
          .toLowerCase()
          .replaceAll('\u0307', '');

  static bool isUnknownLabel(String? raw) {
    final norm = normalizeName(raw ?? '');
    return norm.isEmpty ||
        norm == 'unknown artist' ||
        norm == 'unknown' ||
        norm == 'bilinmeyen sanatçı' ||
        norm == 'unknown album' ||
        norm == 'bilinmeyen albüm';
  }

  /// Builds a resolver from the full available history so ID-less sessions
  /// (such as tracks cached without channel IDs) consistently unify with their
  /// unambiguous verified channel ID across every timeframe and screen, while
  /// never splitting real artist names containing commas or ampersands (`§2`, `§3`).
  factory ArtistIdentityResolver.fromEvents(
    Iterable<EnrichedPlayEvent> events,
  ) {
    final nameToIds = <String, Set<String>>{};
    final displayById = <String, String>{};
    final displayByNorm = <String, String>{};
    final knownWholeNames = <String>{};

    void recordDisplay(
      String rawName, {
      String? id,
      bool markAsWholeArtist = false,
    }) {
      final clean = cleanDisplayName(rawName);
      if (isUnknownLabel(clean)) return;
      final norm = normalizeName(clean);
      displayByNorm.putIfAbsent(norm, () => clean);
      final validId = sanitizeVerifiedArtistId(id);
      if (validId != null) {
        (nameToIds[norm] ??= <String>{}).add(validId);
        displayById.putIfAbsent(validId, () => clean);
        knownWholeNames.add(norm);
      } else if (markAsWholeArtist) {
        knownWholeNames.add(norm);
      }
    }

    // Pass 1: collect verified IDs and structured individual artist objects first.
    for (final ev in events) {
      if (ev.artists.isNotEmpty) {
        for (final ref in ev.artists) {
          final validId = sanitizeVerifiedArtistId(ref.id);
          if (validId != null) {
            recordDisplay(ref.name, id: validId);
          } else {
            final clean = cleanDisplayName(ref.name);
            if (isUnknownLabel(clean)) continue;
            if (_explicitCollabSplitRegex.hasMatch(clean)) {
              for (final part in clean.split(_explicitCollabSplitRegex)) {
                recordDisplay(part, markAsWholeArtist: true);
              }
            } else {
              // Structured artist without ID (e.g. "Tyler, The Creator" or
              // "Earth, Wind & Fire"): preserve intact as a whole artist name!
              recordDisplay(clean, markAsWholeArtist: true);
            }
          }
        }
      }
    }

    // Pass 2: collect fallback display names from legacy unstructured snapshots
    // (without treating bare commas as collaboration delimiters).
    for (final ev in events) {
      if (ev.artists.isNotEmpty) continue;
      final snap = cleanDisplayName(ev.session.artistLabel ?? '');
      if (isUnknownLabel(snap)) continue;
      if (_explicitCollabSplitRegex.hasMatch(snap)) {
        for (final part in snap.split(_explicitCollabSplitRegex)) {
          recordDisplay(part);
        }
      } else if (!snap.contains(',')) {
        recordDisplay(snap, markAsWholeArtist: true);
      } else {
        recordDisplay(snap);
      }
    }

    return ArtistIdentityResolver._(
      nameToVerifiedIds: nameToIds,
      displayNameById: displayById,
      displayNameByNormName: displayByNorm,
      knownWholeArtistNames: knownWholeNames,
    );
  }

  ResolvedArtistCredit _resolveSingle(String rawName, {String? rawId}) {
    final cleanName = cleanDisplayName(rawName);
    final norm = normalizeName(cleanName);
    final validId = sanitizeVerifiedArtistId(rawId);
    if (validId != null) {
      return ResolvedArtistCredit(
        key: 'id:$validId',
        name: _displayNameById[validId] ?? cleanName,
        artistId: validId,
      );
    }
    final verified = _nameToVerifiedIds[norm];
    if (verified != null && verified.length == 1) {
      final uniqueId = verified.single;
      return ResolvedArtistCredit(
        key: 'id:$uniqueId',
        name: _displayNameById[uniqueId] ?? cleanName,
        artistId: uniqueId,
      );
    }
    return ResolvedArtistCredit(
      key: 'name:$norm',
      name: _displayNameByNormName[norm] ?? cleanName,
    );
  }

  /// Splits an unstructured legacy string ONLY when unambiguous collaboration
  /// markers exist OR when every comma-separated part independently matches a
  /// known whole artist in the user's metadata (never guessing on bare commas).
  Iterable<String> _splitUnstructuredLabel(String rawLabel) {
    final clean = cleanDisplayName(rawLabel);
    if (isUnknownLabel(clean)) return const [];
    final normWhole = normalizeName(clean);
    if (_nameToVerifiedIds.containsKey(normWhole) ||
        _knownWholeArtistNames.contains(normWhole)) {
      return [clean];
    }

    final explicitParts = clean
        .split(_explicitCollabSplitRegex)
        .map(cleanDisplayName)
        .where((p) => !isUnknownLabel(p))
        .toList(growable: false);

    final out = <String>[];
    for (final part in explicitParts) {
      final normPart = normalizeName(part);
      if (!part.contains(',') ||
          _nameToVerifiedIds.containsKey(normPart) ||
          _knownWholeArtistNames.contains(normPart)) {
        out.add(part);
        continue;
      }
      final commaParts = part
          .split(',')
          .map(cleanDisplayName)
          .where((p) => !isUnknownLabel(p))
          .toList(growable: false);
      if (commaParts.length >= 2 &&
          commaParts.every((p) {
            final np = normalizeName(p);
            return _nameToVerifiedIds.containsKey(np) ||
                _knownWholeArtistNames.contains(np);
          })) {
        out.addAll(commaParts);
      } else {
        // Insufficient evidence of collaboration: preserve full artist name intact!
        out.add(part);
      }
    }
    return out;
  }

  /// Resolves deduplicated canonical artist credits for [event].
  List<ResolvedArtistCredit> resolveEvent(EnrichedPlayEvent event) {
    final out = <ResolvedArtistCredit>[];
    final seenKeys = <String>{};

    void addPart(String name, {String? id}) {
      final clean = cleanDisplayName(name);
      if (isUnknownLabel(clean)) return;
      final credit = _resolveSingle(clean, rawId: id);
      if (seenKeys.add(credit.key)) {
        out.add(credit);
      }
    }

    if (event.artists.isNotEmpty) {
      for (final ref in event.artists) {
        final validId = sanitizeVerifiedArtistId(ref.id);
        if (validId != null) {
          addPart(ref.name, id: validId);
          continue;
        }
        final clean = cleanDisplayName(ref.name);
        if (isUnknownLabel(clean)) continue;
        final normWhole = normalizeName(clean);
        if (_nameToVerifiedIds.containsKey(normWhole) ||
            !_explicitCollabSplitRegex.hasMatch(clean)) {
          // Structured artist item without explicit feat./•/; marker:
          // keep intact (never split "Tyler, The Creator" or "Earth, Wind & Fire"!).
          addPart(clean);
        } else {
          for (final part in clean.split(_explicitCollabSplitRegex)) {
            addPart(part);
          }
        }
      }
    }

    if (out.isEmpty) {
      final snap = event.session.artistLabel ?? '';
      for (final part in _splitUnstructuredLabel(snap)) {
        addPart(part);
      }
    }

    if (out.isEmpty) {
      out.add(
        const ResolvedArtistCredit(
          key: 'name:unknown artist',
          name: 'Unknown artist',
        ),
      );
    }
    return out;
  }

  /// Resolves the canonical key used to match events in Artist Detail.
  String resolveCanonicalKey({
    String? artistKey,
    String? artistId,
    required String artistName,
  }) {
    final explicitKey = artistKey?.trim();
    if (explicitKey != null && explicitKey.isNotEmpty) {
      if (explicitKey.startsWith('id:')) {
        final rawId = sanitizeVerifiedArtistId(explicitKey.substring(3));
        if (rawId != null) return 'id:$rawId';
      } else if (explicitKey.startsWith('name:')) {
        final rawName = explicitKey.substring(5);
        return _resolveSingle(rawName).key;
      }
    }
    return _resolveSingle(artistName, rawId: artistId).key;
  }
}

/// Exact attribution of a single [EnrichedPlayEvent] to a `[fromMs, toMs)`
/// UTC window.
final class EventWindowAttribution {
  const EventWindowAttribution({
    required this.activeMs,
    required this.hourSlices,
    required this.startedInWindow,
    required this.startLocal,
    required this.startDayLocal,
  });

  final int activeMs;
  final Map<DateTime, int> hourSlices;
  final bool startedInWindow;
  final DateTime startLocal;
  final DateTime startDayLocal;

  bool get participates => startedInWindow || activeMs > 0;
}

final class AnalyticsEngine {
  const AnalyticsEngine._();

  static bool _isUnknownLabel(String? raw) =>
      ArtistIdentityResolver.isUnknownLabel(raw);

  static DateTime localDayStart(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  /// Calendar-safe local day arithmetic (never drifts by 1h across DST).
  static DateTime addLocalDays(DateTime localDay, int days) {
    final norm = DateTime.utc(
      localDay.year,
      localDay.month,
      localDay.day + days,
    );
    return DateTime(norm.year, norm.month, norm.day);
  }

  /// Calendar-day difference between two local-midnight [DateTime]s (DST-safe).
  static int diffLocalDays(DateTime startLocalDay, DateTime endLocalDay) {
    final a = DateTime.utc(
      startLocalDay.year,
      startLocalDay.month,
      startLocalDay.day,
    );
    final b = DateTime.utc(
      endLocalDay.year,
      endLocalDay.month,
      endLocalDay.day,
    );
    return b.difference(a).inDays;
  }

  /// Largest Remainder (Hamilton) integer percentage distribution (`§9`).
  ///
  /// Guarantees:
  /// - When all values are `<= 0`, returns all `0`s (never fabricates 100%).
  /// - When sum > 0, returned percentages sum strictly to `100`.
  /// - Deterministic tie-breaking: larger fractional remainder, then larger
  ///   raw value, then lower index.
  static List<int> distributePercentagesLargestRemainder(List<int> values) {
    if (values.isEmpty) return const [];
    final safe = [for (final v in values) v < 0 ? 0 : v];
    final total = safe.fold<int>(0, (a, b) => a + b);
    if (total <= 0) return List<int>.filled(values.length, 0);

    final floors = List<int>.filled(values.length, 0);
    final remainders = List<double>.filled(values.length, 0.0);
    var floorSum = 0;
    for (var i = 0; i < safe.length; i++) {
      final exact = (safe[i] * 100.0) / total;
      final fl = exact.floor();
      floors[i] = fl;
      remainders[i] = exact - fl;
      floorSum += fl;
    }

    var leftover = 100 - floorSum;
    final order = List<int>.generate(safe.length, (i) => i)
      ..sort((a, b) {
        final remCmp = remainders[b].compareTo(remainders[a]);
        if (remCmp.abs() > 0 && (remainders[b] - remainders[a]).abs() > 1e-12) {
          return remCmp;
        }
        final valCmp = safe[b].compareTo(safe[a]);
        if (valCmp != 0) return valCmp;
        return a.compareTo(b);
      });

    for (var i = 0; i < order.length && leftover > 0; i++) {
      final idx = order[i];
      if (safe[idx] <= 0 && leftover < order.length) continue;
      floors[idx]++;
      leftover--;
    }
    return floors;
  }

  /// Resolves canonical artist credits for a single event (using an optional
  /// shared [resolver]).
  static List<ResolvedArtistCredit> resolveArtistCredits(
    EnrichedPlayEvent event, {
    ArtistIdentityResolver? resolver,
  }) {
    final effective = resolver ?? ArtistIdentityResolver.fromEvents([event]);
    return effective.resolveEvent(event);
  }

  /// Resolves a safe album grouping key. Returns `null` when album metadata is
  /// absent, unknown, or identified as unverified playlist pollution so
  /// unrelated tracks never collapse into a bogus album.
  static ({
    String key,
    String? albumId,
    String name,
    String artistName,
    String? artistId,
  })?
  resolveAlbumIdentity(
    EnrichedPlayEvent event, {
    ArtistIdentityResolver? resolver,
    TrackMetadataResolver? metadataResolver,
  }) {
    if (metadataResolver != null) {
      final resolved = metadataResolver.resolveAlbum(event);
      if (resolved == null) return null;
      return (
        key: resolved.key,
        albumId: resolved.albumId,
        name: resolved.name,
        artistName: resolved.artistName,
        artistId: resolved.artistId,
      );
    }
    final fallbackResolver = TrackMetadataResolver.fromEvents([
      event,
    ], artistResolver: resolver);
    final resolved = fallbackResolver.resolveAlbum(event);
    if (resolved == null) return null;
    return (
      key: resolved.key,
      albumId: resolved.albumId,
      name: resolved.name,
      artistName: resolved.artistName,
      artistId: resolved.artistId,
    );
  }

  /// Splits [event]'s active listening milliseconds accurately across every
  /// local calendar hour it spans (`§1`, `§19`), clamped strictly to
  /// `[clampFromMs, clampToMs)`.
  ///
  /// Uses exact `play_segments` wall-clock slices when present so paused/idle
  /// gaps contribute 0 ms. Steps local hours monotonically so DST spring-forward
  /// and fall-back transitions never loop or drift.
  static Map<DateTime, int> distributeAcrossLocalHours(
    EnrichedPlayEvent event, {
    int? clampFromMs,
    int? clampToMs,
    AnalyticsTimeZone timeZone = const AnalyticsTimeZone.system(),
  }) {
    final out = <DateTime, int>{};

    void addInterval(int startMs, int endMs, int activeMs) {
      if (activeMs <= 0) return;
      final effStart = startMs;
      final effEnd = endMs > startMs ? endMs : startMs + activeMs;
      final totalSpan = effEnd - effStart;
      if (totalSpan <= 0) {
        if ((clampFromMs != null && effStart < clampFromMs) ||
            (clampToMs != null && effStart >= clampToMs)) {
          return;
        }
        final local = timeZone.toLocalWall(effStart);
        final hourBucket = DateTime(
          local.year,
          local.month,
          local.day,
          local.hour,
        );
        out[hourBucket] = (out[hourBucket] ?? 0) + activeMs;
        return;
      }

      if (clampFromMs != null && effEnd <= clampFromMs) return;
      if (clampToMs != null && effStart >= clampToMs) return;
      final clippedStart = clampFromMs != null && effStart < clampFromMs
          ? clampFromMs
          : effStart;
      final clippedEnd = clampToMs != null && effEnd > clampToMs
          ? clampToMs
          : effEnd;
      if (clippedEnd <= clippedStart) return;

      final clippedActive = clippedStart == effStart && clippedEnd == effEnd
          ? activeMs
          : ((activeMs * (clippedEnd - clippedStart)) / totalSpan).round();
      if (clippedActive <= 0) return;

      final clippedSpan = clippedEnd - clippedStart;
      var cursorMs = clippedStart;
      var remainingActive = clippedActive;

      while (cursorMs < clippedEnd && remainingActive > 0) {
        final local = timeZone.toLocalWall(cursorMs);
        final hourBucket = DateTime(
          local.year,
          local.month,
          local.day,
          local.hour,
        );
        final elapsedInHourMs =
            local.minute * 60000 + local.second * 1000 + local.millisecond;
        final untilNextHourMs = math.max(1, 3600000 - elapsedInHourMs);
        final nextHourMs = cursorMs + untilNextHourMs;
        final sliceEnd = nextHourMs < clippedEnd ? nextHourMs : clippedEnd;
        final sliceSpan = sliceEnd - cursorMs;
        final int sliceActive;
        if (sliceEnd >= clippedEnd) {
          sliceActive = remainingActive;
        } else {
          sliceActive = ((clippedActive * sliceSpan) / clippedSpan)
              .round()
              .clamp(0, remainingActive);
        }
        if (sliceActive > 0) {
          out[hourBucket] = (out[hourBucket] ?? 0) + sliceActive;
          remainingActive -= sliceActive;
        }
        if (sliceEnd <= cursorMs) break;
        cursorMs = sliceEnd;
      }
    }

    if (event.segments.isNotEmpty) {
      final segSum = event.segments.fold<int>(0, (s, seg) => s + seg.activeMs);
      if (segSum > 0) {
        final targetActive = math.max(0, event.session.activeMs);
        final scale = targetActive > 0 ? targetActive / segSum : 1.0;
        var assigned = 0;
        for (var i = 0; i < event.segments.length; i++) {
          final seg = event.segments[i];
          final segActive = i == event.segments.length - 1
              ? math.max(0, targetActive - assigned)
              : (seg.activeMs * scale).round();
          assigned += segActive;
          addInterval(seg.wallStartMs, seg.wallEndMs, segActive);
        }
        return out;
      }
    }

    final startMs = event.session.startedAtMs;
    final rawEnd = event.session.endedAtMs;
    final activeMs = math.max<int>(0, event.session.activeMs);
    final int endMs = (rawEnd != null && rawEnd > startMs)
        ? rawEnd
        : startMs + activeMs;
    addInterval(startMs, endMs, activeMs);
    return out;
  }

  /// Unified attribution of [event] against `[fromMs, toMs)` (`§1`).
  ///
  /// Every view (Totals, Daily/Hourly/Weekly/Monthly Chart, Calendar, Custom
  /// Date Filter, Drill-Down, Heatmap, Artist Detail) calls this exact method
  /// so listening duration, play count, and unique track count always match.
  static EventWindowAttribution attributeEventToWindow(
    EnrichedPlayEvent event, {
    int? fromMs,
    int? toMs,
    AnalyticsTimeZone timeZone = const AnalyticsTimeZone.system(),
  }) {
    final startMs = event.session.startedAtMs;
    final startLocal = timeZone.toLocalWall(startMs);
    final startDay = localDayStart(startLocal);
    final startedInWindow =
        (fromMs == null || startMs >= fromMs) &&
        (toMs == null || startMs < toMs);
    final slices = distributeAcrossLocalHours(
      event,
      clampFromMs: fromMs,
      clampToMs: toMs,
      timeZone: timeZone,
    );
    var activeMs = 0;
    for (final v in slices.values) {
      activeMs += v;
    }
    return EventWindowAttribution(
      activeMs: activeMs,
      hourSlices: slices,
      startedInWindow: startedInWindow,
      startLocal: startLocal,
      startDayLocal: startDay,
    );
  }

  /// Resolves the canonical local-calendar `[fromLocal, toLocal)` range
  /// converted to UTC epoch ms, plus the equivalent previous period (`§1`).
  static ({
    DateTime fromLocal,
    DateTime toLocal,
    int? fromMs,
    int? toMs,
    DateTime? prevFromLocal,
    DateTime? prevToLocal,
    int? prevFromMs,
    int? prevToMs,
  })
  resolveLocalRanges({
    required AnalyticsTimeframe timeframe,
    required DateTime nowLocal,
    int? customFromMs,
    int? customToMs,
    AnalyticsTimeZone timeZone = const AnalyticsTimeZone.system(),
  }) {
    final todayStart = localDayStart(nowLocal);
    final tomorrowStart = addLocalDays(todayStart, 1);

    switch (timeframe) {
      case AnalyticsTimeframe.today:
        final todayStartMs = timeZone.localWallToUtcMs(todayStart);
        final tomorrowStartMs = timeZone.localWallToUtcMs(tomorrowStart);
        final nowUtcMs = timeZone.localWallToUtcMs(nowLocal);
        final elapsedMs = math.max(0, nowUtcMs - todayStartMs);
        final yesterdayStart = addLocalDays(todayStart, -1);
        final yesterdayStartMs = timeZone.localWallToUtcMs(yesterdayStart);
        final yesterdaySameTimeMs = math.min(
          todayStartMs,
          yesterdayStartMs + elapsedMs,
        );
        return (
          fromLocal: todayStart,
          toLocal: tomorrowStart,
          fromMs: todayStartMs,
          toMs: tomorrowStartMs,
          prevFromLocal: yesterdayStart,
          prevToLocal: timeZone.toLocalWall(yesterdaySameTimeMs),
          prevFromMs: yesterdayStartMs,
          prevToMs: yesterdaySameTimeMs,
        );
      case AnalyticsTimeframe.last7Days:
        final start = addLocalDays(tomorrowStart, -7);
        final prevStart = addLocalDays(start, -7);
        return (
          fromLocal: start,
          toLocal: tomorrowStart,
          fromMs: timeZone.localWallToUtcMs(start),
          toMs: timeZone.localWallToUtcMs(tomorrowStart),
          prevFromLocal: prevStart,
          prevToLocal: start,
          prevFromMs: timeZone.localWallToUtcMs(prevStart),
          prevToMs: timeZone.localWallToUtcMs(start),
        );
      case AnalyticsTimeframe.last30Days:
        final start = addLocalDays(tomorrowStart, -30);
        final prevStart = addLocalDays(start, -30);
        return (
          fromLocal: start,
          toLocal: tomorrowStart,
          fromMs: timeZone.localWallToUtcMs(start),
          toMs: timeZone.localWallToUtcMs(tomorrowStart),
          prevFromLocal: prevStart,
          prevToLocal: start,
          prevFromMs: timeZone.localWallToUtcMs(prevStart),
          prevToMs: timeZone.localWallToUtcMs(start),
        );
      case AnalyticsTimeframe.last3Months:
        final start = addLocalDays(tomorrowStart, -90);
        final prevStart = addLocalDays(start, -90);
        return (
          fromLocal: start,
          toLocal: tomorrowStart,
          fromMs: timeZone.localWallToUtcMs(start),
          toMs: timeZone.localWallToUtcMs(tomorrowStart),
          prevFromLocal: prevStart,
          prevToLocal: start,
          prevFromMs: timeZone.localWallToUtcMs(prevStart),
          prevToMs: timeZone.localWallToUtcMs(start),
        );
      case AnalyticsTimeframe.last12Months:
        final start = addLocalDays(tomorrowStart, -365);
        final prevStart = addLocalDays(start, -365);
        return (
          fromLocal: start,
          toLocal: tomorrowStart,
          fromMs: timeZone.localWallToUtcMs(start),
          toMs: timeZone.localWallToUtcMs(tomorrowStart),
          prevFromLocal: prevStart,
          prevToLocal: start,
          prevFromMs: timeZone.localWallToUtcMs(prevStart),
          prevToMs: timeZone.localWallToUtcMs(start),
        );
      case AnalyticsTimeframe.allTime:
        return (
          fromLocal: timeZone.toLocalWall(0),
          toLocal: nowLocal,
          fromMs: null,
          toMs: null,
          prevFromLocal: null,
          prevToLocal: null,
          prevFromMs: null,
          prevToMs: null,
        );
      case AnalyticsTimeframe.custom:
        final start = customFromMs != null
            ? timeZone.toLocalWall(customFromMs)
            : addLocalDays(tomorrowStart, -7);
        final end = customToMs != null
            ? timeZone.toLocalWall(customToMs)
            : tomorrowStart;
        final fromMs = customFromMs ?? timeZone.localWallToUtcMs(start);
        final toMs = customToMs ?? timeZone.localWallToUtcMs(end);
        final startDay = localDayStart(start);
        final endDay = localDayStart(end);
        final isAlignedDaySpan =
            start.hour == 0 &&
            start.minute == 0 &&
            start.second == 0 &&
            end.hour == 0 &&
            end.minute == 0 &&
            end.second == 0 &&
            diffLocalDays(startDay, endDay) >= 1;
        if (isAlignedDaySpan) {
          final spanDays = diffLocalDays(startDay, endDay);
          final prevStart = addLocalDays(startDay, -spanDays);
          return (
            fromLocal: startDay,
            toLocal: endDay,
            fromMs: fromMs,
            toMs: toMs,
            prevFromLocal: prevStart,
            prevToLocal: startDay,
            prevFromMs: timeZone.localWallToUtcMs(prevStart),
            prevToMs: fromMs,
          );
        }
        final safeSpanMs = math.max(
          const Duration(days: 1).inMilliseconds,
          toMs - fromMs,
        );
        final prevFromMs = fromMs - safeSpanMs;
        return (
          fromLocal: start,
          toLocal: end,
          fromMs: fromMs,
          toMs: toMs,
          prevFromLocal: timeZone.toLocalWall(prevFromMs),
          prevToLocal: start,
          prevFromMs: prevFromMs,
          prevToMs: fromMs,
        );
    }
  }

  static ActivityGranularity chooseGranularity({
    required AnalyticsTimeframe timeframe,
    required DateTime effectiveStartLocal,
    required DateTime effectiveEndLocal,
  }) {
    switch (timeframe) {
      case AnalyticsTimeframe.today:
        return ActivityGranularity.hourly;
      case AnalyticsTimeframe.last7Days:
      case AnalyticsTimeframe.last30Days:
        return ActivityGranularity.daily;
      case AnalyticsTimeframe.last3Months:
        return ActivityGranularity.weekly;
      case AnalyticsTimeframe.last12Months:
        return ActivityGranularity.monthly;
      case AnalyticsTimeframe.allTime:
      case AnalyticsTimeframe.custom:
        final startDay = localDayStart(effectiveStartLocal);
        final endDay = localDayStart(effectiveEndLocal);
        final days = diffLocalDays(startDay, endDay);
        if (days <= 1) return ActivityGranularity.hourly;
        if (days <= 45) return ActivityGranularity.daily;
        if (days <= 180) return ActivityGranularity.weekly;
        final lastInclusive = addLocalDays(endDay, -1);
        final spanMonths =
            (lastInclusive.year - startDay.year) * 12 +
            (lastInclusive.month - startDay.month) +
            1;
        if (spanMonths <= 60) return ActivityGranularity.monthly;
        if (spanMonths <= 120) return ActivityGranularity.quarterly;
        if (spanMonths <= 240) return ActivityGranularity.semiannual;
        return ActivityGranularity.yearly;
    }
  }

  static String formatDayKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  static double? _percentDelta(num current, num previous, {num minBase = 1}) {
    if (previous < minBase) return null;
    final pct = ((current - previous) / previous) * 100.0;
    return pct.isFinite ? pct : null;
  }

  /// Builds the full rich [AnalyticsSummary] from [allHistoryEvents] (already
  /// scoped to the active account / visible accounts, deduplicated by event ID).
  ///
  /// When [topLimit] is `null` (the default), ALL distinct tracks, artists, and
  /// albums are returned without artificial truncation (`§3`).
  static AnalyticsSummary computeSummary({
    required List<EnrichedPlayEvent> allHistoryEvents,
    required AnalyticsTimeframe timeframe,
    required DateTime nowLocal,
    int? customFromMs,
    int? customToMs,
    int? topLimit,
    int recentLimit = 30,
    Map<(String, String), Duration> accountDurations = const {},
    Set<String> knownPlaylistTitles = const {},
    Map<String, Set<String>> knownPlaylistTitlesByAccount = const {},
    AnalyticsTimeZone timeZone = const AnalyticsTimeZone.system(),
  }) {
    final resolver = ArtistIdentityResolver.fromEvents(allHistoryEvents);
    final metaResolver = TrackMetadataResolver.fromEvents(
      allHistoryEvents,
      knownPlaylistTitles: knownPlaylistTitles,
      knownPlaylistTitlesByAccount: knownPlaylistTitlesByAccount,
      artistResolver: resolver,
    );
    final ranges = resolveLocalRanges(
      timeframe: timeframe,
      nowLocal: nowLocal,
      customFromMs: customFromMs,
      customToMs: customToMs,
      timeZone: timeZone,
    );
    final effFromMs = ranges.fromMs;
    final effToMs = ranges.toMs;

    // Partition history into current window, previous window, and prior history.
    final currentAttributed =
        <({EnrichedPlayEvent event, EventWindowAttribution attr})>[];
    final previousAttributed =
        <({EnrichedPlayEvent event, EventWindowAttribution attr})>[];
    final priorVideoIds = <String>{};
    final priorArtistKeys = <String>{};
    final lastPlayedBeforeRangeByVideo = <String, int>{};
    int? earliestHistoryEventMs;
    var priorHistoryPlays = 0;
    var priorHistoryMs = 0;

    // Global day activity across ALL history for streaks, calendar & memories.
    final allHistoryDayMs = <DateTime, int>{};
    final allHistoryDayPlays = <DateTime, int>{};
    final allHistoryByDayKey =
        <
          String,
          List<({EnrichedPlayEvent event, int activeMs, bool started})>
        >{};

    for (final ev in allHistoryEvents) {
      final s = ev.session;
      final startMs = s.startedAtMs;
      if (earliestHistoryEventMs == null || startMs < earliestHistoryEventMs) {
        earliestHistoryEventMs = startMs;
      }
      final fullAttr = attributeEventToWindow(ev, timeZone: timeZone);
      final startDay = fullAttr.startDayLocal;

      // Distribute global history durations to exact local days (midnight-accurate!)
      final touchedDays = <DateTime, int>{};
      for (final entry in fullAttr.hourSlices.entries) {
        final d = localDayStart(entry.key);
        touchedDays[d] = (touchedDays[d] ?? 0) + entry.value;
      }
      if (touchedDays.isEmpty) {
        touchedDays[startDay] = 0;
      } else {
        touchedDays.putIfAbsent(startDay, () => 0);
      }

      for (final entry in touchedDays.entries) {
        final d = entry.key;
        final ms = entry.value;
        if (ms > 0) {
          allHistoryDayMs[d] = (allHistoryDayMs[d] ?? 0) + ms;
        }
        final isStartDay = d == startDay;
        if (isStartDay || ms > 0) {
          final dk = formatDayKey(d);
          (allHistoryByDayKey[dk] ??= []).add((
            event: ev,
            activeMs: ms,
            started: isStartDay,
          ));
        }
      }
      allHistoryDayPlays[startDay] = (allHistoryDayPlays[startDay] ?? 0) + 1;

      // Current window attribution (includes sessions started before effFromMs
      // that continued playing into [effFromMs, effToMs)!)
      final curAttr = attributeEventToWindow(
        ev,
        fromMs: effFromMs,
        toMs: effToMs,
        timeZone: timeZone,
      );
      if (curAttr.participates) {
        currentAttributed.add((event: ev, attr: curAttr));
      }

      // Previous window attribution
      if (ranges.prevFromMs != null && ranges.prevToMs != null) {
        final prevAttr = attributeEventToWindow(
          ev,
          fromMs: ranges.prevFromMs,
          toMs: ranges.prevToMs,
          timeZone: timeZone,
        );
        if (prevAttr.participates) {
          previousAttributed.add((event: ev, attr: prevAttr));
        }
      }

      if (effFromMs != null && startMs < effFromMs) {
        priorHistoryPlays++;
        priorHistoryMs += math.max(0, s.activeMs);
        priorVideoIds.add(s.videoId);
        for (final c in resolver.resolveEvent(ev)) {
          if (!_isUnknownLabel(c.name)) priorArtistKeys.add(c.key);
        }
        final prevLast = lastPlayedBeforeRangeByVideo[s.videoId];
        if (prevLast == null || startMs > prevLast) {
          lastPlayedBeforeRangeByVideo[s.videoId] = startMs;
        }
      }
    }

    // Core totals for current range
    var totalActiveMs = 0;
    var plays = 0;
    var completedCount = 0;
    var skippedCount = 0;
    var abandonedCount = 0;
    var replacedCount = 0;
    var interruptedCount = 0;
    var errorCount = 0;
    var inProgressCount = 0;
    var finalizedCount = 0;
    var offlinePlays = 0;
    var offlineMs = 0;
    var localPlays = 0;

    final sourceMs = <AnalyticsSource, int>{};
    final sourcePlays = <AnalyticsSource, int>{};
    final uniqueVideoIds = <String>{};
    final uniqueArtistKeys = <String>{};
    final computedAccountMs = <(String, String), int>{};

    // Per-track, per-artist, per-album accumulators
    final trackAcc = <String, _TrackAcc>{};
    final artistAcc = <String, _ArtistAcc>{};
    final albumAcc = <String, _AlbumAcc>{};

    // Local hour / weekday / day accumulators for charts & heatmap
    final hourlyMs = List<int>.filled(24, 0);
    final hourlyPlays = List<int>.filled(24, 0);
    final hourlyTracks = List.generate(24, (_) => <String>{});
    final hourlyArtists = List.generate(24, (_) => <String>{});
    final hourlyArtistMs = List.generate(24, (_) => <String, int>{});
    final dayMs = <DateTime, int>{};
    final dayPlays = <DateTime, int>{};
    final dayTracks = <DateTime, Set<String>>{};
    final dayArtists = <DateTime, Set<String>>{};
    final dayArtistMs = <DateTime, Map<String, int>>{};
    final dayAlbumMs = <DateTime, Map<String, int>>{};

    // 7x24 heatmap accumulators: index = (weekday - 1) * 24 + hour
    final heatMs = List<int>.filled(168, 0);
    final heatPlays = List<int>.filled(168, 0);
    final heatTracks = List.generate(168, (_) => <String>{});
    final heatArtistMs = List.generate(168, (_) => <String, int>{});

    // Period active days for period-longest-streak
    final periodActiveDays = <DateTime>{};

    for (final item in currentAttributed) {
      final ev = item.event;
      final attr = item.attr;
      final s = ev.session;
      final activeMs = attr.activeMs;
      final started = attr.startedInWindow;

      totalActiveMs += activeMs;
      uniqueVideoIds.add(s.videoId);

      if (s.accountId != null &&
          s.accountId!.isNotEmpty &&
          s.provider != null &&
          s.provider!.isNotEmpty &&
          activeMs > 0) {
        final key = (s.accountId!, s.provider!);
        computedAccountMs[key] = (computedAccountMs[key] ?? 0) + activeMs;
      }

      if (started) {
        plays++;
        switch (s.outcome) {
          case PlayEventOutcome.completed:
            completedCount++;
            finalizedCount++;
          case PlayEventOutcome.skipped:
            skippedCount++;
            finalizedCount++;
          case PlayEventOutcome.replaced:
            replacedCount++;
            finalizedCount++;
          case PlayEventOutcome.interrupted:
            interruptedCount++;
            finalizedCount++;
            if (activeMs > 30000) abandonedCount++;
          case PlayEventOutcome.error:
            errorCount++;
            finalizedCount++;
          case PlayEventOutcome.open:
            inProgressCount++;
        }
        if (s.offline) offlinePlays++;
        if (s.isLocalFile) localPlays++;
        sourcePlays[s.source] = (sourcePlays[s.source] ?? 0) + 1;
      }
      if (s.offline) offlineMs += activeMs;
      sourceMs[s.source] = (sourceMs[s.source] ?? 0) + activeMs;

      final credits = resolver.resolveEvent(ev);
      for (final c in credits) {
        uniqueArtistKeys.add(c.key);
      }
      final primaryArtist = credits.first;
      final resolvedTitle = metaResolver.resolveTitle(
        s.videoId,
        fallback: s.title,
      );
      final albumInfo = resolveAlbumIdentity(
        ev,
        resolver: resolver,
        metadataResolver: metaResolver,
      );

      // Track accumulator
      final tAcc = trackAcc.putIfAbsent(
        s.videoId,
        () => _TrackAcc(videoId: s.videoId),
      );
      tAcc.add(
        ev,
        activeMs: activeMs,
        incrementPlays: started,
        resolvedTitle: resolvedTitle,
        primaryArtistName: primaryArtist.name,
        primaryArtistId: primaryArtist.artistId,
        albumId: albumInfo?.albumId,
        albumName: albumInfo?.name,
      );

      // Artist accumulators (each collaborating artist credited cleanly;
      // deduplicated per event so a session is never added twice to one artist,
      // and totalActiveMs is NOT inflated!)
      for (final credit in credits) {
        final aAcc = artistAcc.putIfAbsent(
          credit.key,
          () => _ArtistAcc(
            key: credit.key,
            name: credit.name,
            artistId: credit.artistId,
          ),
        );
        aAcc.add(
          videoId: s.videoId,
          trackTitle: resolvedTitle,
          activeMs: activeMs,
          incrementPlays: started,
          startedAtMs: s.startedAtMs,
          artistId: credit.artistId,
          name: credit.name,
          thumbnailUrl: ev.thumbnailUrl,
        );
      }

      // Album accumulator
      if (albumInfo != null) {
        final alAcc = albumAcc.putIfAbsent(
          albumInfo.key,
          () => _AlbumAcc(
            key: albumInfo.key,
            albumId: albumInfo.albumId,
            albumName: albumInfo.name,
            artistName: albumInfo.artistName,
            artistId: albumInfo.artistId,
          ),
        );
        alAcc.add(
          videoId: s.videoId,
          activeMs: activeMs,
          incrementPlays: started,
          startedAtMs: s.startedAtMs,
          thumbnailUrl: ev.thumbnailUrl,
        );
      }

      // Play count strictly belongs to the start hour/day if started inside window.
      if (started) {
        final startLocal = attr.startLocal;
        final startDay = attr.startDayLocal;
        hourlyPlays[startLocal.hour]++;
        hourlyTracks[startLocal.hour].add(s.videoId);
        dayPlays[startDay] = (dayPlays[startDay] ?? 0) + 1;
        (dayTracks[startDay] ??= <String>{}).add(s.videoId);
        for (final c in credits) {
          hourlyArtists[startLocal.hour].add(c.key);
          (dayArtists[startDay] ??= <String>{}).add(c.key);
        }
        final startHeatIdx = (startLocal.weekday - 1) * 24 + startLocal.hour;
        heatPlays[startHeatIdx]++;
        heatTracks[startHeatIdx].add(s.videoId);
      }

      // Duration & active participation strictly attributed to each local hour slice.
      for (final entry in attr.hourSlices.entries) {
        final hDt = entry.key;
        final ms = entry.value;
        if (ms <= 0) continue;
        final d = localDayStart(hDt);
        hourlyMs[hDt.hour] += ms;
        hourlyTracks[hDt.hour].add(s.videoId);
        dayMs[d] = (dayMs[d] ?? 0) + ms;
        (dayTracks[d] ??= <String>{}).add(s.videoId);
        periodActiveDays.add(d);
        final hIdx = (hDt.weekday - 1) * 24 + hDt.hour;
        heatMs[hIdx] += ms;
        heatTracks[hIdx].add(s.videoId);
        for (final c in credits) {
          hourlyArtists[hDt.hour].add(c.key);
          (dayArtists[d] ??= <String>{}).add(c.key);
          if (!_isUnknownLabel(c.name)) {
            hourlyArtistMs[hDt.hour][c.name] =
                (hourlyArtistMs[hDt.hour][c.name] ?? 0) + ms;
            heatArtistMs[hIdx][c.name] = (heatArtistMs[hIdx][c.name] ?? 0) + ms;
            final da = dayArtistMs[d] ??= <String, int>{};
            da[c.name] = (da[c.name] ?? 0) + ms;
          }
        }
        if (albumInfo != null) {
          final dal = dayAlbumMs[d] ??= <String, int>{};
          dal[albumInfo.name] = (dal[albumInfo.name] ?? 0) + ms;
        }
      }
    }

    final completionRate = finalizedCount > 0
        ? completedCount / finalizedCount
        : 0.0;

    // Effective span days (for Daily Average including zero-listening days — §2.2)
    final todayLocal = localDayStart(nowLocal);
    DateTime effectiveStartLocal;
    DateTime effectiveEndLocal;
    if (timeframe == AnalyticsTimeframe.allTime) {
      if (allHistoryDayMs.isNotEmpty) {
        effectiveStartLocal = allHistoryDayMs.keys.reduce(
          (a, b) => a.isBefore(b) ? a : b,
        );
      } else {
        effectiveStartLocal = todayLocal;
      }
      effectiveEndLocal = addLocalDays(todayLocal, 1);
    } else {
      effectiveStartLocal = localDayStart(ranges.fromLocal);
      final rawEndDay = localDayStart(ranges.toLocal);
      effectiveEndLocal =
          (ranges.toLocal.hour > 0 ||
              ranges.toLocal.minute > 0 ||
              ranges.toLocal.second > 0)
          ? addLocalDays(rawEndDay, 1)
          : rawEndDay;
    }

    final rawSpanDays = diffLocalDays(effectiveStartLocal, effectiveEndLocal);
    final totalSpanDays = rawSpanDays <= 0 ? 1 : rawSpanDays;
    final activeDaysCount = periodActiveDays.length;
    final dailyAvgMs = (plays == 0 && totalActiveMs == 0)
        ? 0
        : (totalActiveMs / totalSpanDays).round();
    final dailyAvgPlays = plays == 0 ? 0.0 : plays / totalSpanDays;

    DateTime? peakDayDate;
    var peakDayMs = 0;
    for (final entry in dayMs.entries) {
      if (entry.value > peakDayMs) {
        peakDayMs = entry.value;
        peakDayDate = entry.key;
      }
    }

    // Previous period comparison (`§1.4`) + FULL prior history artist
    // classification (`NEW` vs `RETURNING` vs rank movement — `§2`).
    PeriodComparison? comparison;
    var hasSufficientPrev = false;
    var hasSufficientPriorBaseline = false;
    final hasAnyPriorHistory =
        timeframe != AnalyticsTimeframe.allTime &&
        effFromMs != null &&
        earliestHistoryEventMs != null &&
        earliestHistoryEventMs < effFromMs;
    final prevArtistRanksByTime = <String, int>{};
    final prevArtistRanksByPlays = <String, int>{};
    final prevArtistKeySet = <String>{};

    if (timeframe != AnalyticsTimeframe.allTime &&
        ranges.prevFromLocal != null &&
        ranges.prevToLocal != null &&
        ranges.prevFromMs != null &&
        ranges.prevToMs != null) {
      var prevMs = 0;
      var prevPlays = 0;
      var prevOfflineMs = 0;
      var prevNightMs = 0;
      final prevVideos = <String>{};
      final prevArtistMsMap = <String, int>{};
      final prevArtistPlaysMap = <String, int>{};

      for (final item in previousAttributed) {
        final ev = item.event;
        final attr = item.attr;
        final ms = attr.activeMs;
        prevMs += ms;
        if (attr.startedInWindow) prevPlays++;
        if (ev.session.offline) prevOfflineMs += ms;
        prevVideos.add(ev.session.videoId);
        for (final c in resolver.resolveEvent(ev)) {
          prevArtistKeySet.add(c.key);
          prevArtistMsMap[c.key] = (prevArtistMsMap[c.key] ?? 0) + ms;
          if (attr.startedInWindow) {
            prevArtistPlaysMap[c.key] = (prevArtistPlaysMap[c.key] ?? 0) + 1;
          }
        }
        for (final entry in attr.hourSlices.entries) {
          final h = entry.key.hour;
          if (h >= 22 || h < 6) prevNightMs += entry.value;
        }
      }

      final prevSpanDays = math.max(
        1,
        diffLocalDays(
          localDayStart(ranges.prevFromLocal!),
          localDayStart(ranges.prevToLocal!),
        ),
      );
      final prevSpanMs = math.max(1, ranges.prevToMs! - ranges.prevFromMs!);
      final double prevCoverageRatio;
      if (earliestHistoryEventMs == null ||
          earliestHistoryEventMs >= ranges.prevToMs!) {
        prevCoverageRatio = 0.0;
      } else {
        final coveredStartMs = math.max(
          earliestHistoryEventMs,
          ranges.prevFromMs!,
        );
        final coveredMs = math.max(0, ranges.prevToMs! - coveredStartMs);
        prevCoverageRatio = (coveredMs / prevSpanMs).clamp(0.0, 1.0);
      }

      // Distinguish genuine prior app usage (even across quiet/vacation days)
      // from newly-installed periods or single stray micro-plays (`§2`).
      final int minBaselinePlays;
      final int minBaselineMs;
      if (timeframe == AnalyticsTimeframe.today || prevSpanDays <= 1) {
        minBaselinePlays = 1;
        minBaselineMs = 30000;
      } else if (prevSpanDays <= 14) {
        minBaselinePlays = 1;
        minBaselineMs = 60000;
      } else if (prevSpanDays <= 45) {
        minBaselinePlays = 3;
        minBaselineMs = 180000;
      } else {
        minBaselinePlays = 5;
        minBaselineMs = 300000;
      }

      hasSufficientPriorBaseline =
          hasAnyPriorHistory &&
          prevCoverageRatio >= 0.50 &&
          priorHistoryPlays >= minBaselinePlays &&
          priorHistoryMs >= minBaselineMs;

      hasSufficientPrev =
          hasSufficientPriorBaseline &&
          prevPlays >= minBaselinePlays &&
          prevMs >= minBaselineMs;
      if (hasSufficientPrev) {
        final prevByTime = prevArtistKeySet.toList()
          ..sort((a, b) {
            final c = (prevArtistMsMap[b] ?? 0).compareTo(
              prevArtistMsMap[a] ?? 0,
            );
            if (c != 0) return c;
            final p = (prevArtistPlaysMap[b] ?? 0).compareTo(
              prevArtistPlaysMap[a] ?? 0,
            );
            if (p != 0) return p;
            return a.compareTo(b);
          });
        for (var i = 0; i < prevByTime.length; i++) {
          prevArtistRanksByTime[prevByTime[i]] = i;
        }

        final prevByPlays = prevArtistKeySet.toList()
          ..sort((a, b) {
            final p = (prevArtistPlaysMap[b] ?? 0).compareTo(
              prevArtistPlaysMap[a] ?? 0,
            );
            if (p != 0) return p;
            final c = (prevArtistMsMap[b] ?? 0).compareTo(
              prevArtistMsMap[a] ?? 0,
            );
            if (c != 0) return c;
            return a.compareTo(b);
          });
        for (var i = 0; i < prevByPlays.length; i++) {
          prevArtistRanksByPlays[prevByPlays[i]] = i;
        }
      }

      final prevDailyAvgMs = prevPlays == 0
          ? 0
          : (prevMs / prevSpanDays).round();

      comparison = PeriodComparison(
        previousFrom: timeZone.localWallToUtc(ranges.prevFromLocal!),
        previousTo: timeZone.localWallToUtc(ranges.prevToLocal!),
        previousListening: Duration(milliseconds: prevMs),
        previousPlays: prevPlays,
        previousUniqueArtists: prevArtistKeySet.length,
        previousUniqueTracks: prevVideos.length,
        previousDailyAverage: Duration(milliseconds: prevDailyAvgMs),
        listeningDeltaPercent: hasSufficientPrev
            ? _percentDelta(totalActiveMs, prevMs, minBase: 10000)
            : null,
        playsDeltaPercent: hasSufficientPrev
            ? _percentDelta(plays, prevPlays, minBase: 1)
            : null,
        uniqueArtistsDelta: hasSufficientPrev
            ? uniqueArtistKeys.length - prevArtistKeySet.length
            : null,
        uniqueArtistsDeltaPercent: hasSufficientPrev
            ? _percentDelta(
                uniqueArtistKeys.length,
                prevArtistKeySet.length,
                minBase: 1,
              )
            : null,
        uniqueTracksDelta: hasSufficientPrev
            ? uniqueVideoIds.length - prevVideos.length
            : null,
        uniqueTracksDeltaPercent: hasSufficientPrev
            ? _percentDelta(
                uniqueVideoIds.length,
                prevVideos.length,
                minBase: 1,
              )
            : null,
        dailyAverageDeltaPercent: hasSufficientPrev
            ? _percentDelta(dailyAvgMs, prevDailyAvgMs, minBase: 1000)
            : null,
        previousNightRatio: prevMs > 0 ? prevNightMs / prevMs : 0.0,
        previousOfflineMs: prevOfflineMs,
      );
    }

    // Build ALL Top Tracks (`§3` — no artificial 200 cap unless topLimit set!)
    final topTrackList = trackAcc.values.toList()
      ..sort((a, b) {
        final cmp = b.totalMs.compareTo(a.totalMs);
        if (cmp != 0) return cmp;
        final pCmp = b.plays.compareTo(a.plays);
        if (pCmp != 0) return pCmp;
        return a.videoId.compareTo(b.videoId);
      });
    final trackSlice = topLimit != null
        ? topTrackList.take(topLimit)
        : topTrackList;
    final topTracks = trackSlice
        .map(
          (a) => TopTrack(
            videoId: a.videoId,
            title: a.title.isNotEmpty ? a.title : a.videoId,
            artistLabel: a.artistLabel.isNotEmpty
                ? a.artistLabel
                : 'Unknown artist',
            activeListening: Duration(milliseconds: a.totalMs),
            plays: a.plays,
            artistId: a.artistId,
            albumId: a.albumId,
            albumName: a.albumName,
            thumbnailUrl: a.thumbnailUrl,
            firstPlayedMs: a.firstPlayedMs,
            lastPlayedMs: a.lastPlayedMs,
            shareRatio: totalActiveMs > 0
                ? (a.totalMs / totalActiveMs).clamp(0.0, 1.0)
                : 0.0,
            trackDurationMs: a.trackDurationMs,
          ),
        )
        .toList(growable: false);

    // Build ALL Top Artists with independent Time & Plays rank deltas (`§2`, `§3`, `§14`)
    final topArtistList = artistAcc.values.toList()
      ..sort((a, b) {
        final cmp = b.totalMs.compareTo(a.totalMs);
        if (cmp != 0) return cmp;
        final pCmp = b.plays.compareTo(a.plays);
        if (pCmp != 0) return pCmp;
        return a.key.compareTo(b.key);
      });
    final currentArtistsByPlays = artistAcc.values.toList()
      ..sort((a, b) {
        final pCmp = b.plays.compareTo(a.plays);
        if (pCmp != 0) return pCmp;
        final cmp = b.totalMs.compareTo(a.totalMs);
        if (cmp != 0) return cmp;
        return a.key.compareTo(b.key);
      });
    final currentPlaysRankMap = <String, int>{
      for (var i = 0; i < currentArtistsByPlays.length; i++)
        currentArtistsByPlays[i].key: i,
    };

    final artistLimit = topLimit ?? topArtistList.length;
    final topArtists = <TopArtist>[];
    for (var i = 0; i < topArtistList.length && i < artistLimit; i++) {
      final a = topArtistList[i];
      final playedInPrevWindow = prevArtistKeySet.contains(a.key);
      final inOlderHistory = priorArtistKeys.contains(a.key);

      ArtistPeriodStatus periodStatus = ArtistPeriodStatus.none;
      int? rankDeltaTime;
      int? rankDeltaPlays;

      if (hasSufficientPriorBaseline && !_isUnknownLabel(a.name)) {
        if (playedInPrevWindow) {
          if (hasSufficientPrev) {
            final prevTimeRank = prevArtistRanksByTime[a.key];
            final prevPlaysRank = prevArtistRanksByPlays[a.key];
            final curPlaysRank = currentPlaysRankMap[a.key] ?? i;
            final rawTimeDelta = prevTimeRank != null
                ? (prevTimeRank - i)
                : null;
            final rawPlaysDelta = prevPlaysRank != null
                ? (prevPlaysRank - curPlaysRank)
                : null;
            rankDeltaTime = (rawTimeDelta != null && rawTimeDelta != 0)
                ? rawTimeDelta
                : null;
            rankDeltaPlays = (rawPlaysDelta != null && rawPlaysDelta != 0)
                ? rawPlaysDelta
                : null;
          }
        } else if (!inOlderHistory) {
          // First time EVER listened across the user's entire recorded history!
          periodStatus = ArtistPeriodStatus.newArtist;
        } else {
          // Absent in the immediately previous equivalent period, but present
          // in older recorded history before that -> RETURNING!
          periodStatus = ArtistPeriodStatus.returning;
        }
      }

      final topSong = a.topTrack();
      topArtists.add(
        TopArtist(
          artistName: a.name,
          activeListening: Duration(milliseconds: a.totalMs),
          plays: a.plays,
          uniqueTracks: a.trackMs.length,
          artistKey: a.key,
          artistId: a.artistId,
          topTrackVideoId: topSong?.videoId,
          topTrackTitle: topSong?.title,
          shareRatio: totalActiveMs > 0
              ? (a.totalMs / totalActiveMs).clamp(0.0, 1.0)
              : 0.0,
          rankDelta: rankDeltaTime,
          rankDeltaPlays: rankDeltaPlays,
          periodStatus: periodStatus,
          firstPlayedMs: a.firstPlayedMs,
          lastPlayedMs: a.lastPlayedMs,
          thumbnailUrl: a.thumbnailUrl,
        ),
      );
    }

    // Build ALL Top Albums (`§3` — no artificial cap unless topLimit set)
    final topAlbumList = albumAcc.values.toList()
      ..sort((a, b) {
        final cmp = b.totalMs.compareTo(a.totalMs);
        if (cmp != 0) return cmp;
        final pCmp = b.plays.compareTo(a.plays);
        if (pCmp != 0) return pCmp;
        return a.key.compareTo(b.key);
      });
    final albumSlice = topLimit != null
        ? topAlbumList.take(topLimit)
        : topAlbumList;
    final topAlbums = albumSlice
        .map(
          (a) => TopAlbum(
            albumKey: a.key,
            albumId: a.albumId,
            albumName: a.albumName,
            artistName: a.artistName,
            artistId: a.artistId,
            thumbnailUrl: a.thumbnailUrl,
            activeListening: Duration(milliseconds: a.totalMs),
            plays: a.plays,
            uniqueTracksPlayed: a.videoIds.length,
            sampleVideoIds: List<String>.unmodifiable(a.videoIds.take(12)),
            firstPlayedMs: a.firstPlayedMs,
            lastPlayedMs: a.lastPlayedMs,
          ),
        )
        .toList(growable: false);

    // Legacy descending non-zero daily buckets for backwards-compatible callers
    final activeDays =
        dayMs.entries
            .where((e) => e.value > 0 || (dayPlays[e.key] ?? 0) > 0)
            .map((e) => e.key)
            .toList()
          ..sort((a, b) => b.compareTo(a));
    final legacyDailyBuckets = [
      for (final dk in activeDays)
        DailyListeningBucket(
          dayStartUtc: timeZone.localWallToUtc(dk),
          dayEndUtc: timeZone.localWallToUtc(addLocalDays(dk, 1)),
          dayKey: formatDayKey(dk),
          activeListening: Duration(milliseconds: dayMs[dk] ?? 0),
          sessions: dayPlays[dk] ?? 0,
          uniqueTracks: dayTracks[dk]?.length ?? 0,
          uniqueArtists: dayArtists[dk]?.length ?? 0,
        ),
    ];

    // Build Activity Buckets with automatic granularity (exact local -> UTC!)
    final granularity = chooseGranularity(
      timeframe: timeframe,
      effectiveStartLocal: effectiveStartLocal,
      effectiveEndLocal: effectiveEndLocal,
    );
    final activityBuckets = _buildActivityBuckets(
      granularity: granularity,
      timeframe: timeframe,
      startLocal: effectiveStartLocal,
      endLocal: effectiveEndLocal,
      todayLocal: todayLocal,
      dayMs: dayMs,
      dayPlays: dayPlays,
      dayTracks: dayTracks,
      dayArtists: dayArtists,
      dayArtistMs: dayArtistMs,
      dayAlbumMs: dayAlbumMs,
      hourlyMs: hourlyMs,
      hourlyPlays: hourlyPlays,
      hourlyTracks: hourlyTracks,
      hourlyArtists: hourlyArtists,
      hourlyArtistMs: hourlyArtistMs,
      timeZone: timeZone,
    );

    // Build 24 Hourly buckets
    final hasAnyHourly =
        hourlyMs.any((m) => m > 0) || hourlyPlays.any((p) => p > 0);
    final hourlyBuckets = hasAnyHourly
        ? List<DailyListeningBucket>.generate(
            24,
            (h) => DailyListeningBucket(
              dayKey: '${h.toString().padLeft(2, '0')}:00',
              dayStartUtc: DateTime.utc(1970, 1, 1, h),
              activeListening: Duration(milliseconds: hourlyMs[h]),
              sessions: hourlyPlays[h],
              uniqueTracks: hourlyTracks[h].length,
              uniqueArtists: hourlyArtists[h].length,
            ),
            growable: false,
          )
        : const <DailyListeningBucket>[];

    // Build 7x24 Heatmap + Busiest Weekday / Hour
    var maxHeatMs = 0;
    final weekdayTotals = List<int>.filled(7, 0);
    for (var idx = 0; idx < 168; idx++) {
      if (heatMs[idx] > maxHeatMs) maxHeatMs = heatMs[idx];
      weekdayTotals[idx ~/ 24] += heatMs[idx];
    }
    int? busiestWeekday;
    var bestWdMs = 0;
    for (var wd = 0; wd < 7; wd++) {
      if (weekdayTotals[wd] > bestWdMs) {
        bestWdMs = weekdayTotals[wd];
        busiestWeekday = wd + 1;
      }
    }
    int? busiestHour;
    var bestHrMs = 0;
    for (var h = 0; h < 24; h++) {
      if (hourlyMs[h] > bestHrMs) {
        bestHrMs = hourlyMs[h];
        busiestHour = h;
      }
    }

    final heatmapCells = List<HeatmapCell>.generate(168, (idx) {
      final weekday = (idx ~/ 24) + 1;
      final hour = idx % 24;
      final ms = heatMs[idx];
      String? topArtist;
      var topA = 0;
      for (final e in heatArtistMs[idx].entries) {
        if (e.value > topA) {
          topA = e.value;
          topArtist = e.key;
        }
      }
      return HeatmapCell(
        weekday: weekday,
        hour: hour,
        activeListening: Duration(milliseconds: ms),
        plays: heatPlays[idx],
        uniqueTracks: heatTracks[idx].length,
        topArtistName: topArtist,
        intensity: maxHeatMs > 0 ? (ms / maxHeatMs).clamp(0.0, 1.0) : 0.0,
      );
    }, growable: false);

    // Time-of-Day 4 slices (`§8.3`, `§9` Largest Remainder -> exact 100%)
    final blockMs = <TimeOfDayBlock, int>{
      for (final b in TimeOfDayBlock.values) b: 0,
    };
    final blockPlays = <TimeOfDayBlock, int>{
      for (final b in TimeOfDayBlock.values) b: 0,
    };
    for (var h = 0; h < 24; h++) {
      final block = timeOfDayForHour(h);
      blockMs[block] = blockMs[block]! + hourlyMs[h];
      blockPlays[block] = blockPlays[block]! + hourlyPlays[h];
    }
    final todValues = [for (final b in TimeOfDayBlock.values) blockMs[b]!];
    final todSum = todValues.fold<int>(0, (a, b) => a + b);
    final todPercents = distributePercentagesLargestRemainder(todValues);
    final timeOfDaySlices = [
      for (var i = 0; i < TimeOfDayBlock.values.length; i++)
        TimeOfDaySlice(
          block: TimeOfDayBlock.values[i],
          activeListening: Duration(milliseconds: todValues[i]),
          ratio: todSum > 0 ? (todValues[i] / todSum).clamp(0.0, 1.0) : 0.0,
          plays: blockPlays[TimeOfDayBlock.values[i]]!,
          displayPercent: todPercents[i],
        ),
    ];

    final weekendMs = weekdayTotals[5] + weekdayTotals[6];
    final listenerType = _classifyListenerType(
      slices: timeOfDaySlices,
      totalMs: todSum,
      weekendMs: weekendMs,
    );

    // Streaks (`§2.3`)
    final allActiveDaysSet = <DateTime>{
      for (final e in allHistoryDayMs.entries)
        if (e.value > 0) e.key,
    };
    final streakStats = _computeStreaks(
      allActiveDays: allActiveDaysSet,
      periodActiveDays: periodActiveDays,
      todayLocal: todayLocal,
    );

    // Insights (`§3`, `§13`)
    final currentEventsOnly = [
      for (final item in currentAttributed)
        if (item.attr.startedInWindow) item.event,
    ];
    final nightRatio = todSum > 0
        ? (blockMs[TimeOfDayBlock.night]! / todSum)
        : 0.0;
    final insights = _buildInsights(
      timeframe: timeframe,
      resolver: resolver,
      metaResolver: metaResolver,
      currentEvents: currentEventsOnly,
      topArtists: topArtists,
      artistAcc: artistAcc,
      hourlyMs: hourlyMs,
      hourlyPlays: hourlyPlays,
      totalActiveMs: totalActiveMs,
      peakDayDate: peakDayDate,
      peakDayMs: peakDayMs,
      effFromMs: effFromMs,
      priorVideoIds: priorVideoIds,
      priorArtistKeys: priorArtistKeys,
      lastPlayedBeforeRangeByVideo: lastPlayedBeforeRangeByVideo,
      comparison: hasSufficientPrev ? comparison : null,
      nightRatio: nightRatio,
      offlineMs: offlineMs,
    );

    // Memories: On This Day (`§9.1`), Forgotten Tracks (`§9.2`), Calendar (`§9.3`)
    final memories = _buildOnThisDayMemories(
      resolver: resolver,
      metaResolver: metaResolver,
      allHistoryByDayKey: allHistoryByDayKey,
      todayLocal: todayLocal,
    );
    final forgotten = _buildForgottenTracks(
      allHistoryEvents: allHistoryEvents,
      metaResolver: metaResolver,
      nowLocal: nowLocal,
      timeZone: timeZone,
    );
    final maxCalMs = allHistoryDayMs.values.isEmpty
        ? 0
        : allHistoryDayMs.values.reduce(math.max);
    final calendarActivity = <String, CalendarDayActivity>{
      for (final entry in allHistoryDayMs.entries)
        if (entry.value > 0 || (allHistoryDayPlays[entry.key] ?? 0) > 0)
          formatDayKey(entry.key): CalendarDayActivity(
            dayKey: formatDayKey(entry.key),
            dateLocal: entry.key,
            activeListening: Duration(milliseconds: entry.value),
            plays: allHistoryDayPlays[entry.key] ?? 0,
            intensity: maxCalMs > 0
                ? (entry.value / maxCalMs).clamp(0.0, 1.0)
                : 0.0,
          ),
    };

    // Sources & recent sessions
    final sources = [
      for (final e in sourceMs.entries)
        SourceBreakdown(
          source: e.key,
          activeListening: Duration(milliseconds: e.value),
          plays: sourcePlays[e.key] ?? 0,
        ),
    ]..sort((a, b) => b.activeListening.compareTo(a.activeListening));

    // Match the DAO's pagination order even for simultaneous plays.
    final recentSorted = List<EnrichedPlayEvent>.of(currentEventsOnly)
      ..sort((a, b) {
        final time = b.session.startedAtMs.compareTo(a.session.startedAtMs);
        if (time != 0) return time;
        final created = b.session.createdAtMs.compareTo(a.session.createdAtMs);
        return created != 0 ? created : b.session.id.compareTo(a.session.id);
      });

    // Prefer engine-computed clamped accountDurations when available so
    // per-account breakdown sums match totalActiveMs exactly (`§1`).
    final resolvedAccountDurations = computedAccountMs.isNotEmpty
        ? <(String, String), Duration>{
            for (final e in computedAccountMs.entries)
              e.key: Duration(milliseconds: e.value),
          }
        : accountDurations;

    return AnalyticsSummary(
      from: timeZone.localWallToUtc(ranges.fromLocal),
      to: timeZone.localWallToUtc(ranges.toLocal),
      timeframe: timeframe,
      activeListening: Duration(milliseconds: totalActiveMs),
      plays: plays,
      completedCount: completedCount,
      skips: skippedCount,
      abandonedCount: abandonedCount,
      replacedCount: replacedCount,
      interruptedCount: interruptedCount,
      errorCount: errorCount,
      inProgressCount: inProgressCount,
      completionRate: completionRate,
      uniqueTracksCount: uniqueVideoIds.length,
      uniqueArtistsCount: (plays == 0 && totalActiveMs == 0)
          ? 0
          : uniqueArtistKeys.length,
      currentStreakDays: streakStats.currentStreak,
      currentStreakStartDate: streakStats.currentStart,
      longestStreakDays: streakStats.longestAllTime,
      periodLongestStreakDays: streakStats.longestInPeriod,
      isNewStreakRecord: streakStats.isNewRecord,
      dailyAverageListening: Duration(milliseconds: dailyAvgMs),
      dailyAveragePlays: dailyAvgPlays,
      activeDaysCount: activeDaysCount,
      totalSpanDays: totalSpanDays,
      peakDayDate: peakDayDate,
      peakDayListening: Duration(milliseconds: peakDayMs),
      offlinePlays: offlinePlays,
      localPlays: localPlays,
      playsBySource: Map<AnalyticsSource, int>.unmodifiable(sourcePlays),
      topTracks: List<TopTrack>.unmodifiable(topTracks),
      topArtists: List<TopArtist>.unmodifiable(topArtists),
      topAlbums: List<TopAlbum>.unmodifiable(topAlbums),
      sources: List<SourceBreakdown>.unmodifiable(sources),
      dailyBuckets: List<DailyListeningBucket>.unmodifiable(legacyDailyBuckets),
      activityBuckets: List<DailyListeningBucket>.unmodifiable(activityBuckets),
      activityGranularity: granularity,
      hourlyBuckets: List<DailyListeningBucket>.unmodifiable(hourlyBuckets),
      heatmapCells: List<HeatmapCell>.unmodifiable(heatmapCells),
      busiestWeekday: busiestWeekday,
      busiestHour: busiestHour,
      timeOfDaySlices: List<TimeOfDaySlice>.unmodifiable(timeOfDaySlices),
      listenerType: listenerType,
      comparison: comparison,
      insights: List<ListeningInsight>.unmodifiable(insights),
      memoriesOnThisDay: List<MemoryOnThisDay>.unmodifiable(memories),
      forgottenTracks: List<ForgottenTrack>.unmodifiable(forgotten),
      calendarActivity: Map<String, CalendarDayActivity>.unmodifiable(
        calendarActivity,
      ),
      accountDurations: Map<(String, String), Duration>.unmodifiable(
        resolvedAccountDurations,
      ),
      recentSessions: List<ListeningSessionRecord>.unmodifiable(
        recentSorted
            .take(recentLimit)
            .map((e) => metaResolver.resolveSession(e.session)),
      ),
    );
  }

  static TimeOfDayBlock timeOfDayForHour(int hour) {
    if (hour >= 6 && hour < 12) return TimeOfDayBlock.morning;
    if (hour >= 12 && hour < 17) return TimeOfDayBlock.afternoon;
    if (hour >= 17 && hour < 22) return TimeOfDayBlock.evening;
    return TimeOfDayBlock.night;
  }

  static ListenerType _classifyListenerType({
    required List<TimeOfDaySlice> slices,
    required int totalMs,
    required int weekendMs,
  }) {
    if (totalMs <= 0 || slices.isEmpty) return ListenerType.balanced;
    final weekendRatio = weekendMs / totalMs;
    if (weekendRatio >= 0.48) return ListenerType.weekend;

    final sorted = List<TimeOfDaySlice>.of(slices)
      ..sort((a, b) => b.ratio.compareTo(a.ratio));
    final top = sorted.first;
    final second = sorted.length > 1 ? sorted[1] : null;
    if (top.ratio < 0.33 ||
        (second != null && (top.ratio - second.ratio) < 0.05)) {
      final activeBlocks = slices.where((s) => s.ratio >= 0.18).length;
      return activeBlocks >= 3 ? ListenerType.allDay : ListenerType.balanced;
    }
    return switch (top.block) {
      TimeOfDayBlock.morning => ListenerType.morning,
      TimeOfDayBlock.afternoon => ListenerType.afternoon,
      TimeOfDayBlock.evening => ListenerType.evening,
      TimeOfDayBlock.night => ListenerType.night,
    };
  }

  static ({
    int currentStreak,
    DateTime? currentStart,
    int longestAllTime,
    int longestInPeriod,
    bool isNewRecord,
  })
  _computeStreaks({
    required Set<DateTime> allActiveDays,
    required Set<DateTime> periodActiveDays,
    required DateTime todayLocal,
  }) {
    int longestOf(Set<DateTime> days) {
      if (days.isEmpty) return 0;
      final sorted = days.toList()..sort();
      var best = 1;
      var run = 1;
      for (var i = 1; i < sorted.length; i++) {
        final diff = diffLocalDays(sorted[i - 1], sorted[i]);
        if (diff == 1) {
          run++;
          if (run > best) best = run;
        } else if (diff > 1) {
          run = 1;
        }
      }
      return best;
    }

    final longestAllTime = longestOf(allActiveDays);
    final longestInPeriod = longestOf(periodActiveDays);

    var cursor = allActiveDays.contains(todayLocal)
        ? todayLocal
        : addLocalDays(todayLocal, -1);
    if (!allActiveDays.contains(cursor)) {
      return (
        currentStreak: 0,
        currentStart: null,
        longestAllTime: longestAllTime,
        longestInPeriod: longestInPeriod,
        isNewRecord: false,
      );
    }

    var streak = 0;
    DateTime? start;
    while (allActiveDays.contains(cursor)) {
      streak++;
      start = cursor;
      cursor = addLocalDays(cursor, -1);
    }

    return (
      currentStreak: streak,
      currentStart: start,
      longestAllTime: longestAllTime,
      longestInPeriod: longestInPeriod,
      isNewRecord: streak >= 2 && streak >= longestAllTime,
    );
  }

  static List<DailyListeningBucket> _buildActivityBuckets({
    required ActivityGranularity granularity,
    required AnalyticsTimeframe timeframe,
    required DateTime startLocal,
    required DateTime endLocal,
    required DateTime todayLocal,
    required Map<DateTime, int> dayMs,
    required Map<DateTime, int> dayPlays,
    required Map<DateTime, Set<String>> dayTracks,
    required Map<DateTime, Set<String>> dayArtists,
    required Map<DateTime, Map<String, int>> dayArtistMs,
    required Map<DateTime, Map<String, int>> dayAlbumMs,
    required List<int> hourlyMs,
    required List<int> hourlyPlays,
    required List<Set<String>> hourlyTracks,
    required List<Set<String>> hourlyArtists,
    required List<Map<String, int>> hourlyArtistMs,
    required AnalyticsTimeZone timeZone,
  }) {
    String? pickTop(Map<String, int>? counts) {
      if (counts == null || counts.isEmpty) return null;
      String? best;
      var bestVal = 0;
      for (final e in counts.entries) {
        if (e.value > bestVal) {
          bestVal = e.value;
          best = e.key;
        }
      }
      return best;
    }

    final rangeStartDay = localDayStart(startLocal);
    final rangeEndDay = localDayStart(endLocal);
    if (!rangeStartDay.isBefore(rangeEndDay) &&
        granularity != ActivityGranularity.hourly) {
      return const [];
    }

    if (granularity == ActivityGranularity.hourly) {
      final day = rangeStartDay;
      return List<DailyListeningBucket>.generate(24, (h) {
        final bStart = DateTime(day.year, day.month, day.day, h);
        final bEnd = h == 23
            ? addLocalDays(day, 1)
            : DateTime(day.year, day.month, day.day, h + 1);
        return DailyListeningBucket(
          dayKey: '${h.toString().padLeft(2, '0')}:00',
          dayStartUtc: timeZone.localWallToUtc(bStart),
          dayEndUtc: timeZone.localWallToUtc(bEnd),
          activeListening: Duration(milliseconds: hourlyMs[h]),
          sessions: hourlyPlays[h],
          uniqueTracks: hourlyTracks[h].length,
          uniqueArtists: hourlyArtists[h].length,
          topArtistName: pickTop(hourlyArtistMs[h]),
        );
      }, growable: false);
    }

    // Build all clamped [bStart, bEnd) calendar windows strictly inside
    // [rangeStartDay, rangeEndDay) (`§1` clamping + `§4` unlimited span!).
    final spans = <({String key, DateTime start, DateTime end})>[];

    void addClampedSpan(String key, DateTime rawStart, DateTime rawEnd) {
      final clampedStart = rawStart.isBefore(rangeStartDay)
          ? rangeStartDay
          : rawStart;
      final clampedEnd = rawEnd.isAfter(rangeEndDay) ? rangeEndDay : rawEnd;
      if (!clampedStart.isBefore(clampedEnd)) return;
      spans.add((key: key, start: clampedStart, end: clampedEnd));
    }

    switch (granularity) {
      case ActivityGranularity.hourly:
        break;
      case ActivityGranularity.daily:
        var firstDay = rangeStartDay;
        if (timeframe == AnalyticsTimeframe.allTime &&
            diffLocalDays(firstDay, rangeEndDay) < 14) {
          firstDay = addLocalDays(todayLocal, -13);
        }
        var cursor = firstDay;
        while (cursor.isBefore(rangeEndDay)) {
          final next = addLocalDays(cursor, 1);
          spans.add((key: formatDayKey(cursor), start: cursor, end: next));
          cursor = next;
        }
      case ActivityGranularity.weekly:
        // Align Monday calendar weeks, then strictly clamp first & last week to
        // [rangeStartDay, rangeEndDay) (`§1`).
        var cursor = addLocalDays(rangeStartDay, -(rangeStartDay.weekday - 1));
        while (cursor.isBefore(rangeEndDay)) {
          final next = addLocalDays(cursor, 7);
          final clampedStart = cursor.isBefore(rangeStartDay)
              ? rangeStartDay
              : cursor;
          addClampedSpan(formatDayKey(clampedStart), cursor, next);
          cursor = next;
        }
      case ActivityGranularity.monthly:
        var year = rangeStartDay.year;
        var month = rangeStartDay.month;
        final lastInclusive = addLocalDays(rangeEndDay, -1);
        final endYear = lastInclusive.year;
        final endMonth = lastInclusive.month;
        while (year < endYear || (year == endYear && month <= endMonth)) {
          final mStart = DateTime(year, month, 1);
          final nextYear = month == 12 ? year + 1 : year;
          final nextMonth = month == 12 ? 1 : month + 1;
          final mEnd = DateTime(nextYear, nextMonth, 1);
          addClampedSpan(
            '$year-${month.toString().padLeft(2, '0')}',
            mStart,
            mEnd,
          );
          year = nextYear;
          month = nextMonth;
        }
      case ActivityGranularity.quarterly:
        var year = rangeStartDay.year;
        var qStartMonth = ((rangeStartDay.month - 1) ~/ 3) * 3 + 1;
        final lastInclusive = addLocalDays(rangeEndDay, -1);
        while (year < lastInclusive.year ||
            (year == lastInclusive.year &&
                qStartMonth <= lastInclusive.month)) {
          final qStart = DateTime(year, qStartMonth, 1);
          final quarter = ((qStartMonth - 1) ~/ 3) + 1;
          final nextMonthRaw = qStartMonth + 3;
          final nextYear = nextMonthRaw > 12 ? year + 1 : year;
          final nextMonth = nextMonthRaw > 12
              ? nextMonthRaw - 12
              : nextMonthRaw;
          final qEnd = DateTime(nextYear, nextMonth, 1);
          addClampedSpan('$year-Q$quarter', qStart, qEnd);
          year = nextYear;
          qStartMonth = nextMonth;
        }
      case ActivityGranularity.semiannual:
        var year = rangeStartDay.year;
        var hStartMonth = rangeStartDay.month <= 6 ? 1 : 7;
        final lastInclusive = addLocalDays(rangeEndDay, -1);
        while (year < lastInclusive.year ||
            (year == lastInclusive.year &&
                hStartMonth <= lastInclusive.month)) {
          final hStart = DateTime(year, hStartMonth, 1);
          final half = hStartMonth == 1 ? 1 : 2;
          final nextYear = hStartMonth == 7 ? year + 1 : year;
          final nextMonth = hStartMonth == 7 ? 1 : 7;
          final hEnd = DateTime(nextYear, nextMonth, 1);
          addClampedSpan('$year-H$half', hStart, hEnd);
          year = nextYear;
          hStartMonth = nextMonth;
        }
      case ActivityGranularity.yearly:
        final lastInclusive = addLocalDays(rangeEndDay, -1);
        for (
          var year = rangeStartDay.year;
          year <= lastInclusive.year;
          year++
        ) {
          final yStart = DateTime(year, 1, 1);
          final yEnd = DateTime(year + 1, 1, 1);
          addClampedSpan('$year', yStart, yEnd);
        }
    }

    if (spans.isEmpty) return const [];

    // Aggregate active days into spans in O(activeDays * log(buckets)) instead
    // of iterating empty days across 25+ year histories (`§4` performance).
    final bMs = List<int>.filled(spans.length, 0);
    final bPlays = List<int>.filled(spans.length, 0);
    final bTracks = List.generate(spans.length, (_) => <String>{});
    final bArtists = List.generate(spans.length, (_) => <String>{});
    final bArtistMs = List.generate(spans.length, (_) => <String, int>{});
    final bAlbumMs = List.generate(spans.length, (_) => <String, int>{});

    int findSpanIndex(DateTime day) {
      var lo = 0;
      var hi = spans.length - 1;
      while (lo <= hi) {
        final mid = (lo + hi) >> 1;
        final s = spans[mid];
        if (day.isBefore(s.start)) {
          hi = mid - 1;
        } else if (!day.isBefore(s.end)) {
          lo = mid + 1;
        } else {
          return mid;
        }
      }
      return -1;
    }

    final activeDays = <DateTime>{
      ...dayMs.keys,
      ...dayPlays.keys,
      ...dayTracks.keys,
      ...dayArtists.keys,
    };
    for (final day in activeDays) {
      if (day.isBefore(rangeStartDay) || !day.isBefore(rangeEndDay)) continue;
      final idx = findSpanIndex(day);
      if (idx < 0) continue;
      bMs[idx] += dayMs[day] ?? 0;
      bPlays[idx] += dayPlays[day] ?? 0;
      if (dayTracks[day] != null) bTracks[idx].addAll(dayTracks[day]!);
      if (dayArtists[day] != null) bArtists[idx].addAll(dayArtists[day]!);
      dayArtistMs[day]?.forEach(
        (k, v) => bArtistMs[idx][k] = (bArtistMs[idx][k] ?? 0) + v,
      );
      dayAlbumMs[day]?.forEach(
        (k, v) => bAlbumMs[idx][k] = (bAlbumMs[idx][k] ?? 0) + v,
      );
    }

    return List<DailyListeningBucket>.generate(spans.length, (i) {
      final s = spans[i];
      return DailyListeningBucket(
        dayKey: s.key,
        dayStartUtc: timeZone.localWallToUtc(s.start),
        dayEndUtc: timeZone.localWallToUtc(s.end),
        activeListening: Duration(milliseconds: bMs[i]),
        sessions: bPlays[i],
        uniqueTracks: bTracks[i].length,
        uniqueArtists: bArtists[i].length,
        topArtistName: pickTop(bArtistMs[i]),
        topAlbumName: pickTop(bAlbumMs[i]),
      );
    }, growable: false);
  }

  /// Computes the longest genuine consecutive repeat run from an unfiltered
  /// chronological session stream (`§13`).
  ///
  /// Rules:
  /// - Failed playback errors (`PlayEventOutcome.error`) and accidental micro-
  ///   taps (`activeMs < 5000` when not completed) are ignored.
  /// - ANY real listen (`activeMs >= 5000 || completed`) of a DIFFERENT track
  ///   breaks the active run immediately (even if `< 20s`!).
  /// - A play increments the run only when it is a meaningful listen
  ///   (`activeMs >= 20000 || completed`) AND the silence gap since the previous
  ///   play ended is `<= 15 minutes` (long pauses never glue separate sessions).
  static ({int runLength, EnrichedPlayEvent? sampleEvent})
  computeLongestConsecutiveRepeat(
    List<EnrichedPlayEvent> chronologicalEvents, {
    String? filterVideoId,
    Duration maxGap = const Duration(minutes: 15),
  }) {
    var bestLen = 0;
    EnrichedPlayEvent? bestEvent;
    var curLen = 0;
    String? curVideo;
    int? curLastEndMs;
    final maxGapMs = maxGap.inMilliseconds;

    for (final ev in chronologicalEvents) {
      final s = ev.session;
      if (s.outcome == PlayEventOutcome.error) continue;
      final isRealListen =
          s.activeMs >= 5000 || s.outcome == PlayEventOutcome.completed;
      if (!isRealListen) continue;

      final isMeaningfulPlay =
          s.activeMs >= 20000 || s.outcome == PlayEventOutcome.completed;
      final evEndMs = s.endedAtMs ?? (s.startedAtMs + s.activeMs);

      if (s.videoId == curVideo) {
        if (!isMeaningfulPlay) {
          // Brief accidental restart of same track: keep timestamp, don't inflate count.
          continue;
        }
        final gapMs = curLastEndMs != null ? s.startedAtMs - curLastEndMs : 0;
        if (gapMs <= maxGapMs) {
          curLen++;
          curLastEndMs = math.max(curLastEndMs ?? evEndMs, evEndMs);
        } else {
          // Gap exceeded consecutive window -> start a fresh run.
          curLen = 1;
          curLastEndMs = evEndMs;
        }
      } else {
        // Different track listened to -> immediately breaks any active run!
        if (isMeaningfulPlay) {
          curVideo = s.videoId;
          curLen = 1;
          curLastEndMs = evEndMs;
        } else {
          curVideo = null;
          curLen = 0;
          curLastEndMs = null;
        }
      }

      if (curVideo != null &&
          (filterVideoId == null || curVideo == filterVideoId) &&
          curLen > bestLen) {
        bestLen = curLen;
        bestEvent = ev;
      }
    }

    return (runLength: bestLen, sampleEvent: bestEvent);
  }

  static List<ListeningInsight> _buildInsights({
    required AnalyticsTimeframe timeframe,
    required ArtistIdentityResolver resolver,
    required TrackMetadataResolver metaResolver,
    required List<EnrichedPlayEvent> currentEvents,
    required List<TopArtist> topArtists,
    required Map<String, _ArtistAcc> artistAcc,
    required List<int> hourlyMs,
    required List<int> hourlyPlays,
    required int totalActiveMs,
    required DateTime? peakDayDate,
    required int peakDayMs,
    required int? effFromMs,
    required Set<String> priorVideoIds,
    required Set<String> priorArtistKeys,
    required Map<String, int> lastPlayedBeforeRangeByVideo,
    required PeriodComparison? comparison,
    required double nightRatio,
    required int offlineMs,
  }) {
    if (currentEvents.length < 3 || totalActiveMs < 180000) {
      return const [];
    }

    final insights = <ListeningInsight>[];
    final usedVideoIds = <String>{};

    // 3.1 Track fixation ("Alex G dinlediğin zamanın %76'sını Sorry ile geçirdin.")
    for (final artist in topArtists.take(8)) {
      if (_isUnknownLabel(artist.artistName)) continue;
      final acc = artistAcc[artist.artistKey];
      if (acc == null || acc.plays < 4 || acc.totalMs < 10 * 60 * 1000) {
        continue;
      }
      if (acc.trackMs.length < 2) continue;
      final best = acc.topTrack();
      if (best == null) continue;
      final ratio = best.ms / acc.totalMs;
      if (ratio >= 0.55) {
        usedVideoIds.add(best.videoId);
        insights.add(
          ListeningInsight(
            id: 'fixation_${artist.artistKey}_${best.videoId}',
            kind: ListeningInsightKind.trackFixation,
            primaryLabel: artist.artistName,
            secondaryLabel: best.title,
            percentValue: (ratio * 100).round().clamp(1, 100),
            targetVideoId: best.videoId,
            targetArtistKey: artist.artistKey,
            targetArtistName: artist.artistName,
            targetArtistId: artist.artistId,
            thumbnailUrl: artist.thumbnailUrl,
          ),
        );
        break;
      }
    }

    // 3.4 Consecutive repeats (`§13` audited unfiltered chronological streak)
    final chronological = List<EnrichedPlayEvent>.of(currentEvents)
      ..sort((a, b) => a.session.startedAtMs.compareTo(b.session.startedAtMs));
    final bestRun = computeLongestConsecutiveRepeat(chronological);
    if (bestRun.runLength >= 3 && bestRun.sampleEvent != null) {
      final ev = bestRun.sampleEvent!;
      final credits = resolver.resolveEvent(ev);
      insights.add(
        ListeningInsight(
          id: 'repeat_${ev.session.videoId}_${bestRun.runLength}',
          kind: ListeningInsightKind.consecutiveRepeats,
          primaryLabel: metaResolver.resolveTitle(
            ev.session.videoId,
            fallback: ev.session.title,
          ),
          secondaryLabel: credits.first.name,
          countValue: bestRun.runLength,
          targetVideoId: ev.session.videoId,
          targetArtistKey: credits.first.key,
          targetArtistName: credits.first.name,
          targetArtistId: credits.first.artistId,
          thumbnailUrl: ev.thumbnailUrl,
        ),
      );
    }

    // 3.3 New discoveries (only when prior history exists before this range!)
    if (effFromMs != null &&
        (priorVideoIds.isNotEmpty || priorArtistKeys.isNotEmpty)) {
      final newTrackTitles = <String, String>{};
      final newArtistNames = <String, String>{};
      for (final ev in currentEvents) {
        if (!priorVideoIds.contains(ev.session.videoId)) {
          newTrackTitles.putIfAbsent(
            ev.session.videoId,
            () => metaResolver.resolveTitle(
              ev.session.videoId,
              fallback: ev.session.title,
            ),
          );
        }
        for (final c in resolver.resolveEvent(ev)) {
          if (!_isUnknownLabel(c.name) && !priorArtistKeys.contains(c.key)) {
            newArtistNames.putIfAbsent(c.key, () => c.name);
          }
        }
      }
      if (newTrackTitles.length >= 3 || newArtistNames.length >= 2) {
        insights.add(
          ListeningInsight(
            id: 'discoveries_${newArtistNames.length}_${newTrackTitles.length}',
            kind: ListeningInsightKind.newDiscoveries,
            countValue: newArtistNames.length,
            secondaryCountValue: newTrackTitles.length,
            detailItems: List<String>.unmodifiable([
              ...newArtistNames.values.take(12),
              ...newTrackTitles.values.take(12),
            ]),
          ),
        );
      }
    }

    // 3.7 Rediscovered track (played in range after >= 30 days gap)
    if (effFromMs != null && lastPlayedBeforeRangeByVideo.isNotEmpty) {
      var bestGapDays = 0;
      EnrichedPlayEvent? bestRediscovered;
      for (final ev in chronological) {
        if (usedVideoIds.contains(ev.session.videoId)) continue;
        final prevMs = lastPlayedBeforeRangeByVideo[ev.session.videoId];
        if (prevMs == null) continue;
        final gapDays = Duration(milliseconds: ev.session.startedAtMs - prevMs)
            .inDays;
        if (gapDays >= 30 && gapDays > bestGapDays) {
          bestGapDays = gapDays;
          bestRediscovered = ev;
        }
      }
      if (bestRediscovered != null && bestGapDays >= 30) {
        final credits = resolver.resolveEvent(bestRediscovered);
        insights.add(
          ListeningInsight(
            id: 'rediscovered_${bestRediscovered.session.videoId}_$bestGapDays',
            kind: ListeningInsightKind.rediscoveredTrack,
            primaryLabel: metaResolver.resolveTitle(
              bestRediscovered.session.videoId,
              fallback: bestRediscovered.session.title,
            ),
            secondaryLabel: credits.first.name,
            countValue: bestGapDays,
            targetVideoId: bestRediscovered.session.videoId,
            targetArtistKey: credits.first.key,
            targetArtistName: credits.first.name,
            targetArtistId: credits.first.artistId,
            thumbnailUrl: bestRediscovered.thumbnailUrl,
          ),
        );
      }
    }

    // 3.6 Top artist share ("Bu ay dinlediğin müziğin %32'si TV Girl'e aitti.")
    if (topArtists.isNotEmpty &&
        !_isUnknownLabel(topArtists.first.artistName) &&
        totalActiveMs >= 15 * 60 * 1000) {
      final top = topArtists.first;
      final pct = (top.shareRatio * 100).round();
      if (pct >= 15) {
        insights.add(
          ListeningInsight(
            id: 'top_artist_share_${top.artistKey}',
            kind: ListeningInsightKind.topArtistShare,
            primaryLabel: top.artistName,
            percentValue: pct,
            targetArtistKey: top.artistKey,
            targetArtistName: top.artistName,
            targetArtistId: top.artistId,
            thumbnailUrl: top.thumbnailUrl,
          ),
        );
      }
    }

    // 3.2 Favorite listening hour
    var bestHour = -1;
    var bestHourMs = 0;
    for (var h = 0; h < 24; h++) {
      if (hourlyMs[h] > bestHourMs && hourlyPlays[h] >= 2) {
        bestHourMs = hourlyMs[h];
        bestHour = h;
      }
    }
    if (bestHour >= 0 && bestHourMs >= 10 * 60 * 1000) {
      insights.add(
        ListeningInsight(
          id: 'favorite_hour_$bestHour',
          kind: ListeningInsightKind.favoriteHour,
          hourValue: bestHour,
          durationValue: Duration(milliseconds: bestHourMs),
        ),
      );
    }

    // 3.5 Longest music day
    if (peakDayDate != null && peakDayMs >= 30 * 60 * 1000) {
      insights.add(
        ListeningInsight(
          id: 'longest_day_${formatDayKey(peakDayDate)}',
          kind: ListeningInsightKind.longestDay,
          dateValue: peakDayDate,
          durationValue: Duration(milliseconds: peakDayMs),
        ),
      );
    }

    // 3.8 Habit shifts vs previous period (emit at most 1 strongest distinct shift)
    if (comparison != null) {
      if (comparison.previousOfflineMs >= 120000 &&
          offlineMs >= (comparison.previousOfflineMs * 1.8).round()) {
        insights.add(
          ListeningInsight(
            id: 'habit_offline',
            kind: ListeningInsightKind.habitShiftOffline,
            percentValue:
                (((offlineMs / comparison.previousOfflineMs) - 1) * 100)
                    .round(),
          ),
        );
      } else if ((nightRatio - comparison.previousNightRatio) >= 0.08 &&
          nightRatio >= 0.25) {
        insights.add(
          ListeningInsight(
            id: 'habit_night',
            kind: ListeningInsightKind.habitShiftNight,
            percentValue: ((nightRatio - comparison.previousNightRatio) * 100)
                .round(),
          ),
        );
      } else if ((comparison.uniqueArtistsDeltaPercent ?? 0) >= 20 &&
          (comparison.uniqueArtistsDelta ?? 0) >= 3) {
        insights.add(
          ListeningInsight(
            id: 'habit_variety',
            kind: ListeningInsightKind.habitShiftVariety,
            countValue: comparison.uniqueArtistsDelta,
            percentValue: comparison.uniqueArtistsDeltaPercent?.round(),
          ),
        );
      } else if (comparison.listeningDeltaPercent != null &&
          comparison.listeningDeltaPercent!.abs() >= 15) {
        insights.add(
          ListeningInsight(
            id: 'habit_listening',
            kind: ListeningInsightKind.habitShiftListening,
            percentValue: comparison.listeningDeltaPercent!.round(),
          ),
        );
      }
    }

    return insights;
  }

  static List<MemoryOnThisDay> _buildOnThisDayMemories({
    required ArtistIdentityResolver resolver,
    required TrackMetadataResolver metaResolver,
    required Map<
      String,
      List<({EnrichedPlayEvent event, int activeMs, bool started})>
    >
    allHistoryByDayKey,
    required DateTime todayLocal,
  }) {
    DateTime subtractMonths(DateTime date, int months) {
      final totalMonths = date.year * 12 + (date.month - 1) - months;
      final targetYear = totalMonths ~/ 12;
      final targetMonth = (totalMonths % 12) + 1;
      final lastDayOfTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
      final clampedDay = date.day <= lastDayOfTargetMonth
          ? date.day
          : lastDayOfTargetMonth;
      return DateTime(targetYear, targetMonth, clampedDay);
    }

    final targets = <(MemoryOffsetKind, DateTime)>[
      (MemoryOffsetKind.oneWeek, addLocalDays(todayLocal, -7)),
      (MemoryOffsetKind.oneMonth, subtractMonths(todayLocal, 1)),
      (MemoryOffsetKind.threeMonths, subtractMonths(todayLocal, 3)),
      (MemoryOffsetKind.sixMonths, subtractMonths(todayLocal, 6)),
      (MemoryOffsetKind.oneYear, subtractMonths(todayLocal, 12)),
    ];

    final out = <MemoryOnThisDay>[];
    for (final (kind, date) in targets) {
      final key = formatDayKey(date);
      final dayEntries = allHistoryByDayKey[key];
      if (dayEntries == null || dayEntries.isEmpty) continue;

      final sorted = List.of(dayEntries)
        ..sort(
          (a, b) => a.event.session.startedAtMs.compareTo(
            b.event.session.startedAtMs,
          ),
        );
      var totalMs = 0;
      var plays = 0;
      final artistMs = <String, int>{};
      final trackAcc = <String, _TrackAcc>{};
      final dayTracks = <Track>[];

      for (final entry in sorted) {
        final ev = entry.event;
        final ms = math.max(0, entry.activeMs);
        totalMs += ms;
        if (entry.started) plays++;
        final credits = resolver.resolveEvent(ev);
        for (final c in credits) {
          if (!_isUnknownLabel(c.name)) {
            artistMs[c.name] = (artistMs[c.name] ?? 0) + ms;
          }
        }
        final resolvedTitle = metaResolver.resolveTitle(
          ev.session.videoId,
          fallback: ev.session.title,
        );
        final albumInfo = resolveAlbumIdentity(
          ev,
          resolver: resolver,
          metadataResolver: metaResolver,
        );
        final tAcc = trackAcc.putIfAbsent(
          ev.session.videoId,
          () => _TrackAcc(videoId: ev.session.videoId),
        );
        tAcc.add(
          ev,
          activeMs: ms,
          incrementPlays: entry.started,
          resolvedTitle: resolvedTitle,
          primaryArtistName: credits.first.name,
          primaryArtistId: credits.first.artistId,
          albumId: albumInfo?.albumId,
          albumName: albumInfo?.name,
        );
        if (entry.started || ms > 0) {
          dayTracks.add(
            Track(
              videoId: ev.session.videoId,
              title: resolvedTitle,
              artists: ev.artists.isNotEmpty
                  ? ev.artists
                  : (ev.session.artistLabel != null &&
                            ev.session.artistLabel!.isNotEmpty
                        ? [ArtistRef(name: ev.session.artistLabel!)]
                        : const []),
              album: albumInfo != null
                  ? AlbumRef(id: albumInfo.albumId, name: albumInfo.name)
                  : null,
              duration: Duration(milliseconds: ev.session.trackDurationMs),
              thumbnails:
                  (ev.thumbnailUrl != null && ev.thumbnailUrl!.isNotEmpty)
                  ? [Thumbnail(url: ev.thumbnailUrl!, width: 300, height: 300)]
                  : const [],
            ),
          );
        }
      }

      if (totalMs <= 0 || trackAcc.isEmpty) continue;
      String topArtist = 'Unknown artist';
      var topArtistMs = 0;
      for (final e in artistMs.entries) {
        if (e.value > topArtistMs) {
          topArtistMs = e.value;
          topArtist = e.key;
        }
      }
      final bestTrackAcc = trackAcc.values.reduce(
        (a, b) => a.totalMs >= b.totalMs ? a : b,
      );
      out.add(
        MemoryOnThisDay(
          offsetKind: kind,
          dateLocal: date,
          totalListening: Duration(milliseconds: totalMs),
          plays: plays,
          topArtistName: topArtist,
          topTrack: TopTrack(
            videoId: bestTrackAcc.videoId,
            title: bestTrackAcc.title,
            artistLabel: bestTrackAcc.artistLabel,
            activeListening: Duration(milliseconds: bestTrackAcc.totalMs),
            plays: bestTrackAcc.plays,
            albumId: bestTrackAcc.albumId,
            albumName: bestTrackAcc.albumName,
            thumbnailUrl: bestTrackAcc.thumbnailUrl,
            trackDurationMs: bestTrackAcc.trackDurationMs,
          ),
          dayTracksChronological: List<Track>.unmodifiable(dayTracks),
        ),
      );
    }
    return out;
  }

  static List<ForgottenTrack> _buildForgottenTracks({
    required List<EnrichedPlayEvent> allHistoryEvents,
    required TrackMetadataResolver metaResolver,
    required DateTime nowLocal,
    required AnalyticsTimeZone timeZone,
  }) {
    final cutoffMs = timeZone.localWallToUtcMs(
      addLocalDays(localDayStart(nowLocal), -30),
    );
    final nowMs = timeZone.localWallToUtcMs(nowLocal);
    final byVideo = <String, _ForgottenAcc>{};

    for (final ev in allHistoryEvents) {
      final s = ev.session;
      final acc = byVideo.putIfAbsent(
        s.videoId,
        () => _ForgottenAcc(videoId: s.videoId),
      );
      final resolvedTitle = metaResolver.resolveTitle(
        s.videoId,
        fallback: s.title,
      );
      final resolvedAlbum = metaResolver.resolveAlbum(ev);
      acc.update(
        ev,
        resolvedTitle: resolvedTitle,
        resolvedAlbumName: resolvedAlbum?.name,
      );
    }

    final candidates = <(double score, ForgottenTrack track)>[];
    for (final acc in byVideo.values) {
      if (acc.meaningfulPlays < 5) continue;
      if (acc.lastPlayedMs >= cutoffMs) continue;
      final daysAgo = Duration(milliseconds: nowMs - acc.lastPlayedMs).inDays;
      if (daysAgo < 30) continue;
      final score = acc.meaningfulPlays * math.log(daysAgo + 1);
      candidates.add((
        score,
        ForgottenTrack(
          videoId: acc.videoId,
          title: acc.title.isNotEmpty ? acc.title : acc.videoId,
          artistLabel: acc.artistLabel.isNotEmpty
              ? acc.artistLabel
              : 'Unknown artist',
          albumName: acc.albumName,
          thumbnailUrl: acc.thumbnailUrl,
          historicalPlays: acc.meaningfulPlays,
          daysSinceLastPlayed: daysAgo,
          lastPlayedMs: acc.lastPlayedMs,
          totalListening: Duration(milliseconds: acc.totalMs),
          trackDurationMs: acc.trackDurationMs,
        ),
      ));
    }

    candidates.sort((a, b) => b.$1.compareTo(a.$1));
    return candidates.take(24).map((c) => c.$2).toList(growable: false);
  }

  /// Builds a unified drill-down summary for any `[fromLocal, toLocal)` period
  /// (activity bar, calendar day, custom range, or explicit hour window — `§1`).
  ///
  /// Uses the EXACT same [attributeEventToWindow] clamping and
  /// [ArtistIdentityResolver] rules as [computeSummary] so every view agrees
  /// on duration, play count, and unique track count!
  static PeriodDrillDown buildPeriodDrillDown({
    required String label,
    required DateTime fromLocal,
    required DateTime toLocal,
    required List<EnrichedPlayEvent> matchingEvents,
    ArtistIdentityResolver? resolver,
    TrackMetadataResolver? metadataResolver,
    Set<String> knownPlaylistTitles = const {},
    Map<String, Set<String>> knownPlaylistTitlesByAccount = const {},
    AnalyticsTimeZone timeZone = const AnalyticsTimeZone.system(),
  }) {
    final effectiveResolver =
        resolver ?? ArtistIdentityResolver.fromEvents(matchingEvents);
    final metaResolver =
        metadataResolver ??
        TrackMetadataResolver.fromEvents(
          matchingEvents,
          knownPlaylistTitles: knownPlaylistTitles,
          knownPlaylistTitlesByAccount: knownPlaylistTitlesByAccount,
          artistResolver: effectiveResolver,
        );
    final fromMs = timeZone.localWallToUtcMs(fromLocal);
    final toMs = timeZone.localWallToUtcMs(toLocal);

    final attributed =
        <({EnrichedPlayEvent event, EventWindowAttribution attr})>[];
    for (final ev in matchingEvents) {
      final attr = attributeEventToWindow(
        ev,
        fromMs: fromMs,
        toMs: toMs,
        timeZone: timeZone,
      );
      if (attr.participates) {
        attributed.add((event: ev, attr: attr));
      }
    }
    attributed.sort(
      (a, b) =>
          a.event.session.startedAtMs.compareTo(b.event.session.startedAtMs),
    );

    var totalMs = 0;
    var plays = 0;
    final trackAcc = <String, _TrackAcc>{};
    final artistMs = <String, int>{};
    final albumMs = <String, int>{};
    final uniqueArtists = <String>{};

    for (final item in attributed) {
      final ev = item.event;
      final attr = item.attr;
      final s = ev.session;
      final ms = attr.activeMs;
      totalMs += ms;
      if (attr.startedInWindow) plays++;

      final credits = effectiveResolver.resolveEvent(ev);
      for (final c in credits) {
        uniqueArtists.add(c.key);
        if (!_isUnknownLabel(c.name)) {
          artistMs[c.name] = (artistMs[c.name] ?? 0) + ms;
        }
      }
      final resolvedTitle = metaResolver.resolveTitle(
        s.videoId,
        fallback: s.title,
      );
      final albumInfo = resolveAlbumIdentity(
        ev,
        resolver: effectiveResolver,
        metadataResolver: metaResolver,
      );
      if (albumInfo != null) {
        albumMs[albumInfo.name] = (albumMs[albumInfo.name] ?? 0) + ms;
      }
      final tAcc = trackAcc.putIfAbsent(
        s.videoId,
        () => _TrackAcc(videoId: s.videoId),
      );
      tAcc.add(
        ev,
        activeMs: ms,
        incrementPlays: attr.startedInWindow,
        resolvedTitle: resolvedTitle,
        primaryArtistName: credits.first.name,
        primaryArtistId: credits.first.artistId,
        albumId: albumInfo?.albumId,
        albumName: albumInfo?.name,
      );
    }

    String? topKey(Map<String, int> m) {
      String? best;
      var val = 0;
      for (final e in m.entries) {
        if (e.value > val) {
          val = e.value;
          best = e.key;
        }
      }
      return best;
    }

    final tracks =
        (trackAcc.values.toList()..sort((a, b) {
              final c = b.totalMs.compareTo(a.totalMs);
              if (c != 0) return c;
              final p = b.plays.compareTo(a.plays);
              if (p != 0) return p;
              return a.videoId.compareTo(b.videoId);
            }))
            .map(
              (a) => TopTrack(
                videoId: a.videoId,
                title: a.title,
                artistLabel: a.artistLabel,
                activeListening: Duration(milliseconds: a.totalMs),
                plays: a.plays,
                artistId: a.artistId,
                albumId: a.albumId,
                albumName: a.albumName,
                thumbnailUrl: a.thumbnailUrl,
                firstPlayedMs: a.firstPlayedMs,
                lastPlayedMs: a.lastPlayedMs,
                shareRatio: totalMs > 0
                    ? (a.totalMs / totalMs).clamp(0.0, 1.0)
                    : 0.0,
                trackDurationMs: a.trackDurationMs,
              ),
            )
            .toList(growable: false);

    return PeriodDrillDown(
      label: label,
      fromLocal: fromLocal,
      toLocal: toLocal,
      totalListening: Duration(milliseconds: totalMs),
      plays: plays,
      uniqueTracks: trackAcc.length,
      uniqueArtists: uniqueArtists.length,
      topArtistName: topKey(artistMs),
      topAlbumName: topKey(albumMs),
      tracks: List<TopTrack>.unmodifiable(tracks),
      sessionsChronological: List<ListeningSessionRecord>.unmodifiable(
        attributed.map((e) => metaResolver.resolveSession(e.event.session)),
      ),
    );
  }

  /// Builds a unified drill-down for a specific local [hour] (0..23) and
  /// optional [weekday] (1=Mon..7=Sun) within `[fromMs, toMs)` (`§1`, `§8`).
  static PeriodDrillDown buildHourDrillDown({
    required String label,
    required int hour,
    int? weekday,
    int? fromMs,
    int? toMs,
    required List<EnrichedPlayEvent> allEvents,
    DateTime? nowLocal,
    Set<String> knownPlaylistTitles = const {},
    Map<String, Set<String>> knownPlaylistTitlesByAccount = const {},
    AnalyticsTimeZone timeZone = const AnalyticsTimeZone.system(),
  }) {
    final resolver = ArtistIdentityResolver.fromEvents(allEvents);
    final metaResolver = TrackMetadataResolver.fromEvents(
      allEvents,
      knownPlaylistTitles: knownPlaylistTitles,
      knownPlaylistTitlesByAccount: knownPlaylistTitlesByAccount,
      artistResolver: resolver,
    );
    final entries =
        <({EnrichedPlayEvent event, int activeMs, bool startedInCell})>[];

    for (final ev in allEvents) {
      final attr = attributeEventToWindow(
        ev,
        fromMs: fromMs,
        toMs: toMs,
        timeZone: timeZone,
      );
      if (!attr.participates) continue;

      final startedMatch =
          attr.startedInWindow &&
          attr.startLocal.hour == hour &&
          (weekday == null || attr.startLocal.weekday == weekday);

      var cellMs = 0;
      for (final slice in attr.hourSlices.entries) {
        final dt = slice.key;
        if (dt.hour == hour && (weekday == null || dt.weekday == weekday)) {
          cellMs += slice.value;
        }
      }

      if (startedMatch || cellMs > 0) {
        entries.add((event: ev, activeMs: cellMs, startedInCell: startedMatch));
      }
    }

    entries.sort(
      (a, b) =>
          a.event.session.startedAtMs.compareTo(b.event.session.startedAtMs),
    );

    var totalMs = 0;
    var plays = 0;
    final trackAcc = <String, _TrackAcc>{};
    final artistMs = <String, int>{};
    final albumMs = <String, int>{};
    final uniqueArtists = <String>{};

    for (final item in entries) {
      final ev = item.event;
      final s = ev.session;
      final ms = item.activeMs;
      totalMs += ms;
      if (item.startedInCell) plays++;

      final credits = resolver.resolveEvent(ev);
      for (final c in credits) {
        uniqueArtists.add(c.key);
        if (!_isUnknownLabel(c.name)) {
          artistMs[c.name] = (artistMs[c.name] ?? 0) + ms;
        }
      }
      final resolvedTitle = metaResolver.resolveTitle(
        s.videoId,
        fallback: s.title,
      );
      final albumInfo = resolveAlbumIdentity(
        ev,
        resolver: resolver,
        metadataResolver: metaResolver,
      );
      if (albumInfo != null) {
        albumMs[albumInfo.name] = (albumMs[albumInfo.name] ?? 0) + ms;
      }
      final tAcc = trackAcc.putIfAbsent(
        s.videoId,
        () => _TrackAcc(videoId: s.videoId),
      );
      tAcc.add(
        ev,
        activeMs: ms,
        incrementPlays: item.startedInCell,
        resolvedTitle: resolvedTitle,
        primaryArtistName: credits.first.name,
        primaryArtistId: credits.first.artistId,
        albumId: albumInfo?.albumId,
        albumName: albumInfo?.name,
      );
    }

    String? topKey(Map<String, int> m) {
      String? best;
      var val = 0;
      for (final e in m.entries) {
        if (e.value > val) {
          val = e.value;
          best = e.key;
        }
      }
      return best;
    }

    final tracks =
        (trackAcc.values.toList()
              ..sort((a, b) => b.totalMs.compareTo(a.totalMs)))
            .map(
              (a) => TopTrack(
                videoId: a.videoId,
                title: a.title,
                artistLabel: a.artistLabel,
                activeListening: Duration(milliseconds: a.totalMs),
                plays: a.plays,
                artistId: a.artistId,
                albumId: a.albumId,
                albumName: a.albumName,
                thumbnailUrl: a.thumbnailUrl,
                firstPlayedMs: a.firstPlayedMs,
                lastPlayedMs: a.lastPlayedMs,
                shareRatio: totalMs > 0
                    ? (a.totalMs / totalMs).clamp(0.0, 1.0)
                    : 0.0,
                trackDurationMs: a.trackDurationMs,
              ),
            )
            .toList(growable: false);

    final refDay = localDayStart(nowLocal ?? DateTime.now());
    return PeriodDrillDown(
      label: label,
      fromLocal: DateTime(refDay.year, refDay.month, refDay.day, hour),
      toLocal: hour == 23
          ? addLocalDays(refDay, 1)
          : DateTime(refDay.year, refDay.month, refDay.day, hour + 1),
      totalListening: Duration(milliseconds: totalMs),
      plays: plays,
      uniqueTracks: trackAcc.length,
      uniqueArtists: uniqueArtists.length,
      topArtistName: topKey(artistMs),
      topAlbumName: topKey(albumMs),
      tracks: List<TopTrack>.unmodifiable(tracks),
      sessionsChronological: List<ListeningSessionRecord>.unmodifiable(
        entries.map((e) => metaResolver.resolveSession(e.event.session)),
      ),
    );
  }

  /// Builds artist-specific deep statistics (`§2`, `§6`, `§8`) using the same
  /// canonical [ArtistIdentityResolver] and dynamic-resolution timeline as the
  /// main Statistics dashboard.
  static ArtistAnalyticsDetail buildArtistDetail({
    required String artistName,
    String? artistKey,
    String? artistId,
    String? thumbnailUrl,
    required List<EnrichedPlayEvent> allEvents,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    DateTime? nowLocal,
    int? customFromMs,
    int? customToMs,
    Set<String> knownPlaylistTitles = const {},
    Map<String, Set<String>> knownPlaylistTitlesByAccount = const {},
    AnalyticsTimeZone timeZone = const AnalyticsTimeZone.system(),
  }) {
    final resolver = ArtistIdentityResolver.fromEvents(allEvents);
    final metaResolver = TrackMetadataResolver.fromEvents(
      allEvents,
      knownPlaylistTitles: knownPlaylistTitles,
      knownPlaylistTitlesByAccount: knownPlaylistTitlesByAccount,
      artistResolver: resolver,
    );
    final canonicalKey = resolver.resolveCanonicalKey(
      artistKey: artistKey,
      artistId: artistId,
      artistName: artistName,
    );
    final refNow = nowLocal ?? DateTime.now();
    final ranges = resolveLocalRanges(
      timeframe: timeframe,
      nowLocal: refNow,
      customFromMs: customFromMs,
      customToMs: customToMs,
      timeZone: timeZone,
    );
    final effFromMs = ranges.fromMs;
    final effToMs = ranges.toMs;

    final matching =
        <({EnrichedPlayEvent event, EventWindowAttribution attr})>[];
    String resolvedName = ArtistIdentityResolver.cleanDisplayName(artistName);
    String? resolvedId = artistId?.trim().isNotEmpty == true
        ? artistId!.trim()
        : (canonicalKey.startsWith('id:') ? canonicalKey.substring(3) : null);

    for (final ev in allEvents) {
      final credits = resolver.resolveEvent(ev);
      ResolvedArtistCredit? matchedCredit;
      for (final c in credits) {
        if (c.key == canonicalKey) {
          matchedCredit = c;
          break;
        }
      }
      if (matchedCredit == null) continue;
      if (matchedCredit.name.isNotEmpty) {
        resolvedName = matchedCredit.name;
      }
      resolvedId ??= matchedCredit.artistId;

      final attr = attributeEventToWindow(
        ev,
        fromMs: effFromMs,
        toMs: effToMs,
        timeZone: timeZone,
      );
      if (attr.participates) {
        matching.add((event: ev, attr: attr));
      }
    }

    var totalMs = 0;
    var plays = 0;
    int? firstMs;
    int? lastMs;
    final trackAcc = <String, _TrackAcc>{};
    final albumAcc = <String, _AlbumAcc>{};
    final dayMs = <DateTime, int>{};
    final dayPlays = <DateTime, int>{};
    final dayTracks = <DateTime, Set<String>>{};
    final dayArtists = <DateTime, Set<String>>{};
    final dayArtistMs = <DateTime, Map<String, int>>{};
    final dayAlbumMs = <DateTime, Map<String, int>>{};
    final hourlyMs = List<int>.filled(24, 0);
    final hourlyPlays = List<int>.filled(24, 0);
    final hourlyTracks = List.generate(24, (_) => <String>{});
    final hourlyArtists = List.generate(24, (_) => <String>{});
    final hourlyArtistMs = List.generate(24, (_) => <String, int>{});
    String? resolvedThumb = thumbnailUrl;

    for (final item in matching) {
      final ev = item.event;
      final attr = item.attr;
      final s = ev.session;
      final ms = attr.activeMs;
      totalMs += ms;
      if (attr.startedInWindow) plays++;
      if (firstMs == null || s.startedAtMs < firstMs) firstMs = s.startedAtMs;
      if (lastMs == null || s.startedAtMs > lastMs) lastMs = s.startedAtMs;
      resolvedThumb ??= ev.thumbnailUrl;

      final resolvedTitle = metaResolver.resolveTitle(
        s.videoId,
        fallback: s.title,
      );
      final albumInfo = resolveAlbumIdentity(
        ev,
        resolver: resolver,
        metadataResolver: metaResolver,
      );
      final tAcc = trackAcc.putIfAbsent(
        s.videoId,
        () => _TrackAcc(videoId: s.videoId),
      );
      tAcc.add(
        ev,
        activeMs: ms,
        incrementPlays: attr.startedInWindow,
        resolvedTitle: resolvedTitle,
        primaryArtistName: resolvedName,
        primaryArtistId: resolvedId,
        albumId: albumInfo?.albumId,
        albumName: albumInfo?.name,
      );
      if (albumInfo != null) {
        final alAcc = albumAcc.putIfAbsent(
          albumInfo.key,
          () => _AlbumAcc(
            key: albumInfo.key,
            albumId: albumInfo.albumId,
            albumName: albumInfo.name,
            artistName: albumInfo.artistName,
            artistId: albumInfo.artistId,
          ),
        );
        alAcc.add(
          videoId: s.videoId,
          activeMs: ms,
          incrementPlays: attr.startedInWindow,
          startedAtMs: s.startedAtMs,
          thumbnailUrl: ev.thumbnailUrl,
        );
      }

      if (attr.startedInWindow) {
        hourlyPlays[attr.startLocal.hour]++;
        hourlyTracks[attr.startLocal.hour].add(s.videoId);
        dayPlays[attr.startDayLocal] = (dayPlays[attr.startDayLocal] ?? 0) + 1;
        (dayTracks[attr.startDayLocal] ??= <String>{}).add(s.videoId);
      }

      for (final entry in attr.hourSlices.entries) {
        final hDt = entry.key;
        final sliceMs = entry.value;
        if (sliceMs <= 0) continue;
        final d = localDayStart(hDt);
        hourlyMs[hDt.hour] += sliceMs;
        hourlyTracks[hDt.hour].add(s.videoId);
        dayMs[d] = (dayMs[d] ?? 0) + sliceMs;
        (dayTracks[d] ??= <String>{}).add(s.videoId);
      }
    }

    final topTracks =
        (trackAcc.values.toList()..sort((a, b) {
              final c = b.totalMs.compareTo(a.totalMs);
              if (c != 0) return c;
              return b.plays.compareTo(a.plays);
            }))
            .take(10)
            .map(
              (a) => TopTrack(
                videoId: a.videoId,
                title: a.title,
                artistLabel: resolvedName,
                activeListening: Duration(milliseconds: a.totalMs),
                plays: a.plays,
                artistId: resolvedId,
                albumId: a.albumId,
                albumName: a.albumName,
                thumbnailUrl: a.thumbnailUrl,
                firstPlayedMs: a.firstPlayedMs,
                lastPlayedMs: a.lastPlayedMs,
                shareRatio: totalMs > 0
                    ? (a.totalMs / totalMs).clamp(0.0, 1.0)
                    : 0.0,
                trackDurationMs: a.trackDurationMs,
              ),
            )
            .toList(growable: false);

    final topAlbums =
        (albumAcc.values.toList()..sort((a, b) {
              final c = b.totalMs.compareTo(a.totalMs);
              if (c != 0) return c;
              return b.plays.compareTo(a.plays);
            }))
            .take(12)
            .map(
              (a) => TopAlbum(
                albumKey: a.key,
                albumId: a.albumId,
                albumName: a.albumName,
                artistName: a.artistName,
                artistId: a.artistId,
                thumbnailUrl: a.thumbnailUrl,
                activeListening: Duration(milliseconds: a.totalMs),
                plays: a.plays,
                uniqueTracksPlayed: a.videoIds.length,
                sampleVideoIds: List<String>.unmodifiable(a.videoIds.take(12)),
                firstPlayedMs: a.firstPlayedMs,
                lastPlayedMs: a.lastPlayedMs,
              ),
            )
            .toList(growable: false);

    // Dynamic resolution timeline matching selected period (`§8`)
    final todayLocal = localDayStart(refNow);
    DateTime effectiveStartLocal;
    DateTime effectiveEndLocal;
    if (timeframe == AnalyticsTimeframe.allTime) {
      if (dayMs.isNotEmpty) {
        effectiveStartLocal = dayMs.keys.reduce(
          (a, b) => a.isBefore(b) ? a : b,
        );
      } else {
        effectiveStartLocal = todayLocal;
      }
      effectiveEndLocal = addLocalDays(todayLocal, 1);
    } else {
      effectiveStartLocal = localDayStart(ranges.fromLocal);
      final rawEndDay = localDayStart(ranges.toLocal);
      effectiveEndLocal =
          (ranges.toLocal.hour > 0 ||
              ranges.toLocal.minute > 0 ||
              ranges.toLocal.second > 0)
          ? addLocalDays(rawEndDay, 1)
          : rawEndDay;
    }

    final timelineGranularity = chooseGranularity(
      timeframe: timeframe,
      effectiveStartLocal: effectiveStartLocal,
      effectiveEndLocal: effectiveEndLocal,
    );
    final timelineBuckets = _buildActivityBuckets(
      granularity: timelineGranularity,
      timeframe: timeframe,
      startLocal: effectiveStartLocal,
      endLocal: effectiveEndLocal,
      todayLocal: todayLocal,
      dayMs: dayMs,
      dayPlays: dayPlays,
      dayTracks: dayTracks,
      dayArtists: dayArtists,
      dayArtistMs: dayArtistMs,
      dayAlbumMs: dayAlbumMs,
      hourlyMs: hourlyMs,
      hourlyPlays: hourlyPlays,
      hourlyTracks: hourlyTracks,
      hourlyArtists: hourlyArtists,
      hourlyArtistMs: hourlyArtistMs,
      timeZone: timeZone,
    );

    final hourlyBuckets = List<DailyListeningBucket>.generate(
      24,
      (h) => DailyListeningBucket(
        dayKey: '${h.toString().padLeft(2, '0')}:00',
        dayStartUtc: DateTime.utc(1970, 1, 1, h),
        activeListening: Duration(milliseconds: hourlyMs[h]),
        sessions: hourlyPlays[h],
        uniqueTracks: hourlyTracks[h].length,
      ),
      growable: false,
    );

    return ArtistAnalyticsDetail(
      artistName: resolvedName,
      artistKey: canonicalKey,
      artistId: resolvedId,
      thumbnailUrl: resolvedThumb,
      firstPlayedMs: firstMs,
      lastPlayedMs: lastMs,
      totalListening: Duration(milliseconds: totalMs),
      plays: plays,
      uniqueTracks: trackAcc.length,
      topTracks: List<TopTrack>.unmodifiable(topTracks),
      topAlbums: List<TopAlbum>.unmodifiable(topAlbums),
      timelineBuckets: List<DailyListeningBucket>.unmodifiable(timelineBuckets),
      timelineGranularity: timelineGranularity,
      hourlyBuckets: List<DailyListeningBucket>.unmodifiable(hourlyBuckets),
    );
  }

  /// Builds track-specific listening statistics (`§7` non-destructive insight
  /// drill-down for consecutive repeats, track fixation, and rediscovered tracks).
  static TrackAnalyticsDetail buildTrackDetail({
    required String videoId,
    required List<EnrichedPlayEvent> allEvents,
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    DateTime? nowLocal,
    int? customFromMs,
    int? customToMs,
    Set<String> knownPlaylistTitles = const {},
    Map<String, Set<String>> knownPlaylistTitlesByAccount = const {},
    AnalyticsTimeZone timeZone = const AnalyticsTimeZone.system(),
  }) {
    final resolver = ArtistIdentityResolver.fromEvents(allEvents);
    final metaResolver = TrackMetadataResolver.fromEvents(
      allEvents,
      knownPlaylistTitles: knownPlaylistTitles,
      knownPlaylistTitlesByAccount: knownPlaylistTitlesByAccount,
      artistResolver: resolver,
    );
    final ranges = resolveLocalRanges(
      timeframe: timeframe,
      nowLocal: nowLocal ?? DateTime.now(),
      customFromMs: customFromMs,
      customToMs: customToMs,
      timeZone: timeZone,
    );
    final effFromMs = ranges.fromMs;
    final effToMs = ranges.toMs;

    final inWindowChronological = <EnrichedPlayEvent>[];
    final trackMatches =
        <({EnrichedPlayEvent event, EventWindowAttribution attr})>[];
    for (final ev in allEvents) {
      final attr = attributeEventToWindow(
        ev,
        fromMs: effFromMs,
        toMs: effToMs,
        timeZone: timeZone,
      );
      if (!attr.participates) continue;
      if (attr.startedInWindow) inWindowChronological.add(ev);
      if (ev.session.videoId == videoId) {
        trackMatches.add((event: ev, attr: attr));
      }
    }

    inWindowChronological.sort(
      (a, b) => a.session.startedAtMs.compareTo(b.session.startedAtMs),
    );
    final streak = computeLongestConsecutiveRepeat(
      inWindowChronological,
      filterVideoId: videoId,
    );

    var totalMs = 0;
    var plays = 0;
    var completed = 0;
    var skipped = 0;
    int? firstMs;
    int? lastMs;
    String title = metaResolver.resolveTitle(videoId);
    String artistLabel = 'Unknown artist';
    String? artistId;
    String? artistKey;
    String? albumName;
    String? thumbUrl;
    var trackDurMs = 0;

    trackMatches.sort(
      (a, b) =>
          b.event.session.startedAtMs.compareTo(a.event.session.startedAtMs),
    );

    for (final item in trackMatches) {
      final ev = item.event;
      final attr = item.attr;
      final s = ev.session;
      totalMs += attr.activeMs;
      if (attr.startedInWindow) {
        plays++;
        if (s.outcome == PlayEventOutcome.completed) completed++;
        if (s.outcome == PlayEventOutcome.skipped) skipped++;
      }
      if (firstMs == null || s.startedAtMs < firstMs) firstMs = s.startedAtMs;
      if (lastMs == null || s.startedAtMs > lastMs) lastMs = s.startedAtMs;
      final credits = resolver.resolveEvent(ev);
      if (!_isUnknownLabel(credits.first.name)) {
        artistLabel = credits.first.name;
        artistId ??= credits.first.artistId;
        artistKey ??= credits.first.key;
      }
      final al = resolveAlbumIdentity(
        ev,
        resolver: resolver,
        metadataResolver: metaResolver,
      );
      if (al != null && albumName == null) albumName = al.name;
      if (thumbUrl == null &&
          ev.thumbnailUrl != null &&
          ev.thumbnailUrl!.isNotEmpty) {
        thumbUrl = ev.thumbnailUrl;
      }
      if (s.trackDurationMs > trackDurMs) trackDurMs = s.trackDurationMs;
    }

    return TrackAnalyticsDetail(
      videoId: videoId,
      title: title,
      artistLabel: artistLabel,
      artistId: artistId,
      artistKey: artistKey,
      albumName: albumName,
      thumbnailUrl: thumbUrl,
      firstPlayedMs: firstMs,
      lastPlayedMs: lastMs,
      totalListening: Duration(milliseconds: totalMs),
      plays: plays,
      completedPlays: completed,
      skippedPlays: skipped,
      longestConsecutiveRun: streak.runLength,
      trackDurationMs: trackDurMs,
      recentSessions: List<ListeningSessionRecord>.unmodifiable(
        trackMatches
            .take(25)
            .map((m) => metaResolver.resolveSession(m.event.session)),
      ),
    );
  }
}

final class _TrackAcc {
  _TrackAcc({required this.videoId});

  final String videoId;
  String title = '';
  String artistLabel = '';
  String? artistId;
  String? albumId;
  String? albumName;
  String? thumbnailUrl;
  int totalMs = 0;
  int plays = 0;
  int? firstPlayedMs;
  int? lastPlayedMs;
  int trackDurationMs = 0;

  void add(
    EnrichedPlayEvent ev, {
    required int activeMs,
    required bool incrementPlays,
    String? resolvedTitle,
    required String primaryArtistName,
    String? primaryArtistId,
    String? albumId,
    String? albumName,
  }) {
    final s = ev.session;
    totalMs += activeMs;
    if (incrementPlays) plays++;
    if (firstPlayedMs == null || s.startedAtMs < firstPlayedMs!) {
      firstPlayedMs = s.startedAtMs;
    }
    final effectiveTitle =
        (resolvedTitle != null && resolvedTitle.trim().isNotEmpty)
        ? resolvedTitle.trim()
        : s.title.trim();
    if (effectiveTitle.isNotEmpty) {
      title = effectiveTitle;
    }
    if (lastPlayedMs == null || s.startedAtMs >= lastPlayedMs!) {
      lastPlayedMs = s.startedAtMs;
      final snapArtist = s.artistLabel?.trim() ?? '';
      if (snapArtist.isNotEmpty) {
        artistLabel = snapArtist;
      } else if (artistLabel.isEmpty) {
        artistLabel = primaryArtistName;
      }
      if (ev.thumbnailUrl != null && ev.thumbnailUrl!.isNotEmpty) {
        thumbnailUrl = ev.thumbnailUrl;
      }
    }
    if (title.isEmpty && s.title.trim().isNotEmpty) title = s.title.trim();
    if (artistLabel.isEmpty) artistLabel = primaryArtistName;
    artistId ??= primaryArtistId;
    if (albumName != null && albumName.isNotEmpty) {
      this.albumName ??= albumName;
      this.albumId ??= albumId;
    }
    if (thumbnailUrl == null &&
        ev.thumbnailUrl != null &&
        ev.thumbnailUrl!.isNotEmpty) {
      thumbnailUrl = ev.thumbnailUrl;
    }
    if (s.trackDurationMs > trackDurationMs) {
      trackDurationMs = s.trackDurationMs;
    }
  }
}

final class _ArtistAcc {
  _ArtistAcc({required this.key, required this.name, this.artistId});

  final String key;
  String name;
  String? artistId;
  String? thumbnailUrl;
  int totalMs = 0;
  int plays = 0;
  int? firstPlayedMs;
  int? lastPlayedMs;
  final Map<String, ({int ms, String title})> trackMs = {};

  void add({
    required String videoId,
    required String trackTitle,
    required int activeMs,
    required bool incrementPlays,
    required int startedAtMs,
    String? artistId,
    required String name,
    String? thumbnailUrl,
  }) {
    totalMs += activeMs;
    if (incrementPlays) plays++;
    this.artistId ??= artistId;
    if (this.name.isEmpty && name.isNotEmpty) this.name = name;
    if (firstPlayedMs == null || startedAtMs < firstPlayedMs!) {
      firstPlayedMs = startedAtMs;
    }
    if (lastPlayedMs == null || startedAtMs >= lastPlayedMs!) {
      lastPlayedMs = startedAtMs;
      if (thumbnailUrl != null && thumbnailUrl.isNotEmpty) {
        this.thumbnailUrl = thumbnailUrl;
      }
    }
    if (this.thumbnailUrl == null &&
        thumbnailUrl != null &&
        thumbnailUrl.isNotEmpty) {
      this.thumbnailUrl = thumbnailUrl;
    }
    final prev = trackMs[videoId];
    final cleanTitle = trackTitle.trim().isNotEmpty
        ? trackTitle.trim()
        : (prev?.title ?? videoId);
    trackMs[videoId] = (ms: (prev?.ms ?? 0) + activeMs, title: cleanTitle);
  }

  ({String videoId, String title, int ms})? topTrack() {
    if (trackMs.isEmpty) return null;
    String? bestId;
    String bestTitle = '';
    var bestMs = -1;
    for (final e in trackMs.entries) {
      if (e.value.ms > bestMs) {
        bestMs = e.value.ms;
        bestId = e.key;
        bestTitle = e.value.title;
      }
    }
    if (bestId == null) return null;
    return (videoId: bestId, title: bestTitle, ms: bestMs);
  }
}

final class _AlbumAcc {
  _AlbumAcc({
    required this.key,
    this.albumId,
    required this.albumName,
    required this.artistName,
    this.artistId,
  });

  final String key;
  final String? albumId;
  final String albumName;
  final String artistName;
  final String? artistId;
  String? thumbnailUrl;
  int totalMs = 0;
  int plays = 0;
  int? firstPlayedMs;
  int? lastPlayedMs;
  final Set<String> videoIds = <String>{};

  void add({
    required String videoId,
    required int activeMs,
    required bool incrementPlays,
    required int startedAtMs,
    String? thumbnailUrl,
  }) {
    totalMs += activeMs;
    if (incrementPlays) plays++;
    videoIds.add(videoId);
    if (firstPlayedMs == null || startedAtMs < firstPlayedMs!) {
      firstPlayedMs = startedAtMs;
    }
    if (lastPlayedMs == null || startedAtMs >= lastPlayedMs!) {
      lastPlayedMs = startedAtMs;
      if (thumbnailUrl != null && thumbnailUrl.isNotEmpty) {
        this.thumbnailUrl = thumbnailUrl;
      }
    }
    if (this.thumbnailUrl == null &&
        thumbnailUrl != null &&
        thumbnailUrl.isNotEmpty) {
      this.thumbnailUrl = thumbnailUrl;
    }
  }
}

final class _ForgottenAcc {
  _ForgottenAcc({required this.videoId});

  final String videoId;
  String title = '';
  String artistLabel = '';
  String? albumName;
  String? thumbnailUrl;
  int totalMs = 0;
  int meaningfulPlays = 0;
  int lastPlayedMs = 0;
  int trackDurationMs = 0;

  void update(
    EnrichedPlayEvent ev, {
    String? resolvedTitle,
    String? resolvedAlbumName,
  }) {
    final s = ev.session;
    totalMs += math.max(0, s.activeMs);
    if (s.activeMs >= 30000 || s.outcome == PlayEventOutcome.completed) {
      meaningfulPlays++;
    }
    final effTitle = (resolvedTitle != null && resolvedTitle.trim().isNotEmpty)
        ? resolvedTitle.trim()
        : s.title.trim();
    if (effTitle.isNotEmpty) title = effTitle;
    if (resolvedAlbumName != null && resolvedAlbumName.trim().isNotEmpty) {
      albumName = resolvedAlbumName.trim();
    }
    if (s.startedAtMs >= lastPlayedMs) {
      lastPlayedMs = s.startedAtMs;
      if (s.artistLabel != null && s.artistLabel!.trim().isNotEmpty) {
        artistLabel = s.artistLabel!.trim();
      }
      if (ev.thumbnailUrl != null && ev.thumbnailUrl!.isNotEmpty) {
        thumbnailUrl = ev.thumbnailUrl;
      }
    }
    if (s.trackDurationMs > trackDurationMs) {
      trackDurationMs = s.trackDurationMs;
    }
  }
}
