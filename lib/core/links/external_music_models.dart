/// Value models for external music link metadata (Spotify & Apple Music) and
/// playlist import progress.
///
/// Ownership: `lib/core/links/`. Pure Dart; zero Flutter imports.
library;

import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/links/link_parser.dart';

final class ExternalTrackInfo {
  ExternalTrackInfo({
    required this.title,
    List<String> artists = const [],
    this.album,
    this.duration = Duration.zero,
    this.coverUrl,
    this.sourceUrl,
  }) : artists = List<String>.unmodifiable(artists);

  final String title;
  final List<String> artists;
  final String? album;
  final Duration duration;
  final String? coverUrl;
  final String? sourceUrl;

  String get primaryArtist => artists.isNotEmpty ? artists.first : '';
  String get artistLabel => artists.join(', ');
}

final class ExternalAlbumInfo {
  ExternalAlbumInfo({
    required this.provider,
    required this.title,
    this.artist = '',
    this.coverUrl,
    List<ExternalTrackInfo> tracks = const [],
    this.sourceUrl,
  }) : tracks = List<ExternalTrackInfo>.unmodifiable(tracks);

  final LinkSourceProvider provider;
  final String title;
  final String artist;
  final String? coverUrl;
  final List<ExternalTrackInfo> tracks;
  final String? sourceUrl;
}

final class ExternalArtistInfo {
  ExternalArtistInfo({
    required this.provider,
    required this.name,
    this.coverUrl,
    List<ExternalTrackInfo> topTracks = const [],
    this.sourceUrl,
  }) : topTracks = List<ExternalTrackInfo>.unmodifiable(topTracks);

  final LinkSourceProvider provider;
  final String name;
  final String? coverUrl;
  final List<ExternalTrackInfo> topTracks;
  final String? sourceUrl;
}

final class ExternalPlaylistInfo {
  ExternalPlaylistInfo({
    required this.provider,
    required this.sourceUrl,
    required this.externalId,
    required this.title,
    this.owner,
    this.coverUrl,
    List<ExternalTrackInfo> tracks = const [],
    this.totalTrackCount,
  }) : tracks = List<ExternalTrackInfo>.unmodifiable(tracks);

  final LinkSourceProvider provider;
  final String sourceUrl;
  final String externalId;
  final String title;
  final String? owner;
  final String? coverUrl;
  final List<ExternalTrackInfo> tracks;
  final int? totalTrackCount;

  bool get isTruncated =>
      totalTrackCount != null && totalTrackCount! > tracks.length;
}

final class ExternalTrackMatchResult {
  const ExternalTrackMatchResult({required this.source, this.matchedTrack});

  final ExternalTrackInfo source;
  final Track? matchedTrack;

  bool get isMatched => matchedTrack != null;
}

enum PlaylistImportPhase {
  idle,
  fetching,
  ready,
  matching,
  creating,
  completed,
  cancelled,
  error,
}

final class PlaylistImportSnapshot {
  PlaylistImportSnapshot({
    this.phase = PlaylistImportPhase.idle,
    this.sourcePlaylist,
    this.processedCount = 0,
    this.matchedCount = 0,
    this.totalCount = 0,
    List<ExternalTrackInfo> unmatchedTracks = const [],
    this.createdPlaylist,
    this.coverApplied = false,
    this.errorMessage,
  }) : unmatchedTracks = List<ExternalTrackInfo>.unmodifiable(unmatchedTracks);

  static final PlaylistImportSnapshot idle = PlaylistImportSnapshot();

  final PlaylistImportPhase phase;
  final ExternalPlaylistInfo? sourcePlaylist;
  final int processedCount;
  final int matchedCount;
  final int totalCount;
  final List<ExternalTrackInfo> unmatchedTracks;
  final LibraryPlaylist? createdPlaylist;
  final bool coverApplied;
  final String? errorMessage;

  bool get isBusy =>
      phase == PlaylistImportPhase.fetching ||
      phase == PlaylistImportPhase.matching ||
      phase == PlaylistImportPhase.creating;

  double get matchProgress =>
      totalCount > 0 ? (processedCount / totalCount).clamp(0.0, 1.0) : 0.0;
}
