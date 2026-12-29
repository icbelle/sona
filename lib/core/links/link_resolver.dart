/// Link resolver turning parsed YouTube, YouTube Music, Spotify, and Apple Music
/// URLs into hydrated playable targets, albums, or artists.
///
/// Ownership: `lib/core/links/`. Confines InnerTube adapter & external metadata
/// calls cleanly inside core.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/innertube/player_adapter.dart';
import 'package:ytmusic_client/core/innertube/radio_adapter.dart';
import 'package:ytmusic_client/core/innertube/search_adapter.dart';
import 'package:ytmusic_client/core/links/external_music_service.dart';
import 'package:ytmusic_client/core/links/link_parser.dart';
import 'package:ytmusic_client/core/storage/track_dao.dart';

final class ResolvedLinkTarget {
  ResolvedLinkTarget({
    required this.parsed,
    this.track,
    List<Track> playlistTracks = const [],
    this.continuation,
    this.radioPage,
    this.artistBrowseId,
    this.artistName,
    this.albumBrowseId,
    this.albumTitle,
    List<Thumbnail> albumThumbnails = const [],
    this.displayTitle,
  }) : playlistTracks = List<Track>.unmodifiable(playlistTracks),
       albumThumbnails = List<Thumbnail>.unmodifiable(albumThumbnails);

  final ParsedLink parsed;
  final Track? track;
  final List<Track> playlistTracks;
  final String? continuation;

  /// Optional pre-fetched watch-next / radio page captured during single-track
  /// hydration so `QueueState.startRadio` can populate `UP NEXT` with zero
  /// duplicate `/next` round-trips.
  final RadioPage? radioPage;

  /// Resolved YouTube Music artist channel (`UC...` / `MPLA...`) for external
  /// Spotify / Apple Music artist links.
  final String? artistBrowseId;
  final String? artistName;

  /// Resolved YouTube Music album browse ID (`MPREb_...`) for external
  /// Spotify / Apple Music album links.
  final String? albumBrowseId;
  final String? albumTitle;
  final List<Thumbnail> albumThumbnails;

  /// Optional human-readable label for banners (e.g. playlist/album/artist name).
  final String? displayTitle;

  bool get isArtist => artistBrowseId != null && artistBrowseId!.isNotEmpty;
  bool get isAlbum => albumBrowseId != null && albumBrowseId!.isNotEmpty;

  bool get isPlaylist =>
      (parsed.kind == ParsedLinkKind.playlist ||
          parsed.kind == ParsedLinkKind.browse ||
          parsed.kind == ParsedLinkKind.album) &&
      playlistTracks.isNotEmpty;
}

final class LinkResolver {
  const LinkResolver({
    required this.browseAdapter,
    this.trackDao,
    this.radioAdapter,
    this.playerAdapter,
    this.searchAdapter,
    this.httpClient,
    this.externalMusicService,
  });

  static const Duration _oEmbedTimeout = Duration(seconds: 4);

  final BrowseAdapter browseAdapter;
  final TrackDao? trackDao;
  final RadioAdapter? radioAdapter;
  final PlayerAdapter? playerAdapter;
  final SearchAdapter? searchAdapter;
  final http.Client? httpClient;
  final ExternalMusicService? externalMusicService;

  ExternalMusicService? get _effectiveExternalService {
    if (externalMusicService != null) return externalMusicService;
    if (httpClient != null) {
      return ExternalMusicService(
        httpClient: httpClient!,
        searchAdapter: searchAdapter,
      );
    }
    return null;
  }

  /// Returns `true` when [track] looks like an unhydrated placeholder stub
  /// (e.g. `'Video <id>'` or missing artist/duration/thumbnails).
  static bool isStubTrack(Track track) {
    final trimmedTitle = track.title.trim();
    if (trimmedTitle.isEmpty ||
        trimmedTitle == track.videoId ||
        trimmedTitle == 'Video ${track.videoId}') {
      return true;
    }
    return false;
  }

  static bool _needsEnrichment(Track track) =>
      isStubTrack(track) ||
      track.artists.isEmpty ||
      track.duration <= Duration.zero ||
      track.thumbnails.isEmpty;

  Future<ResolvedLinkTarget> resolve(ParsedLink parsed) async {
    if (parsed.isExternal) {
      return _resolveExternalLink(parsed);
    }

    switch (parsed.kind) {
      case ParsedLinkKind.track:
        final videoId = parsed.videoId;
        if (videoId == null || videoId.isEmpty) {
          throw const FormatException('Parsed track link has no videoId.');
        }
        return _resolveTrackLink(parsed, videoId);

      case ParsedLinkKind.playlist:
        final playlistId = parsed.playlistId;
        if (playlistId == null || playlistId.isEmpty) {
          throw const FormatException(
            'Parsed playlist link has no playlistId.',
          );
        }
        final page = await browseAdapter.fetchAllPlaylistTracks(playlistId);
        if (page.tracks.isEmpty) {
          throw FormatException(
            'Playlist $playlistId returned no playable tracks.',
          );
        }
        return ResolvedLinkTarget(
          parsed: parsed,
          track: page.tracks.first,
          playlistTracks: page.tracks,
          continuation: page.continuation,
        );

      case ParsedLinkKind.channel:
        final browseId = parsed.browseId?.trim() ?? '';
        if (browseId.isNotEmpty) {
          return ResolvedLinkTarget(
            parsed: parsed,
            artistBrowseId: browseId,
            artistName: browseId,
          );
        }
        throw FormatException(
          'Channel links (${parsed.browseId}) are not directly playable as tracks/playlists.',
        );

      case ParsedLinkKind.browse:
        final browseId = parsed.browseId?.trim() ?? '';
        final isPlayableBrowse =
            browseId.startsWith('MPRE') ||
            browseId.startsWith('MPSPP') ||
            browseId.startsWith('VL') ||
            browseId.startsWith('OLAK') ||
            browseId.startsWith('PL') ||
            browseId.startsWith('RD');
        if (isPlayableBrowse) {
          final page = await browseAdapter.fetchAllPlaylistTracks(browseId);
          if (page.tracks.isEmpty) {
            throw FormatException(
              'Browse target $browseId returned no playable tracks.',
            );
          }
          return ResolvedLinkTarget(
            parsed: parsed,
            track: page.tracks.first,
            playlistTracks: page.tracks,
            continuation: page.continuation,
          );
        }
        throw FormatException(
          'Browse links (${parsed.browseId}) are not directly playable as tracks/playlists.',
        );

      case ParsedLinkKind.album:
      case ParsedLinkKind.artist:
      case ParsedLinkKind.shortLink:
      case ParsedLinkKind.unsupported:
        throw FormatException(
          parsed.errorReason ?? 'Unsupported URL: ${parsed.rawInput}',
        );
    }
  }

  Future<ResolvedLinkTarget> _resolveExternalLink(ParsedLink parsed) async {
    final ext = _effectiveExternalService;
    if (ext == null || ext.searchAdapter == null) {
      throw const FormatException(
        'External music link resolution is not configured.',
      );
    }

    final effective = parsed.kind == ParsedLinkKind.shortLink
        ? await ext.expandShortLink(parsed)
        : parsed;

    switch (effective.kind) {
      case ParsedLinkKind.track:
        final info = await ext.fetchTrack(effective);
        final matched = await ext.matchTrack(info);
        if (matched == null) {
          throw FormatException(
            'Could not find "${info.title}" on YouTube Music.',
          );
        }
        return _resolveTrackLink(effective, matched.videoId);

      case ParsedLinkKind.album:
        final albumInfo = await ext.fetchAlbum(effective);
        final matchedAlbum = await ext.matchAlbum(albumInfo);
        if (matchedAlbum != null && matchedAlbum.browseId.isNotEmpty) {
          RadioPage? page;
          try {
            page = await browseAdapter.fetchPlaylist(matchedAlbum.browseId);
          } catch (_) {
            page = null;
          }
          return ResolvedLinkTarget(
            parsed: effective,
            track: page != null && page.tracks.isNotEmpty
                ? page.tracks.first
                : null,
            playlistTracks: page?.tracks ?? const [],
            continuation: page?.continuation,
            albumBrowseId: matchedAlbum.browseId,
            albumTitle: matchedAlbum.album.name,
            albumThumbnails: matchedAlbum.thumbnails,
            displayTitle: matchedAlbum.album.name,
          );
        }
        // Fallback: match the album's tracks individually if album entity search missed.
        if (albumInfo.tracks.isNotEmpty) {
          final matches = await ext.matchTracksBatch(albumInfo.tracks);
          final resolved = matches
              .map((m) => m.matchedTrack)
              .whereType<Track>()
              .toList(growable: false);
          if (resolved.isNotEmpty) {
            return ResolvedLinkTarget(
              parsed: effective,
              track: resolved.first,
              playlistTracks: resolved,
              displayTitle: albumInfo.title,
            );
          }
        }
        throw FormatException(
          'Could not find album "${albumInfo.title}" on YouTube Music.',
        );

      case ParsedLinkKind.artist:
        final artistInfo = await ext.fetchArtist(effective);
        final matchedArtist = await ext.matchArtist(artistInfo);
        if (matchedArtist != null && matchedArtist.browseId.isNotEmpty) {
          return ResolvedLinkTarget(
            parsed: effective,
            artistBrowseId: matchedArtist.browseId,
            artistName: matchedArtist.name,
            displayTitle: matchedArtist.name,
          );
        }
        // Fallback: play top tracks if artist channel couldn't be resolved.
        if (artistInfo.topTracks.isNotEmpty) {
          final matches = await ext.matchTracksBatch(
            artistInfo.topTracks.take(10).toList(growable: false),
          );
          final resolved = matches
              .map((m) => m.matchedTrack)
              .whereType<Track>()
              .toList(growable: false);
          if (resolved.isNotEmpty) {
            return ResolvedLinkTarget(
              parsed: effective,
              track: resolved.first,
              playlistTracks: resolved,
              displayTitle: artistInfo.name,
            );
          }
        }
        throw FormatException(
          'Could not find artist "${artistInfo.name}" on YouTube Music.',
        );

      case ParsedLinkKind.playlist:
        final playlistInfo = await ext.fetchPlaylist(effective);
        final matches = await ext.matchTracksBatch(playlistInfo.tracks);
        final resolved = matches
            .map((m) => m.matchedTrack)
            .whereType<Track>()
            .toList(growable: false);
        if (resolved.isEmpty) {
          throw FormatException(
            'Could not find matching tracks for "${playlistInfo.title}" on YouTube Music.',
          );
        }
        return ResolvedLinkTarget(
          parsed: effective,
          track: resolved.first,
          playlistTracks: resolved,
          displayTitle: playlistInfo.title,
        );

      case ParsedLinkKind.channel:
      case ParsedLinkKind.browse:
      case ParsedLinkKind.shortLink:
      case ParsedLinkKind.unsupported:
        throw FormatException(
          effective.errorReason ?? 'Unsupported external link.',
        );
    }
  }

  Future<ResolvedLinkTarget> _resolveTrackLink(
    ParsedLink parsed,
    String videoId,
  ) async {
    Track? cached;
    if (trackDao != null) {
      try {
        cached = (await trackDao!.findByVideoId(videoId))?.track;
      } catch (_) {
        cached = null;
      }
    }

    RadioPage? radioPage;
    Track? fromNext;

    // 1. Primary hydration: InnerTube `next` (same watch-next endpoint used by Search
    //    when starting radio), yielding both full Track metadata (title, artist,
    //    duration, thumbnails, videoType, pairedVideoId) AND the UP NEXT queue.
    if (radioAdapter != null) {
      try {
        radioPage = await radioAdapter!.startRadio(videoId);
        fromNext = _findTrackByVideoId(radioPage.tracks, videoId);
      } catch (_) {
        radioPage = null;
      }

      if (fromNext == null) {
        try {
          final watchPage = await radioAdapter!.fetchWatchNext(videoId);
          fromNext = _findTrackByVideoId(watchPage.tracks, videoId);
          if (radioPage == null || radioPage.tracks.isEmpty) {
            radioPage = watchPage;
          }
        } catch (_) {
          // Fall through to player / oEmbed metadata hydration.
        }
      }
    }

    var hydrated = _mergeTrack(
      primary: fromNext,
      secondary: cached != null && !isStubTrack(cached) ? cached : null,
    );

    // 2. Secondary hydration: InnerTube `player` `videoDetails` (works for any
    //    public YouTube video, including regular non-music uploads, and provides
    //    1280x720 thumbnails + exact duration + channel name).
    if (playerAdapter != null &&
        (hydrated == null || _needsEnrichment(hydrated))) {
      try {
        final fromPlayer = await playerAdapter!.fetchTrackMetadata(videoId);
        hydrated = _mergeTrack(primary: hydrated, secondary: fromPlayer);
      } catch (_) {
        // Fall through to oEmbed.
      }
    }

    // 3. Tertiary fallback: lightweight YouTube oEmbed JSON (title, author, thumbnail).
    if (httpClient != null && (hydrated == null || isStubTrack(hydrated))) {
      final fromOEmbed = await _fetchOEmbedMetadata(videoId);
      hydrated = _mergeTrack(primary: hydrated, secondary: fromOEmbed);
    }

    var resolvedTrack =
        hydrated ?? cached ?? Track(videoId: videoId, title: 'Video $videoId');
    resolvedTrack = _ensureFallbackThumbnail(resolvedTrack);

    // Upgrade any stale local stub row in SQLite when we have real metadata.
    if (trackDao != null && !isStubTrack(resolvedTrack)) {
      try {
        await trackDao!.upsertTrack(resolvedTrack);
      } catch (_) {
        // Best-effort cache refresh; never block playback.
      }
    }

    return ResolvedLinkTarget(
      parsed: parsed,
      track: resolvedTrack,
      radioPage: radioPage,
      displayTitle: resolvedTrack.title,
    );
  }

  static Track? _findTrackByVideoId(List<Track> tracks, String videoId) {
    for (final t in tracks) {
      if (t.videoId == videoId) return t;
    }
    return null;
  }

  static Track? _mergeTrack({Track? primary, Track? secondary}) {
    if (primary == null) return secondary;
    if (secondary == null) return primary;

    final title = !isStubTrack(primary)
        ? primary.title
        : (!isStubTrack(secondary) ? secondary.title : primary.title);
    final artists = primary.artists.isNotEmpty
        ? primary.artists
        : secondary.artists;
    final album = primary.album ?? secondary.album;
    final duration = primary.duration > Duration.zero
        ? primary.duration
        : secondary.duration;
    final thumbnails = _pickRicherThumbnails(
      primary.thumbnails,
      secondary.thumbnails,
    );
    final videoType = primary.videoType ?? secondary.videoType;
    final pairedVideoId = primary.pairedVideoId ?? secondary.pairedVideoId;
    final isVideo =
        primary.isVideo ||
        secondary.isVideo ||
        videoType == 'MUSIC_VIDEO_TYPE_OMV' ||
        videoType == 'MUSIC_VIDEO_TYPE_UGC';

    return Track(
      videoId: primary.videoId,
      setVideoId: primary.setVideoId ?? secondary.setVideoId,
      title: title,
      artists: artists,
      album: album,
      duration: duration,
      thumbnails: thumbnails,
      explicit: primary.explicit || secondary.explicit,
      videoType: videoType,
      itagHint: primary.itagHint ?? secondary.itagHint,
      likeStatus: primary.likeStatus ?? secondary.likeStatus,
      pairedVideoId: pairedVideoId,
      isVideo: isVideo,
      subtitle: primary.subtitle ?? secondary.subtitle,
    );
  }

  static List<Thumbnail> _pickRicherThumbnails(
    List<Thumbnail> a,
    List<Thumbnail> b,
  ) {
    if (a.isEmpty) return b;
    if (b.isEmpty) return a;
    int maxWidth(List<Thumbnail> list) {
      var best = 0;
      for (final t in list) {
        if (t.width > best) best = t.width;
      }
      return best;
    }

    return maxWidth(b) > maxWidth(a) ? b : a;
  }

  static Track _ensureFallbackThumbnail(Track track) {
    if (track.thumbnails.isNotEmpty) return track;
    return Track(
      videoId: track.videoId,
      setVideoId: track.setVideoId,
      title: track.title,
      artists: track.artists,
      album: track.album,
      duration: track.duration,
      thumbnails: [
        Thumbnail(
          url: 'https://i.ytimg.com/vi/${track.videoId}/hqdefault.jpg',
          width: 480,
          height: 360,
        ),
      ],
      explicit: track.explicit,
      videoType: track.videoType,
      itagHint: track.itagHint,
      likeStatus: track.likeStatus,
      pairedVideoId: track.pairedVideoId,
      isVideo: track.isVideo,
      subtitle: track.subtitle,
    );
  }

  Future<Track?> _fetchOEmbedMetadata(String videoId) async {
    final client = httpClient;
    if (client == null) return null;
    try {
      final uri = Uri.https('www.youtube.com', '/oembed', {
        'url': 'https://www.youtube.com/watch?v=$videoId',
        'format': 'json',
      });
      final response = await client.get(uri).timeout(_oEmbedTimeout);
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
      if (decoded is! Map<String, dynamic>) return null;
      final title = asNonEmptyString(decoded['title']);
      if (title == null) return null;
      final author = asNonEmptyString(decoded['author_name']);
      final thumbUrl = asNonEmptyString(decoded['thumbnail_url']);
      final thumbW = asIntValue(decoded['thumbnail_width']) ?? 480;
      final thumbH = asIntValue(decoded['thumbnail_height']) ?? 360;
      return Track(
        videoId: videoId,
        title: title,
        artists: author != null ? [ArtistRef(name: author)] : const [],
        thumbnails: thumbUrl != null
            ? [Thumbnail(url: thumbUrl, width: thumbW, height: thumbH)]
            : const [],
        videoType: 'MUSIC_VIDEO_TYPE_UGC',
        isVideo: true,
      );
    } catch (_) {
      return null;
    }
  }
}
