/// Pure state-layer builder for Sona's 7 smart local Home shelves fed from
/// local listening sessions, analytics summaries, listening history, liked
/// tracks, library playlists, and pins.
///
/// Ownership: `lib/state/models/`. Pure Dart / Foundation-only; zero UI imports.
library;

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/analytics/analytics_models.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/state/models/home_layout.dart';

@immutable
final class SmartHomeShelfData {
  const SmartHomeShelfData({
    required this.key,
    this.items = const <FeedItem>[],
    this.previewThumbs = const <String>[],
    this.isArtistShelf = false,
  });

  final String key;
  final List<FeedItem> items;
  final List<String> previewThumbs;
  final bool isArtistShelf;

  bool get hasItems => items.isNotEmpty;
}

abstract final class HomeSmartShelvesBuilder {
  static const int _maxItemsPerShelf = 14;

  static String _norm(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static String _primaryArtist(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return trimmed
        .split(
          RegExp(
            r'\s*(?:,|&|•|·|×)\s*|\s+(?:feat\.?|ft\.?|x)\s+',
            caseSensitive: false,
          ),
        )
        .first
        .replaceFirst(RegExp(r'\s*-\s*topic$', caseSensitive: false), '')
        .trim();
  }

  static String _itemIdentity(FeedItem item) => switch (item) {
    FeedTrack(:final track) => 't:${track.videoId}',
    FeedAlbum(:final browseId, :final album) =>
      'al:${browseId.isNotEmpty ? browseId : _norm(album.name)}',
    FeedArtist(:final browseId, :final name) =>
      'ar:${browseId.isNotEmpty ? browseId : _norm(name)}',
    FeedPlaylist(:final browseId, :final title) =>
      'p:${browseId.isNotEmpty ? browseId : _norm(title)}',
  };

  /// Computes all 7 smart local shelves synchronously from in-memory local state.
  static Map<String, SmartHomeShelfData> build({
    required HomeFeed? feed,
    HomeFeed? exploreFeed,
    required List<ListeningSessionRecord> homeSessions,
    required AnalyticsSummary analyticsSummary,
    required ArtistProfileCacheEntry? Function(String artistName)
    artistProfileLookup,
    HomeFeed? listeningHistory,
    List<Track> likedTracks = const <Track>[],
    required List<Track> pinnedTracks,
    required List<LibraryPlaylist> userPinnedPlaylists,
    required List<LibraryPlaylist> allPlaylists,
    required String? Function(String playlistId) playlistCoverLookup,
    DateTime? now,
  }) {
    final currentNow = now ?? DateTime.now();

    // Build lookup indexes from all known local/cached tracks so sessions and
    // top tracks can resolve rich album metadata and thumbnails cleanly.
    final knownTracksByVideoId = <String, Track>{};
    final knownArtistThumbs = <String, String>{};
    final knownArtistBrowseIds = <String, String>{};

    void indexTrack(Track track) {
      final existing = knownTracksByVideoId[track.videoId];
      // Prefer whichever Track instance carries an AlbumRef / richer thumbs.
      if (existing == null ||
          (existing.album == null && track.album != null) ||
          (existing.thumbnails.isEmpty && track.thumbnails.isNotEmpty)) {
        knownTracksByVideoId[track.videoId] = track;
      }
      final primary = _norm(_primaryArtist(track.artistLabel));
      if (primary.isNotEmpty) {
        final aid = track.artists.firstOrNull?.id?.trim();
        if (aid != null && aid.isNotEmpty) {
          knownArtistBrowseIds.putIfAbsent(primary, () => aid);
        }
      }
    }

    void indexFeed(HomeFeed? target) {
      if (target == null) return;
      for (final row in target.rows) {
        for (final item in row.items) {
          switch (item) {
            case FeedTrack(:final track):
              indexTrack(track);
            case FeedArtist(:final browseId, :final name):
              final primary = _norm(_primaryArtist(name));
              if (primary.isNotEmpty) {
                if (browseId.isNotEmpty) {
                  knownArtistBrowseIds.putIfAbsent(primary, () => browseId);
                }
                final thumb = DiscoveredHomeShelf.bestItemThumbUrl(item);
                if (thumb != null) {
                  knownArtistThumbs.putIfAbsent(primary, () => thumb);
                }
              }
            case FeedAlbum(:final artistName, :final artistBrowseId):
              final primary = _norm(_primaryArtist(artistName ?? ''));
              if (primary.isNotEmpty &&
                  artistBrowseId != null &&
                  artistBrowseId.isNotEmpty) {
                knownArtistBrowseIds.putIfAbsent(primary, () => artistBrowseId);
              }
            case FeedPlaylist():
              break;
          }
        }
      }
    }

    indexFeed(feed);
    indexFeed(listeningHistory);
    indexFeed(exploreFeed);
    for (final track in likedTracks) {
      indexTrack(track);
    }
    for (final track in pinnedTracks) {
      indexTrack(track);
    }

    final userArtists = _collectUserArtists(
      homeSessions: homeSessions,
      analyticsSummary: analyticsSummary,
      listeningHistory: listeningHistory,
      likedTracks: likedTracks,
      pinnedTracks: pinnedTracks,
    );

    // 1. Öne çıkanlar (`local:highlights`): round-robin picks from YT shelves below.
    final highlightsItems = _buildHighlights(feed);

    // 2. Yeniden dinleyin (`local:recent_collections`): recently listened albums & playlists.
    final recentCollections = _buildRecentCollections(
      homeSessions: homeSessions,
      listeningHistory: listeningHistory,
      knownTracksByVideoId: knownTracksByVideoId,
      allPlaylists: allPlaylists,
      playlistCoverLookup: playlistCoverLookup,
    );

    // 3. Bu haftaki sanatçıların (`local:weekly_artists`): most-listened artists.
    final weeklyArtists = _buildWeeklyArtists(
      homeSessions: homeSessions,
      analyticsSummary: analyticsSummary,
      artistProfileLookup: artistProfileLookup,
      knownArtistThumbs: knownArtistThumbs,
      knownArtistBrowseIds: knownArtistBrowseIds,
      now: currentNow,
    );

    // 4. Sık dönenler (`local:heavy_rotation`): albums returned to repeatedly.
    final heavyRotation = _buildHeavyRotationAlbums(
      feed: feed,
      homeSessions: homeSessions,
      analyticsSummary: analyticsSummary,
      listeningHistory: listeningHistory,
      likedTracks: likedTracks,
      knownTracksByVideoId: knownTracksByVideoId,
      userArtists: userArtists,
    );

    // 5. Sanatçılarından en yeniler (`local:new_from_artists`): new music from listened/liked artists.
    final newFromArtists = _buildNewFromYourArtists(
      feed: feed,
      exploreFeed: exploreFeed,
      homeSessions: homeSessions,
      listeningHistory: listeningHistory,
      userArtists: userArtists,
    );

    // 6. Bu saatlerde (`local:time_of_day`): tracks listened around current hour of day.
    final timeOfDay = _buildTimeOfDay(
      homeSessions: homeSessions,
      knownTracksByVideoId: knownTracksByVideoId,
      now: currentNow,
    );

    // 7. Kısayollar (`local:shortcuts`): pinned tracks, pinned playlists, and top library shortcuts.
    final shortcuts = _buildShortcuts(
      pinnedTracks: pinnedTracks,
      userPinnedPlaylists: userPinnedPlaylists,
      allPlaylists: allPlaylists,
      playlistCoverLookup: playlistCoverLookup,
    );

    SmartHomeShelfData wrap(
      String key,
      List<FeedItem> items, {
      bool isArtistShelf = false,
    }) {
      final immutableItems = List<FeedItem>.unmodifiable(items);
      return SmartHomeShelfData(
        key: key,
        items: immutableItems,
        previewThumbs: DiscoveredHomeShelf.extractPreviewThumbs(immutableItems),
        isArtistShelf: isArtistShelf,
      );
    }

    return Map<String, SmartHomeShelfData>.unmodifiable({
      HomeShelfKey.localHighlights: wrap(
        HomeShelfKey.localHighlights,
        highlightsItems,
      ),
      HomeShelfKey.localRecentCollections: wrap(
        HomeShelfKey.localRecentCollections,
        recentCollections,
      ),
      HomeShelfKey.localWeeklyArtists: wrap(
        HomeShelfKey.localWeeklyArtists,
        weeklyArtists,
        isArtistShelf: true,
      ),
      HomeShelfKey.localHeavyRotation: wrap(
        HomeShelfKey.localHeavyRotation,
        heavyRotation,
      ),
      HomeShelfKey.localNewFromArtists: wrap(
        HomeShelfKey.localNewFromArtists,
        newFromArtists,
      ),
      HomeShelfKey.localTimeOfDay: wrap(HomeShelfKey.localTimeOfDay, timeOfDay),
      HomeShelfKey.localShortcuts: wrap(HomeShelfKey.localShortcuts, shortcuts),
    });
  }

  static Iterable<String> _artistTokens(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return const <String>[];
    const ignoredTokens = {
      'unknown artist',
      'album',
      'ep',
      'single',
      'song',
      'video',
      'playlist',
      'albüm',
      'tekli',
      'şarkı',
    };
    final out = <String>[];
    final parts = trimmed.split(
      RegExp(
        r'\s*(?:,|&|•|·|×)\s*|\s+(?:feat\.?|ft\.?|x)\s+',
        caseSensitive: false,
      ),
    );
    for (final part in parts) {
      final cleaned = _norm(
        part.replaceFirst(RegExp(r'\s*-\s*topic$', caseSensitive: false), ''),
      );
      if (cleaned.isEmpty || ignoredTokens.contains(cleaned)) continue;
      if (RegExp(r'^\d{4}$').hasMatch(cleaned)) continue;
      out.add(cleaned);
    }
    return out;
  }

  static ({Set<String> names, Set<String> ids}) _collectUserArtists({
    required List<ListeningSessionRecord> homeSessions,
    required AnalyticsSummary analyticsSummary,
    required HomeFeed? listeningHistory,
    required List<Track> likedTracks,
    required List<Track> pinnedTracks,
  }) {
    final names = <String>{};
    final ids = <String>{};

    void addNameString(String? raw) {
      for (final token in _artistTokens(raw)) {
        names.add(token);
      }
    }

    void addTrack(Track track) {
      for (final artist in track.artists) {
        addNameString(artist.name);
        final id = artist.id?.trim() ?? '';
        if (id.isNotEmpty) ids.add(id);
      }
      addNameString(track.artistLabel);
    }

    for (final session in homeSessions) {
      addNameString(session.artistLabel);
    }
    for (final top in analyticsSummary.topArtists) {
      addNameString(top.artistName);
    }
    for (final track in likedTracks) {
      addTrack(track);
    }
    for (final pinned in pinnedTracks) {
      addTrack(pinned);
    }
    if (listeningHistory != null) {
      for (final row in listeningHistory.rows) {
        for (final item in row.items) {
          if (item is FeedTrack) {
            addTrack(item.track);
          }
        }
      }
    }
    return (names: names, ids: ids);
  }

  static bool _trackMatchesUserArtists(
    Track track,
    ({Set<String> names, Set<String> ids}) userArtists,
  ) {
    for (final artist in track.artists) {
      final id = artist.id?.trim() ?? '';
      if (id.isNotEmpty && userArtists.ids.contains(id)) return true;
      for (final token in _artistTokens(artist.name)) {
        if (userArtists.names.contains(token)) return true;
      }
    }
    for (final token in _artistTokens(track.artistLabel)) {
      if (userArtists.names.contains(token)) return true;
    }
    return false;
  }

  static bool _albumMatchesUserArtists(
    FeedAlbum item,
    ({Set<String> names, Set<String> ids}) userArtists,
  ) {
    final browseId = item.artistBrowseId?.trim() ?? '';
    if (browseId.isNotEmpty && userArtists.ids.contains(browseId)) return true;
    for (final token in _artistTokens(item.artistName)) {
      if (userArtists.names.contains(token)) return true;
    }
    for (final token in _artistTokens(item.subtitle)) {
      if (userArtists.names.contains(token)) return true;
    }
    return false;
  }

  static List<FeedItem> _buildHighlights(HomeFeed? feed) {
    if (feed == null || feed.rows.length < 2) return const [];
    final picks = <FeedItem>[];
    final seen = <String>{};
    for (var pass = 0; pass < 2 && picks.length < _maxItemsPerShelf; pass++) {
      for (final row in feed.rows) {
        if (picks.length >= _maxItemsPerShelf) break;
        if (row.items.length <= pass) continue;
        final candidate = row.items[pass];
        if (seen.add(_itemIdentity(candidate))) {
          picks.add(candidate);
        }
      }
    }
    return picks;
  }

  static List<FeedItem> _buildRecentCollections({
    required List<ListeningSessionRecord> homeSessions,
    required HomeFeed? listeningHistory,
    required Map<String, Track> knownTracksByVideoId,
    required List<LibraryPlaylist> allPlaylists,
    required String? Function(String playlistId) playlistCoverLookup,
  }) {
    final result = <FeedItem>[];
    final seenAlbums = <String>{};

    void maybeAddAlbumFromTrack(Track track) {
      if (result.length >= _maxItemsPerShelf) return;
      final album = track.album;
      if (album == null) return;
      final albumId = album.id?.trim() ?? '';
      final albumName = album.name.trim();
      if (albumId.isEmpty || albumName.isEmpty) return;
      if (!seenAlbums.add(albumId)) return;
      result.add(
        FeedAlbum(
          browseId: albumId,
          album: album,
          thumbnails: track.thumbnails,
          artistName: track.artistLabel.isNotEmpty ? track.artistLabel : null,
          artistBrowseId: track.artists.firstOrNull?.id,
        ),
      );
    }

    // 1. Recent listening sessions enriched with known album refs.
    final sortedSessions = List<ListeningSessionRecord>.of(homeSessions)
      ..sort((a, b) => b.startedAtMs.compareTo(a.startedAtMs));
    for (final session in sortedSessions) {
      final known = knownTracksByVideoId[session.videoId];
      if (known != null) {
        maybeAddAlbumFromTrack(known);
      }
    }

    // 2. Remote YouTube Music listening history albums.
    if (listeningHistory != null) {
      for (final row in listeningHistory.rows) {
        for (final item in row.items) {
          if (item is FeedTrack) {
            maybeAddAlbumFromTrack(item.track);
          }
        }
      }
    }

    // 3. Recently engaged playlists once listening activity exists.
    if (homeSessions.isNotEmpty || result.isNotEmpty) {
      final seenPlaylists = <String>{};
      for (final pl in allPlaylists) {
        if (result.length >= _maxItemsPerShelf) break;
        if (pl.isLikedMusic) continue;
        if (!pl.isPinned && !pl.canManage) continue;
        if (!seenPlaylists.add(pl.browseId)) continue;
        final customCover = playlistCoverLookup(pl.playlistId);
        final thumbs = customCover != null && customCover.isNotEmpty
            ? [Thumbnail(url: customCover, width: 226, height: 226)]
            : pl.thumbnails;
        result.add(
          FeedPlaylist(
            browseId: pl.browseId,
            title: pl.title,
            thumbnails: thumbs,
            subtitle: pl.subtitle.isNotEmpty ? pl.subtitle : null,
          ),
        );
      }
    }

    return result;
  }

  static List<FeedItem> _buildWeeklyArtists({
    required List<ListeningSessionRecord> homeSessions,
    required AnalyticsSummary analyticsSummary,
    required ArtistProfileCacheEntry? Function(String artistName)
    artistProfileLookup,
    required Map<String, String> knownArtistThumbs,
    required Map<String, String> knownArtistBrowseIds,
    required DateTime now,
  }) {
    final weekCutoffMs = now
        .subtract(const Duration(days: 7))
        .millisecondsSinceEpoch;
    final weeklyScores = <String, ({String display, int ms, int plays})>{};

    for (final session in homeSessions) {
      if (session.startedAtMs < weekCutoffMs) continue;
      final primary = _primaryArtist(session.artistLabel ?? '');
      final key = _norm(primary);
      if (key.isEmpty || key == 'unknown artist') continue;
      final prev = weeklyScores[key];
      weeklyScores[key] = (
        display: prev?.display ?? primary,
        ms: (prev?.ms ?? 0) + (session.activeMs > 0 ? session.activeMs : 1),
        plays: (prev?.plays ?? 0) + 1,
      );
    }

    // Fallback to AnalyticsSummary topArtists when weekly session list has none
    // yet (e.g. sessions older than 7 days or aggregated summary already loaded).
    if (weeklyScores.isEmpty) {
      for (final top in analyticsSummary.topArtists) {
        final primary = _primaryArtist(top.artistName);
        final key = _norm(primary);
        if (key.isEmpty || key == 'unknown artist') continue;
        weeklyScores[key] = (
          display: primary,
          ms: top.totalListenedMs > 0 ? top.totalListenedMs : top.plays,
          plays: top.plays,
        );
      }
    }

    if (weeklyScores.isEmpty) return const [];
    final ranked = weeklyScores.entries.toList(growable: false)
      ..sort((a, b) {
        final byMs = b.value.ms.compareTo(a.value.ms);
        if (byMs != 0) return byMs;
        return b.value.plays.compareTo(a.value.plays);
      });

    final result = <FeedItem>[];
    for (final entry in ranked.take(_maxItemsPerShelf)) {
      final name = entry.value.display;
      final key = entry.key;
      final cached = artistProfileLookup(name);
      final browseId = cached?.browseId ?? knownArtistBrowseIds[key] ?? '';
      final avatarUrl = cached?.avatarUrl ?? knownArtistThumbs[key];
      result.add(
        FeedArtist(
          browseId: browseId,
          name: name,
          thumbnails: avatarUrl != null && avatarUrl.isNotEmpty
              ? [Thumbnail(url: avatarUrl, width: 226, height: 226)]
              : const [],
        ),
      );
    }
    return result;
  }

  static List<FeedItem> _buildHeavyRotationAlbums({
    required HomeFeed? feed,
    required List<ListeningSessionRecord> homeSessions,
    required AnalyticsSummary analyticsSummary,
    required HomeFeed? listeningHistory,
    required List<Track> likedTracks,
    required Map<String, Track> knownTracksByVideoId,
    required ({Set<String> names, Set<String> ids}) userArtists,
  }) {
    final counts = <String, ({FeedAlbum album, int score, int ms})>{};

    void countTrack(Track track, {required int weight, required int activeMs}) {
      final album = track.album;
      if (album == null) return;
      final albumId = album.id?.trim() ?? '';
      final albumName = album.name.trim();
      if (albumId.isEmpty || albumName.isEmpty) return;
      final prev = counts[albumId];
      counts[albumId] = (
        album:
            prev?.album ??
            FeedAlbum(
              browseId: albumId,
              album: album,
              thumbnails: track.thumbnails,
              artistName: track.artistLabel.isNotEmpty
                  ? track.artistLabel
                  : null,
              artistBrowseId: track.artists.firstOrNull?.id,
            ),
        score: (prev?.score ?? 0) + weight,
        ms: (prev?.ms ?? 0) + activeMs,
      );
    }

    // 1. Local active listening sessions (highest signal).
    for (final session in homeSessions) {
      final known = knownTracksByVideoId[session.videoId];
      if (known != null) {
        countTrack(known, weight: 2, activeMs: session.activeMs);
      }
    }

    // 2. Aggregated analytics top tracks.
    for (final top in analyticsSummary.topTracks) {
      final known = knownTracksByVideoId[top.videoId];
      if (known != null) {
        countTrack(
          known,
          weight: top.plays.clamp(1, 10),
          activeMs: top.totalListenedMs,
        );
      }
    }

    // 3. Remote YouTube Music listening history (always merged, never skipped).
    if (listeningHistory != null) {
      for (final row in listeningHistory.rows) {
        for (final item in row.items) {
          if (item is FeedTrack) {
            countTrack(item.track, weight: 1, activeMs: 1);
          }
        }
      }
    }

    // 4. Liked tracks grouped by album (multiple liked tracks from the same
    //    album indicate strong repeat affinity).
    final likedAlbumCounts = <String, int>{};
    final likedAlbumSamples = <String, Track>{};
    for (final track in likedTracks) {
      final albumId = track.album?.id?.trim() ?? '';
      final albumName = track.album?.name.trim() ?? '';
      if (albumId.isEmpty || albumName.isEmpty) continue;
      likedAlbumCounts[albumId] = (likedAlbumCounts[albumId] ?? 0) + 1;
      likedAlbumSamples.putIfAbsent(albumId, () => track);
    }
    for (final entry in likedAlbumCounts.entries) {
      if (entry.value >= 2) {
        countTrack(
          likedAlbumSamples[entry.key]!,
          weight: entry.value,
          activeMs: 0,
        );
      }
    }

    final ranked =
        counts.values.where((entry) => entry.score >= 2).toList(growable: false)
          ..sort((a, b) {
            final byScore = b.score.compareTo(a.score);
            if (byScore != 0) return byScore;
            return b.ms.compareTo(a.ms);
          });

    final result = <FeedItem>[];
    final seenAlbumIds = <String>{};
    for (final entry in ranked.take(_maxItemsPerShelf)) {
      if (seenAlbumIds.add(entry.album.browseId)) {
        result.add(entry.album);
      }
    }

    // 5. Enrich with FeedAlbum cards from personal/recommended Home shelves
    //    matching the user's listened/liked artists when fewer than 8 albums
    //    accumulated from track-level AlbumRefs.
    final hasUserSignals =
        userArtists.names.isNotEmpty || userArtists.ids.isNotEmpty;
    if (result.length < 8 && feed != null && hasUserSignals) {
      const albumRelevantShelves = {
        'shelf:listen_again',
        'shelf:replay',
        'shelf:forgotten_favorites',
        'shelf:from_your_library',
        'shelf:keep_listening',
        'shelf:albums_for_you',
        'shelf:recommended_albums',
        'shelf:favorites',
      };
      for (final row in feed.rows) {
        if (result.length >= _maxItemsPerShelf) break;
        final rowKey = HomeShelfKey.canonicalKeyForTitle(row.title);
        final isPersonalRow = albumRelevantShelves.contains(rowKey);
        for (final item in row.items) {
          if (result.length >= _maxItemsPerShelf) break;
          if (item is! FeedAlbum) continue;
          if (item.browseId.isEmpty || seenAlbumIds.contains(item.browseId)) {
            continue;
          }
          if (isPersonalRow || _albumMatchesUserArtists(item, userArtists)) {
            seenAlbumIds.add(item.browseId);
            result.add(item);
          }
        }
      }
    }

    // 6. If still fewer than 6 albums and we have single-play history albums,
    //    include those so the shelf feels complete instead of showing 1 cover.
    if (result.length < 6 && counts.isNotEmpty) {
      final remainder =
          counts.values
              .where((e) => !seenAlbumIds.contains(e.album.browseId))
              .toList(growable: false)
            ..sort((a, b) => b.ms.compareTo(a.ms));
      for (final entry in remainder) {
        if (result.length >= 8) break;
        if (seenAlbumIds.add(entry.album.browseId)) {
          result.add(entry.album);
        }
      }
    }

    // 6b. If still fewer than 6 albums and the user has liked tracks belonging
    //     to albums, include those liked albums so the shelf never stalls at
    //     a single cover when the user has plenty of liked music.
    if (result.length < 6 && likedAlbumSamples.isNotEmpty) {
      for (final entry in likedAlbumSamples.entries) {
        if (result.length >= 8) break;
        final albumId = entry.key;
        if (seenAlbumIds.contains(albumId)) continue;
        final track = entry.value;
        final album = track.album;
        if (album == null) continue;
        seenAlbumIds.add(albumId);
        result.add(
          FeedAlbum(
            browseId: albumId,
            album: album,
            thumbnails: track.thumbnails,
            artistName: track.artistLabel.isNotEmpty ? track.artistLabel : null,
            artistBrowseId: track.artists.firstOrNull?.id,
          ),
        );
      }
    }

    return result;
  }

  static List<FeedItem> _buildNewFromYourArtists({
    required HomeFeed? feed,
    required HomeFeed? exploreFeed,
    required List<ListeningSessionRecord> homeSessions,
    required HomeFeed? listeningHistory,
    required ({Set<String> names, Set<String> ids}) userArtists,
  }) {
    if (userArtists.names.isEmpty && userArtists.ids.isEmpty) return const [];

    bool isPriorityReleaseShelf(String rawTitle) {
      final key = HomeShelfKey.canonicalKeyForTitle(rawTitle);
      return key == 'shelf:new_releases' ||
          key == 'shelf:new_release_albums' ||
          key == 'shelf:new_music_videos' ||
          key == 'shelf:albums_for_you' ||
          key == 'shelf:recommended_albums' ||
          key.startsWith('pattern:more_from:') ||
          rawTitle.toLowerCase().contains('new') ||
          rawTitle.toLowerCase().contains('fresh') ||
          rawTitle.toLowerCase().contains('yeni');
    }

    bool isPersonalizedReleaseShelf(String rawTitle) {
      final key = HomeShelfKey.canonicalKeyForTitle(rawTitle);
      return key == 'shelf:new_releases' ||
          key == 'shelf:new_release_albums' ||
          key == 'shelf:new_music_videos' ||
          key == 'shelf:albums_for_you' ||
          key == 'shelf:recommended_albums';
    }

    bool shelfTargetsUserArtist(String rawTitle) {
      final key = HomeShelfKey.canonicalKeyForTitle(rawTitle);
      if (key.startsWith('pattern:more_from:')) {
        final target = key.substring('pattern:more_from:'.length).trim();
        return target.isNotEmpty && userArtists.names.contains(target);
      }
      return false;
    }

    final playedVideoIds = <String>{
      for (final s in homeSessions) s.videoId,
      if (listeningHistory != null)
        for (final row in listeningHistory.rows)
          for (final item in row.items)
            if (item is FeedTrack) item.track.videoId,
    };
    final matched = <FeedItem>[];
    final seen = <String>{};

    bool matchesArtist(FeedItem item) => switch (item) {
      FeedTrack(:final track) => _trackMatchesUserArtists(track, userArtists),
      FeedAlbum() => _albumMatchesUserArtists(item, userArtists),
      _ => false,
    };

    void scanFeed(
      HomeFeed? target, {
      required bool priorityShelvesOnly,
      bool unplayedOnly = false,
      bool albumsOnly = false,
      bool personalizedReleaseFallback = false,
    }) {
      if (target == null) return;
      for (final row in target.rows) {
        if (personalizedReleaseFallback) {
          if (!isPersonalizedReleaseShelf(row.title)) continue;
        } else if (priorityShelvesOnly && !isPriorityReleaseShelf(row.title)) {
          continue;
        }
        final wholeShelfMatches =
            personalizedReleaseFallback || shelfTargetsUserArtist(row.title);
        for (final item in row.items) {
          final cap = personalizedReleaseFallback ? 8 : _maxItemsPerShelf;
          if (matched.length >= cap) return;
          if (albumsOnly) {
            if (item is! FeedAlbum) continue;
          } else if (item is! FeedTrack && item is! FeedAlbum) {
            continue;
          }
          if (unplayedOnly &&
              item is FeedTrack &&
              playedVideoIds.contains(item.track.videoId)) {
            continue;
          }
          if (!wholeShelfMatches && !matchesArtist(item)) continue;
          if (seen.add(_itemIdentity(item))) {
            matched.add(item);
          }
        }
      }
    }

    // Pass 1: Direct hits in New Releases / Fresh / Recommended Albums / More from <Artist>.
    scanFeed(feed, priorityShelvesOnly: true);
    scanFeed(exploreFeed, priorityShelvesOnly: true);

    // Pass 2: Unplayed tracks & albums from the user's artists across the rest of Home/Explore.
    if (matched.length < 8) {
      scanFeed(feed, priorityShelvesOnly: false, unplayedOnly: true);
      scanFeed(exploreFeed, priorityShelvesOnly: false, unplayedOnly: true);
    }

    // Pass 3: Remaining albums from the user's artists across Home/Explore.
    if (matched.length < 6) {
      scanFeed(feed, priorityShelvesOnly: false, albumsOnly: true);
      scanFeed(exploreFeed, priorityShelvesOnly: false, albumsOnly: true);
    }

    // Pass 4: Personalized YouTube Music release shelves fallback (handles
    // alternate-script artist names like Korean/Japanese vs Romanized).
    if (matched.length < 4) {
      scanFeed(
        feed,
        priorityShelvesOnly: true,
        personalizedReleaseFallback: true,
      );
      scanFeed(
        exploreFeed,
        priorityShelvesOnly: true,
        personalizedReleaseFallback: true,
      );
    }

    return matched;
  }

  static List<FeedItem> _buildTimeOfDay({
    required List<ListeningSessionRecord> homeSessions,
    required Map<String, Track> knownTracksByVideoId,
    required DateTime now,
  }) {
    if (homeSessions.isEmpty) return const [];
    final currentHour = now.hour;

    bool withinWindow(int hour) {
      final diff = (hour - currentHour).abs();
      final circularDiff = diff > 12 ? 24 - diff : diff;
      return circularDiff <= 2;
    }

    final scored =
        <String, ({ListeningSessionRecord latest, int plays, int ms})>{};
    for (final session in homeSessions) {
      final localHour = DateTime.fromMillisecondsSinceEpoch(session.startedAtMs)
          .hour;
      if (!withinWindow(localHour)) continue;
      final prev = scored[session.videoId];
      scored[session.videoId] = (
        latest: prev == null || session.startedAtMs > prev.latest.startedAtMs
            ? session
            : prev.latest,
        plays: (prev?.plays ?? 0) + 1,
        ms: (prev?.ms ?? 0) + session.activeMs,
      );
    }

    if (scored.isEmpty) return const [];
    final ranked = scored.values.toList(growable: false)
      ..sort((a, b) {
        final byPlays = b.plays.compareTo(a.plays);
        if (byPlays != 0) return byPlays;
        return b.latest.startedAtMs.compareTo(a.latest.startedAtMs);
      });

    final result = <FeedItem>[];
    for (final entry in ranked.take(_maxItemsPerShelf)) {
      final session = entry.latest;
      final known = knownTracksByVideoId[session.videoId];
      final track =
          known ??
          Track(
            videoId: session.videoId,
            title: session.title.isNotEmpty ? session.title : session.videoId,
            artists: (session.artistLabel ?? '').trim().isNotEmpty
                ? [ArtistRef(name: session.artistLabel!.trim())]
                : const [],
            duration: Duration(milliseconds: session.trackDurationMs),
          );
      result.add(FeedTrack(track: track));
    }
    return result;
  }

  static List<FeedItem> _buildShortcuts({
    required List<Track> pinnedTracks,
    required List<LibraryPlaylist> userPinnedPlaylists,
    required List<LibraryPlaylist> allPlaylists,
    required String? Function(String playlistId) playlistCoverLookup,
  }) {
    final result = <FeedItem>[];
    final seen = <String>{};

    void addPlaylist(LibraryPlaylist pl) {
      if (result.length >= _maxItemsPerShelf) return;
      final customCover = playlistCoverLookup(pl.playlistId);
      final thumbs = customCover != null && customCover.isNotEmpty
          ? [Thumbnail(url: customCover, width: 226, height: 226)]
          : pl.thumbnails;
      final item = FeedPlaylist(
        browseId: pl.browseId,
        title: pl.title,
        thumbnails: thumbs,
        subtitle: pl.subtitle.isNotEmpty ? pl.subtitle : null,
      );
      if (seen.add(_itemIdentity(item))) {
        result.add(item);
      }
    }

    // 1. Explicitly pinned tracks.
    for (final track in pinnedTracks) {
      if (result.length >= _maxItemsPerShelf) break;
      final item = FeedTrack(track: track);
      if (seen.add(_itemIdentity(item))) {
        result.add(item);
      }
    }

    // 2. Explicitly sidebar-pinned playlists/albums.
    for (final pl in userPinnedPlaylists) {
      addPlaylist(pl);
    }

    // 3. Top library/sidebar playlists (Liked Music, owned playlists, saved
    //    playlists) so Shortcuts provides fast 1-click access to multiple items.
    for (final pl in allPlaylists) {
      if (result.length >= _maxItemsPerShelf) break;
      if (pl.isLikedMusic || pl.isPinned || pl.canManage) {
        addPlaylist(pl);
      }
    }
    for (final pl in allPlaylists) {
      if (result.length >= _maxItemsPerShelf) break;
      addPlaylist(pl);
    }

    return result;
  }
}
