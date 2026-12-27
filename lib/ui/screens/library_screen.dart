/// Library (`Library` / `FEmusic_library_landing` + `FEmusic_liked_playlists`) screen.
///
/// Ownership: `lib/ui/screens/`. Uses `package:material_ui/material_ui.dart` and `lib/state/` only.
/// NEVER imports `lib/core/`.
library;

import 'dart:async';

import 'package:ytmusic_client/ui/widgets/library_motion.dart';

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/widgets/motion/feed_entrance.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/widgets/beat_indicator.dart';
import 'package:ytmusic_client/ui/widgets/playlist_import_dialog.dart';
import 'package:ytmusic_client/ui/widgets/track_actions.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';
import 'package:ytmusic_client/ui/widgets/track_tile.dart';

final class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.appState,
    required this.strings,
    required this.filterQuery,
    required this.onOpenPlaylist,
    required this.onCreatePlaylist,
    required this.onOpenSettings,
  });

  final AppState appState;
  final AppStrings strings;
  final String filterQuery;
  final ValueChanged<LibraryPlaylist> onOpenPlaylist;
  final VoidCallback onCreatePlaylist;
  final VoidCallback onOpenSettings;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

final class _LibraryScreenState extends State<LibraryScreen> {
  @override
  void initState() {
    super.initState();
    final app = widget.appState;
    if (app.settings.authStatus.isAuthenticated &&
        app.library.libraryFeed == null &&
        !app.library.libraryLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.appState.library.refreshLibrary();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final strings = widget.strings;

    return AnimatedBuilder(
      animation: Listenable.merge([
        app.library,
        app.settings,
        app.downloads.statusChanges,
        app.palette,
      ]),
      builder: (context, _) {
        final auth = app.settings.authStatus;
        final lib = app.library;
        final palette = AppPaletteColors.of(context, app.palette.palette);
        final width = MediaQuery.sizeOf(context).width;
        final isCompact = width < 720;
        final horizontalPad = isCompact ? 14.0 : 28.0;

        if (!auth.isAuthenticated) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      SonaIcons.library,
                      size: 38,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      strings.navLibrary,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      strings.playlistAuthRequired,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: app.settings.isSigningInWithGoogle
                          ? null
                          : () {
                              if (app.settings.supportsGoogleSignIn) {
                                unawaited(
                                  app.settings.signInWithGoogle(
                                    windowTitle:
                                        strings.googleSignInWindowTitle,
                                  ),
                                );
                              } else {
                                widget.onOpenSettings();
                              }
                            },
                      child: Text(
                        app.settings.isSigningInWithGoogle
                            ? strings.waitingForGoogleSignIn
                            : strings.signInWithGoogle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final query = widget.filterQuery.trim().toLowerCase();
        final all = ytCollections(app);
        final playlists = query.isEmpty
            ? all
            : all
                  .where(
                    (p) =>
                        p.title.toLowerCase().contains(query) ||
                        p.subtitle.toLowerCase().contains(query) ||
                        strings
                            .localizeSubtitle(p.subtitle)
                            .toLowerCase()
                            .contains(query),
                  )
                  .toList();

        final history = [
          for (final row in lib.listeningHistory?.rows ?? const <FeedRow>[])
            for (final item in row.items.whereType<FeedTrack>())
              if (query.isEmpty ||
                  item.track.title.toLowerCase().contains(query) ||
                  item.track.artistLabel.toLowerCase().contains(query))
                item,
        ];

        return ScrollConfiguration(
          behavior: const NoMouseDragScrollBehavior(),
          child: FeedEntrance(
            padding: EdgeInsets.fromLTRB(horizontalPad, 4, horizontalPad, 40),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.navLibrary,
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.9,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.librarySubtitle,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: widget.onCreatePlaylist,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.textPrimary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            SonaIcons.newPlaylist,
                            size: 17,
                            color: AppColors.bg,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            strings.newPlaylist,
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
                ],
              ),
              const SizedBox(height: 24),

              if (lib.playlistsLoading && playlists.isEmpty)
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
              else if (playlists.isEmpty && query.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Center(
                    child: Text(
                      strings.libraryNoMatchingPlaylists,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                )
              else
                LibraryGrid(
                  ids: playlists.map((p) => p.playlistId).toList(),
                  pinned: lib.isPinnedToSidebar,
                  accent: palette.accent,
                  onMove: playlists.isEmpty
                      ? null
                      : (a, b) => app.settings.reorderLibrary(
                          playlists.map((p) => p.playlistId).toList(),
                          a,
                          b,
                        ),
                  cards: [
                    for (final pl in playlists)
                      _LibraryPlaylistCard(
                        appState: app,
                        playlist: pl,
                        strings: strings,
                        accentColor: palette.accent,
                        onTap: () => widget.onOpenPlaylist(pl),
                      ),
                  ],
                  trailingCard: query.isEmpty
                      ? _LibraryImportPlaylistCard(
                          strings: strings,
                          accentColor: palette.accent,
                          onTap: () => unawaited(
                            showPlaylistImportDialog(
                              context,
                              appState: app,
                              strings: strings,
                              onOpenPlaylist: widget.onOpenPlaylist,
                            ),
                          ),
                        )
                      : null,
                ),
              if (history.isNotEmpty) ...[
                const SizedBox(height: 28),
                Text(
                  strings.youtubeListeningHistory,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                for (final item in history)
                  TrackTile(
                    track: item.track,
                    accentColor: palette.accent,
                    onTap: () => app.home.playFromItem(item),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

final class _LibraryPlaylistCard extends StatefulWidget {
  const _LibraryPlaylistCard({
    required this.appState,
    required this.playlist,
    required this.strings,
    required this.accentColor,
    required this.onTap,
  });

  final AppState appState;
  final LibraryPlaylist playlist;
  final AppStrings strings;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  State<_LibraryPlaylistCard> createState() => _LibraryPlaylistCardState();
}

final class _LibraryPlaylistCardState extends State<_LibraryPlaylistCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pl = widget.playlist;
    final title = pl.isLikedMusic
        ? widget.strings.likedMusicTitle
        : widget.strings.localizeItemTitle(pl.title);
    final subtitle = pl.isPinned && pl.subtitle.isEmpty
        ? widget.strings.autoPlaylistSubtitle
        : widget.strings.localizeSubtitle(pl.subtitle);

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth.clamp(120.0, 204.0)
            : 184.0;
        final artSize = (cardWidth - 20).clamp(96.0, 184.0);
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: cardWidth,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _hovered ? AppColors.card : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      TrackArtwork(
                        url:
                            widget.appState.settings.playlistCover(
                              pl.playlistId,
                            ) ??
                            pickBestThumbnailUrl(pl.thumbnails),
                        size: artSize,
                        borderRadius: 6,
                      ),
                      SquareCoverHoverOverlay(
                        visible: _hovered,
                        isPlaying: false,
                        moreTooltip: widget.strings.actionMore,
                        style: CoverOverlayStyle.cornerCollection,
                        borderRadius: 6,
                        onMoreTap: (pos) => showFeedItemContextMenu(
                          context: context,
                          globalPosition: pos,
                          appState: widget.appState,
                          strings: widget.strings,
                          item: FeedPlaylist(
                            browseId: pl.browseId,
                            title: pl.title,
                            subtitle: pl.subtitle,
                            thumbnails: pl.thumbnails,
                          ),
                          onPlay: widget.onTap,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (pl.isPinned ||
                          widget.appState.library.isPinnedToSidebar(
                            pl.browseId,
                          )) ...[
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
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (widget.appState.library.isPlaylistFullyDownloaded(
                        pl.playlistId,
                        widget.appState.downloads.isDownloaded,
                      )) ...[
                        const SizedBox(width: 5),
                        Tooltip(
                          message: widget.strings.tooltipDownloaded,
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
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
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

final class _LibraryImportPlaylistCard extends StatefulWidget {
  const _LibraryImportPlaylistCard({
    required this.strings,
    required this.accentColor,
    required this.onTap,
  });

  final AppStrings strings;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  State<_LibraryImportPlaylistCard> createState() =>
      _LibraryImportPlaylistCardState();
}

final class _LibraryImportPlaylistCardState
    extends State<_LibraryImportPlaylistCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.accentColor;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth.clamp(120.0, 204.0)
            : 184.0;
        final artSize = (cardWidth - 20).clamp(96.0, 184.0);
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            key: const Key('library_import_playlist_card'),
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              width: cardWidth,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _hovered ? AppColors.card : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    width: artSize,
                    height: artSize,
                    decoration: BoxDecoration(
                      color: _hovered
                          ? accent.withValues(alpha: 0.14)
                          : AppColors.card.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: _hovered
                            ? accent.withValues(alpha: 0.75)
                            : AppColors.border,
                        width: _hovered ? 1.4 : 1.0,
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: _hovered
                              ? accent.withValues(alpha: 0.22)
                              : AppColors.panel.withValues(alpha: 0.9),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _hovered
                                ? accent.withValues(alpha: 0.55)
                                : AppColors.border,
                          ),
                        ),
                        child: Icon(
                          SonaIcons.download,
                          size: 22,
                          color: _hovered ? accent : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.strings.importPlaylistCardTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.strings.importPlaylistCardSubtitle,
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
          ),
        );
      },
    );
  }
}
