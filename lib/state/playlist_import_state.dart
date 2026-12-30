/// Reactive coordinator for importing public Spotify and Apple Music playlists
/// into the active YouTube Music library, preserving or customizing title & cover art.
///
/// Ownership: `lib/state/`. Foundation-only reactivity (`ChangeNotifier`).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/links/external_music_service.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/library_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/playlist_cover_store.dart';
import 'package:ytmusic_client/state/settings_state.dart';

typedef CoverDownloadFn = Future<String> Function(String httpsUrl);
typedef CoverPersistFn = Future<String> Function(
  String accountScope,
  String playlistId,
  String uri,
);

final class PlaylistImportState extends ChangeNotifier {
  PlaylistImportState({
    required this._service,
    required this._library,
    required this._settings,
    CoverDownloadFn? downloadCover,
    CoverPersistFn? persistCover,
  }) : _downloadCover = downloadCover ?? downloadDroppedCoverToTemp,
       _persistCover = persistCover ?? _defaultPersistCover;

  static Future<String> _defaultPersistCover(
    String accountScope,
    String playlistId,
    String uri,
  ) {
    final store = PlaylistCoverStore(accountScope, playlistId);
    return store.importFile(uri);
  }

  final ExternalMusicService _service;
  final LibraryState _library;
  final SettingsState _settings;
  final CoverDownloadFn _downloadCover;
  final CoverPersistFn _persistCover;

  PlaylistImportSnapshot _snapshot = PlaylistImportSnapshot.idle;
  int _generation = 0;
  bool _disposed = false;

  PlaylistImportSnapshot get snapshot => _snapshot;
  bool get isBusy => _snapshot.isBusy;

  void reset() {
    _generation++;
    _snapshot = PlaylistImportSnapshot.idle;
    _notify();
  }

  /// Seeds the import flow with an already-fetched [ExternalPlaylistInfo] (for
  /// example from the global search-bar link preview card) to avoid refetching.
  void seedPreviewPlaylist(ExternalPlaylistInfo source) {
    if (_disposed) return;
    _generation++;
    _snapshot = PlaylistImportSnapshot(
      phase: PlaylistImportPhase.ready,
      sourcePlaylist: source,
      totalCount: source.tracks.length,
    );
    _notify();
  }

  void cancel() {
    if (!_snapshot.isBusy) return;
    _generation++;
    _snapshot = PlaylistImportSnapshot(
      phase: PlaylistImportPhase.cancelled,
      sourcePlaylist: _snapshot.sourcePlaylist,
      processedCount: _snapshot.processedCount,
      matchedCount: _snapshot.matchedCount,
      totalCount: _snapshot.totalCount,
    );
    _notify();
  }

  /// Fetches metadata (name, cover URL, track list) for a public Spotify or
  /// Apple Music playlist URL so the user can review/customize before importing.
  Future<ExternalPlaylistInfo?> fetchPlaylist(String rawUrl) async {
    if (_disposed) return null;
    final gen = ++_generation;
    _snapshot = PlaylistImportSnapshot(phase: PlaylistImportPhase.fetching);
    _notify();

    try {
      final info = await _service.fetchPlaylistFromUrl(rawUrl);
      if (_disposed || gen != _generation) return null;
      _snapshot = PlaylistImportSnapshot(
        phase: PlaylistImportPhase.ready,
        sourcePlaylist: info,
        totalCount: info.tracks.length,
      );
      _notify();
      return info;
    } on FormatException catch (e) {
      if (_disposed || gen != _generation) return null;
      _snapshot = PlaylistImportSnapshot(
        phase: PlaylistImportPhase.error,
        errorMessage: e.message,
      );
      _notify();
      return null;
    } catch (e) {
      if (_disposed || gen != _generation) return null;
      final failure = mapInnerTubeException(e);
      _snapshot = PlaylistImportSnapshot(
        phase: PlaylistImportPhase.error,
        errorMessage: failure.userMessage,
      );
      _notify();
      return null;
    }
  }

  /// Matches tracks on YouTube Music, creates the new playlist, batch-adds
  /// matched tracks, and saves either the user's custom cover or (by default)
  /// the source playlist's original cover art.
  Future<LibraryPlaylist?> importPlaylist({
    required ExternalPlaylistInfo source,
    String? titleOverride,
    String description = '',
    String privacyStatus = 'PRIVATE',
    String? customCoverFileUri,
    bool useSourceCover = true,
  }) async {
    if (_disposed) return null;
    if (!_settings.authStatus.isAuthenticated) {
      _snapshot = PlaylistImportSnapshot(
        phase: PlaylistImportPhase.error,
        sourcePlaylist: source,
        errorMessage: 'Sign in with YouTube Music to import playlists.',
      );
      _notify();
      return null;
    }

    final finalTitle = (titleOverride ?? '').trim().isNotEmpty
        ? titleOverride!.trim()
        : source.title.trim();
    if (finalTitle.isEmpty) {
      _snapshot = PlaylistImportSnapshot(
        phase: PlaylistImportPhase.error,
        sourcePlaylist: source,
        errorMessage: 'Playlist title cannot be empty.',
      );
      _notify();
      return null;
    }

    final gen = ++_generation;
    final accountGen = _library.accountGeneration;
    final scope = _settings.libraryScope;

    _snapshot = PlaylistImportSnapshot(
      phase: PlaylistImportPhase.matching,
      sourcePlaylist: source,
      processedCount: 0,
      matchedCount: 0,
      totalCount: source.tracks.length,
    );
    _notify();

    try {
      final results = await _service.matchTracksBatch(
        source.tracks,
        concurrency: 3,
        isCancelled: () =>
            _disposed ||
            gen != _generation ||
            accountGen != _library.accountGeneration,
        onProgress: (processed, matched) {
          if (_disposed || gen != _generation) return;
          _snapshot = PlaylistImportSnapshot(
            phase: PlaylistImportPhase.matching,
            sourcePlaylist: source,
            processedCount: processed,
            matchedCount: matched,
            totalCount: source.tracks.length,
          );
          _notify();
        },
      );

      if (_disposed ||
          gen != _generation ||
          accountGen != _library.accountGeneration) {
        return null;
      }

      final matchedIds = <String>[];
      final seenIds = <String>{};
      final unmatched = <ExternalTrackInfo>[];
      for (final r in results) {
        final vid = r.matchedTrack?.videoId.trim();
        if (vid != null && vid.isNotEmpty) {
          if (seenIds.add(vid)) {
            matchedIds.add(vid);
          }
        } else {
          unmatched.add(r.source);
        }
      }

      if (matchedIds.isEmpty) {
        _snapshot = PlaylistImportSnapshot(
          phase: PlaylistImportPhase.error,
          sourcePlaylist: source,
          processedCount: source.tracks.length,
          matchedCount: 0,
          totalCount: source.tracks.length,
          unmatchedTracks: unmatched,
          errorMessage:
              'Could not match any tracks from this playlist on YouTube Music.',
        );
        _notify();
        return null;
      }

      _snapshot = PlaylistImportSnapshot(
        phase: PlaylistImportPhase.creating,
        sourcePlaylist: source,
        processedCount: source.tracks.length,
        matchedCount: matchedIds.length,
        totalCount: source.tracks.length,
        unmatchedTracks: unmatched,
      );
      _notify();

      final createRes = await _library.createPlaylist(
        title: finalTitle,
        description: description.trim(),
        privacyStatus: privacyStatus,
      );
      if (_disposed ||
          gen != _generation ||
          accountGen != _library.accountGeneration) {
        return null;
      }
      if (createRes is! CommandSuccess<String> ||
          createRes.value == null ||
          createRes.value!.isEmpty) {
        final msg = createRes is CommandFailure
            ? createRes.failure.userMessage
            : 'Failed to create playlist on YouTube Music.';
        _snapshot = PlaylistImportSnapshot(
          phase: PlaylistImportPhase.error,
          sourcePlaylist: source,
          processedCount: source.tracks.length,
          matchedCount: matchedIds.length,
          totalCount: source.tracks.length,
          unmatchedTracks: unmatched,
          errorMessage: msg,
        );
        _notify();
        return null;
      }

      final playlistId = createRes.value!;
      final createdPlaylist =
          _library.playlists
              .where((p) => p.playlistId == playlistId)
              .firstOrNull ??
          LibraryPlaylist(
            browseId: 'VL$playlistId',
            title: finalTitle,
            subtitle: description.trim(),
            isEditable: true,
          );

      final addRes = await _library.addTracksToPlaylist(
        playlist: createdPlaylist,
        videoIds: matchedIds,
      );
      if (_disposed ||
          gen != _generation ||
          accountGen != _library.accountGeneration) {
        return null;
      }
      if (addRes is CommandFailure) {
        _snapshot = PlaylistImportSnapshot(
          phase: PlaylistImportPhase.error,
          sourcePlaylist: source,
          processedCount: source.tracks.length,
          matchedCount: 0,
          totalCount: source.tracks.length,
          unmatchedTracks: unmatched,
          errorMessage: addRes.failure.userMessage,
        );
        _notify();
        return null;
      }
      final addedCount = addRes is CommandSuccess<int> && addRes.value != null
          ? addRes.value!
          : matchedIds.length;
      if (addedCount <= 0) {
        _snapshot = PlaylistImportSnapshot(
          phase: PlaylistImportPhase.error,
          sourcePlaylist: source,
          processedCount: source.tracks.length,
          matchedCount: 0,
          totalCount: source.tracks.length,
          unmatchedTracks: unmatched,
          errorMessage: 'Playlist was created on YouTube Music, but tracks could not be added.',
        );
        _notify();
        return null;
      }

      // Cover art is stored locally in Sona only (YouTube Music keeps its default
      // cover). Custom user-selected cover takes precedence; otherwise keep the
      // original Spotify / Apple Music playlist cover best-effort.
      var coverApplied = false;
      if (scope == _settings.libraryScope) {
        coverApplied = await _applyCoverBestEffort(
          accountScope: scope,
          playlistId: playlistId,
          customCoverFileUri: customCoverFileUri,
          sourceCoverUrl: useSourceCover ? source.coverUrl : null,
        );
      }

      if (_disposed ||
          gen != _generation ||
          accountGen != _library.accountGeneration) {
        return null;
      }

      final latestPlaylist =
          _library.playlists
              .where((p) => p.playlistId == playlistId)
              .firstOrNull ??
          createdPlaylist;

      _snapshot = PlaylistImportSnapshot(
        phase: PlaylistImportPhase.completed,
        sourcePlaylist: source,
        processedCount: source.tracks.length,
        matchedCount: addedCount,
        totalCount: source.tracks.length,
        unmatchedTracks: unmatched,
        createdPlaylist: latestPlaylist,
        coverApplied: coverApplied,
      );
      _notify();
      return latestPlaylist;
    } catch (e) {
      if (_disposed || gen != _generation) return null;
      final failure = mapInnerTubeException(e);
      _snapshot = PlaylistImportSnapshot(
        phase: PlaylistImportPhase.error,
        sourcePlaylist: source,
        processedCount: _snapshot.processedCount,
        matchedCount: _snapshot.matchedCount,
        totalCount: source.tracks.length,
        errorMessage: failure.userMessage,
      );
      _notify();
      return null;
    }
  }

  Future<bool> _applyCoverBestEffort({
    required String accountScope,
    required String playlistId,
    String? customCoverFileUri,
    String? sourceCoverUrl,
  }) async {
    try {
      String? localUri;
      final custom = customCoverFileUri?.trim();
      if (custom != null && custom.isNotEmpty) {
        localUri = custom.startsWith('file://')
            ? custom
            : File(custom).uri.toString();
      } else {
        final remote = sourceCoverUrl?.trim();
        if (remote != null && remote.startsWith('https://')) {
          final downloadedPath = await _downloadCover(remote);
          localUri = downloadedPath.startsWith('file://')
              ? downloadedPath
              : File(downloadedPath).uri.toString();
        }
      }
      if (localUri == null || localUri.isEmpty) return false;
      final saved = await _persistCover(accountScope, playlistId, localUri);
      if (_disposed || accountScope != _settings.libraryScope) return false;
      await _settings.setPlaylistCover(playlistId, saved);
      return true;
    } catch (_) {
      // Never fail a completed playlist import just because cover download failed.
      return false;
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
