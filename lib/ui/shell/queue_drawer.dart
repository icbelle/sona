/// Collapsible right "Upcoming tracks" Queue Drawer matching `docsui_reference.html`.
///
/// Ownership: `lib/ui/shell/`. Uses `package:material_ui/material_ui.dart` and `lib/state/` only.
/// NEVER imports `lib/core/`.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/widgets/beat_indicator.dart';
import 'package:ytmusic_client/ui/widgets/queue_motion.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/motion/remove_gesture.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/motion/tactile_reorder_list.dart';
import 'package:ytmusic_client/ui/widgets/track_actions.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';
import 'package:ytmusic_client/ui/widgets/track_multi_select.dart';
import 'package:ytmusic_client/ui/widgets/visual_effects_preferences.dart';

final class QueueDrawerContent extends StatefulWidget {
  const QueueDrawerContent({
    super.key,
    required this.appState,
    required this.strings,
    required this.accentColor,
    required this.onClose,
    this.onLyrics,
    required this.onOpenNowPlaying,
  });

  final AppState appState;
  final AppStrings strings;
  final Color accentColor;
  final VoidCallback onClose;
  final VoidCallback? onLyrics;
  final VoidCallback onOpenNowPlaying;

  @override
  State<QueueDrawerContent> createState() => _QueueDrawerContentState();
}

final class _QueueDrawerContentState extends State<QueueDrawerContent> {
  final TrackMultiSelectionController _selection =
      TrackMultiSelectionController();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  String _queueRowKey(QueueItem item) => 'qd_${identityHashCode(item)}';

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final strings = widget.strings;
    final accentColor = widget.accentColor;

    return AnimatedBuilder(
      animation: Listenable.merge([
        appState.queue,
        appState.playback.transport,
        appState.downloads.statusChanges,
        appState.library,
        appState.settings,
        _selection,
      ]),
      builder: (context, _) {
        final q = appState.queue.snapshot;
        final pb = appState.playback.snapshot;
        final currentTrack = pb.track ?? q.currentItem?.track;
        final upNextIndices = <int>[];
        for (var i = 0; i < q.items.length; i++) {
          if (i > q.currentIndex) {
            upNextIndices.add(i);
          }
        }
        final upNextKeys = [
          for (final idx in upNextIndices) _queueRowKey(q.items[idx]),
        ];
        if (_selection.isActive) {
          _selection.pruneToValidKeys(upNextKeys);
        }
        final selectedQueueIndices = <int>[
          for (var localIdx = 0; localIdx < upNextIndices.length; localIdx++)
            if (_selection.isSelected(upNextKeys[localIdx]))
              upNextIndices[localIdx],
        ];
        final selectedTracks = [
          for (final idx in selectedQueueIndices) q.items[idx].track,
        ];

        return Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Cascade(
                  0,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            strings.queueDrawerTitle,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        _lyricsPreviewButton(),
                        IconButton(
                          tooltip: strings.close,
                          onPressed: widget.onClose,
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            SonaIcons.close,
                            size: 18,
                            color: AppColors.iconMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Body
                Expanded(
                  child: ScrollConfiguration(
                    behavior: const NoMouseDragScrollBehavior(),
                    child: CustomScrollView(
                      scrollCacheExtent: const ScrollCacheExtent.pixels(800),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // NOW PLAYING
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    8,
                                    0,
                                    8,
                                    8,
                                  ),
                                  child: Text(
                                    strings.nowPlayingSection,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.0,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),

                                if (currentTrack != null)
                                  Cascade(
                                    1,
                                    child: _NowPlayingQueueCard(
                                      track: currentTrack,
                                      strings: strings,
                                      accentColor: accentColor,
                                      rating: appState.library.ratingFor(
                                        currentTrack.videoId,
                                      ),
                                      onLike: () => appState.library.toggleLike(
                                        currentTrack,
                                      ),
                                      onDislike: () => appState.library
                                          .toggleDislike(currentTrack),
                                      onTap: widget.onOpenNowPlaying,
                                    ),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: AppColors.card,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          strings.nothingPlaying,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          strings.queueEmptyHint,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (currentTrack != null)
                                  _ContextCards(
                                    key: ValueKey(
                                      appState.settings.libraryScope,
                                    ),
                                    track: currentTrack,
                                    app: appState,
                                    strings: strings,
                                    accent: accentColor,
                                    onLyrics:
                                        widget.onLyrics ??
                                        widget.onOpenNowPlaying,
                                  ),

                                const SizedBox(height: 16),

                                // Autoplay toggle card
                                _autoplayCard(),

                                const SizedBox(height: 16),

                                // UP NEXT + Clear
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    8,
                                    0,
                                    8,
                                    6,
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        strings.upNextSection,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.0,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                      const Spacer(),
                                      if (q.items.isNotEmpty)
                                        InkWell(
                                          onTap: appState.queue.clear,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 3,
                                            ),
                                            child: Text(
                                              strings.clear,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),

                                if (upNextIndices.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      strings.queueEmpty,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),

                        if (upNextIndices.isNotEmpty)
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            sliver: SliverTactileReorderList(
                              itemCount: upNextIndices.length,
                              accentColor: accentColor,
                              onReorder: (oldLocal, newLocal) {
                                if (oldLocal < 0 ||
                                    oldLocal >= upNextIndices.length ||
                                    newLocal < 0 ||
                                    newLocal >= upNextIndices.length) {
                                  return;
                                }
                                appState.queue.reorder(
                                  upNextIndices[oldLocal],
                                  upNextIndices[newLocal],
                                );
                              },
                              itemBuilder: (context, localIdx) {
                                final idx = upNextIndices[localIdx];
                                final queueItem = q.items[idx];
                                final rowKey = upNextKeys[localIdx];
                                return RemoveGesture(
                                  key: ValueKey<Object>((
                                    'drawer_q',
                                    ObjectKey(queueItem),
                                  )),
                                  enabled: !_selection.isActive,
                                  deleteLabel: strings.actionSwipeRemove,
                                  onDelete: () async {
                                    final items = appState.queue.snapshot.items;
                                    if (idx >= items.length ||
                                        !identical(items[idx], queueItem)) {
                                      return;
                                    }
                                    final removal = appState.queue.removeAt(
                                      idx,
                                    );
                                    AppToastHost.show(
                                      context,
                                      duration:
                                          appState.settings.queueNoticeDuration,
                                      message: strings.toastQueueRemoved(
                                        queueItem.track.title,
                                      ),
                                      actionLabel: strings.actionUndo,
                                      onAction: () => appState.queue.insertAt(
                                        idx,
                                        queueItem,
                                      ),
                                      stripeColor: accentColor,
                                      icon: SonaIcons.trash,
                                    );
                                    await removal;
                                  },
                                  child: Cascade(
                                    4 + localIdx,
                                    child: _QueueItemRow(
                                      reorderIndex: localIdx,
                                      track: queueItem.track,
                                      strings: strings,
                                      accentColor: accentColor,
                                      selected: _selection.isSelected(rowKey),
                                      selectionMode: _selection.isActive,
                                      onTap: () {
                                        if (_selection.handleRowTap(
                                          key: rowKey,
                                          index: localIdx,
                                          orderedKeys: upNextKeys,
                                        )) {
                                          return;
                                        }
                                        appState.queue.jumpTo(idx);
                                      },
                                      onMoreTap: (pos) => showTrackContextMenu(
                                        context: context,
                                        globalPosition: pos,
                                        appState: appState,
                                        strings: strings,
                                        track: queueItem.track,
                                        queueIndex: idx,
                                        onCloseQueue: widget.onClose,
                                        onSelect: () =>
                                            _selection.selectFromMenu(
                                              key: rowKey,
                                              index: localIdx,
                                            ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),

                        if (q.autoplayEnabled && q.hasMore)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                            sliver: SliverToBoxAdapter(
                              child: OutlinedButton.icon(
                                onPressed: q.autoExtending
                                    ? null
                                    : appState.queue.loadMoreRadio,
                                icon: q.autoExtending
                                    ? const BeatIndicator.compact(size: 14)
                                    : const Icon(SonaIcons.sparkle, size: 15),
                                label: Text(strings.loadMoreRadio),
                              ),
                            ),
                          ),

                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: _selection.isActive ? 86 : 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: MultiSelectActionBar(
                count: selectedTracks.length,
                strings: strings,
                accentColor: accentColor,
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
                onRemoveFromList: selectedQueueIndices.isNotEmpty
                    ? () => unawaited(() async {
                        final removed = await appState.queue.removeIndices(
                          selectedQueueIndices,
                        );
                        _selection.clear();
                        if (!context.mounted || removed.isEmpty) return;
                        AppToastHost.show(
                          context,
                          duration: appState.settings.queueNoticeDuration,
                          message: strings.toastRemovedTracksFromQueue(
                            removed.length,
                          ),
                          actionLabel: strings.actionUndo,
                          onAction: () => appState.queue.insertMany(removed),
                          stripeColor: accentColor,
                          icon: SonaIcons.trash,
                        );
                      }())
                    : null,
                onCancel: _selection.clear,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _autoplayCard() => Container(
    margin: const EdgeInsets.symmetric(horizontal: 4),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.strings.autoplayTitle,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.strings.autoplaySubtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Switch(
          key: const ValueKey('ytm-autoplay'),
          value: widget.appState.queue.autoplayEnabled,
          activeThumbColor: AppColors.onAccent(widget.accentColor),
          activeTrackColor: widget.accentColor,
          onChanged: (v) {
            widget.appState.queue.setAutoplayEnabled(v);
          },
        ),
      ],
    ),
  );
  Widget _lyricsPreviewButton() {
    final enabled = widget.appState.settings.lyricsPreview;
    return IconButton(
      key: const ValueKey('queue-lyrics-preview-toggle'),
      tooltip: widget.strings.lyricsPreview,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        backgroundColor: enabled
            ? widget.accentColor.withValues(alpha: 0.14)
            : Colors.transparent,
      ),
      onPressed: () {
        final next = !widget.appState.settings.lyricsPreview;
        unawaited(
          widget.appState.settings.setPreference(
            widget.appState.settings.previewKey,
            next,
          ),
        );
        if (next) {
          final hasLines =
              widget.appState.lyrics.snapshot.document?.hasLyrics ?? false;
          unawaited(
            widget.appState.lyrics.fetchForCurrentTrack(
              forceRefresh: !hasLines,
            ),
          );
        }
      },
      icon: Icon(
        enabled ? SonaIcons.lyricsActive : SonaIcons.lyrics,
        size: 18,
        color: enabled ? widget.accentColor : AppColors.iconMuted,
      ),
    );
  }
}

final class _NowPlayingQueueCard extends StatelessWidget {
  const _NowPlayingQueueCard({
    required this.track,
    required this.strings,
    required this.accentColor,
    required this.rating,
    required this.onLike,
    required this.onDislike,
    required this.onTap,
  });

  final Track track;
  final AppStrings strings;
  final Color accentColor;
  final TrackRating rating;
  final VoidCallback onLike;
  final VoidCallback onDislike;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final thumbUrl = pickBestThumbnailUrl(
      track.thumbnails,
      videoId: track.videoId,
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, constraints) => TrackArtwork(
                  url: thumbUrl,
                  size: constraints.maxWidth,
                  borderRadius: 8,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.35,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings.localizeArtist(
                          track.artistLabel,
                          fallback: track.videoId,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: rating == TrackRating.liked
                      ? strings.actionUnlike
                      : strings.actionLike,
                  onPressed: onLike,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    rating == TrackRating.liked
                        ? SonaIcons.likeActive
                        : SonaIcons.like,
                    size: 18,
                    color: rating == TrackRating.liked
                        ? accentColor
                        : AppColors.iconMuted,
                  ),
                ),
                IconButton(
                  tooltip: rating == TrackRating.disliked
                      ? strings.actionUndislike
                      : strings.actionDislike,
                  onPressed: onDislike,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    rating == TrackRating.disliked
                        ? SonaIcons.dislikeActive
                        : SonaIcons.dislike,
                    size: 18,
                    color: rating == TrackRating.disliked
                        ? AppColors.textPrimary
                        : AppColors.iconMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

final class _QueueItemRow extends StatefulWidget {
  const _QueueItemRow({
    required this.reorderIndex,
    required this.track,
    required this.strings,
    required this.onTap,
    required this.onMoreTap,
    this.accentColor = AppColors.defaultAccent,
    this.selected = false,
    this.selectionMode = false,
  });

  final int reorderIndex;
  final Track track;
  final AppStrings strings;
  final VoidCallback onTap;
  final void Function(Offset globalPos) onMoreTap;
  final Color accentColor;
  final bool selected;
  final bool selectionMode;

  @override
  State<_QueueItemRow> createState() => _QueueItemRowState();
}

final class _QueueItemRowState extends State<_QueueItemRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onSecondaryTapDown: (d) => widget.onMoreTap(d.globalPosition),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: widget.selected
                ? widget.accentColor.withValues(alpha: 0.16)
                : (_hovered ? AppColors.cardHover : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
            border: widget.selected
                ? Border.all(color: widget.accentColor.withValues(alpha: 0.38))
                : null,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TrackArtwork(
                      url: pickBestThumbnailUrl(
                        widget.track.thumbnails,
                        videoId: widget.track.videoId,
                      ),
                      size: 40,
                      borderRadius: 4,
                    ),
                    if (widget.selected)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.56),
                          alignment: Alignment.center,
                          child: Icon(
                            SonaIcons.checkCircleFill,
                            size: 19,
                            color: widget.accentColor,
                          ),
                        ),
                      )
                    else if (_hovered && !widget.selectionMode)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.56),
                          alignment: Alignment.center,
                          child: const Icon(
                            SonaIcons.play,
                            size: 18,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.strings.localizeArtist(
                        widget.track.artistLabel,
                        fallback: widget.track.videoId,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_hovered)
                Tooltip(
                  message: widget.strings.actionMore,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) =>
                        widget.onMoreTap(details.globalPosition),
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                      child: const Icon(
                        SonaIcons.more,
                        size: 18,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                )
              else if (widget.track.duration > Duration.zero)
                Text(
                  formatClockDuration(widget.track.duration),
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontSize: 12,
                    fontFeatures: AppTheme.tabularNums,
                    color: AppColors.textDim,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContextCards extends StatefulWidget {
  const _ContextCards({
    super.key,
    required this.track,
    required this.app,
    required this.strings,
    required this.accent,
    required this.onLyrics,
  });
  final Track track;
  final AppState app;
  final AppStrings strings;
  final Color accent;
  final VoidCallback onLyrics;
  @override
  State<_ContextCards> createState() => _Cards();
}

class _Cards extends State<_ContextCards> {
  ArtistPage? yt;
  bool? following;
  bool _bannerAvailable = true;
  bool busy = false, requested = false;
  int _artistLoadGeneration = 0;
  bool _wasPreviewEnabled = false;
  bool _userReopenedPreview = false;

  @override
  void initState() {
    super.initState();
    _wasPreviewEnabled = widget.app.settings.lyricsPreview;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(loadArtist(widget.track));
        loadLyrics();
      }
    });
  }

  @override
  void didUpdateWidget(_ContextCards old) {
    super.didUpdateWidget(old);
    final trackChanged = old.track.videoId != widget.track.videoId;
    final artistHydrated =
        !trackChanged &&
        yt == null &&
        (old.track.artists.firstOrNull?.id ?? '').trim().isEmpty &&
        (widget.track.artists.firstOrNull?.id ?? '').trim().isNotEmpty;
    final previewEnabled = widget.app.settings.lyricsPreview;
    final reopened = !_wasPreviewEnabled && previewEnabled;
    _wasPreviewEnabled = previewEnabled;
    if (!previewEnabled) {
      _userReopenedPreview = false;
    } else if (reopened) {
      _userReopenedPreview = true;
    }
    if (trackChanged) {
      // Invalidate pending metadata before the first frame of the new track.
      final scheduledGen = ++_artistLoadGeneration;
      yt = null;
      following = null;
      busy = false;
      _bannerAvailable = false;
      requested = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || scheduledGen != _artistLoadGeneration) return;
        unawaited(loadArtist(widget.track));
        loadLyrics();
      });
    } else if (artistHydrated) {
      final scheduledGen = ++_artistLoadGeneration;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || scheduledGen != _artistLoadGeneration) return;
        unawaited(loadArtist(widget.track));
      });
    } else if (reopened || (!requested && previewEnabled)) {
      if (reopened) requested = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) loadLyrics(forceIfEmpty: reopened);
      });
    }
  }

  void loadLyrics({bool forceIfEmpty = false}) {
    final app = widget.app;
    if (!app.settings.lyricsPreview) return;
    if (requested && !forceIfEmpty) return;
    requested = true;
    final hasLines = app.lyrics.snapshot.document?.hasLyrics ?? false;
    unawaited(
      app.lyrics.fetchForCurrentTrack(forceRefresh: forceIfEmpty && !hasLines),
    );
  }

  Future<void> loadArtist(Track track) async {
    final gen = ++_artistLoadGeneration;
    final app = widget.app;
    try {
      final nextArtist = await app.library.previewArtist(track);
      if (!mounted || gen != _artistLoadGeneration) return;

      // Decode the incoming banner before showing the new card.
      final nextImage = nextArtist == null
          ? null
          : pickBestThumbnailUrl(nextArtist.thumbnails);
      var bannerReady = nextImage != null && nextImage.trim().isNotEmpty;
      if (bannerReady && WidgetsBinding.instance is WidgetsFlutterBinding) {
        bannerReady = await TrackArtwork.precacheCoverAsync(
          context,
          nextImage,
          edge: 316,
          timeout: const Duration(milliseconds: 2500),
        );
        if (!mounted || gen != _artistLoadGeneration) return;
      }

      final nextFollowing = nextArtist == null
          ? null
          : app.library.subscriptionStatus(nextArtist);
      setState(() {
        yt = nextArtist;
        following = nextFollowing;
        _bannerAvailable = bannerReady;
      });
    } catch (_) {
      /* Optional metadata may be unavailable offline. */
    }
  }

  Future<void> toggle() async {
    if (busy) return;
    if (yt == null || following == null) return;
    final currentFollow = following!;
    final value = !currentFollow;
    setState(() => busy = true);
    final generation = _artistLoadGeneration;
    final ok = await widget.app.library.followArtist(yt!, value);
    if (!mounted || generation != _artistLoadGeneration) return;
    setState(() {
      busy = false;
      if (ok) following = value;
    });
    if (!ok) {
      AppToastHost.show(
        context,
        message:
            widget.app.library.lastFollowError ?? widget.strings.writeFailure,
      );
    }
  }

  Widget box(Widget child, {Key? key}) => Container(
    key: key,
    margin: const EdgeInsets.only(top: 12),
    decoration: BoxDecoration(
      color: Color.lerp(AppColors.card, widget.accent, .16),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final app = widget.app, s = widget.strings;
    return ListenableBuilder(
      listenable: Listenable.merge([
        app.library,
        app.playback.transport,
        app.queue,
        app.settings,
      ]),
      builder: (context, _) {
        final name = yt?.name;
        final image = yt == null ? null : pickBestThumbnailUrl(yt!.thumbnails);
        final sub = yt?.subtitle;
        final bio = yt?.description;
        if (yt != null) {
          following = app.library.subscriptionStatus(yt!);
        }
        final effectiveFollowing = following;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Cascade(
              2,
              child: _LyricsPreviewReveal(
                app: app,
                strings: s,
                accent: widget.accent,
                enabled: app.settings.lyricsPreview,
                userReopened: _userReopenedPreview,
                onLyrics: widget.onLyrics,
              ),
            ),
            if (name != null && name.isNotEmpty)
              Cascade(
                3,
                child: box(
                  key: const ValueKey('queue-about-artist-card'),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (image != null && image.isNotEmpty && _bannerAvailable)
                        SizedBox(
                          height: 136,
                          child: LayoutBuilder(
                            builder: (_, constraints) {
                              final w =
                                  constraints.maxWidth.isFinite &&
                                      constraints.maxWidth > 0
                                  ? constraints.maxWidth
                                  : 316.0;
                              return TrackArtwork(
                                key: const ValueKey(
                                  'queue-about-artist-banner',
                                ),
                                url: image,
                                size: w,
                                width: w,
                                height: 136,
                                borderRadius: 0,
                                showBorder: false,
                                keepPreviousOnChange: true,
                                fallbackIcon: SonaIcons.artist,
                              );
                            },
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.aboutArtist,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      InkWell(
                                        onTap: () {
                                          if (yt != null) {
                                            app.library.openArtist(
                                              browseId: yt!.browseId,
                                              artistName: name,
                                            );
                                          }
                                        },
                                        child: Text(
                                          name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 17,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (sub != null && sub.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          s.localizeSubtitle(sub),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (effectiveFollowing != null) ...[
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    key: const ValueKey(
                                      'queue-about-artist-follow-btn',
                                    ),
                                    onPressed: busy ? null : toggle,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.textPrimary,
                                      side: const BorderSide(
                                        color: Colors.white24,
                                      ),
                                      shape: const StadiumBorder(),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    child: Text(
                                      effectiveFollowing
                                          ? s.following
                                          : s.follow,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (bio != null && bio.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                bio,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Isolated staggered downward reveal host for the right-sidebar `Lyrics preview`.
///
/// Drives its own `AnimationController` (`240ms` open / `175ms` close) so ticks
/// never rebuild `AppShell`, playback transport, or `About the artist`, and
/// detaches its `app.lyrics` listener completely once fully collapsed.
final class _LyricsPreviewReveal extends StatefulWidget {
  const _LyricsPreviewReveal({
    required this.app,
    required this.strings,
    required this.accent,
    required this.enabled,
    required this.userReopened,
    required this.onLyrics,
  });

  final AppState app;
  final AppStrings strings;
  final Color accent;
  final bool enabled;
  final bool userReopened;
  final VoidCallback onLyrics;

  @override
  State<_LyricsPreviewReveal> createState() => _LyricsPreviewRevealState();
}

final class _LyricsPreviewRevealState extends State<_LyricsPreviewReveal>
    with SingleTickerProviderStateMixin {
  static const Duration _openDuration = Duration(milliseconds: 240);
  static const Duration _closeDuration = Duration(milliseconds: 175);

  late final AnimationController _controller;
  late final CurvedAnimation _sizeAnimation;
  late final CurvedAnimation _headerCurve;
  late final Animation<Offset> _headerSlide;
  late final CurvedAnimation _bodyCurve;
  late final Animation<double> _bodySlideY;

  bool _lyricsListenerAttached = false;
  bool _targetOpen = false;
  bool _wasDisabledByMedia = false;

  // Snapshot of last rendered lines so collapsing keeps content visible while
  // fading out smoothly even if lyrics state changes during teardown.
  List<String> _cachedLines = const [];
  int _cachedActiveIndex = -1;
  bool _cachedSynced = false;
  bool _cachedLoading = false;
  bool _cachedPlaying = false;
  String _cachedTrackKey = 'ytm_none';
  VoidCallback? _cachedInterpolateTick;

  bool get _reduceMotion =>
      widget.app.settings.reduceVisualMotion || _wasDisabledByMedia;

  @override
  void initState() {
    super.initState();
    _syncLyricsListener(attach: widget.enabled);
    _captureLyricsState();
    _targetOpen = _computeTargetOpen();

    _controller = AnimationController(
      vsync: this,
      duration: _openDuration,
      reverseDuration: _closeDuration,
      value: _targetOpen ? 1.0 : 0.0,
    );
    _controller.addStatusListener(_handleAnimationStatus);

    _sizeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic.flipped,
    );
    _headerCurve = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      reverseCurve: const Interval(0.45, 1.0, curve: Curves.easeIn),
    );
    _headerSlide = Tween<Offset>(
      begin: const Offset(0, -0.25),
      end: Offset.zero,
    ).animate(_headerCurve);

    _bodyCurve = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
      reverseCurve: const Interval(0.45, 1.0, curve: Curves.easeIn),
    );
    _bodySlideY = Tween<double>(begin: -10.0, end: 0.0).animate(_bodyCurve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled != _wasDisabledByMedia) {
      _wasDisabledByMedia = disabled;
      if (disabled) {
        _controller.value = _targetOpen ? 1.0 : 0.0;
        _syncLyricsListener(
          attach:
              widget.enabled || _controller.status != AnimationStatus.dismissed,
        );
      }
    }
  }

  @override
  void didUpdateWidget(covariant _LyricsPreviewReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.app != widget.app) {
      if (_lyricsListenerAttached) {
        oldWidget.app.lyrics.removeListener(_onLyricsChanged);
        _lyricsListenerAttached = false;
      }
    }
    if (widget.enabled) {
      _syncLyricsListener(attach: true);
      _captureLyricsState();
    }
    _syncTargetOpen();
  }

  void _syncLyricsListener({required bool attach}) {
    if (attach && !_lyricsListenerAttached) {
      widget.app.lyrics.addListener(_onLyricsChanged);
      _lyricsListenerAttached = true;
    } else if (!attach && _lyricsListenerAttached) {
      widget.app.lyrics.removeListener(_onLyricsChanged);
      _lyricsListenerAttached = false;
    }
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (!mounted) return;
    if (status == AnimationStatus.dismissed && !widget.enabled) {
      _syncLyricsListener(attach: false);
      setState(() {});
    }
  }

  void _onLyricsChanged() {
    if (!mounted) return;
    _captureLyricsState();
    final nextOpen = _computeTargetOpen();
    if (nextOpen != _targetOpen) {
      _syncTargetOpen();
    }
    setState(() {});
  }

  bool _computeTargetOpen() {
    if (!widget.enabled) return false;
    return _cachedLines.isNotEmpty || _cachedLoading || widget.userReopened;
  }

  void _syncTargetOpen() {
    final nextOpen = _computeTargetOpen();
    if (nextOpen == _targetOpen) return;
    _targetOpen = nextOpen;
    if (_reduceMotion) {
      _controller.value = nextOpen ? 1.0 : 0.0;
      if (!nextOpen && !widget.enabled) {
        _syncLyricsListener(attach: false);
      }
      return;
    }
    if (nextOpen) {
      unawaited(_controller.forward());
    } else {
      unawaited(_controller.reverse());
    }
  }

  void _captureLyricsState() {
    final app = widget.app;
    final snap = app.lyrics.snapshot;
    final lines = <String>[];
    var activeIndex = -1;
    var isSynced = false;
    VoidCallback? onInterpolateTick;

    final activeTrack =
        app.playback.snapshot.track ?? app.queue.snapshot.currentItem?.track;
    final isPlaying = app.playback.snapshot.phase == PlaybackPhase.playing;
    final trackKey = activeTrack?.videoId ?? 'ytm_none';
    if (activeTrack != null && snap.videoId == activeTrack.videoId) {
      final doc = snap.document;
      if (doc != null) {
        if (doc.synced && doc.lines.isNotEmpty) {
          isSynced = true;
          onInterpolateTick = app.lyrics.refreshActiveLineInterpolated;
          final rawActive = snap.activeLineIndex;
          for (var i = 0; i < doc.lines.length; i++) {
            final text = doc.lines[i].text.trim();
            if (text.isEmpty) continue;
            lines.add(text);
            if (i <= rawActive) {
              activeIndex = lines.length - 1;
            }
          }
        } else {
          lines.addAll(
            (doc.plainLyrics?.split('\n') ?? const <String>[])
                .map((l) => l.trim())
                .where((l) => l.isNotEmpty),
          );
        }
      }
    }

    _cachedLines = lines;
    _cachedActiveIndex = activeIndex;
    _cachedSynced = isSynced;
    _cachedLoading = snap.loading;
    _cachedPlaying = isPlaying;
    _cachedTrackKey = trackKey;
    _cachedInterpolateTick = onInterpolateTick;
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleAnimationStatus);
    _syncLyricsListener(attach: false);
    _bodyCurve.dispose();
    _headerCurve.dispose();
    _sizeAnimation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = _reduceMotion;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (!_targetOpen && _controller.status == AnimationStatus.dismissed) {
          return const SizedBox.shrink();
        }
        if (_controller.value == 0.0 && !_targetOpen) {
          return const SizedBox.shrink();
        }

        final bodyContent = _cachedLines.isEmpty
            ? Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: Text(
                  _cachedLoading
                      ? widget.strings.loading
                      : widget.strings.lyricsNotFound,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                    height: 1.4,
                  ),
                ),
              )
            : AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  if (reduceMotion) return child;
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.05),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: _LyricsPreviewScroller(
                  key: ValueKey('lyrics_preview_$_cachedTrackKey'),
                  trackKey: _cachedTrackKey,
                  lines: _cachedLines,
                  activeIndex: _cachedActiveIndex,
                  isSynced: _cachedSynced,
                  isPlaying: _cachedPlaying,
                  accentColor: widget.accent,
                  reduceMotion: reduceMotion,
                  onInterpolateTick: _cachedInterpolateTick,
                ),
              );

        return ClipRect(
          key: const ValueKey('queue-lyrics-preview-clip'),
          child: SizeTransition(
            key: const ValueKey('queue-lyrics-preview-size'),
            sizeFactor: _sizeAnimation,
            axis: Axis.vertical,
            alignment: Alignment.topCenter,
            child: _FramelessLyricsPreview(
              key: const ValueKey('queue-lyrics-preview-card'),
              label: widget.strings.lyricsPreview,
              reduceMotion: reduceMotion,
              headerOpacity: _headerCurve,
              headerSlide: _headerSlide,
              bodyOpacity: _bodyCurve,
              bodySlideY: _bodySlideY,
              onTap: widget.onLyrics,
              child: bodyContent,
            ),
          ),
        );
      },
    );
  }
}

/// Frameless, transparent open-space container for the right sidebar's
/// `Lyrics preview` section. Renders completely transparent at rest (no card
/// fill, border, or elevation) and reveals only a subtle 4% surface wash on
/// pointer hover to indicate that clicking opens the full lyrics view.
final class _FramelessLyricsPreview extends StatefulWidget {
  const _FramelessLyricsPreview({
    super.key,
    required this.label,
    required this.reduceMotion,
    required this.headerOpacity,
    required this.headerSlide,
    required this.bodyOpacity,
    required this.bodySlideY,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool reduceMotion;
  final Animation<double> headerOpacity;
  final Animation<Offset> headerSlide;
  final Animation<double> bodyOpacity;
  final Animation<double> bodySlideY;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_FramelessLyricsPreview> createState() =>
      _FramelessLyricsPreviewState();
}

final class _FramelessLyricsPreviewState
    extends State<_FramelessLyricsPreview> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final disableAnim =
        widget.reduceMotion || MediaQuery.disableAnimationsOf(context);
    final hoverDuration = disableAnim
        ? Duration.zero
        : const Duration(milliseconds: 150);

    final headerWidget = Text(
      widget.label,
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        color: AppColors.textDim,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 2),
      child: Semantics(
        button: true,
        label: widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: AnimatedContainer(
              key: const ValueKey('queue-lyrics-preview-surface'),
              duration: hoverDuration,
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              decoration: BoxDecoration(
                color: _hovered
                    ? Colors.white.withValues(alpha: 0.04)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (disableAnim)
                    headerWidget
                  else
                    FadeTransition(
                      key: const ValueKey('queue-lyrics-preview-header-fade'),
                      opacity: widget.headerOpacity,
                      child: SlideTransition(
                        position: widget.headerSlide,
                        child: headerWidget,
                      ),
                    ),
                  const SizedBox(height: 4),
                  if (disableAnim)
                    widget.child
                  else
                    FadeTransition(
                      key: const ValueKey('queue-lyrics-preview-body-fade'),
                      opacity: widget.bodyOpacity,
                      child: Transform.translate(
                        offset: Offset(0, widget.bodySlideY.value),
                        child: widget.child,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Smooth auto-scrolling lyrics preview matching `NowPlayingScreen`'s
/// `_SyncedLyricsView` motion inside the Queue Drawer sidebar.
final class _LyricsPreviewScroller extends StatefulWidget {
  const _LyricsPreviewScroller({
    super.key,
    required this.trackKey,
    required this.lines,
    required this.activeIndex,
    required this.isSynced,
    required this.isPlaying,
    required this.accentColor,
    required this.reduceMotion,
    this.onInterpolateTick,
  });

  final String trackKey;
  final List<String> lines;
  final int activeIndex;
  final bool isSynced;
  final bool isPlaying;
  final Color accentColor;
  final bool reduceMotion;
  final VoidCallback? onInterpolateTick;

  @override
  State<_LyricsPreviewScroller> createState() => _LyricsPreviewScrollerState();
}

final class _LyricsPreviewScrollerState extends State<_LyricsPreviewScroller>
    with WidgetsBindingObserver {
  static const double _viewportHeight = 172.0;
  static const double _topPadding = 22.0;
  static const Duration _scrollAnimDuration = Duration(milliseconds: 460);
  static const Duration _interpolatedTickInterval = Duration(milliseconds: 100);
  static const Duration _perfTickInterval = Duration(milliseconds: 250);

  final ScrollController _scrollController = ScrollController();
  final GlobalKey _viewportKey = GlobalKey();
  late List<GlobalKey> _lineKeys;

  Timer? _interpolatedSyncTimer;
  Duration? _activeTickInterval;
  AppLifecycleState? _lifecycleState;
  bool _performanceMode = false;
  bool _pauseWhenUnfocused = true;
  int _lastScrolledLine = -1;
  bool _tickerEnabled = true;

  bool get _isRealFlutterBinding =>
      WidgetsBinding.instance is WidgetsFlutterBinding;

  @override
  void initState() {
    super.initState();
    _lifecycleState = WidgetsBinding.instance.lifecycleState;
    WidgetsBinding.instance.addObserver(this);
    _lineKeys = List<GlobalKey>.generate(
      widget.lines.length,
      (_) => GlobalKey(),
    );
    _syncInterpolatedTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.isSynced && widget.activeIndex >= 0) {
        _lastScrolledLine = widget.activeIndex;
        _scrollToLine(widget.activeIndex, animate: false);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final prefs = VisualEffectsPreferences.maybeOf(context);
    final nextPerf = prefs?.performanceMode ?? false;
    final nextPauseUnfocused = prefs?.pauseAnimationsWhenUnfocused ?? true;
    final enabled = TickerMode.valuesOf(context).enabled;
    if (enabled != _tickerEnabled ||
        nextPerf != _performanceMode ||
        nextPauseUnfocused != _pauseWhenUnfocused) {
      _tickerEnabled = enabled;
      _performanceMode = nextPerf;
      _pauseWhenUnfocused = nextPauseUnfocused;
      _syncInterpolatedTimer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final prev = _lifecycleState;
    _lifecycleState = state;
    _syncInterpolatedTimer();
    if (state == AppLifecycleState.resumed && prev != state && mounted) {
      widget.onInterpolateTick?.call();
    }
  }

  @override
  void didUpdateWidget(covariant _LyricsPreviewScroller oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncInterpolatedTimer();

    final trackChanged = oldWidget.trackKey != widget.trackKey;
    final countChanged = oldWidget.lines.length != widget.lines.length;
    if (trackChanged || countChanged) {
      _lineKeys = List<GlobalKey>.generate(
        widget.lines.length,
        (_) => GlobalKey(),
      );
      _lastScrolledLine = -1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.isSynced && widget.activeIndex >= 0) {
          _lastScrolledLine = widget.activeIndex;
          _scrollToLine(widget.activeIndex, animate: false);
        } else if (_scrollController.hasClients) {
          _scrollController.jumpTo(0.0);
        }
      });
      return;
    }

    if (widget.isSynced &&
        widget.activeIndex != _lastScrolledLine &&
        widget.activeIndex >= 0) {
      _lastScrolledLine = widget.activeIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _scrollToLine(widget.activeIndex, animate: true);
      });
    } else if (widget.isSynced &&
        widget.activeIndex < 0 &&
        _lastScrolledLine >= 0) {
      _lastScrolledLine = -1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        if (widget.reduceMotion || MediaQuery.disableAnimationsOf(context)) {
          _scrollController.jumpTo(0.0);
        } else {
          unawaited(
            _scrollController.animateTo(
              0.0,
              duration: _scrollAnimDuration,
              curve: Curves.easeInOutCubic,
            ),
          );
        }
      });
    }
  }

  void _syncInterpolatedTimer() {
    if (!_isRealFlutterBinding) return;
    final tick = widget.onInterpolateTick;
    final allowed =
        _tickerEnabled &&
        lifecycleAllowsAnimation(
          _lifecycleState,
          pauseWhenUnfocused: _performanceMode || _pauseWhenUnfocused,
        );
    final desiredInterval = _performanceMode
        ? _perfTickInterval
        : _interpolatedTickInterval;
    if (allowed &&
        tick != null &&
        widget.isSynced &&
        widget.isPlaying &&
        widget.lines.isNotEmpty) {
      if (_interpolatedSyncTimer == null ||
          _activeTickInterval != desiredInterval) {
        _interpolatedSyncTimer?.cancel();
        _activeTickInterval = desiredInterval;
        _interpolatedSyncTimer = Timer.periodic(desiredInterval, (_) {
          if (!mounted) return;
          widget.onInterpolateTick?.call();
        });
      }
    } else {
      _interpolatedSyncTimer?.cancel();
      _interpolatedSyncTimer = null;
      _activeTickInterval = null;
    }
  }

  void _scrollToLine(int index, {required bool animate}) {
    if (!mounted || !_scrollController.hasClients) return;
    if (index < 0 || index >= _lineKeys.length) return;
    final lineBox =
        _lineKeys[index].currentContext?.findRenderObject() as RenderBox?;
    final viewportBox =
        _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (lineBox == null ||
        viewportBox == null ||
        !lineBox.hasSize ||
        !viewportBox.hasSize) {
      return;
    }

    final lineTopInViewport = lineBox
        .localToGlobal(Offset.zero, ancestor: viewportBox)
        .dy;
    final desiredTop = index <= 0
        ? _topPadding
        : viewportBox.size.height * 0.20;
    final delta = lineTopInViewport - desiredTop;
    final maxExtent = _scrollController.position.maxScrollExtent;
    final targetOffset = (_scrollController.offset + delta).clamp(
      0.0,
      maxExtent,
    );
    if ((targetOffset - _scrollController.offset).abs() < 1.0) return;

    final instant =
        !animate ||
        widget.reduceMotion ||
        MediaQuery.disableAnimationsOf(context);
    if (instant) {
      _scrollController.jumpTo(targetOffset);
    } else {
      unawaited(
        _scrollController.animateTo(
          targetOffset,
          duration: _scrollAnimDuration,
          curve: Curves.easeInOutCubic,
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _interpolatedSyncTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeIdx = widget.isSynced ? widget.activeIndex : -1;
    final animDuration = widget.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 280);

    return RepaintBoundary(
      child: SizedBox(
        key: _viewportKey,
        height: _viewportHeight,
        child: ShaderMask(
          key: const ValueKey('queue-lyrics-preview-mask'),
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
            stops: [0.0, 0.14, 0.80, 1.0],
          ).createShader(bounds),
          blendMode: BlendMode.dstIn,
          child: SingleChildScrollView(
            key: const ValueKey('queue-lyrics-preview-scroll'),
            controller: _scrollController,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(0, _topPadding, 0, 128),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < widget.lines.length; i++)
                  _buildLine(
                    index: i,
                    text: widget.lines[i],
                    activeIdx: activeIdx,
                    animDuration: animDuration,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLine({
    required int index,
    required String text,
    required int activeIdx,
    required Duration animDuration,
  }) {
    final isActive = widget.isSynced && index == activeIdx;
    final isPast = widget.isSynced && activeIdx >= 0 && index < activeIdx;
    final textColor = !widget.isSynced
        ? Colors.white.withValues(alpha: 0.82)
        : isActive
        ? Colors.white
        : (activeIdx < 0 && index == 0)
        ? Colors.white.withValues(alpha: 0.88)
        : isPast
        ? Colors.white.withValues(alpha: 0.34)
        : Colors.white.withValues(alpha: 0.56);

    return KeyedSubtree(
      key: _lineKeys[index],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedContainer(
                duration: animDuration,
                curve: Curves.easeOutCubic,
                width: 2.5,
                margin: const EdgeInsets.symmetric(vertical: 5),
                decoration: BoxDecoration(
                  color: isActive ? widget.accentColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(9, 4, 4, 4),
                  child: AnimatedDefaultTextStyle(
                    duration: animDuration,
                    curve: Curves.easeOutCubic,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.38,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                      letterSpacing: -0.15,
                      color: textColor,
                      shadows: isActive
                          ? [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.55),
                                blurRadius: 8,
                              ),
                              Shadow(
                                color: Colors.white.withValues(alpha: 0.18),
                                blurRadius: 10,
                              ),
                            ]
                          : [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 6,
                              ),
                            ],
                    ),
                    child: Text(
                      text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
