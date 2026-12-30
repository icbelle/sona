/// Playlist detail & tracklist screen opened from the sidebar playlists or Library.
///
/// Ownership: `lib/ui/screens/`. Uses `package:material_ui/material_ui.dart` and `lib/state/` only.
/// NEVER imports `lib/core/`.
library;

import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/motion/remove_gesture.dart';

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/widgets/motion/feed_entrance.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/playlist_cover_store.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/widgets/beat_indicator.dart';
import 'package:ytmusic_client/ui/widgets/file_drop_zone.dart';
import 'package:ytmusic_client/ui/widgets/motion/tactile_reorder_list.dart';
import 'package:ytmusic_client/ui/widgets/playlist_editor.dart';
import 'package:ytmusic_client/ui/widgets/download_progress.dart';
import 'package:ytmusic_client/ui/widgets/track_actions.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';
import 'package:ytmusic_client/ui/widgets/track_multi_select.dart';
import 'package:ytmusic_client/ui/widgets/track_tile.dart';

final class PlaylistDetailScreen extends StatefulWidget {
  const PlaylistDetailScreen({
    super.key,
    required this.appState,
    required this.strings,
    required this.filterQuery,
  });

  final AppState appState;
  final AppStrings strings;
  final String filterQuery;

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

final class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  String? _busyAction;
  String? _busyPlaylistId;
  final TrackMultiSelectionController _selection =
      TrackMultiSelectionController();
  String? _lastPlaylistBrowseId;
  bool _multiSelectBusy = false;

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  String _trackRowKey(Track track, int index) {
    final setId = track.setVideoId?.trim();
    if (setId != null && setId.isNotEmpty) return setId;
    return '${track.videoId}#$index';
  }

  Future<void> _removeSelectedTracks(
    BuildContext context,
    LibraryPlaylist playlist,
    List<Track> selectedTracks,
    AppStrings strings,
  ) async {
    if (_multiSelectBusy || selectedTracks.isEmpty) return;
    final removable = playlist.isLikedMusic
        ? selectedTracks
        : selectedTracks
              .where((t) => t.setVideoId != null && t.setVideoId!.isNotEmpty)
              .toList(growable: false);
    if (removable.isEmpty) return;

    final confirmed = await showMultiSelectRemoveConfirmDialog(
      context,
      strings: strings,
      count: removable.length,
    );
    if (!confirmed || !mounted || !context.mounted) return;

    setState(() => _multiSelectBusy = true);
    var removedCount = 0;
    try {
      for (final track in removable) {
        if (!mounted) break;
        final ok = await widget.appState.library.removePlaylistTrack(
          playlist,
          track,
        );
        if (ok) removedCount++;
      }
    } finally {
      if (mounted) {
        setState(() => _multiSelectBusy = false);
      }
    }
    _selection.clear();
    if (!context.mounted) return;
    if (removedCount > 0) {
      AppToastHost.show(
        context,
        message: strings.toastRemovedTracksFromList(removedCount),
        icon: SonaIcons.trash,
      );
    } else {
      AppToastHost.show(context, message: strings.writeFailure);
    }
  }

  Future<void> _runFullPlaylistAction(
    LibraryPlaylist playlist,
    String action,
    FutureOr<void> Function(List<Track> fullTracks) onReady,
  ) async {
    if (_busyAction != null && _busyPlaylistId == playlist.playlistId) return;
    final lib = widget.appState.library;
    if (lib.activePlaylistLoading ||
        lib.activePlaylistError != null ||
        lib.activePlaylist?.playlistId != playlist.playlistId) {
      return;
    }
    if (!lib.activePlaylistHasMore) {
      final current = lib.activePlaylistTracks;
      if (current.isEmpty) return;
      await onReady(current);
      return;
    }

    setState(() {
      _busyAction = action;
      _busyPlaylistId = playlist.playlistId;
    });
    try {
      final fullTracks = await lib.ensureActivePlaylistFullyLoaded(
        expectedPlaylistId: playlist.playlistId,
      );
      if (!mounted || fullTracks.isEmpty) return;
      await onReady(fullTracks);
    } finally {
      if (mounted &&
          _busyAction == action &&
          _busyPlaylistId == playlist.playlistId) {
        setState(() {
          _busyAction = null;
          _busyPlaylistId = null;
        });
      }
    }
  }

  void _playFromTrackIndex(
    LibraryPlaylist playlist,
    List<Track> allTracks,
    int startIndex,
  ) {
    if (startIndex < 0 || startIndex >= allTracks.length) return;
    final clickedTrack = allTracks[startIndex];
    if (widget.appState.playback.snapshot.track?.videoId ==
        clickedTrack.videoId) {
      unawaited(widget.appState.playback.togglePlayPause());
      return;
    }
    final initialCount = allTracks.length;
    final rotated = [...allTracks.sublist(startIndex)];
    final lib = widget.appState.library;
    final hadMore = lib.activePlaylistHasMore;

    unawaited(
      widget.appState.queue
          .loadTracks(rotated, origin: QueueOrigin.home, autoPlay: true)
          .then((_) async {
            if (!hadMore || !mounted) return;
            final fullTracks = await lib.ensureActivePlaylistFullyLoaded(
              expectedPlaylistId: playlist.playlistId,
            );
            if (!mounted || fullTracks.length <= initialCount) return;
            await widget.appState.queue.appendPlaylistTailTracks(
              fullTracks.sublist(initialCount),
              expectedActiveVideoId: clickedTrack.videoId,
              origin: QueueOrigin.home,
            );
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final strings = widget.strings;
    final filterQuery = widget.filterQuery;

    return AnimatedBuilder(
      animation: Listenable.merge([
        appState.library,
        appState.settings,
        appState.playback.transport,
        appState.downloads.statusChanges,
        appState.palette,
        _selection,
      ]),
      builder: (context, _) {
        final lib = appState.library;

        final pb = appState.playback.snapshot;
        final palette = AppPaletteColors.of(context, appState.palette.palette);
        final playlist = lib.activePlaylist;
        if (playlist == null) {
          if (_lastPlaylistBrowseId != null) {
            _lastPlaylistBrowseId = null;
            _selection.clear();
          }
          return Center(
            child: Text(
              strings.playlistEmpty,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          );
        }
        if (_lastPlaylistBrowseId != playlist.browseId) {
          _lastPlaylistBrowseId = playlist.browseId;
          _selection.clear();
        }

        final width = MediaQuery.sizeOf(context).width;
        final isCompact = width < 720;
        final horizontalPad = isCompact ? 14.0 : 28.0;

        final allTracks = lib.activePlaylistTracks;
        final loaded =
            !lib.activePlaylistLoading && lib.activePlaylistError == null;
        final canPlay = loaded && allTracks.isNotEmpty;
        final query = filterQuery.trim().toLowerCase();
        final tracks = query.isEmpty
            ? allTracks
            : allTracks
                  .where(
                    (t) =>
                        t.title.toLowerCase().contains(query) ||
                        t.artistLabel.toLowerCase().contains(query),
                  )
                  .toList();
        final visibleKeys = [
          for (var i = 0; i < tracks.length; i++) _trackRowKey(tracks[i], i),
        ];
        if (_selection.isActive) {
          _selection.pruneToValidKeys(visibleKeys);
        }
        final selectedTracks = <Track>[
          for (var i = 0; i < tracks.length; i++)
            if (_selection.isSelected(visibleKeys[i])) tracks[i],
        ];
        final canRemoveSelected =
            selectedTracks.isNotEmpty &&
            (playlist.isLikedMusic ||
                (playlist.canManage &&
                    selectedTracks.any(
                      (t) => t.setVideoId != null && t.setVideoId!.isNotEmpty,
                    )));
        final actionBusyHere =
            _busyAction != null && _busyPlaylistId == playlist.playlistId;

        final displayTitle = playlist.isLikedMusic
            ? strings.likedMusicTitle
            : strings.localizeItemTitle(playlist.title);
        final rawSubtitle = playlist.isPinned && playlist.subtitle.isEmpty
            ? strings.autoPlaylistSubtitle
            : lib.playlistDescription(playlist.playlistId) ?? playlist.subtitle;
        final displaySubtitle = strings.localizeSubtitle(rawSubtitle);
        final heroThumb =
            appState.settings.playlistCover(playlist.playlistId) ??
            pickBestThumbnailUrl(playlist.thumbnails) ??
            (allTracks.isNotEmpty
                ? pickBestThumbnailUrl(
                    allTracks.first.thumbnails,
                    videoId: allTracks.first.videoId,
                  )
                : null);

        final trackSlivers = <Widget>[
          if (!lib.activePlaylistLoading &&
              lib.activePlaylistError == null &&
              tracks.isNotEmpty)
            if (playlist.canManage &&
                !lib.activePlaylistHasMore &&
                query.isEmpty &&
                tracks.length > 1 &&
                tracks.every(
                  (t) => t.setVideoId != null && t.setVideoId!.isNotEmpty,
                ))
              SliverTactileReorderList(
                key: const ValueKey('yt-playlist-reorder-list'),
                itemCount: tracks.length,
                accentColor: palette.accent,
                onReorder: (oldIndex, newIndex) async {
                  final ok = await lib.reorderActivePlaylistTrack(
                    oldIndex,
                    newIndex,
                  );
                  if (!ok && context.mounted) {
                    AppToastHost.show(context, message: strings.writeFailure);
                  }
                },
                itemBuilder: (context, i) {
                  final track = tracks[i];
                  final rowKey = visibleKeys[i];
                  return RemoveGesture(
                    key: ValueKey(
                      'yt-row-${track.setVideoId ?? '${track.videoId}_$i'}',
                    ),
                    enabled: !_selection.isActive,
                    deleteLabel: strings.actionSwipeRemove,
                    confirmDelete: () async {
                      final ok = await lib.removePlaylistTrack(playlist, track);
                      if (!ok && context.mounted) {
                        AppToastHost.show(
                          context,
                          message: strings.writeFailure,
                        );
                      }
                      return ok;
                    },
                    child: TrackTile(
                      track: track,
                      accentColor: palette.accent,
                      indexLabel: i + 1,
                      reorderIndex: _selection.isActive ? null : i,
                      isCurrent: pb.track?.videoId == track.videoId,
                      isPlaying:
                          pb.track?.videoId == track.videoId &&
                          pb.phase == PlaybackPhase.playing,
                      selected: _selection.isSelected(rowKey),
                      selectionMode: _selection.isActive,
                      downloadStatus: appState.downloads.statusFor(
                        track.videoId,
                      ),
                      onDownloadTap: () =>
                          appState.downloads.downloadTrack(track),
                      rating: lib.ratingFor(track.videoId),
                      strings: strings,
                      onLike: () => lib.toggleLike(track),
                      onDislike: () => lib.toggleDislike(track),
                      onMoreTap: (pos) => showTrackContextMenu(
                        context: context,
                        globalPosition: pos,
                        appState: appState,
                        strings: strings,
                        track: track,
                        fromPlaylist: playlist,
                        onSelect: () =>
                            _selection.selectFromMenu(key: rowKey, index: i),
                      ),
                      onTap: () {
                        if (_selection.handleRowTap(
                          key: rowKey,
                          index: i,
                          orderedKeys: visibleKeys,
                        )) {
                          return;
                        }
                        _playFromTrackIndex(playlist, allTracks, i);
                      },
                    ),
                  );
                },
              )
            else
              SliverList.builder(
                itemCount: tracks.length,
                itemBuilder: (context, i) {
                  final track = tracks[i];
                  final rowKey = visibleKeys[i];
                  return RemoveGesture(
                    key: ValueKey(
                      'yt-row-${track.setVideoId ?? '${track.videoId}_$i'}',
                    ),
                    enabled:
                        !_selection.isActive &&
                        (playlist.isLikedMusic ||
                            (playlist.canManage && track.setVideoId != null)),
                    deleteLabel: strings.actionSwipeRemove,
                    confirmDelete: () async {
                      final ok = await lib.removePlaylistTrack(playlist, track);
                      if (!ok && context.mounted) {
                        AppToastHost.show(
                          context,
                          message: strings.writeFailure,
                        );
                      }
                      return ok;
                    },
                    child: TrackTile(
                      track: track,
                      accentColor: palette.accent,
                      indexLabel: i + 1,
                      isCurrent: pb.track?.videoId == track.videoId,
                      isPlaying:
                          pb.track?.videoId == track.videoId &&
                          pb.phase == PlaybackPhase.playing,
                      selected: _selection.isSelected(rowKey),
                      selectionMode: _selection.isActive,
                      downloadStatus: appState.downloads.statusFor(
                        track.videoId,
                      ),
                      onDownloadTap: () =>
                          appState.downloads.downloadTrack(track),
                      rating: lib.ratingFor(track.videoId),
                      strings: strings,
                      onLike: () => lib.toggleLike(track),
                      onDislike: () => lib.toggleDislike(track),
                      onMoreTap: (pos) => showTrackContextMenu(
                        context: context,
                        globalPosition: pos,
                        appState: appState,
                        strings: strings,
                        track: track,
                        fromPlaylist: playlist,
                        onSelect: () =>
                            _selection.selectFromMenu(key: rowKey, index: i),
                      ),
                      onTap: () {
                        if (_selection.handleRowTap(
                          key: rowKey,
                          index: i,
                          orderedKeys: visibleKeys,
                        )) {
                          return;
                        }
                        final idx = query.isEmpty
                            ? i
                            : allTracks.indexOf(track);
                        _playFromTrackIndex(playlist, allTracks, idx);
                      },
                    ),
                  );
                },
              ),
          if (!lib.activePlaylistLoading &&
              lib.activePlaylistError == null &&
              (lib.activePlaylistLoadingMore || lib.activePlaylistHasMore))
            SliverToBoxAdapter(
              key: const ValueKey('yt-playlist-loading-more'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: lib.activePlaylistLoadingMore
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            BeatIndicator.compact(
                              size: 16,
                              color: palette.accent,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              strings.loading,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        )
                      : OutlinedButton(
                          onPressed: () =>
                              unawaited(lib.loadMoreActivePlaylistTracks()),
                          child: Text(strings.retry),
                        ),
                ),
              ),
            ),
        ];

        return Stack(
          children: [
            ScrollConfiguration(
              behavior: const NoMouseDragScrollBehavior(),
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (lib.activePlaylistHasMore &&
                      !lib.activePlaylistLoadingMore &&
                      notification.metrics.pixels >=
                          notification.metrics.maxScrollExtent - 320) {
                    unawaited(lib.loadMoreActivePlaylistTracks());
                  }
                  return false;
                },
                child: FeedEntrance(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    8,
                    horizontalPad,
                    _selection.isActive ? 96 : 40,
                  ),
                  trailingSlivers: trackSlivers,
                  children: [
                    // Hero Header
                    Wrap(
                      spacing: 20,
                      runSpacing: 16,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        if (playlist.canManage && !playlist.isLikedMusic)
                          FileDropZone(
                            key: Key(
                              'playlist-detail-cover-drop-zone-${playlist.playlistId}',
                            ),
                            onFileDropped: (dropped) => unawaited(() async {
                              try {
                                final file =
                                    await resolveDroppedImageToLocalFile(
                                      dropped,
                                    );
                                if (!context.mounted) return;
                                final saved = await saveLocalCover(
                                  context,
                                  appState,
                                  strings,
                                  playlist.playlistId,
                                  file.uri.toString(),
                                );
                                if (saved && context.mounted) {
                                  AppToastHost.show(
                                    context,
                                    message: strings.writeSuccess,
                                  );
                                }
                              } on FormatException {
                                if (context.mounted) {
                                  AppToastHost.show(
                                    context,
                                    message: strings.unsupportedCoverFormat,
                                  );
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  AppToastHost.show(
                                    context,
                                    message: strings.coverSaveFailed,
                                  );
                                }
                              }
                            }()),
                            onUnsupportedFile: () {
                              if (context.mounted) {
                                AppToastHost.show(
                                  context,
                                  message: strings.unsupportedCoverFormat,
                                );
                              }
                            },
                            builder: (_, isDragHovering) {
                              final artSize = isCompact ? 120.0 : 164.0;
                              return AnimatedContainer(
                                key: Key(
                                  'playlist-detail-cover-surface-${playlist.playlistId}',
                                ),
                                duration: const Duration(milliseconds: 160),
                                curve: Curves.easeOutCubic,
                                padding: EdgeInsets.all(isDragHovering ? 3 : 0),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(13),
                                  border: isDragHovering
                                      ? Border.all(
                                          color: palette.accent.withValues(
                                            alpha: 0.9,
                                          ),
                                          width: 2,
                                        )
                                      : null,
                                ),
                                child: SizedBox(
                                  width: artSize,
                                  height: artSize,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      TrackArtwork(
                                        url: heroThumb,
                                        size: artSize,
                                        borderRadius: 10,
                                        keepPreviousOnChange: true,
                                      ),
                                      if (isDragHovering)
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(
                                              alpha: 0.65,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Center(
                                            child: Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    SonaIcons.image,
                                                    size: 24,
                                                    color: palette.accent,
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    strings.dropCoverHint,
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: palette.accent,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          )
                        else
                          TrackArtwork(
                            url: heroThumb,
                            size: isCompact ? 120 : 164,
                            borderRadius: 10,
                            keepPreviousOnChange: true,
                          ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (displaySubtitle.isNotEmpty)
                                Text(
                                  displaySubtitle,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              const SizedBox(height: 6),
                              Text(
                                displayTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isCompact ? 24 : 30,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.8,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (loaded &&
                                      (allTracks.isNotEmpty ||
                                          !lib.activePlaylistHasMore))
                                    Text(
                                      strings.trackCountLabel(allTracks.length),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  if (loaded &&
                                      !lib.activePlaylistHasMore &&
                                      allTracks.isNotEmpty &&
                                      allTracks.every(
                                        (t) => appState.downloads.isDownloaded(
                                          t.videoId,
                                        ),
                                      )) ...[
                                    const SizedBox(width: 6),
                                    Tooltip(
                                      message: strings.tooltipDownloaded,
                                      child: Icon(
                                        SonaIcons.downloaded,
                                        key: Key(
                                          'playlist_detail_downloaded_${playlist.playlistId}',
                                        ),
                                        size: 15,
                                        color: AppColors.statusGreen,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  InkWell(
                                    onTap: !canPlay || actionBusyHere
                                        ? null
                                        : () => unawaited(
                                            _runFullPlaylistAction(
                                              playlist,
                                              'play',
                                              (fullTracks) =>
                                                  appState.queue.loadTracks(
                                                    fullTracks,
                                                    origin: QueueOrigin.home,
                                                    autoPlay: true,
                                                  ),
                                            ),
                                          ),
                                    borderRadius: BorderRadius.circular(999),
                                    child: Opacity(
                                      opacity: !canPlay ? 0.45 : 1.0,
                                      child: Container(
                                        height: 36,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.textPrimary,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (actionBusyHere &&
                                                _busyAction == 'play')
                                              const BeatIndicator.compact(
                                                size: 14,
                                                color: AppColors.bg,
                                              )
                                            else
                                              const Icon(
                                                SonaIcons.play,
                                                size: 18,
                                                color: AppColors.bg,
                                              ),
                                            const SizedBox(width: 6),
                                            Text(
                                              strings.playAll,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.bg,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: !canPlay || actionBusyHere
                                        ? null
                                        : () => unawaited(
                                            _runFullPlaylistAction(
                                              playlist,
                                              'shuffle',
                                              (fullTracks) async {
                                                final shuffled =
                                                    List<Track>.from(fullTracks)
                                                      ..shuffle(Random());
                                                await appState.queue.loadTracks(
                                                  shuffled,
                                                  origin: QueueOrigin.home,
                                                  autoPlay: true,
                                                );
                                              },
                                            ),
                                          ),
                                    borderRadius: BorderRadius.circular(999),
                                    child: Opacity(
                                      opacity: !canPlay ? 0.45 : 1.0,
                                      child: Container(
                                        height: 36,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF24242B),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (actionBusyHere &&
                                                _busyAction == 'shuffle')
                                              const BeatIndicator.compact(
                                                size: 14,
                                                color: AppColors.textPrimary,
                                              )
                                            else
                                              const Icon(
                                                SonaIcons.shuffle,
                                                size: 16,
                                                color: AppColors.textPrimary,
                                              ),
                                            const SizedBox(width: 6),
                                            Text(
                                              strings.shufflePlay,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    key: const ValueKey('yt-download-all'),
                                    onTap: !canPlay || actionBusyHere
                                        ? null
                                        : () => unawaited(
                                            _runFullPlaylistAction(
                                              playlist,
                                              'download',
                                              (fullTracks) {
                                                final queued = appState
                                                    .downloads
                                                    .downloadTracks(fullTracks);
                                                if (!mounted) return;
                                                AppToastHost.show(
                                                  this.context,
                                                  message: queued
                                                      ? strings.downloadQueued
                                                      : strings.writeFailure,
                                                );
                                              },
                                            ),
                                          ),
                                    borderRadius: BorderRadius.circular(999),
                                    child: Opacity(
                                      opacity: !canPlay ? 0.45 : 1.0,
                                      child: Container(
                                        height: 36,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF24242B),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (actionBusyHere &&
                                                _busyAction == 'download')
                                              const BeatIndicator.compact(
                                                size: 14,
                                                color: AppColors.textPrimary,
                                              )
                                            else
                                              const Icon(
                                                SonaIcons.download,
                                                size: 16,
                                                color: AppColors.textPrimary,
                                              ),
                                            const SizedBox(width: 6),
                                            Text(
                                              strings.downloadAll,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (playlist.canManage)
                                    TextButton(
                                      key: const ValueKey('yt-edit-playlist'),
                                      onPressed:
                                          lib.writingPlaylist(
                                            playlist.playlistId,
                                          )
                                          ? null
                                          : () => managePlaylist(
                                              context,
                                              appState,
                                              strings,
                                              delete: false,
                                              yt: playlist,
                                            ),
                                      child: Text(strings.editPlaylist),
                                    ),
                                  if (!playlist.isLikedMusic)
                                    Builder(
                                      builder: (context) {
                                        final isPinned = lib
                                            .isUserPinnedToSidebar(
                                              playlist.browseId,
                                            );
                                        return InkWell(
                                          onTap: () =>
                                              lib.togglePinSidebarPlaylist(
                                                playlist,
                                              ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          child: Container(
                                            height: 36,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isPinned
                                                  ? palette.accent.withValues(
                                                      alpha: 0.16,
                                                    )
                                                  : const Color(0xFF24242B),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: isPinned
                                                    ? palette.accent.withValues(
                                                        alpha: 0.45,
                                                      )
                                                    : AppColors.border,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  isPinned
                                                      ? SonaIcons.pinActive
                                                      : SonaIcons.pin,
                                                  size: 16,
                                                  color: isPinned
                                                      ? palette.accent
                                                      : AppColors.textPrimary,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  isPinned
                                                      ? strings
                                                            .actionUnpinFromSidebar
                                                      : strings
                                                            .actionPinToSidebar,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: isPinned
                                                        ? palette.accent
                                                        : AppColors.textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (playlist.canManage)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          key: const ValueKey('yt-delete-playlist'),
                          onPressed: lib.writingPlaylist(playlist.playlistId)
                              ? null
                              : () => managePlaylist(
                                  context,
                                  appState,
                                  strings,
                                  delete: true,
                                  yt: playlist,
                                ),
                          child: Text(
                            strings.deletePlaylist,
                            style: const TextStyle(color: AppColors.danger),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    DownloadProgress(
                      downloads: appState.downloads,
                      strings: strings,
                      accent: palette.accent,
                    ),
                    const SizedBox(height: 8),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 12),

                    if (lib.activePlaylistLoading)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: BeatIndicator(
                            color: palette.accent,
                            label: strings.loading,
                            showTimer: true,
                          ),
                        ),
                      )
                    else if (lib.activePlaylistError != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Column(
                          children: [
                            Text(
                              lib.activePlaylistError!.userMessage,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: () => lib.openPlaylist(playlist),
                              child: Text(strings.retry),
                            ),
                          ],
                        ),
                      )
                    else if (tracks.isEmpty &&
                        (allTracks.isNotEmpty || !lib.activePlaylistHasMore))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: Text(
                            query.isNotEmpty
                                ? strings.filterNoMatches(filterQuery.trim())
                                : strings.playlistEmpty,
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: MultiSelectActionBar(
                count: selectedTracks.length,
                strings: strings,
                accentColor: palette.lightAccent,
                busy: _multiSelectBusy,
                reducedMotion: appState.settings.reduceVisualMotion,
                onAddToPlaylist: () => unawaited(() async {
                  final ok = await showAddTracksToPlaylistPicker(
                    context: context,
                    appState: appState,
                    strings: strings,
                    tracks: selectedTracks,
                  );
                  if (ok && mounted) {
                    _selection.clear();
                  }
                }()),
                onAddToQueue: () => unawaited(() async {
                  await appState.queue.addTracksToQueue(
                    selectedTracks,
                    origin: QueueOrigin.home,
                  );
                  if (!context.mounted) return;
                  AppToastHost.show(
                    context,
                    message: strings.toastAddedTracksToQueue(
                      selectedTracks.length,
                    ),
                  );
                  _selection.clear();
                }()),
                onRemoveFromList: canRemoveSelected
                    ? () => unawaited(
                        _removeSelectedTracks(
                          context,
                          playlist,
                          selectedTracks,
                          strings,
                        ),
                      )
                    : null,
                onCancel: _selection.clear,
              ),
            ),
          ],
        );
      },
    );
  }
}
