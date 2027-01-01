/// Reusable cards, context menus, virtualized track table, and local folder
/// management widgets for all 8 Library categories (`§13`, `§14`, `§18`, `§20`).
///
/// Ownership: `lib/ui/widgets/library/`. Imports `lib/state/` and `lib/ui/` only.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_dialogs.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/player_motion.dart';
import 'package:ytmusic_client/ui/widgets/playlist_editor.dart';
import 'package:ytmusic_client/ui/widgets/track_actions.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';
import 'package:ytmusic_client/ui/widgets/track_multi_select.dart';

// ── Shared Section Header for "Hepsi" (`§13.1`) ─────────────────────────────

final class LibrarySectionHeader extends StatelessWidget {
  const LibrarySectionHeader({
    super.key,
    required this.title,
    required this.showAllLabel,
    required this.onShowAll,
  });

  final String title;
  final String showAllLabel;
  final VoidCallback? onShowAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (onShowAll != null)
            TextButton(
              onPressed: onShowAll,
              child: Text(
                showAllLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── §13.2. Playlist Card & Full Context Menu ────────────────────────────────

Future<void> showLibraryPlaylistContextMenu({
  required BuildContext context,
  required Offset globalPosition,
  required AppState appState,
  required AppStrings strings,
  required LibraryPlaylist playlist,
  required VoidCallback onOpen,
}) async {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (overlay == null) return;
  final isPinned = appState.library.isPinnedToSidebar(playlist.browseId);
  final canManage = playlist.canManage;

  final chosen = await showMenu<String>(
    context: context,
    color: AppColors.panel,
    position: RelativeRect.fromRect(
      Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
      Offset.zero & overlay.size,
    ),
    items: [
      PopupMenuItem(
        value: 'play',
        child: _MenuRow(icon: SonaIcons.play, label: strings.playAll),
      ),
      PopupMenuItem(
        value: 'shuffle',
        child: _MenuRow(icon: SonaIcons.shuffle, label: strings.shufflePlay),
      ),
      PopupMenuItem(
        value: 'play_next',
        child: _MenuRow(
          icon: SonaIcons.playNext,
          label: strings.actionPlayNext,
        ),
      ),
      PopupMenuItem(
        value: 'queue',
        child: _MenuRow(icon: SonaIcons.queue, label: strings.actionAddToQueue),
      ),
      PopupMenuItem(
        value: 'download',
        child: _MenuRow(icon: SonaIcons.download, label: strings.downloadAll),
      ),
      PopupMenuItem(
        value: 'pin',
        child: _MenuRow(
          icon: isPinned ? SonaIcons.pinActive : SonaIcons.pin,
          label: isPinned
              ? strings.actionUnpinFromSidebar
              : strings.actionPinToSidebar,
        ),
      ),
      PopupMenuItem(
        value: 'copy',
        child: _MenuRow(icon: SonaIcons.link, label: strings.actionCopyLink),
      ),
      if (canManage) ...[
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'edit',
          child: _MenuRow(
            icon: SonaIcons.settings,
            label: strings.editPlaylist,
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: _MenuRow(
            icon: SonaIcons.trash,
            label: strings.deletePlaylist,
            danger: true,
          ),
        ),
      ],
    ],
  );
  if (chosen == null || !context.mounted) return;

  switch (chosen) {
    case 'play':
      unawaited(appState.library.playPlaylistDirect(playlist));
    case 'shuffle':
      unawaited(
        appState.library.playAlbumById(
          playlist.browseId,
          title: playlist.title,
          shuffle: true,
        ),
      );
    case 'play_next':
    case 'queue':
      unawaited(
        appState.library.playAlbumById(
          playlist.browseId,
          title: playlist.title,
          enqueueOnly: true,
        ),
      );
    case 'download':
      onOpen();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (appState.library.activePlaylistTracks.isNotEmpty) {
          appState.downloads.downloadTracks(
            appState.library.activePlaylistTracks,
          );
        }
      });
    case 'pin':
      unawaited(appState.library.togglePinSidebarPlaylist(playlist));
    case 'copy':
      final url =
          'https://music.youtube.com/playlist?list=${playlist.playlistId}';
      unawaited(Clipboard.setData(ClipboardData(text: url)));
      AppToastHost.show(context, message: strings.toastLinkCopied);
    case 'edit':
      unawaited(
        managePlaylist(context, appState, strings, delete: false, yt: playlist),
      );
    case 'delete':
      unawaited(
        managePlaylist(context, appState, strings, delete: true, yt: playlist),
      );
  }
}

final class LibraryPlaylistTileCard extends StatefulWidget {
  const LibraryPlaylistTileCard({
    super.key,
    required this.appState,
    required this.playlist,
    required this.strings,
    required this.accentColor,
    required this.onTap,
    this.listView = false,
    this.cardWidth = 216,
  });

  final AppState appState;
  final LibraryPlaylist playlist;
  final AppStrings strings;
  final Color accentColor;
  final VoidCallback onTap;
  final bool listView;
  final double cardWidth;

  @override
  State<LibraryPlaylistTileCard> createState() =>
      _LibraryPlaylistTileCardState();
}

class _LibraryPlaylistTileCardState extends State<LibraryPlaylistTileCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pl = widget.playlist;
    final strings = widget.strings;
    final title = pl.isLikedMusic
        ? strings.likedMusicTitle
        : strings.localizeItemTitle(pl.title);
    final subtitle = pl.isPinned && pl.subtitle.isEmpty
        ? strings.autoPlaylistSubtitle
        : strings.localizeSubtitle(pl.subtitle);
    final coverUrl =
        widget.appState.settings.playlistCover(pl.playlistId) ??
        pickBestThumbnailUrl(pl.thumbnails);
    final isPinned =
        pl.isPinned || widget.appState.library.isPinnedToSidebar(pl.browseId);
    final isDownloaded = widget.appState.library.isPlaylistFullyDownloaded(
      pl.playlistId,
      widget.appState.downloads.isDownloaded,
    );

    if (widget.listView) {
      const artSize = 48.0;
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          onSecondaryTapDown: (d) => showLibraryPlaylistContextMenu(
            context: context,
            globalPosition: d.globalPosition,
            appState: widget.appState,
            strings: strings,
            playlist: pl,
            onOpen: widget.onTap,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: _hovered ? AppColors.card : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                TrackArtwork(url: coverUrl, size: artSize, borderRadius: 6),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (isPinned) ...[
                            const Icon(
                              SonaIcons.pinActive,
                              size: 12,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (isDownloaded) ...[
                            const SizedBox(width: 5),
                            Icon(
                              SonaIcons.downloaded,
                              key: Key(
                                'library_playlist_downloaded_${pl.playlistId}',
                              ),
                              size: 14,
                              color: AppColors.statusGreen,
                            ),
                          ],
                        ],
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    SonaIcons.more,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () {
                    final box = context.findRenderObject() as RenderBox?;
                    final pos = box != null
                        ? box.localToGlobal(box.size.centerRight(Offset.zero))
                        : Offset.zero;
                    unawaited(
                      showLibraryPlaylistContextMenu(
                        context: context,
                        globalPosition: pos,
                        appState: widget.appState,
                        strings: strings,
                        playlist: pl,
                        onOpen: widget.onTap,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite
            ? constraints.maxWidth.clamp(116.0, 260.0)
            : widget.cardWidth;
        final artSize = (w - 20).clamp(96.0, 240.0);
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onTap,
            onSecondaryTapDown: (d) => showLibraryPlaylistContextMenu(
              context: context,
              globalPosition: d.globalPosition,
              appState: widget.appState,
              strings: strings,
              playlist: pl,
              onOpen: widget.onTap,
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: w,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _hovered ? AppColors.card : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      TrackArtwork(
                        url: coverUrl,
                        size: artSize,
                        borderRadius: 7,
                      ),
                      SquareCoverHoverOverlay(
                        visible: _hovered,
                        isPlaying: false,
                        moreTooltip: strings.actionMore,
                        style: CoverOverlayStyle.cornerCollection,
                        borderRadius: 7,
                        onPlayTap: () => unawaited(
                          widget.appState.library.playPlaylistDirect(pl),
                        ),
                        onMoreTap: (pos) => showLibraryPlaylistContextMenu(
                          context: context,
                          globalPosition: pos,
                          appState: widget.appState,
                          strings: strings,
                          playlist: pl,
                          onOpen: widget.onTap,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      if (isPinned) ...[
                        const Icon(
                          SonaIcons.pinActive,
                          size: 13,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (isDownloaded) ...[
                        const SizedBox(width: 5),
                        Tooltip(
                          message: strings.tooltipDownloaded,
                          child: Icon(
                            SonaIcons.downloaded,
                            key: Key(
                              'library_playlist_downloaded_${pl.playlistId}',
                            ),
                            size: 15,
                            color: AppColors.statusGreen,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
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
          ),
        );
      },
    );
  }
}

// ── §13.3. Album Card & Context Menu ────────────────────────────────────────

Future<void> showLibraryAlbumContextMenu({
  required BuildContext context,
  required Offset globalPosition,
  required AppState appState,
  required AppStrings strings,
  required LibraryAlbum album,
}) async {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (overlay == null) return;
  final isPinned = appState.settings.libraryLayout.isAlbumPinned(
    album.browseId,
  );

  final chosen = await showMenu<String>(
    context: context,
    color: AppColors.panel,
    position: RelativeRect.fromRect(
      Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
      Offset.zero & overlay.size,
    ),
    items: [
      PopupMenuItem(
        value: 'play',
        child: _MenuRow(icon: SonaIcons.play, label: strings.playAll),
      ),
      PopupMenuItem(
        value: 'shuffle',
        child: _MenuRow(icon: SonaIcons.shuffle, label: strings.shufflePlay),
      ),
      PopupMenuItem(
        value: 'queue',
        child: _MenuRow(icon: SonaIcons.queue, label: strings.actionAddToQueue),
      ),
      PopupMenuItem(
        value: 'pin',
        child: _MenuRow(
          icon: isPinned ? SonaIcons.pinActive : SonaIcons.pin,
          label: isPinned
              ? strings.actionUnpinFromSidebar
              : strings.actionPinToSidebar,
        ),
      ),
      if (album.artistName.isNotEmpty)
        PopupMenuItem(
          value: 'artist',
          child: _MenuRow(
            icon: SonaIcons.artist,
            label: strings.actionGoToArtist,
          ),
        ),
      const PopupMenuDivider(),
      PopupMenuItem(
        value: 'remove',
        child: _MenuRow(
          icon: SonaIcons.removeCircle,
          label: strings.libActionRemoveFromLibrary,
          danger: true,
        ),
      ),
    ],
  );
  if (chosen == null || !context.mounted) return;
  switch (chosen) {
    case 'play':
      unawaited(
        appState.library.playAlbumById(album.browseId, title: album.title),
      );
    case 'shuffle':
      unawaited(
        appState.library.playAlbumById(
          album.browseId,
          title: album.title,
          shuffle: true,
        ),
      );
    case 'queue':
      unawaited(
        appState.library.playAlbumById(
          album.browseId,
          title: album.title,
          enqueueOnly: true,
        ),
      );
    case 'pin':
      unawaited(appState.settings.togglePinAlbum(album.browseId));
    case 'artist':
      unawaited(
        appState.library.openArtist(
          browseId: album.artistBrowseId,
          artistName: album.artistName,
        ),
      );
    case 'remove':
      await appState.library.removeAlbumFromLibrary(album);
      if (context.mounted) {
        AppToastHost.show(context, message: strings.libToastRemovedFromLibrary);
      }
  }
}

final class LibraryAlbumCard extends StatefulWidget {
  const LibraryAlbumCard({
    super.key,
    required this.appState,
    required this.album,
    required this.strings,
    required this.accentColor,
    required this.onOpen,
    this.listView = false,
  });

  final AppState appState;
  final LibraryAlbum album;
  final AppStrings strings;
  final Color accentColor;
  final VoidCallback onOpen;
  final bool listView;

  @override
  State<LibraryAlbumCard> createState() => _LibraryAlbumCardState();
}

class _LibraryAlbumCardState extends State<LibraryAlbumCard> {
  bool _hovered = false;

  String _typeLabel(AppStrings s, LibraryAlbumType t) => switch (t) {
    LibraryAlbumType.single => s.libFilterSingles,
    LibraryAlbumType.ep => s.libFilterEps,
    _ => s.itemAlbum,
  };

  @override
  Widget build(BuildContext context) {
    final al = widget.album;
    final strings = widget.strings;
    final cover = pickBestThumbnailUrl(al.thumbnails);
    final isPinned = widget.appState.settings.libraryLayout.isAlbumPinned(
      al.browseId,
    );
    final meta = [
      if (al.artistName.isNotEmpty) al.artistName,
      if (al.year != null) '${al.year}',
      _typeLabel(strings, al.albumType),
      if (al.trackCount != null) strings.trackCountLabel(al.trackCount!),
    ].join(' · ');

    if (widget.listView) {
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onOpen,
          onSecondaryTapDown: (d) => showLibraryAlbumContextMenu(
            context: context,
            globalPosition: d.globalPosition,
            appState: widget.appState,
            strings: strings,
            album: al,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: _hovered ? AppColors.card : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                TrackArtwork(url: cover, size: 48, borderRadius: 6),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (isPinned) ...[
                            const Icon(
                              SonaIcons.pinActive,
                              size: 12,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              al.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    SonaIcons.more,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () {
                    final box = context.findRenderObject() as RenderBox?;
                    final pos = box != null
                        ? box.localToGlobal(box.size.centerRight(Offset.zero))
                        : Offset.zero;
                    unawaited(
                      showLibraryAlbumContextMenu(
                        context: context,
                        globalPosition: pos,
                        appState: widget.appState,
                        strings: strings,
                        album: al,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (_, constraints) {
        final w = constraints.maxWidth.isFinite
            ? constraints.maxWidth.clamp(116.0, 260.0)
            : 184.0;
        final artSize = (w - 20).clamp(96.0, 240.0);
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onOpen,
            onSecondaryTapDown: (d) => showLibraryAlbumContextMenu(
              context: context,
              globalPosition: d.globalPosition,
              appState: widget.appState,
              strings: strings,
              album: al,
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: w,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _hovered ? AppColors.card : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      TrackArtwork(url: cover, size: artSize, borderRadius: 7),
                      SquareCoverHoverOverlay(
                        visible: _hovered,
                        isPlaying: false,
                        moreTooltip: strings.actionMore,
                        style: CoverOverlayStyle.cornerCollection,
                        borderRadius: 7,
                        onPlayTap: () => unawaited(
                          widget.appState.library.playAlbumById(
                            al.browseId,
                            title: al.title,
                          ),
                        ),
                        onMoreTap: (pos) => showLibraryAlbumContextMenu(
                          context: context,
                          globalPosition: pos,
                          appState: widget.appState,
                          strings: strings,
                          album: al,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      if (isPinned) ...[
                        const Icon(
                          SonaIcons.pinActive,
                          size: 12,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          al.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── §13.4. Artist Card & Context Menu ───────────────────────────────────────

Future<void> showLibraryArtistContextMenu({
  required BuildContext context,
  required Offset globalPosition,
  required AppState appState,
  required AppStrings strings,
  required LibraryArtist artist,
  required Color accentColor,
}) async {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (overlay == null) return;
  final isPinned = appState.settings.libraryLayout.isArtistPinned(
    artist.browseId.isNotEmpty ? artist.browseId : artist.name,
  );
  final followed =
      appState.library.isSubscribed(artist.browseId) ?? artist.isFollowed;

  final chosen = await showMenu<String>(
    context: context,
    color: AppColors.panel,
    position: RelativeRect.fromRect(
      Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
      Offset.zero & overlay.size,
    ),
    items: [
      PopupMenuItem(
        value: 'open',
        child: _MenuRow(
          icon: SonaIcons.artist,
          label: strings.actionGoToArtist,
        ),
      ),
      PopupMenuItem(
        value: 'radio',
        child: _MenuRow(icon: SonaIcons.radio, label: strings.artistRadio),
      ),
      PopupMenuItem(
        value: 'follow',
        child: _MenuRow(
          icon: followed ? SonaIcons.checkCircleFill : SonaIcons.addToPlaylist,
          label: followed ? strings.libActionUnfollow : strings.libActionFollow,
        ),
      ),
      PopupMenuItem(
        value: 'stats',
        child: _MenuRow(
          icon: SonaIcons.chartLine,
          label: strings.statsArtistStatsAction,
        ),
      ),
      PopupMenuItem(
        value: 'pin',
        child: _MenuRow(
          icon: isPinned ? SonaIcons.pinActive : SonaIcons.pin,
          label: isPinned
              ? strings.actionUnpinFromSidebar
              : strings.actionPinToSidebar,
        ),
      ),
    ],
  );
  if (chosen == null || !context.mounted) return;
  switch (chosen) {
    case 'open':
      unawaited(
        appState.library.openArtist(
          browseId: artist.browseId,
          artistName: artist.name,
        ),
      );
    case 'radio':
      final page = await appState.library.openArtist(
        browseId: artist.browseId,
        artistName: artist.name,
      );
      if (page != null && page.topSongs.isNotEmpty) {
        unawaited(
          appState.queue.startRadio(page.topSongs.first, autoPlay: true),
        );
      }
    case 'follow':
      if (artist.browseId.isNotEmpty) {
        unawaited(
          appState.library.toggleSubscribe(
            artist.browseId,
            name: artist.name,
            currentlySubscribed: followed,
          ),
        );
      }
    case 'stats':
      final detail = await appState.analytics.loadArtistDetail(
        artistName: artist.name,
        artistId: artist.browseId.isNotEmpty ? artist.browseId : null,
        thumbnailUrl: pickBestThumbnailUrl(artist.thumbnails),
      );
      if (context.mounted && detail != null) {
        await showArtistStatsDialog(
          context: context,
          appState: appState,
          strings: strings,
          detail: detail,
          accentColor: accentColor,
        );
      }
    case 'pin':
      unawaited(
        appState.settings.togglePinArtist(
          artist.browseId.isNotEmpty ? artist.browseId : artist.name,
        ),
      );
  }
}

final class LibraryArtistCard extends StatefulWidget {
  const LibraryArtistCard({
    super.key,
    required this.appState,
    required this.artist,
    required this.strings,
    required this.accentColor,
    this.listenedDuration,
    this.listView = false,
  });

  final AppState appState;
  final LibraryArtist artist;
  final AppStrings strings;
  final Color accentColor;
  final Duration? listenedDuration;
  final bool listView;

  @override
  State<LibraryArtistCard> createState() => _LibraryArtistCardState();
}

class _LibraryArtistCardState extends State<LibraryArtistCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ar = widget.artist;
    final strings = widget.strings;
    final cached = widget.appState.analytics.artistProfileFor(ar.name);
    final avatar = pickBestThumbnailUrl(ar.thumbnails) ?? cached?.avatarUrl;
    final followed =
        widget.appState.library.isSubscribed(ar.browseId) ?? ar.isFollowed;
    final meta = [
      if (followed) strings.following,
      if (ar.libraryTrackCount != null)
        strings.trackCountLabel(ar.libraryTrackCount!),
      if (widget.listenedDuration != null &&
          widget.listenedDuration! > Duration.zero)
        strings.formatDurationDetailed(widget.listenedDuration!),
    ].join(' · ');

    void openArtist() {
      unawaited(
        widget.appState.library.openArtist(
          browseId: ar.browseId.isNotEmpty ? ar.browseId : cached?.browseId,
          artistName: ar.name,
        ),
      );
    }

    if (widget.listView) {
      const sz = 48.0;
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: openArtist,
          onSecondaryTapDown: (d) => showLibraryArtistContextMenu(
            context: context,
            globalPosition: d.globalPosition,
            appState: widget.appState,
            strings: strings,
            artist: ar,
            accentColor: widget.accentColor,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: _hovered ? AppColors.card : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                ClipOval(
                  child: TrackArtwork(
                    url: avatar,
                    size: sz,
                    borderRadius: sz / 2,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ar.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (meta.isNotEmpty)
                        Text(
                          meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    SonaIcons.more,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () {
                    final box = context.findRenderObject() as RenderBox?;
                    final pos = box != null
                        ? box.localToGlobal(box.size.centerRight(Offset.zero))
                        : Offset.zero;
                    unawaited(
                      showLibraryArtistContextMenu(
                        context: context,
                        globalPosition: pos,
                        appState: widget.appState,
                        strings: strings,
                        artist: ar,
                        accentColor: widget.accentColor,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (_, constraints) {
        final w = constraints.maxWidth.isFinite
            ? constraints.maxWidth.clamp(116.0, 240.0)
            : 172.0;
        final artSize = (w - 24).clamp(90.0, 200.0);
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: openArtist,
            onSecondaryTapDown: (d) => showLibraryArtistContextMenu(
              context: context,
              globalPosition: d.globalPosition,
              appState: widget.appState,
              strings: strings,
              artist: ar,
              accentColor: widget.accentColor,
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: w,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _hovered ? AppColors.card : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipOval(
                    child: TrackArtwork(
                      url: avatar,
                      size: artSize,
                      borderRadius: artSize / 2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    ar.name,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── §13.5 & §13.6. Virtualized Songs Table Row (Multi-select + Drag + Keys) ──

final class LibrarySongTableRow extends StatefulWidget {
  const LibrarySongTableRow({
    super.key,
    required this.index,
    required this.track,
    required this.appState,
    required this.strings,
    required this.accentColor,
    required this.selection,
    required this.orderedKeys,
    required this.compact,
    required this.showAlbumColumn,
    required this.showDateColumn,
    this.addedDateLabel,
    this.isActive = false,
    this.isPlaying = false,
    required this.onPlay,
    this.onRemoveFromLibrary,
    this.localFilePath,
  });

  final int index;
  final Track track;
  final AppState appState;
  final AppStrings strings;
  final Color accentColor;
  final TrackMultiSelectionController selection;
  final List<String> orderedKeys;
  final bool compact;
  final bool showAlbumColumn;
  final bool showDateColumn;
  final String? addedDateLabel;
  final bool isActive;
  final bool isPlaying;
  final VoidCallback onPlay;
  final VoidCallback? onRemoveFromLibrary;
  final String? localFilePath;

  @override
  State<LibrarySongTableRow> createState() => _LibrarySongTableRowState();
}

class _LibrarySongTableRowState extends State<LibrarySongTableRow> {
  bool _hovered = false;

  void _handleActivate() {
    final consumed = widget.selection.handleRowTap(
      key: widget.track.videoId,
      index: widget.index,
      orderedKeys: widget.orderedKeys,
    );
    if (!consumed) {
      widget.onPlay();
    }
  }

  Future<void> _openContextMenu(Offset pos) async {
    if (widget.localFilePath != null) {
      final overlay =
          Overlay.of(context).context.findRenderObject() as RenderBox?;
      if (overlay == null) return;
      final chosen = await showMenu<String>(
        context: context,
        color: AppColors.panel,
        position: RelativeRect.fromRect(
          Rect.fromLTWH(pos.dx, pos.dy, 0, 0),
          Offset.zero & overlay.size,
        ),
        items: [
          PopupMenuItem(
            value: 'select',
            child: _MenuRow(
              icon: SonaIcons.selectCheck,
              label: widget.strings.actionSelect,
            ),
          ),
          PopupMenuItem(
            value: 'play',
            child: _MenuRow(
              icon: SonaIcons.play,
              label: widget.strings.playAction,
            ),
          ),
          PopupMenuItem(
            value: 'queue',
            child: _MenuRow(
              icon: SonaIcons.queue,
              label: widget.strings.actionAddToQueue,
            ),
          ),
          PopupMenuItem(
            value: 'explorer',
            child: _MenuRow(
              icon: SonaIcons.folderOpen,
              label: widget.strings.libActionOpenInExplorer,
            ),
          ),
          if (widget.onRemoveFromLibrary != null) ...[
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'remove',
              child: _MenuRow(
                icon: SonaIcons.removeCircle,
                label: widget.strings.libActionRemoveFromLibrary,
                danger: true,
              ),
            ),
          ],
        ],
      );
      if (chosen == null || !mounted) return;
      switch (chosen) {
        case 'select':
          widget.selection.selectFromMenu(
            key: widget.track.videoId,
            index: widget.index,
          );
        case 'play':
          widget.onPlay();
        case 'queue':
          unawaited(
            widget.appState.queue.addTracksToQueue([
              widget.track,
            ], origin: QueueOrigin.download),
          );
          AppToastHost.show(context, message: widget.strings.toastAddedQueue);
        case 'explorer':
          unawaited(
            widget.appState.localMusic.revealInExplorer(widget.localFilePath!),
          );
        case 'remove':
          widget.onRemoveFromLibrary?.call();
      }
      return;
    }

    await showTrackContextMenu(
      context: context,
      globalPosition: pos,
      appState: widget.appState,
      strings: widget.strings,
      track: widget.track,
      onSelect: () => widget.selection.selectFromMenu(
        key: widget.track.videoId,
        index: widget.index,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final strings = widget.strings;
    final selected = widget.selection.isSelected(track.videoId);
    final isDownloaded = widget.appState.downloads.isDownloaded(track.videoId);
    final thumbUrl = pickBestThumbnailUrl(
      track.thumbnails,
      videoId: track.videoId,
    );

    final rowContent = Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.space)) {
          _handleActivate();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: _handleActivate,
          onSecondaryTapDown: (d) => _openContextMenu(d.globalPosition),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: widget.compact ? 5 : 8,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? widget.accentColor.withValues(alpha: 0.16)
                  : (_hovered
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.transparent),
              borderRadius: BorderRadius.circular(8),
              border: selected
                  ? Border.all(
                      color: widget.accentColor.withValues(alpha: 0.42),
                    )
                  : null,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: selected
                      ? Icon(
                          SonaIcons.checkCircleFill,
                          size: 16,
                          color: widget.accentColor,
                        )
                      : Text(
                          '${widget.index + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            color: widget.isActive
                                ? widget.accentColor
                                : AppColors.textMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                ),
                TrackArtwork(
                  url: thumbUrl,
                  size: widget.compact ? 34 : 42,
                  borderRadius: 6,
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: widget.compact ? 13 : 13.5,
                                fontWeight: FontWeight.w600,
                                color: widget.isActive
                                    ? widget.accentColor
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (isDownloaded) ...[
                            const SizedBox(width: 5),
                            const Icon(
                              SonaIcons.downloaded,
                              size: 13,
                              color: Color(0xFF4ADE80),
                            ),
                          ],
                        ],
                      ),
                      if (!widget.showAlbumColumn)
                        Text(
                          strings.localizeArtist(track.artistLabel),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (widget.showAlbumColumn) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: Text(
                      strings.localizeArtist(track.artistLabel),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: Text(
                      track.album?.name ?? '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
                if (widget.showDateColumn) ...[
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 86,
                    child: Text(
                      widget.addedDateLabel ?? '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 10),
                SizedBox(
                  width: 52,
                  child: Text(
                    track.duration > Duration.zero
                        ? formatClockDuration(track.duration)
                        : '—',
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  icon: const Icon(
                    SonaIcons.more,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () {
                    final box = context.findRenderObject() as RenderBox?;
                    final pos = box != null
                        ? box.localToGlobal(box.size.centerRight(Offset.zero))
                        : Offset.zero;
                    unawaited(_openContextMenu(pos));
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (widget.localFilePath != null) {
      return rowContent;
    }

    return Draggable<SonaTrackDragData>(
      data: SonaTrackDragData(
        widget.appState.settings.libraryScope,
        track: track,
      ),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.panel,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: widget.accentColor.withValues(alpha: 0.5),
            ),
          ),
          child: Text(
            track.title,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
      child: rowContent,
    );
  }
}

final class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = danger ? AppColors.danger : AppColors.textPrimary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 15,
          color: danger ? AppColors.danger : AppColors.textMuted,
        ),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(fontSize: 13, color: c)),
      ],
    );
  }
}
