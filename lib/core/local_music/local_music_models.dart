/// Pure immutable models for user-added local computer music files.
///
/// Ownership: `lib/core/local_music/`. Pure Dart; zero Flutter imports.
library;

import 'package:ytmusic_client/core/innertube/models/models.dart';

/// Prefix for synthetic `videoId`s assigned to local audio files so they remain
/// compatible with `play_events` (no `:` character) and never trigger YouTube
/// thumbnail or InnerTube stream lookups.
const String kLocalTrackVideoIdPrefix = 'local_';

bool isLocalTrackVideoId(String videoId) =>
    videoId.startsWith(kLocalTrackVideoIdPrefix);

/// Supported local audio file extensions (lowercase, leading dot).
const Set<String> kSupportedLocalAudioExtensions = <String>{
  '.mp3',
  '.flac',
  '.wav',
  '.m4a',
  '.aac',
  '.ogg',
  '.opus',
  '.wma',
  '.webm',
};

final class LocalMusicTrack {
  const LocalMusicTrack({
    required this.videoId,
    required this.filePath,
    required this.folderPath,
    required this.title,
    this.artist,
    this.album,
    this.albumArtist,
    this.year,
    this.discNumber,
    this.trackNumber,
    this.isCompilation = false,
    this.musicBrainzAlbumId,
    this.durationMs = 0,
    this.fileSizeBytes = 0,
    this.modifiedMs = 0,
    this.coverPath,
    required this.addedAtMs,
    this.hidden = false,
  });

  final String videoId;
  final String filePath;
  final String folderPath;
  final String title;
  final String? artist;
  final String? album;
  final String? albumArtist;
  final int? year;
  final int? discNumber;
  final int? trackNumber;
  final bool isCompilation;
  final String? musicBrainzAlbumId;
  final int durationMs;
  final int fileSizeBytes;
  final int modifiedMs;
  final String? coverPath;
  final int addedAtMs;
  final bool hidden;

  Duration get duration =>
      Duration(milliseconds: durationMs < 0 ? 0 : durationMs);

  String get artistLabel {
    final trimmed = artist?.trim() ?? '';
    return trimmed.isEmpty ? 'Unknown artist' : trimmed;
  }

  String get albumLabel => album?.trim() ?? '';

  String? get albumArtistLabel {
    final trimmed = albumArtist?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  Track toTrack() {
    final artistText = artist?.trim() ?? '';
    final albumText = album?.trim() ?? '';
    final cover = coverPath?.trim() ?? '';
    return Track(
      videoId: videoId,
      title: title,
      artists: artistText.isEmpty
          ? const <ArtistRef>[]
          : <ArtistRef>[ArtistRef(name: artistText)],
      album: albumText.isEmpty
          ? null
          : AlbumRef(
              name: albumText,
              year: year,
              albumArtist: albumArtistLabel,
              isCompilation: isCompilation,
              musicBrainzAlbumId: musicBrainzAlbumId,
              source: AlbumMetadataSource.localAudioTag,
            ),
      duration: duration,
      thumbnails: cover.isEmpty
          ? const <Thumbnail>[]
          : <Thumbnail>[
              Thumbnail(
                url: Uri.file(cover).toString(),
                width: 300,
                height: 300,
              ),
            ],
      subtitle: filePath,
    );
  }

  LocalMusicTrack copyWith({
    String? title,
    String? artist,
    String? album,
    String? albumArtist,
    int? year,
    int? discNumber,
    int? trackNumber,
    bool? isCompilation,
    String? musicBrainzAlbumId,
    int? durationMs,
    int? fileSizeBytes,
    int? modifiedMs,
    String? coverPath,
    bool? hidden,
  }) {
    return LocalMusicTrack(
      videoId: videoId,
      filePath: filePath,
      folderPath: folderPath,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      albumArtist: albumArtist ?? this.albumArtist,
      year: year ?? this.year,
      discNumber: discNumber ?? this.discNumber,
      trackNumber: trackNumber ?? this.trackNumber,
      isCompilation: isCompilation ?? this.isCompilation,
      musicBrainzAlbumId: musicBrainzAlbumId ?? this.musicBrainzAlbumId,
      durationMs: durationMs ?? this.durationMs,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      modifiedMs: modifiedMs ?? this.modifiedMs,
      coverPath: coverPath ?? this.coverPath,
      addedAtMs: addedAtMs,
      hidden: hidden ?? this.hidden,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LocalMusicTrack &&
      other.videoId == videoId &&
      other.filePath == filePath &&
      other.folderPath == folderPath &&
      other.title == title &&
      other.artist == artist &&
      other.album == album &&
      other.albumArtist == albumArtist &&
      other.year == year &&
      other.discNumber == discNumber &&
      other.trackNumber == trackNumber &&
      other.isCompilation == isCompilation &&
      other.musicBrainzAlbumId == musicBrainzAlbumId &&
      other.durationMs == durationMs &&
      other.fileSizeBytes == fileSizeBytes &&
      other.modifiedMs == modifiedMs &&
      other.coverPath == coverPath &&
      other.addedAtMs == addedAtMs &&
      other.hidden == hidden;

  @override
  int get hashCode => Object.hash(
    videoId,
    filePath,
    folderPath,
    title,
    artist,
    album,
    albumArtist,
    year,
    discNumber,
    trackNumber,
    isCompilation,
    musicBrainzAlbumId,
    durationMs,
    fileSizeBytes,
    modifiedMs,
    coverPath,
    addedAtMs,
    hidden,
  );
}

final class LocalMusicScanResult {
  const LocalMusicScanResult({
    required this.scannedFiles,
    required this.addedOrUpdated,
    required this.removedPaths,
  });

  final int scannedFiles;
  final List<LocalMusicTrack> addedOrUpdated;
  final List<String> removedPaths;
}
