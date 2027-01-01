/// Rich floating-island modal dialog for customizing Sona's Home screen:
/// - Separate top "Mood filters" toggle card (OFF by default)
/// - Reorderable & toggleable shelf catalog combining Sona's smart local shelves
///   and all discovered/remembered YouTube Music shelves
/// - Visual 4-card stacked cover previews, circular artist avatars, empty-state
///   icons, and muted music-note placeholders.
///
/// Ownership: `lib/ui/widgets/`. Imports `lib/state/` and `lib/ui/` only; NEVER `lib/core/`.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/beat_indicator.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';

enum _PreviewMode {
  stackedCovers,
  artistAvatars,
  emptyLocalIcon,
  missingCoverPlaceholders,
}

final class _EditableHomeShelf {
  const _EditableHomeShelf({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.previewMode,
    this.previewThumbs = const <String>[],
    this.emptyIcon = SonaIcons.musicNote,
    this.isMissingToday = false,
  });

  final String key;
  final String title;
  final String subtitle;
  final _PreviewMode previewMode;
  final List<String> previewThumbs;
  final IconData emptyIcon;
  final bool isMissingToday;
}

/// Opens Sona's transient dark-island Home layout editor dialog.
Future<void> showHomeLayoutEditorDialog(
  BuildContext context, {
  required AppState appState,
  required AppStrings strings,
}) async {
  final homeSnap = appState.home.snapshot;
  if (homeSnap.feed == null && !homeSnap.loading) {
    unawaited(appState.home.refresh());
  }

  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: 0.62),
    builder: (ctx) =>
        _HomeLayoutEditorDialog(appState: appState, strings: strings),
  );
}

final class _HomeLayoutEditorDialog extends StatelessWidget {
  const _HomeLayoutEditorDialog({
    required this.appState,
    required this.strings,
  });

  final AppState appState;
  final AppStrings strings;

  static ({String title, String subtitle, IconData icon}) _localShelfMeta(
    String key,
    AppStrings strings,
  ) => switch (key) {
    HomeShelfKey.localHighlights => (
      title: strings.homeShelfHighlightsTitle,
      subtitle: strings.homeShelfHighlightsSubtitle,
      icon: SonaIcons.sparkle,
    ),
    HomeShelfKey.localRecentCollections => (
      title: strings.homeShelfRecentCollectionsTitle,
      subtitle: strings.homeShelfRecentCollectionsSubtitle,
      icon: SonaIcons.history,
    ),
    HomeShelfKey.localWeeklyArtists => (
      title: strings.homeShelfWeeklyArtistsTitle,
      subtitle: strings.homeShelfWeeklyArtistsSubtitle,
      icon: SonaIcons.artist,
    ),
    HomeShelfKey.localHeavyRotation => (
      title: strings.homeShelfHeavyRotationTitle,
      subtitle: strings.homeShelfHeavyRotationSubtitle,
      icon: SonaIcons.album,
    ),
    HomeShelfKey.localNewFromArtists => (
      title: strings.homeShelfNewFromArtistsTitle,
      subtitle: strings.homeShelfNewFromArtistsSubtitle,
      icon: SonaIcons.musicNote,
    ),
    HomeShelfKey.localTimeOfDay => (
      title: strings.homeShelfTimeOfDayTitle,
      subtitle: strings.homeShelfTimeOfDaySubtitle,
      icon: SonaIcons.clock,
    ),
    HomeShelfKey.localShortcuts => (
      title: strings.homeShelfShortcutsTitle,
      subtitle: strings.homeShelfShortcutsSubtitle,
      icon: SonaIcons.editHome,
    ),
    _ => (
      title: strings.homeShelfQuickAccess,
      subtitle: strings.homeShelfQuickAccessSubtitle,
      icon: SonaIcons.editHome,
    ),
  };

  List<String> _quickAccessPreviewThumbs(HomeFeed? feed) {
    final urls = <String>[];
    final seen = <String>{};
    void addThumb(String? raw) {
      if (urls.length >= DiscoveredHomeShelf.maxPreviewThumbs) return;
      final clean = raw?.trim() ?? '';
      if (clean.isNotEmpty && seen.add(clean)) {
        urls.add(clean);
      }
    }

    for (final pinned in appState.settings.pinnedTracks) {
      if (urls.length >= DiscoveredHomeShelf.maxPreviewThumbs) break;
      addThumb(DiscoveredHomeShelf.bestItemThumbUrl(FeedTrack(track: pinned)));
    }
    if (feed != null) {
      for (final row in feed.rows) {
        for (final item in row.items) {
          if (urls.length >= DiscoveredHomeShelf.maxPreviewThumbs) break;
          addThumb(DiscoveredHomeShelf.bestItemThumbUrl(item));
        }
      }
    }
    for (final session in appState.analytics.homeSessions) {
      if (urls.length >= DiscoveredHomeShelf.maxPreviewThumbs) break;
      if (session.videoId.isNotEmpty) {
        addThumb('https://i.ytimg.com/vi/${session.videoId}/mqdefault.jpg');
      }
    }
    return urls;
  }

  List<_EditableHomeShelf> _buildEditableShelves(
    HomeFeed? feed,
    HomeLayoutPreferences layout,
  ) {
    final smartShelves = HomeSmartShelvesBuilder.build(
      feed: feed,
      initialPageRowCount: appState.home.initialPageRowCount,
      exploreFeed: appState.library.exploreFeed,
      homeSessions: appState.analytics.homeSessions,
      analyticsSummary: appState.analytics.current,
      artistProfileLookup: (name) =>
          appState.analytics.artistProfileFor(name) ??
          appState.library.cachedArtistProfile(name),
      listeningHistory: appState.library.listeningHistory,
      likedTracks: appState.library.likedTracks,
      pinnedTracks: appState.settings.pinnedTracks,
      userPinnedPlaylists: appState.library.orderedSidebarPlaylists
          .where((p) => appState.library.isUserPinnedToSidebar(p.browseId))
          .toList(growable: false),
      allPlaylists: appState.library.orderedSidebarPlaylists,
      playlistCoverLookup: appState.settings.playlistCover,
    );

    final raw = <_EditableHomeShelf>[];
    final addedKeys = <String>{};

    // 1. Built-in Quick Access section
    final qaThumbs = _quickAccessPreviewThumbs(feed);
    raw.add(
      _EditableHomeShelf(
        key: HomeShelfKey.quickAccess,
        title: strings.homeShelfQuickAccess,
        subtitle: qaThumbs.isNotEmpty
            ? strings.homeShelfQuickAccessSubtitle
            : '${strings.homeShelfQuickAccessSubtitle} · ${strings.homeShelfFillsAsYouListen}',
        previewMode: qaThumbs.isNotEmpty
            ? _PreviewMode.stackedCovers
            : _PreviewMode.emptyLocalIcon,
        previewThumbs: qaThumbs,
        emptyIcon: SonaIcons.editHome,
      ),
    );
    addedKeys.add(HomeShelfKey.quickAccess);

    // 2. All 7 Smart Local Shelves
    for (final key in HomeShelfKey.allLocalShelfKeys) {
      final meta = _localShelfMeta(key, strings);
      final data = smartShelves[key];
      final hasItems = data != null && data.hasItems;
      final thumbs = data?.previewThumbs ?? const <String>[];
      final isArtist = data?.isArtistShelf ?? false;

      final _PreviewMode mode;
      if (!hasItems) {
        mode = _PreviewMode.emptyLocalIcon;
      } else if (isArtist) {
        mode = _PreviewMode.artistAvatars;
      } else if (thumbs.isNotEmpty) {
        mode = _PreviewMode.stackedCovers;
      } else {
        mode = _PreviewMode.missingCoverPlaceholders;
      }

      final subtitle = hasItems
          ? meta.subtitle
          : '${meta.subtitle} · ${strings.homeShelfFillsAsYouListen}';

      raw.add(
        _EditableHomeShelf(
          key: key,
          title: meta.title,
          subtitle: subtitle,
          previewMode: mode,
          previewThumbs: thumbs,
          emptyIcon: meta.icon,
        ),
      );
      addedKeys.add(key);
    }

    // 3. Live YouTube Music shelves in today's feed
    final liveRowKeys = feed != null && feed.rows.isNotEmpty
        ? HomeShelfKey.keysForFeedRows(feed.rows)
        : const <String>[];
    if (feed != null) {
      for (var i = 0; i < feed.rows.length; i++) {
        final row = feed.rows[i];
        final key = liveRowKeys[i];
        if (!addedKeys.add(key)) continue;
        final liveThumbs = DiscoveredHomeShelf.extractPreviewThumbs(row.items);
        final savedThumbs =
            layout.discoveredShelves[key]?.previewThumbs ?? const <String>[];
        final thumbs = liveThumbs.isNotEmpty ? liveThumbs : savedThumbs;
        final isArtist = DiscoveredHomeShelf.detectIsArtistShelf(row.items);

        raw.add(
          _EditableHomeShelf(
            key: key,
            title: strings.localizeShelfTitle(row.title),
            subtitle: strings.homeShelfFromYouTubeMusic,
            previewMode: isArtist
                ? _PreviewMode.artistAvatars
                : (thumbs.isNotEmpty
                      ? _PreviewMode.stackedCovers
                      : _PreviewMode.missingCoverPlaceholders),
            previewThumbs: thumbs,
          ),
        );
      }
    }

    // 4. Previously discovered YouTube Music shelves absent from today's feed
    final missingDiscovered =
        layout.discoveredShelves.values
            .where((shelf) => !addedKeys.contains(shelf.key))
            .toList(growable: false)
          ..sort((a, b) => b.lastSeenMs.compareTo(a.lastSeenMs));
    for (final shelf in missingDiscovered) {
      if (!addedKeys.add(shelf.key)) continue;
      raw.add(
        _EditableHomeShelf(
          key: shelf.key,
          title: strings.localizeShelfTitle(shelf.rawTitle),
          subtitle: strings.homeShelfNotInTodayFeed,
          previewMode: shelf.isArtistShelf
              ? _PreviewMode.artistAvatars
              : (shelf.previewThumbs.isNotEmpty
                    ? _PreviewMode.stackedCovers
                    : _PreviewMode.missingCoverPlaceholders),
          previewThumbs: shelf.previewThumbs,
          isMissingToday: true,
        ),
      );
    }

    return layout.applyOrder(raw, (item) => item.key);
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Focus(
        autofocus: true,
        child: Dialog(
          key: const Key('home_layout_editor_dialog'),
          backgroundColor: const Color(0xFF121216),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.borderHover),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 28,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580, maxHeight: 680),
            child: AnimatedBuilder(
              animation: Listenable.merge([
                appState.home,
                appState.settings,
                appState.analytics,
                appState.library,
                appState.palette,
              ]),
              builder: (context, _) {
                final homeSnap = appState.home.snapshot;
                final unfilteredFeed = appState.home.unfilteredFeed;
                final layout = appState.settings.homeLayout;
                final palette = AppPaletteColors.of(
                  context,
                  appState.palette.palette,
                );
                final shelves = _buildEditableShelves(unfilteredFeed, layout);
                final displayedKeys = [for (final s in shelves) s.key];

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 14, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Icon(
                              SonaIcons.editHome,
                              size: 18,
                              color: palette.lightAccent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.editHome,
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.25,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  strings.editHomeSubtitle,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: strings.close,
                            visualDensity: VisualDensity.compact,
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              SonaIcons.close,
                              size: 18,
                              color: AppColors.iconMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.border),

                    // Separate top card: Mood filters toggle (OFF by default)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      child: Container(
                        key: const Key('home_editor_mood_filters_card'),
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF18181F),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    strings.homeMoodFiltersTitle,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    strings.homeMoodFiltersSubtitle,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      height: 1.35,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Transform.scale(
                              scale: 0.88,
                              child: Switch(
                                key: const Key(
                                  'home_editor_mood_filters_switch',
                                ),
                                value: layout.showMoodFilters,
                                activeThumbColor: palette.lightAccent,
                                onChanged: (enabled) {
                                  unawaited(
                                    appState.settings.setHomeMoodFiltersEnabled(
                                      enabled,
                                    ),
                                  );
                                  if (!enabled) {
                                    unawaited(appState.home.clearMoodFilter());
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Section header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                      child: Row(
                        children: [
                          Text(
                            strings.homeEditorShelvesSectionTitle.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.85,
                              color: AppColors.textDim,
                            ),
                          ),
                          if (homeSnap.loading && unfilteredFeed == null) ...[
                            const SizedBox(width: 8),
                            BeatIndicator.compact(
                              size: 12,
                              color: palette.accent,
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Reorderable shelf list with visual previews
                    Flexible(
                      child: ReorderableListView.builder(
                        key: const Key('home_editor_reorder_list'),
                        shrinkWrap: true,
                        buildDefaultDragHandles: false,
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                        proxyDecorator: (child, index, animation) {
                          return Material(
                            color: Colors.transparent,
                            elevation: 10,
                            shadowColor: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(12),
                            child: child,
                          );
                        },
                        itemCount: shelves.length,
                        onReorderItem: (oldIndex, newIndex) {
                          unawaited(
                            appState.settings.reorderHomeShelves(
                              displayedKeys,
                              oldIndex,
                              newIndex,
                            ),
                          );
                        },
                        itemBuilder: (context, index) {
                          final shelf = shelves[index];
                          final visible = !layout.isHidden(shelf.key);
                          return Container(
                            key: ValueKey('home_editor_row_${shelf.key}'),
                            margin: const EdgeInsets.symmetric(vertical: 3.5),
                            padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
                            decoration: BoxDecoration(
                              color: visible
                                  ? const Color(0xFF18181E)
                                  : const Color(0xFF141418),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: visible
                                    ? AppColors.border
                                    : Colors.white.withValues(alpha: 0.04),
                              ),
                            ),
                            child: Row(
                              children: [
                                ReorderableDragStartListener(
                                  index: index,
                                  child: MouseRegion(
                                    cursor: SystemMouseCursors.grab,
                                    child: Padding(
                                      key: Key('home_editor_drag_${shelf.key}'),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 8,
                                      ),
                                      child: Icon(
                                        SonaIcons.dragHandle,
                                        size: 18,
                                        color: visible
                                            ? AppColors.iconMuted
                                            : AppColors.textDim,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Opacity(
                                  opacity: visible
                                      ? (shelf.isMissingToday ? 0.72 : 1.0)
                                      : 0.45,
                                  child: _ShelfVisualPreview(
                                    shelf: shelf,
                                    cardSurface: visible
                                        ? const Color(0xFF18181E)
                                        : const Color(0xFF141418),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        shelf.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: visible
                                              ? AppColors.textPrimary
                                              : AppColors.textDim,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        shelf.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: visible
                                              ? AppColors.textMuted
                                              : AppColors.textDim,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Transform.scale(
                                  scale: 0.85,
                                  child: Switch(
                                    key: Key('home_editor_toggle_${shelf.key}'),
                                    value: visible,
                                    activeThumbColor: palette.lightAccent,
                                    onChanged: (nextVisible) => unawaited(
                                      appState.settings.setHomeShelfVisible(
                                        shelf.key,
                                        visible: nextVisible,
                                        displayedOrder: displayedKeys,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),

                    // Footer
                    const Divider(height: 1, color: AppColors.border),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Row(
                        children: [
                          if (!layout.isDefault)
                            TextButton(
                              key: const Key('home_editor_reset_btn'),
                              onPressed: () {
                                unawaited(appState.settings.resetHomeLayout());
                                unawaited(appState.home.clearMoodFilter());
                              },
                              child: Text(
                                strings.resetDefaultOrder,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          const Spacer(),
                          FilledButton(
                            key: const Key('home_editor_done_btn'),
                            onPressed: () => Navigator.of(context).pop(),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.textPrimary,
                              foregroundColor: AppColors.onOffWhite,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: Text(
                              strings.done,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Fixed-width (`82x40`) visual preview widget for a Home shelf row inside the
/// editor: overlapping 4-card cover deck, circular artist avatars, empty local
/// shelf icon box, or overlapping muted music-note mini placeholders.
final class _ShelfVisualPreview extends StatelessWidget {
  const _ShelfVisualPreview({required this.shelf, required this.cardSurface});

  static const double slotWidth = 82.0;
  static const double slotHeight = 40.0;

  final _EditableHomeShelf shelf;
  final Color cardSurface;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: slotWidth,
      height: slotHeight,
      child: switch (shelf.previewMode) {
        _PreviewMode.stackedCovers => _buildStackedCovers(),
        _PreviewMode.artistAvatars => _buildArtistAvatars(),
        _PreviewMode.emptyLocalIcon => _buildEmptyLocalIcon(),
        _PreviewMode.missingCoverPlaceholders => _buildMusicNotePlaceholders(),
      },
    );
  }

  Widget _buildStackedCovers() {
    final thumbs = shelf.previewThumbs
        .take(DiscoveredHomeShelf.maxPreviewThumbs)
        .toList(growable: false);
    const cardSize = 34.0;
    const step = 15.0;
    return Stack(
      key: Key('home_editor_preview_stack_${shelf.key}'),
      alignment: Alignment.centerLeft,
      children: [
        for (var i = thumbs.length - 1; i >= 0; i--)
          Positioned(
            left: i * step,
            top: (slotHeight - cardSize) / 2,
            child: Container(
              width: cardSize,
              height: cardSize,
              decoration: BoxDecoration(
                color: const Color(0xFF202028),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: cardSurface, width: 1.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5.5),
                child: TrackArtwork(
                  url: thumbs[i],
                  size: cardSize,
                  borderRadius: 5.5,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildArtistAvatars() {
    final thumbs = shelf.previewThumbs.take(3).toList(growable: false);
    const avatarSize = 36.0;
    if (thumbs.isEmpty) {
      return Align(
        key: Key('home_editor_preview_artist_${shelf.key}'),
        alignment: Alignment.centerLeft,
        child: Container(
          width: avatarSize,
          height: avatarSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF202028),
            border: Border.all(color: AppColors.border),
          ),
          alignment: Alignment.center,
          child: const Icon(
            SonaIcons.artist,
            size: 17,
            color: AppColors.textMuted,
          ),
        ),
      );
    }

    const step = 20.0;
    return Stack(
      key: Key('home_editor_preview_artist_${shelf.key}'),
      alignment: Alignment.centerLeft,
      children: [
        for (var i = thumbs.length - 1; i >= 0; i--)
          Positioned(
            left: i * step,
            top: (slotHeight - avatarSize) / 2,
            child: Container(
              width: avatarSize,
              height: avatarSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF202028),
                border: Border.all(color: cardSurface, width: 1.75),
              ),
              child: ClipOval(
                child: TrackArtwork(
                  url: thumbs[i],
                  size: avatarSize,
                  borderRadius: avatarSize / 2,
                  fallbackIcon: SonaIcons.artist,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyLocalIcon() {
    return Align(
      key: Key('home_editor_preview_icon_${shelf.key}'),
      alignment: Alignment.centerLeft,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: const Color(0xFF1F2028),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        alignment: Alignment.center,
        child: Icon(shelf.emptyIcon, size: 18, color: AppColors.textMuted),
      ),
    );
  }

  Widget _buildMusicNotePlaceholders() {
    const cardSize = 34.0;
    const step = 15.0;
    const count = 3;
    return Stack(
      key: Key('home_editor_preview_placeholder_${shelf.key}'),
      alignment: Alignment.centerLeft,
      children: [
        for (var i = count - 1; i >= 0; i--)
          Positioned(
            left: i * step,
            top: (slotHeight - cardSize) / 2,
            child: Container(
              width: cardSize,
              height: cardSize,
              decoration: BoxDecoration(
                color: const Color(0xFF1F2028),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: cardSurface, width: 1.5),
              ),
              alignment: Alignment.center,
              child: const Icon(
                SonaIcons.musicNote,
                size: 14,
                color: AppColors.textDim,
              ),
            ),
          ),
      ],
    );
  }
}
