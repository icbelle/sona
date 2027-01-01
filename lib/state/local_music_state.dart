/// Local computer music library state: watched folders, background Isolate
/// scanning, SQLite persistence, and Windows Explorer reveal (`§13.8`, `§20`).
///
/// Ownership: `lib/state/`. Foundation-only reactivity (`ChangeNotifier`).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/local_music/local_music_dao.dart';
import 'package:ytmusic_client/core/local_music/local_music_models.dart';
import 'package:ytmusic_client/core/local_music/local_music_scanner.dart';
import 'package:ytmusic_client/state/settings_state.dart';

final class LocalMusicState extends ChangeNotifier {
  LocalMusicState({
    required this._settings,
    this.coverCacheDirProvider,
    this.onMetadataChanged,
    this.useIsolate = true,
  });

  static const MethodChannel _windowChannel = MethodChannel(
    'ytmusic_client/window',
  );

  final SettingsState _settings;
  final String? Function()? coverCacheDirProvider;
  final VoidCallback? onMetadataChanged;
  final bool useIsolate;

  LocalMusicDao? _dao;
  List<LocalMusicTrack> _tracks = const [];
  bool _scanning = false;
  int _lastScannedCount = 0;
  String? _lastError;
  int _scanGeneration = 0;
  bool _disposed = false;

  List<LocalMusicTrack> get tracks => _tracks;
  List<String> get folders => _settings.libraryLayout.localMusicFolders;
  List<String> get standaloneFiles => _settings.libraryLayout.localMusicFiles;
  bool get hasSources => folders.isNotEmpty || standaloneFiles.isNotEmpty;
  bool get scanning => _scanning;
  int get lastScannedCount => _lastScannedCount;
  String? get lastError => _lastError;

  void attachDao(LocalMusicDao dao) {
    _dao = dao;
    unawaited(reloadFromDb());
  }

  Future<void> reloadFromDb() async {
    final dao = _dao;
    if (dao == null || _disposed) return;
    try {
      final rows = await dao.listAll();
      if (_disposed) return;
      _tracks = rows;
      notifyListeners();
    } catch (_) {}
  }

  /// Opens the native Windows folder picker via `ytmusic_client/window` and
  /// adds + scans the selected folder. Returns the chosen path or `null`.
  Future<String?> pickAndAddFolder() async {
    if (_disposed) return null;
    try {
      final picked = await _windowChannel.invokeMethod<String>('pickFolder');
      if (picked == null || picked.trim().isEmpty) return null;
      await addFolder(picked);
      return picked;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<bool> addFolder(String rawPath) async {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty || _disposed) return false;
    final normalized = p.normalize(trimmed);
    if (!Directory(normalized).existsSync()) {
      _lastError = 'Folder does not exist.';
      notifyListeners();
      return false;
    }
    final existing = List<String>.of(folders);
    final already = existing.any(
      (f) => p.normalize(f).toLowerCase() == normalized.toLowerCase(),
    );
    if (!already) {
      existing.add(normalized);
      await _settings.updateLibraryLayout(
        (c) => c.copyWith(localMusicFolders: existing),
      );
    }
    final dao = _dao;
    if (dao != null) {
      try {
        await dao.unhideByFolder(normalized);
      } catch (_) {}
    }
    await rescan();
    return true;
  }

  /// Imports any mix of dropped local folders and supported audio files in one
  /// batch, persisting them non-destructively and running a single rescan.
  Future<({int addedFolders, int addedFiles, int skippedUnsupported})>
  addDroppedPaths(List<String> rawPaths) async {
    if (_disposed || rawPaths.isEmpty) {
      return (addedFolders: 0, addedFiles: 0, skippedUnsupported: 0);
    }
    final nextFolders = List<String>.of(folders);
    final seenFolders = nextFolders
        .map((f) => p.normalize(f).toLowerCase())
        .toSet();
    final nextFiles = List<String>.of(standaloneFiles);
    final seenFiles = nextFiles
        .map((f) => p.normalize(f).toLowerCase())
        .toSet();

    final acceptedFolders = <String>[];
    final acceptedFiles = <String>[];
    var addedFolders = 0;
    var addedFiles = 0;
    var skippedUnsupported = 0;

    for (final raw in rawPaths) {
      var candidate = raw.trim();
      if (candidate.isEmpty) continue;
      final uri = Uri.tryParse(candidate);
      if (uri != null && uri.isScheme('file')) {
        try {
          candidate = uri.toFilePath();
        } catch (_) {}
      }
      final normalized = p.normalize(candidate);
      final lower = normalized.toLowerCase();
      if (Directory(normalized).existsSync()) {
        acceptedFolders.add(normalized);
        if (seenFolders.add(lower)) {
          nextFolders.add(normalized);
          addedFolders++;
        }
      } else if (File(normalized).existsSync() &&
          kSupportedLocalAudioExtensions.contains(
            p.extension(normalized).toLowerCase(),
          )) {
        acceptedFiles.add(normalized);
        if (seenFiles.add(lower)) {
          nextFiles.add(normalized);
          addedFiles++;
        }
      } else {
        skippedUnsupported++;
      }
    }

    if (acceptedFolders.isEmpty && acceptedFiles.isEmpty) {
      return (
        addedFolders: 0,
        addedFiles: 0,
        skippedUnsupported: skippedUnsupported,
      );
    }

    if (addedFolders > 0 || addedFiles > 0) {
      await _settings.updateLibraryLayout(
        (c) => c.copyWith(
          localMusicFolders: nextFolders,
          localMusicFiles: nextFiles,
        ),
      );
    }

    final dao = _dao;
    if (dao != null) {
      try {
        for (final f in acceptedFolders) {
          await dao.unhideByFolder(f);
        }
        if (acceptedFiles.isNotEmpty) {
          await dao.unhideByLowerFilePaths(
            acceptedFiles.map((f) => f.toLowerCase()),
          );
        }
      } catch (_) {}
    }

    await rescan();
    return (
      addedFolders: acceptedFolders.length,
      addedFiles: acceptedFiles.length,
      skippedUnsupported: skippedUnsupported,
    );
  }

  /// Groups local tracks into albums using the exact same provenance and
  /// multi-artist album grouping rules used by Statistics.
  List<LocalMusicAlbumGroup> groupTracksByAlbum(
    Iterable<LocalMusicTrack> source, {
    String untitledAlbumLabel = '',
  }) => TrackMetadataResolver.groupLocalMusicAlbums(
    source,
    untitledAlbumLabel: untitledAlbumLabel,
  );

  Future<void> removeFolder(String folderPath) async {
    if (_disposed) return;
    final target = p.normalize(folderPath.trim()).toLowerCase();
    final next = folders
        .where((f) => p.normalize(f).toLowerCase() != target)
        .toList(growable: false);
    await _settings.updateLibraryLayout(
      (c) => c.copyWith(localMusicFolders: next),
    );
    final dao = _dao;
    if (dao != null) {
      try {
        await dao.deleteByFolder(folderPath);
        if (standaloneFiles.isNotEmpty) {
          await rescan();
          return;
        }
        _tracks = await dao.listAll();
      } catch (_) {}
    } else {
      _tracks = _tracks
          .where((t) => p.normalize(t.folderPath).toLowerCase() != target)
          .toList(growable: false);
    }
    if (!_disposed) {
      notifyListeners();
      onMetadataChanged?.call();
    }
  }

  Future<void> rescan({bool forceRescan = false}) async {
    final dao = _dao;
    if (dao == null || _disposed) return;
    final activeFolders = List<String>.of(folders);
    final activeFiles = List<String>.of(standaloneFiles);
    if (activeFolders.isEmpty && activeFiles.isEmpty) {
      _tracks = const [];
      _scanning = false;
      _lastError = null;
      notifyListeners();
      return;
    }

    final gen = ++_scanGeneration;
    _scanning = true;
    _lastError = null;
    notifyListeners();

    try {
      final existingAll = await dao.listAll(includeHidden: true);
      if (_disposed || gen != _scanGeneration) return;

      final result = await scanLocalMusicFolders(
        folders: activeFolders,
        files: activeFiles,
        existingTracks: existingAll,
        coverCacheDir: coverCacheDirProvider?.call(),
        useIsolate: useIsolate,
        forceRescan: forceRescan,
      );
      if (_disposed || gen != _scanGeneration) return;

      final mutated =
          result.addedOrUpdated.isNotEmpty || result.removedPaths.isNotEmpty;
      if (result.addedOrUpdated.isNotEmpty) {
        await dao.upsertTracks(result.addedOrUpdated);
      }
      if (result.removedPaths.isNotEmpty) {
        await dao.deleteByLowerFilePaths(result.removedPaths);
      }
      final fresh = await dao.listAll();
      if (_disposed || gen != _scanGeneration) return;
      _tracks = fresh;
      _lastScannedCount = result.scannedFiles;
      _scanning = false;
      notifyListeners();
      if (mutated) {
        onMetadataChanged?.call();
      }
    } catch (e) {
      if (_disposed || gen != _scanGeneration) return;
      _scanning = false;
      _lastError = '$e';
      notifyListeners();
    }
  }

  /// Removes a track from Sona's Library ONLY — NEVER deletes the physical
  /// audio file on the user's disk (`§13.8`).
  Future<void> removeTrackFromLibraryOnly(String videoId) async {
    if (_disposed) return;
    final removedTrack = _tracks.where((t) => t.videoId == videoId).firstOrNull;
    final dao = _dao;
    if (dao != null) {
      await dao.hideTrack(videoId);
    }
    if (removedTrack != null && standaloneFiles.isNotEmpty) {
      final removedLower = p.normalize(removedTrack.filePath).toLowerCase();
      final nextFiles = standaloneFiles
          .where((f) => p.normalize(f).toLowerCase() != removedLower)
          .toList(growable: false);
      if (nextFiles.length != standaloneFiles.length) {
        await _settings.updateLibraryLayout(
          (c) => c.copyWith(localMusicFiles: nextFiles),
        );
      }
    }
    _tracks = _tracks
        .where((t) => t.videoId != videoId)
        .toList(growable: false);
    if (!_disposed) {
      notifyListeners();
      onMetadataChanged?.call();
    }
  }

  /// Reveals the physical audio file in Windows File Explorer (`explorer.exe /select`).
  Future<bool> revealInExplorer(String filePath) async {
    final trimmed = filePath.trim();
    if (trimmed.isEmpty) return false;
    try {
      final ok = await _windowChannel.invokeMethod<bool>(
        'revealInExplorer',
        trimmed,
      );
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      if (Platform.isWindows) {
        try {
          await Process.start('explorer.exe', ['/select,', trimmed]);
          return true;
        } catch (_) {}
      }
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
