/// Background isolate folder scanner for local computer audio files.
///
/// Ownership: `lib/core/local_music/`. Pure Dart; zero Flutter imports.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:ytmusic_client/core/local_music/audio_tag_reader.dart';
import 'package:ytmusic_client/core/local_music/local_music_models.dart';

final class _ScanRequest {
  const _ScanRequest({
    required this.folders,
    required this.files,
    required this.existingByPath,
    required this.coverCacheDir,
    required this.nowMs,
    this.forceRescan = false,
  });

  final List<String> folders;
  final List<String> files;
  final Map<
    String,
    ({
      int size,
      int modifiedMs,
      String videoId,
      int addedAtMs,
      String? coverPath,
      bool hidden,
    })
  >
  existingByPath;
  final String? coverCacheDir;
  final int nowMs;
  final bool forceRescan;
}

/// Scans [folders] recursively and optional standalone [files] inside a
/// background [Isolate], skipping unchanged files and writing extracted
/// embedded cover images to [coverCacheDir] (deduplicated by content hash).
Future<LocalMusicScanResult> scanLocalMusicFolders({
  required List<String> folders,
  List<String> files = const [],
  required List<LocalMusicTrack> existingTracks,
  String? coverCacheDir,
  bool useIsolate = true,
  bool forceRescan = false,
  DateTime? now,
}) async {
  final normalizedFolders = folders
      .map((f) => p.normalize(f.trim()))
      .where((f) => f.isNotEmpty)
      .toSet()
      .toList(growable: false);
  final normalizedFiles = files
      .map((f) => p.normalize(f.trim()))
      .where((f) => f.isNotEmpty)
      .toSet()
      .toList(growable: false);
  final existingMap =
      <
        String,
        ({
          int size,
          int modifiedMs,
          String videoId,
          int addedAtMs,
          String? coverPath,
          bool hidden,
        })
      >{
        for (final t in existingTracks)
          p.normalize(t.filePath).toLowerCase(): (
            size: t.fileSizeBytes,
            modifiedMs: t.modifiedMs,
            videoId: t.videoId,
            addedAtMs: t.addedAtMs,
            coverPath: t.coverPath,
            hidden: t.hidden,
          ),
      };
  final request = _ScanRequest(
    folders: normalizedFolders,
    files: normalizedFiles,
    existingByPath: existingMap,
    coverCacheDir: coverCacheDir,
    nowMs: (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch,
    forceRescan: forceRescan,
  );
  if (useIsolate) {
    return Isolate.run(() => _runScan(request));
  }
  return _runScan(request);
}

String generateLocalTrackVideoId(String filePath) {
  final normalized = p.normalize(filePath).toLowerCase();
  final digest = sha256
      .convert(utf8.encode('sona-local:$normalized'))
      .toString();
  return '$kLocalTrackVideoIdPrefix${digest.substring(0, 16)}';
}

LocalMusicScanResult _runScan(_ScanRequest request) {
  final discoveredKeys = <String>{};
  final addedOrUpdated = <LocalMusicTrack>[];
  var scannedCount = 0;

  Directory? coverDir;
  if (request.coverCacheDir != null && request.coverCacheDir!.isNotEmpty) {
    coverDir = Directory(request.coverCacheDir!);
    if (!coverDir.existsSync()) {
      try {
        coverDir.createSync(recursive: true);
      } catch (_) {
        coverDir = null;
      }
    }
  }

  void scanSingleFile(File entity, String ownerFolder) {
    final ext = p.extension(entity.path).toLowerCase();
    if (!kSupportedLocalAudioExtensions.contains(ext)) return;

    final normPath = p.normalize(entity.path);
    final key = normPath.toLowerCase();
    if (!discoveredKeys.add(key)) return;
    scannedCount++;

    FileStat stat;
    try {
      stat = entity.statSync();
    } catch (_) {
      return;
    }
    final size = stat.size;
    final modifiedMs = stat.modified.toUtc().millisecondsSinceEpoch;
    final existing = request.existingByPath[key];
    if (!request.forceRescan &&
        existing != null &&
        existing.size == size &&
        existing.modifiedMs == modifiedMs) {
      return;
    }

    final meta = readLocalAudioMetadata(normPath);
    String? coverPath = existing?.coverPath;
    if (meta.coverBytes != null &&
        meta.coverBytes!.isNotEmpty &&
        coverDir != null) {
      try {
        final hash = sha256
            .convert(meta.coverBytes!)
            .toString()
            .substring(0, 16);
        final outPath = p.join(coverDir.path, 'cover_$hash${meta.coverExt}');
        final outFile = File(outPath);
        if (!outFile.existsSync()) {
          outFile.writeAsBytesSync(meta.coverBytes!, flush: false);
        }
        coverPath = outPath;
      } catch (_) {}
    }

    addedOrUpdated.add(
      LocalMusicTrack(
        videoId: existing?.videoId ?? generateLocalTrackVideoId(normPath),
        filePath: normPath,
        folderPath: ownerFolder,
        title: meta.title,
        artist: meta.artist,
        album: meta.album,
        albumArtist: meta.albumArtist,
        year: meta.year,
        discNumber: meta.discNumber,
        trackNumber: meta.trackNumber,
        isCompilation: meta.isCompilation,
        musicBrainzAlbumId: meta.musicBrainzAlbumId,
        durationMs: meta.durationMs,
        fileSizeBytes: size,
        modifiedMs: modifiedMs,
        coverPath: coverPath,
        addedAtMs: existing?.addedAtMs ?? request.nowMs,
        hidden: existing?.hidden ?? false,
      ),
    );
  }

  for (final folder in request.folders) {
    final dir = Directory(folder);
    if (!dir.existsSync()) continue;
    try {
      for (final entity in dir.listSync(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        scanSingleFile(entity, folder);
      }
    } catch (_) {
      // Skip unreadable directories without aborting other folders.
    }
  }

  for (final filePath in request.files) {
    final file = File(filePath);
    if (!file.existsSync()) continue;
    try {
      scanSingleFile(file, p.dirname(filePath));
    } catch (_) {
      // Skip unreadable files without aborting remaining items.
    }
  }

  final removedPaths = <String>[];
  for (final existingKey in request.existingByPath.keys) {
    if (!discoveredKeys.contains(existingKey)) {
      removedPaths.add(existingKey);
    }
  }

  return LocalMusicScanResult(
    scannedFiles: scannedCount,
    addedOrUpdated: List<LocalMusicTrack>.unmodifiable(addedOrUpdated),
    removedPaths: List<String>.unmodifiable(removedPaths),
  );
}
