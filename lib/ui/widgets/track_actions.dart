/// Shared YouTube Music-style track/card context menu (`⋮`), playlist picker, and hover overlays.
///
/// Ownership: `lib/ui/widgets/`. Uses `package:material_ui/material_ui.dart` and `lib/state/` only.
/// NEVER imports `lib/core/`.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';

import 'package:ytmusic_client/ui/widgets/playlist_editor.dart';
import 'package:ytmusic_client/ui/widgets/sleep_timer_button.dart';

enum _TrackMenuAction {
  select,
  like,
  dislike,
  sleepTimer,
  removeFromPlaylist,
  goToAlbum,
  copyLink,
  startMix,
  playNext,
  addToQueue,
  download,
  saveToPlaylist,
  removeFromQueue,
  goToArtist,
  pinListenAgain,
  dismissQueue,
}

enum _FeedItemMenuAction { playNow, pinToSidebar, goToArtist, copyLink }

void _showToast(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  IconData? icon,
}) {
  AppToastHost.show(
    context,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
    icon: icon,
  );
}

Future<bool> showAddToPlaylistPicker({
  required BuildContext context,
  required AppState appState,
  required AppStrings strings,
  required Track track,
}) => showAddTracksToPlaylistPicker(
  context: context,
  appState: appState,
  strings: strings,
  tracks: [track],
);

Future<bool> showAddTracksToPlaylistPicker({
  required BuildContext context,
  required AppState appState,
  required AppStrings strings,
  required List<Track> tracks,
}) async {
  if (tracks.isEmpty) return false;
  if (!appState.settings.authStatus.isAuthenticated) {
    _showToast(context, strings.playlistAuthRequired);
    return false;
  }
  final generation = appState.library.accountGeneration;
  final editable = appState.library.playlists
      .where((p) => p.canManage)
      .toList();
  const create = LibraryPlaylist(browseId: '', title: '');
  var picked = await showDialog<LibraryPlaylist>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(strings.actionSaveToPlaylist),
      content: SizedBox(
        width: 360,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 340),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: editable.length + 1,
            separatorBuilder: (_, _) =>
                const Divider(height: 1, color: AppColors.border),
            itemBuilder: (ctx, i) {
              if (i == 0) {
                return ListTile(
                  leading: const Icon(SonaIcons.newPlaylist),
                  title: Text(strings.newPlaylist),
                  onTap: () => Navigator.pop(ctx, create),
                );
              }
              final pl = editable[i - 1];
              return ListTile(
                dense: true,
                title: Text(
                  strings.localizeItemTitle(pl.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: pl.subtitle.isNotEmpty
                    ? Text(
                        strings.localizeSubtitle(pl.subtitle),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      )
                    : null,
                onTap: () => Navigator.of(ctx).pop(pl),
              );
            },
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(strings.cancel),
        ),
      ],
    ),
  );

  if (identical(picked, create) &&
      context.mounted &&
      generation == appState.library.accountGeneration) {
    picked = await createYouTubePlaylist(
      context,
      appState,
      strings,
      onFailure: () => _showToast(context, strings.writeFailure),
    );
  }
  if (picked == null ||
      !context.mounted ||
      generation != appState.library.accountGeneration) {
    return false;
  }
  if (tracks.length == 1) {
    final res = await appState.library.addTrackToPlaylist(
      playlist: picked,
      videoId: tracks.first.videoId,
    );
    if (!context.mounted || generation != appState.library.accountGeneration) {
      return false;
    }
    if (res is CommandSuccess<String>) {
      _showToast(context, strings.toastAddedToPlaylist(picked.title));
      return true;
    } else if (res case CommandFailure(:final failure)) {
      _showToast(context, failure.userMessage);
    }
    return false;
  }

  final res = await appState.library.addTracksToPlaylist(
    playlist: picked,
    videoIds: [for (final t in tracks) t.videoId],
  );
  if (!context.mounted || generation != appState.library.accountGeneration) {
    return false;
  }
  if (res is CommandSuccess<int>) {
    final addedCount = res.value ?? tracks.length;
    _showToast(
      context,
      strings.toastAddedTracksToPlaylist(addedCount, picked.title),
    );
    return true;
  } else if (res case CommandFailure(:final failure)) {
    _showToast(context, failure.userMessage);
  }
  return false;
}

/// Top horizontal Like / Dislike icon strip inside the track context menu.
final class _TrackRatingBarMenuEntry extends PopupMenuEntry<_TrackMenuAction> {
  const _TrackRatingBarMenuEntry({
    required this.liked,
    required this.disliked,
    required this.likeTooltip,
    required this.dislikeTooltip,
    required this.accentColor,
  });

  final bool liked;
  final bool disliked;
  final String likeTooltip;
  final String dislikeTooltip;
  final Color accentColor;

  @override
  double get height => 48.0;

  @override
  bool represents(_TrackMenuAction? value) =>
      value == _TrackMenuAction.like || value == _TrackMenuAction.dislike;

  @override
  State<_TrackRatingBarMenuEntry> createState() =>
      _TrackRatingBarMenuEntryState();
}

final class _TrackRatingBarMenuEntryState
    extends State<_TrackRatingBarMenuEntry> {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
          child: SizedBox(
            height: 40,
            child: Row(
              key: const Key('track_menu_rating_bar'),
              children: [
                Expanded(
                  child: _RatingStripButton(
                    key: const Key('track_menu_like_btn'),
                    tooltip: widget.likeTooltip,
                    icon: widget.liked ? SonaIcons.likeActive : SonaIcons.like,
                    active: widget.liked,
                    activeColor: widget.accentColor,
                    onTap: () => Navigator.pop(context, _TrackMenuAction.like),
                  ),
                ),
                Container(
                  key: const Key('track_menu_rating_divider_v'),
                  width: 1,
                  height: 22,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  color: AppColors.border,
                ),
                Expanded(
                  child: _RatingStripButton(
                    key: const Key('track_menu_dislike_btn'),
                    tooltip: widget.dislikeTooltip,
                    icon: widget.disliked
                        ? SonaIcons.dislikeActive
                        : SonaIcons.dislike,
                    active: widget.disliked,
                    activeColor: AppColors.textPrimary,
                    onTap: () =>
                        Navigator.pop(context, _TrackMenuAction.dislike),
                  ),
                ),
              ],
            ),
          ),
        ),
        const Divider(
          key: Key('track_menu_rating_divider_h'),
          height: 1,
          thickness: 1,
          color: AppColors.border,
        ),
      ],
    );
  }
}

final class _RatingStripButton extends StatefulWidget {
  const _RatingStripButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  State<_RatingStripButton> createState() => _RatingStripButtonState();
}

final class _RatingStripButtonState extends State<_RatingStripButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.active
        ? widget.activeColor.withValues(alpha: 0.16)
        : (_hovered
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.transparent);
    final iconColor = widget.active
        ? widget.activeColor
        : (_hovered ? AppColors.textPrimary : AppColors.iconMuted);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(8),
            hoverColor: Colors.transparent,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Icon(widget.icon, size: 20, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows the YouTube Music-style `⋮` popup menu anchored at [globalPosition] for a [Track].
Future<void> showTrackContextMenu({
  required BuildContext context,
  required Offset globalPosition,
  required AppState appState,
  required AppStrings strings,
  required Track track,
  LibraryPlaylist? fromPlaylist,
  int? queueIndex,
  VoidCallback? onCloseQueue,
  VoidCallback? onSelect,
  bool showSleepTimer = false,
}) async {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (overlay == null) return;

  final downloaded = appState.downloads.isDownloaded(track.videoId);
  final generation = appState.library.accountGeneration;
  final liked = appState.library.isLiked(track.videoId);
  final disliked = appState.library.isDisliked(track.videoId);
  final pinned = appState.settings.isTrackPinned(track.videoId);
  final palette = AppPaletteColors.of(context, appState.palette.palette);
  final activeTrackId = appState.playback.snapshot.track?.videoId;
  final includeSleepTimer =
      showSleepTimer ||
      (activeTrackId != null && activeTrackId == track.videoId);
  final sleepSnap = appState.sleepTimer.snapshot;

  PopupMenuItem<_TrackMenuAction> buildSleepTimerMenuItem() {
    final active = sleepSnap.isActive;
    final String? subtitle;
    final String? trailingClock;
    if (sleepSnap.isCountdown && sleepSnap.endsAt != null) {
      subtitle = strings.sleepTimerStopsAt(
        SleepTimerSnapshot.formatStopClockTime(sleepSnap.endsAt!),
      );
      trailingClock = SleepTimerSnapshot.formatCountdownClock(
        sleepSnap.remaining,
      );
    } else if (sleepSnap.isEndOfTrack) {
      subtitle = strings.sleepTimerTooltipEndOfTrack;
      trailingClock = null;
    } else {
      subtitle = null;
      trailingClock = null;
    }

    return PopupMenuItem<_TrackMenuAction>(
      key: const Key('track_menu_sleep_timer_item'),
      value: _TrackMenuAction.sleepTimer,
      height: subtitle != null ? 46 : 38,
      child: Row(
        children: [
          Icon(
            active ? SonaIcons.sleepTimerActive : SonaIcons.sleepTimer,
            size: 17,
            color: active ? palette.lightAccent : AppColors.iconMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  strings.sleepTimerTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    color: active ? palette.lightAccent : AppColors.textPrimary,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    key: const Key('track_menu_sleep_timer_subtitle'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFeatures: AppTheme.tabularNums,
                      color: AppColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (trailingClock != null) ...[
            const SizedBox(width: 8),
            Text(
              trailingClock,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                fontFeatures: AppTheme.tabularNums,
                color: palette.lightAccent,
              ),
            ),
          ],
        ],
      ),
    );
  }

  final actionItems = <PopupMenuEntry<_TrackMenuAction>>[
    if (onSelect != null)
      _menuItem(
        _TrackMenuAction.select,
        SonaIcons.selectCheck,
        strings.actionSelect,
      ),
    _menuItem(
      _TrackMenuAction.startMix,
      SonaIcons.radio,
      strings.actionStartMix,
    ),
    _menuItem(
      _TrackMenuAction.playNext,
      SonaIcons.playNext,
      strings.actionPlayNext,
    ),
    _menuItem(
      _TrackMenuAction.addToQueue,
      SonaIcons.queue,
      strings.actionAddToQueue,
    ),
    _menuItem(
      _TrackMenuAction.download,
      downloaded ? SonaIcons.downloaded : SonaIcons.download,
      downloaded ? strings.tooltipDownloaded : strings.actionDownload,
    ),
    _menuItem(
      _TrackMenuAction.saveToPlaylist,
      SonaIcons.addToPlaylist,
      strings.actionSaveToPlaylist,
    ),
    if (fromPlaylist != null &&
        (fromPlaylist.isLikedMusic ||
            (fromPlaylist.canManage && track.setVideoId != null)))
      _menuItem(
        _TrackMenuAction.removeFromPlaylist,
        SonaIcons.removeCircle,
        strings.removePlaylistItem,
      ),
    _menuItem(
      _TrackMenuAction.removeFromQueue,
      SonaIcons.removeCircle,
      strings.actionRemoveFromQueue,
    ),
    _menuItem(
      _TrackMenuAction.goToArtist,
      SonaIcons.artist,
      strings.actionGoToArtist,
    ),
    _menuItem(_TrackMenuAction.goToAlbum, SonaIcons.album, strings.openAlbum),
    _menuItem(
      _TrackMenuAction.copyLink,
      SonaIcons.externalLink,
      strings.actionCopyLink,
    ),
    _menuItem(
      _TrackMenuAction.pinListenAgain,
      pinned ? SonaIcons.pinActive : SonaIcons.pin,
      pinned ? strings.actionUnpinListenAgain : strings.actionPinListenAgain,
    ),
    _menuItem(
      _TrackMenuAction.dismissQueue,
      SonaIcons.trash,
      strings.actionDismissQueue,
    ),
  ];

  if (includeSleepTimer) {
    // Strictly 3rd row (0-based index 2) of the action list on the playing track.
    actionItems.insert(
      actionItems.length >= 2 ? 2 : actionItems.length,
      buildSleepTimerMenuItem(),
    );
  }

  final selected = await showMenu<_TrackMenuAction>(
    context: context,
    color: AppColors.panel,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: const BorderSide(color: AppColors.borderHover),
    ),
    position: RelativeRect.fromRect(
      Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
      Offset.zero & overlay.size,
    ),
    items: [
      _TrackRatingBarMenuEntry(
        liked: liked,
        disliked: disliked,
        likeTooltip: liked ? strings.actionUnlike : strings.actionLike,
        dislikeTooltip: disliked
            ? strings.actionUndislike
            : strings.actionDislike,
        accentColor: palette.lightAccent,
      ),
      ...actionItems,
    ],
  );

  if (selected == null ||
      !context.mounted ||
      generation != appState.library.accountGeneration) {
    return;
  }
  switch (selected) {
    case _TrackMenuAction.select:
      onSelect?.call();
    case _TrackMenuAction.like:
      await appState.library.toggleLike(track);
    case _TrackMenuAction.dislike:
      await appState.library.toggleDislike(track);
    case _TrackMenuAction.sleepTimer:
      await showSleepTimerPopover(
        context: context,
        globalPosition: globalPosition,
        appState: appState,
        strings: strings,
        accentColor: palette.accent,
      );
    case _TrackMenuAction.removeFromPlaylist:
      if (fromPlaylist == null) return;
      final ok = await appState.library.removePlaylistTrack(
        fromPlaylist,
        track,
      );
      if (!ok && context.mounted && !fromPlaylist.isLikedMusic) {
        _showToast(context, strings.writeFailure);
      }
    case _TrackMenuAction.goToAlbum:
      final album = track.album;
      if (album != null && (album.id?.isNotEmpty ?? false)) {
        await appState.library.openAlbum(album);
      } else {
        _showToast(context, strings.albumUnavailable);
      }
    case _TrackMenuAction.copyLink:
      await Clipboard.setData(
        ClipboardData(
          text: Uri.https('music.youtube.com', '/watch', {
            'v': track.videoId,
          }).toString(),
        ),
      );
      if (context.mounted) _showToast(context, strings.toastLinkCopied);
    case _TrackMenuAction.startMix:
      await appState.queue.startRadio(track, autoPlay: true);
    case _TrackMenuAction.playNext:
      await appState.queue.playNext(track);
      if (context.mounted) _showToast(context, strings.toastAddedNext);
    case _TrackMenuAction.addToQueue:
      final wasAutoplay = appState.queue.autoplayEnabled;
      await appState.queue.addToQueue(track);
      if (context.mounted) {
        _showToast(
          context,
          wasAutoplay
              ? strings.toastAddedQueueAutoplayOff
              : strings.toastAddedQueue,
        );
      }
    case _TrackMenuAction.download:
      if (!downloaded) {
        await appState.downloads.downloadTrack(track);
      }
    case _TrackMenuAction.saveToPlaylist:
      await showAddToPlaylistPicker(
        context: context,
        appState: appState,
        strings: strings,
        track: track,
      );
    case _TrackMenuAction.removeFromQueue:
      final items = appState.queue.snapshot.items;
      final targetIdx =
          queueIndex ??
          items.indexWhere((i) => i.track.videoId == track.videoId);
      final removedItem = (targetIdx >= 0 && targetIdx < items.length)
          ? items[targetIdx]
          : null;
      final res = queueIndex != null
          ? await appState.queue.removeAt(queueIndex)
          : await appState.queue.removeByVideoId(track.videoId);
      if (context.mounted && res.ok) {
        _showToast(
          context,
          strings.toastRemovedFromQueue,
          actionLabel: removedItem != null ? strings.actionUndo : null,
          onAction: removedItem != null
              ? () => appState.queue.insertAt(targetIdx, removedItem)
              : null,
          icon: SonaIcons.trash,
        );
      }
    case _TrackMenuAction.goToArtist:
      final artistId = track.artists
          .where((a) => a.id != null && a.id!.trim().isNotEmpty)
          .map((a) => a.id!.trim())
          .firstOrNull;
      final artistName = track.artists.isNotEmpty
          ? track.artists.first.name
          : track.artistLabel;
      if (artistName.trim().isNotEmpty && artistName != 'Unknown artist') {
        await appState.library.openArtist(
          browseId: artistId,
          artistName: artistName,
        );
      } else if (context.mounted) {
        _showToast(context, strings.toastArtistUnavailable);
      }
    case _TrackMenuAction.pinListenAgain:
      final res = await appState.settings.togglePinTrack(track);
      if (context.mounted) {
        if (res case CommandSuccess<bool>(:final value)) {
          _showToast(
            context,
            value == true
                ? strings.toastPinnedListenAgain
                : strings.toastUnpinnedListenAgain,
          );
        }
      }
    case _TrackMenuAction.dismissQueue:
      await appState.queue.clear();
      await appState.playback.stop();
      onCloseQueue?.call();
      if (context.mounted) {
        _showToast(context, strings.toastQueueDismissed);
      }
  }
}

/// Shows the `⋮` popup menu for non-track [FeedItem] cards (playlist, album, artist).
Future<void> showFeedItemContextMenu({
  required BuildContext context,
  required Offset globalPosition,
  required AppState appState,
  required AppStrings strings,
  required FeedItem item,
  required VoidCallback onPlay,
}) async {
  if (item case FeedTrack(:final track)) {
    await showTrackContextMenu(
      context: context,
      globalPosition: globalPosition,
      appState: appState,
      strings: strings,
      track: track,
    );
    return;
  }

  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (overlay == null) return;

  final shareUrl = switch (item) {
    FeedPlaylist(:final browseId) =>
      'https://music.youtube.com/playlist?list=${browseId.startsWith('VL') ? browseId.substring(2) : browseId}',
    FeedAlbum(:final browseId) => 'https://music.youtube.com/browse/$browseId',
    FeedArtist(:final browseId) =>
      'https://music.youtube.com/channel/$browseId',
    FeedTrack(:final track) =>
      'https://music.youtube.com/watch?v=${track.videoId}',
  };

  final artistTarget = switch (item) {
    FeedArtist(:final browseId, :final name) => (id: browseId, name: name),
    FeedAlbum(:final artistBrowseId, :final artistName, :final album) =>
      (artistName != null && artistName.isNotEmpty)
          ? (id: artistBrowseId, name: artistName)
          : (id: artistBrowseId, name: album.name),
    _ => null,
  };

  final pinnablePlaylist = switch (item) {
    FeedPlaylist(
      :final browseId,
      :final title,
      :final thumbnails,
      :final subtitle,
    )
        when browseId.isNotEmpty && browseId != 'VLLM' && browseId != 'LM' =>
      LibraryPlaylist(
        browseId: browseId,
        title: title,
        subtitle: subtitle ?? '',
        thumbnails: thumbnails,
      ),
    FeedAlbum(:final browseId, :final album, :final thumbnails, :final subtitle)
        when browseId.isNotEmpty =>
      LibraryPlaylist(
        browseId: browseId,
        title: album.name,
        subtitle: subtitle ?? '',
        thumbnails: thumbnails,
      ),
    _ => null,
  };
  final isAlreadyPinned =
      pinnablePlaylist != null &&
      appState.library.isUserPinnedToSidebar(pinnablePlaylist.browseId);

  final selected = await showMenu<_FeedItemMenuAction>(
    context: context,
    color: AppColors.panel,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: const BorderSide(color: AppColors.borderHover),
    ),
    position: RelativeRect.fromRect(
      Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
      Offset.zero & overlay.size,
    ),
    items: [
      _menuItem(
        _FeedItemMenuAction.playNow,
        SonaIcons.play,
        strings.actionPlayNow,
      ),
      if (pinnablePlaylist != null)
        _menuItem(
          _FeedItemMenuAction.pinToSidebar,
          isAlreadyPinned ? SonaIcons.pin : SonaIcons.pinActive,
          isAlreadyPinned
              ? strings.actionUnpinFromSidebar
              : strings.actionPinToSidebar,
        ),
      if (artistTarget != null)
        _menuItem(
          _FeedItemMenuAction.goToArtist,
          SonaIcons.artist,
          strings.actionGoToArtist,
        ),
      _menuItem(
        _FeedItemMenuAction.copyLink,
        SonaIcons.link,
        strings.actionCopyLink,
      ),
    ],
  );

  if (selected == null || !context.mounted) return;
  switch (selected) {
    case _FeedItemMenuAction.playNow:
      onPlay();
    case _FeedItemMenuAction.pinToSidebar:
      if (pinnablePlaylist != null) {
        await appState.library.togglePinSidebarPlaylist(pinnablePlaylist);
      }
    case _FeedItemMenuAction.goToArtist:
      if (artistTarget != null) {
        await appState.library.openArtist(
          browseId: artistTarget.id,
          artistName: artistTarget.name,
        );
      }
    case _FeedItemMenuAction.copyLink:
      await Clipboard.setData(ClipboardData(text: shareUrl));
      if (context.mounted) _showToast(context, strings.toastLinkCopied);
  }
}

PopupMenuItem<T> _menuItem<T>(T value, IconData icon, String label) {
  return PopupMenuItem<T>(
    value: value,
    height: 38,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: AppColors.textPrimary),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}

enum CoverOverlayStyle {
  /// Track square cards: dark scrim + large centered white play triangle + top-right `⋮`.
  centeredTrack,

  /// Album / playlist / mix square cards: subtle gradient + top-right `⋮` + bottom-right dark circular white play button.
  cornerCollection,
}

/// YouTube Music-style hover overlay for square cover cards:
/// - `centeredTrack`: dark scrim, large centered white Play/Pause triangle, and top-right `⋮`.
/// - `cornerCollection`: subtle gradient, top-right `⋮`, and bottom-right dark circular white Play button.
final class SquareCoverHoverOverlay extends StatelessWidget {
  const SquareCoverHoverOverlay({
    super.key,
    required this.visible,
    required this.isPlaying,
    required this.moreTooltip,
    required this.onMoreTap,
    this.onPlayTap,
    this.style = CoverOverlayStyle.centeredTrack,
    this.borderRadius = 6,
  });

  final bool visible;
  final bool isPlaying;
  final String moreTooltip;
  final void Function(Offset globalPos) onMoreTap;
  final VoidCallback? onPlayTap;
  final CoverOverlayStyle style;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();

    final isCorner = style == CoverOverlayStyle.cornerCollection;

    return Positioned.fill(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isCorner
                  ? [
                      Colors.black.withValues(alpha: 0.36),
                      Colors.black.withValues(alpha: 0.06),
                      Colors.black.withValues(alpha: 0.32),
                    ]
                  : [
                      Colors.black.withValues(alpha: 0.50),
                      Colors.black.withValues(alpha: 0.34),
                      Colors.black.withValues(alpha: 0.44),
                    ],
            ),
          ),
          child: Stack(
            children: [
              if (isCorner)
                // Album / Playlist style: bottom-right dark translucent circle with crisp white play triangle
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onPlayTap,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withValues(alpha: 0.72),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        isPlaying ? SonaIcons.pause : SonaIcons.play,
                        size: 20,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                )
              else
                // Track style: large centered crisp off-white play/pause triangle
                Center(
                  child: Icon(
                    isPlaying ? SonaIcons.pause : SonaIcons.play,
                    size: 38,
                    color: AppColors.textPrimary,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.55),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                ),

              // Top-right 3-dot overflow button (⋮)
              Positioned(
                top: 4,
                right: 4,
                child: Tooltip(
                  message: moreTooltip,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) => onMoreTap(details.globalPosition),
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      child: const Icon(
                        SonaIcons.more,
                        size: 19,
                        color: AppColors.textPrimary,
                      ),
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

/// YouTube Music-style horizontal row trailing actions on hover (Screenshot #1):
/// Thumbs Up, Thumbs Down, and 3-dot menu (`⋮`).
final class TrackRowHoverActions extends StatelessWidget {
  const TrackRowHoverActions({
    super.key,
    required this.rating,
    required this.strings,
    required this.onLike,
    required this.onDislike,
    required this.onMoreTap,
    this.compact = false,
  });

  final TrackRating rating;
  final AppStrings strings;
  final VoidCallback onLike;
  final VoidCallback onDislike;
  final void Function(Offset globalPos) onMoreTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isLiked = rating == TrackRating.liked;
    final isDisliked = rating == TrackRating.disliked;
    final iconSize = compact ? 17.0 : 19.0;
    final boxSize = compact ? 30.0 : 34.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: isLiked ? strings.actionUnlike : strings.actionLike,
          child: InkWell(
            onTap: onLike,
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              width: boxSize,
              height: boxSize,
              child: Icon(
                isLiked ? SonaIcons.likeActive : SonaIcons.like,
                size: iconSize,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
        Tooltip(
          message: isDisliked ? strings.actionUndislike : strings.actionDislike,
          child: InkWell(
            onTap: onDislike,
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              width: boxSize,
              height: boxSize,
              child: Icon(
                isDisliked ? SonaIcons.dislikeActive : SonaIcons.dislike,
                size: iconSize,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
        Tooltip(
          message: strings.actionMore,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => onMoreTap(details.globalPosition),
            child: SizedBox(
              width: boxSize,
              height: boxSize,
              child: Icon(
                SonaIcons.more,
                size: iconSize,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
