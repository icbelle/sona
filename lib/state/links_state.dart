/// YouTube, YouTube Music, Spotify, and Apple Music link parser & resolver state (`CONTRACTS.md` §6.8).
///
/// Ownership: `lib/state/`. Foundation-only reactivity (`ChangeNotifier`).
library;

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/links/link_parser.dart';
import 'package:ytmusic_client/core/links/link_resolver.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/downloads_state.dart';
import 'package:ytmusic_client/state/library_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/playback_state.dart';
import 'package:ytmusic_client/state/queue_state.dart';

final class LinksState extends ChangeNotifier {
  static const int maxHistory = 20;

  LinkResolver? _resolver;
  PlaybackState? _playback;
  QueueState? _queue;
  DownloadsState? _downloads;
  LibraryState? _library;
  bool _disposed = false;

  ParsedLink? _lastParsed;
  ResolvedLinkTarget? _lastResolved;
  final List<ParsedLink> _history = [];
  bool _resolving = false;
  CommandResult? _lastResult;

  LinkPreviewSnapshot _previewSnapshot = LinkPreviewSnapshot.idle;
  int _previewGeneration = 0;

  ParsedLink? get lastParsed => _lastParsed;
  ResolvedLinkTarget? get lastResolved => _lastResolved;
  List<ParsedLink> get history => List<ParsedLink>.unmodifiable(_history);
  bool get resolving => _resolving;
  LinkPreviewSnapshot get previewSnapshot => _previewSnapshot;
  String get phaseLabel =>
      'Phase 6 (YouTube / YT Music / Spotify / Apple Music link resolver)';
  CommandResult? get lastResult => _lastResult;

  void attach({
    required LinkResolver resolver,
    required PlaybackState playback,
    required QueueState queue,
    required DownloadsState downloads,
    LibraryState? library,
  }) {
    _resolver = resolver;
    _playback = playback;
    _queue = queue;
    _downloads = downloads;
    _library = library;
  }

  /// Fast heuristic used by the search bar to recognize URLs and `spotify:` URIs.
  bool looksLikeLink(String input) => LinkParser.looksLikeSupportedLink(input);

  /// Returns `true` when [input] should display the instant search-bar link
  /// preview card (YouTube / YouTube Music tracks & playlists, Spotify / Apple
  /// Music playlists, or invalid URLs targeting those hosts).
  bool supportsInstantPreview(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty || !looksLikeLink(trimmed)) return false;
    final parsed = LinkParser.parse(trimmed);
    if (!parsed.isSupported) {
      // Show a clean "link not found" preview for broken YouTube / Spotify /
      // Apple Music URLs instead of leaving the user with no feedback.
      return parsed.provider == LinkSourceProvider.spotify ||
          parsed.provider == LinkSourceProvider.appleMusic ||
          trimmed.toLowerCase().contains('youtube.com') ||
          trimmed.toLowerCase().contains('youtu.be');
    }
    if (!parsed.isExternal) {
      return parsed.kind == ParsedLinkKind.track ||
          parsed.kind == ParsedLinkKind.playlist ||
          parsed.kind == ParsedLinkKind.browse;
    }
    return parsed.kind == ParsedLinkKind.playlist ||
        parsed.kind == ParsedLinkKind.shortLink;
  }

  void clearPreview() {
    _previewGeneration++;
    if (_previewSnapshot.isIdle) return;
    _previewSnapshot = LinkPreviewSnapshot.idle;
    _notify();
  }

  /// Fetches preview metadata for [input] while invalidating any older in-flight
  /// preview requests so stale network responses never overwrite newer input.
  Future<void> requestPreview(String input) async {
    if (_disposed) return;
    final trimmed = input.trim();
    if (trimmed.isEmpty || !supportsInstantPreview(trimmed)) {
      clearPreview();
      return;
    }
    if (_previewSnapshot.rawInput == trimmed &&
        (_previewSnapshot.isLoading || _previewSnapshot.isReady)) {
      return;
    }

    final gen = ++_previewGeneration;
    final parsed = LinkParser.parse(trimmed);
    if (!parsed.isSupported) {
      _previewSnapshot = LinkPreviewSnapshot(
        phase: LinkPreviewPhase.error,
        rawInput: trimmed,
        parsed: parsed,
        errorMessage: parsed.errorReason,
      );
      _notify();
      return;
    }

    final resolver = _resolver;
    if (resolver == null) {
      _previewSnapshot = LinkPreviewSnapshot(
        phase: LinkPreviewPhase.error,
        rawInput: trimmed,
        parsed: parsed,
        errorMessage: 'Link resolver is not attached.',
      );
      _notify();
      return;
    }

    _previewSnapshot = LinkPreviewSnapshot(
      phase: LinkPreviewPhase.loading,
      rawInput: trimmed,
      parsed: parsed,
    );
    _notify();

    try {
      final preview = await resolver.fetchPreview(parsed);
      if (_disposed || gen != _previewGeneration) return;
      _previewSnapshot = LinkPreviewSnapshot(
        phase: LinkPreviewPhase.ready,
        rawInput: trimmed,
        parsed: preview.parsed,
        preview: preview,
      );
      _notify();
    } catch (e) {
      if (_disposed || gen != _previewGeneration) return;
      _previewSnapshot = LinkPreviewSnapshot(
        phase: LinkPreviewPhase.error,
        rawInput: trimmed,
        parsed: parsed,
        errorMessage: e.toString(),
      );
      _notify();
    }
  }

  /// Plays an already-previewed single track using its hydrated metadata &
  /// optional prefetched radio page without duplicating metadata fetches.
  Future<CommandResult> playPreview(LinkPreview preview) async {
    final track = preview.track;
    final queue = _queue;
    final playback = _playback;
    if (track == null || queue == null || playback == null) {
      return resolveAndPlay(preview.rawInput);
    }
    _lastParsed = preview.parsed;
    _recordHistory(preview.parsed);
    _lastResolved = ResolvedLinkTarget(
      parsed: preview.parsed,
      track: track,
      radioPage: preview.radioPage,
      displayTitle: track.title,
    );
    _resolving = true;
    _notify();
    try {
      final radioResult = await queue.startRadio(
        track,
        autoPlay: true,
        startPosition: preview.parsed.startPosition,
        origin: QueueOrigin.link,
        prefetchedPage: preview.radioPage,
      );
      final CommandResult result;
      if (radioResult.ok || playback.snapshot.track?.videoId == track.videoId) {
        result = radioResult;
      } else {
        result = await queue.loadTracks(
          [track],
          origin: QueueOrigin.link,
          autoPlay: true,
          startPosition: preview.parsed.startPosition,
          sourceLabel: track.title,
        );
      }
      _resolving = false;
      _lastResult = result;
      _notify();
      return result;
    } catch (e) {
      _resolving = false;
      final result = CommandFailure(mapInnerTubeException(e));
      _lastResult = result;
      _notify();
      return result;
    }
  }

  /// Appends an already-previewed single track to the active queue without
  /// interrupting the currently playing track.
  Future<CommandResult> addPreviewToQueue(LinkPreview preview) async {
    final track = preview.track;
    final queue = _queue;
    if (track == null || queue == null) {
      return const CommandFailure(
        InvalidState('No single track available to add to queue.'),
      );
    }
    final result = await queue.addToQueue(track, origin: QueueOrigin.link);
    _lastResult = result;
    _notify();
    return result;
  }

  ParsedLink parse(String input) {
    final parsed = LinkParser.parse(input);
    _lastParsed = parsed;
    _recordHistory(parsed);
    _lastResult = parsed.isSupported
        ? CommandSuccess<ParsedLink>(parsed)
        : CommandFailure(
            InvalidState(parsed.errorReason ?? 'Unsupported link.'),
          );
    _notify();
    return parsed;
  }

  Future<CommandResult> resolveAndPlay(String input) =>
      _executeAction(input, _LinkAction.playNow);

  Future<CommandResult> resolveAndPlayRadio(String input) =>
      _executeAction(input, _LinkAction.playRadio);

  Future<CommandResult> resolveAndQueue(String input) =>
      _executeAction(input, _LinkAction.queue);

  Future<CommandResult> resolveAndDownload(String input) =>
      _executeAction(input, _LinkAction.download);

  void clearHistory() {
    _history.clear();
    _lastParsed = null;
    _lastResolved = null;
    _lastResult = const CommandSuccess<void>();
    _notify();
  }

  Future<CommandResult> _executeAction(String input, _LinkAction action) async {
    final parsed = LinkParser.parse(input);
    _lastParsed = parsed;
    _recordHistory(parsed);

    if (!parsed.isSupported) {
      final result = CommandFailure(
        InvalidState(parsed.errorReason ?? 'Unsupported URL.'),
      );
      _lastResult = result;
      _notify();
      return result;
    }

    final resolver = _resolver;
    final playback = _playback;
    final queue = _queue;
    final downloads = _downloads;
    if (resolver == null ||
        playback == null ||
        queue == null ||
        downloads == null) {
      const result = CommandFailure(
        InvalidState('LinksState dependencies are not attached.'),
      );
      _lastResult = result;
      _notify();
      return result;
    }

    _resolving = true;
    _notify();

    try {
      final target = await resolver.resolve(parsed);
      _lastResolved = target;

      final CommandResult actionResult;
      if (target.isArtist) {
        if (_library != null) {
          final page = await _library!.openArtist(
            browseId: target.artistBrowseId,
            artistName: target.artistName ?? target.displayTitle ?? '',
          );
          actionResult = page != null
              ? CommandSuccess<ArtistPage>(page)
              : CommandSuccess<ResolvedLinkTarget>(target);
        } else if (target.playlistTracks.isNotEmpty) {
          actionResult = await queue.loadTracks(
            target.playlistTracks,
            origin: QueueOrigin.link,
            autoPlay: action != _LinkAction.queue,
            sourceLabel: target.displayTitle,
          );
        } else {
          actionResult = const CommandFailure(
            InvalidState('Artist page navigation is not available.'),
          );
        }
      } else if (target.isAlbum &&
          action == _LinkAction.playNow &&
          _library != null) {
        actionResult = await _library!.openAlbum(
          AlbumRef(
            id: target.albumBrowseId,
            name: target.albumTitle ?? target.displayTitle ?? 'Album',
          ),
          thumbnails: target.albumThumbnails,
        );
      } else {
        switch (action) {
          case _LinkAction.playNow:
            if (target.isPlaylist) {
              actionResult = await queue.loadTracks(
                target.playlistTracks,
                origin: QueueOrigin.link,
                continuation: target.continuation,
                autoPlay: true,
                startPosition: parsed.startPosition,
                sourceLabel: target.displayTitle,
              );
            } else {
              // Route hydrated direct links through the exact same queue/radio
              // initialization pipeline used by Search results so UP NEXT,
              // mood chips, lyrics/related IDs, and playback state stay in sync.
              final radioResult = await queue.startRadio(
                target.track!,
                autoPlay: true,
                startPosition: parsed.startPosition,
                origin: QueueOrigin.link,
                prefetchedPage: target.radioPage,
              );
              if (radioResult.ok ||
                  playback.snapshot.track?.videoId == target.track!.videoId) {
                actionResult = radioResult;
              } else {
                // If radio context could not be fetched (e.g. non-radioable upload
                // or offline track), still replace UP NEXT with the hydrated track
                // and start playback cleanly instead of leaving a stale queue.
                actionResult = await queue.loadTracks(
                  [target.track!],
                  origin: QueueOrigin.link,
                  autoPlay: true,
                  startPosition: parsed.startPosition,
                  sourceLabel: target.track!.title,
                );
              }
            }
          case _LinkAction.playRadio:
            if (target.isPlaylist) {
              actionResult = await queue.loadTracks(
                target.playlistTracks,
                origin: QueueOrigin.link,
                continuation: target.continuation,
                autoPlay: true,
                startPosition: parsed.startPosition,
                sourceLabel: target.displayTitle,
              );
            } else {
              actionResult = await queue.startRadio(
                target.track!,
                autoPlay: true,
                startPosition: parsed.startPosition,
                origin: QueueOrigin.link,
                prefetchedPage: target.radioPage,
              );
            }
          case _LinkAction.queue:
            if (target.isPlaylist) {
              actionResult = await queue.loadTracks(
                target.playlistTracks,
                origin: QueueOrigin.link,
                continuation: target.continuation,
                autoPlay: false,
                sourceLabel: target.displayTitle,
              );
            } else {
              actionResult = await queue.loadTracks(
                [target.track!],
                origin: QueueOrigin.link,
                autoPlay: false,
              );
            }
          case _LinkAction.download:
            if (target.track == null) {
              actionResult = const CommandFailure(
                InvalidState('No single track target to download.'),
              );
            } else {
              actionResult = await downloads.downloadTrack(target.track!);
            }
        }
      }

      _resolving = false;
      _lastResult = actionResult;
      _notify();
      return actionResult;
    } catch (e) {
      _resolving = false;
      final failure = mapInnerTubeException(e);
      final result = CommandFailure(failure);
      _lastResult = result;
      _notify();
      return result;
    }
  }

  void _recordHistory(ParsedLink parsed) {
    _history.removeWhere((item) => item.rawInput == parsed.rawInput);
    _history.insert(0, parsed);
    if (_history.length > maxHistory) {
      _history.removeRange(maxHistory, _history.length);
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
    super.dispose();
  }
}

enum _LinkAction { playNow, playRadio, queue, download }
