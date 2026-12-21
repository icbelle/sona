/// Link resolver turning parsed YouTube / YouTube Music URLs into playable targets.
///
/// Ownership: `lib/core/links/`. Confines InnerTube adapter calls cleanly inside core.
library;

import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/links/link_parser.dart';
import 'package:ytmusic_client/core/storage/track_dao.dart';

final class ResolvedLinkTarget {
  ResolvedLinkTarget({
    required this.parsed,
    this.track,
    List<Track> playlistTracks = const [],
    this.continuation,
  }) : playlistTracks = List<Track>.unmodifiable(playlistTracks);

  final ParsedLink parsed;
  final Track? track;
  final List<Track> playlistTracks;
  final String? continuation;

  bool get isPlaylist =>
      (parsed.kind == ParsedLinkKind.playlist ||
          parsed.kind == ParsedLinkKind.browse) &&
      playlistTracks.isNotEmpty;
}

final class LinkResolver {
  const LinkResolver({required this.browseAdapter, this.trackDao});

  final BrowseAdapter browseAdapter;
  final TrackDao? trackDao;

  Future<ResolvedLinkTarget> resolve(ParsedLink parsed) async {
    switch (parsed.kind) {
      case ParsedLinkKind.track:
        final videoId = parsed.videoId;
        if (videoId == null || videoId.isEmpty) {
          throw const FormatException('Parsed track link has no videoId.');
        }
        Track? cached;
        if (trackDao != null) {
          try {
            cached = (await trackDao!.findByVideoId(videoId))?.track;
          } catch (_) {
            cached = null;
          }
        }
        final resolvedTrack =
            cached ?? Track(videoId: videoId, title: 'Video $videoId');
        return ResolvedLinkTarget(parsed: parsed, track: resolvedTrack);

      case ParsedLinkKind.playlist:
        final playlistId = parsed.playlistId;
        if (playlistId == null || playlistId.isEmpty) {
          throw const FormatException(
            'Parsed playlist link has no playlistId.',
          );
        }
        final page = await browseAdapter.fetchPlaylist(playlistId);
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
          final page = await browseAdapter.fetchPlaylist(browseId);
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

      case ParsedLinkKind.unsupported:
        throw FormatException(
          parsed.errorReason ?? 'Unsupported URL: ${parsed.rawInput}',
        );
    }
  }
}
