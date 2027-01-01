/// Redesigned Library Screen (`§12`–`§18`, `§20`, `§21`).
///
/// Exact section order (`§21`):
/// 1. Library header (+ New playlist CTA).
/// 2. Animated sliding category bar + customization button.
/// 3. Library-scoped inline search bar (Turkish & diacritic aware).
/// 4. Category sub-filters.
/// 5. Sort & view options (+ card size slider).
/// 6. Virtualized selected category content (with independent per-category scroll).
/// 7. Pagination / continuation loader when available.
///
/// Ownership: `lib/ui/screens/`. Imports `lib/state/` and `lib/ui/` only.
/// NEVER imports `lib/core/`.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/beat_indicator.dart';
import 'package:ytmusic_client/ui/widgets/file_drop_zone.dart';
import 'package:ytmusic_client/ui/widgets/library/library_category_views.dart';
import 'package:ytmusic_client/ui/widgets/library/library_controls_and_dialogs.dart';
import 'package:ytmusic_client/ui/widgets/library_motion.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/playlist_import_dialog.dart';
import 'package:ytmusic_client/ui/widgets/track_actions.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';
import 'package:ytmusic_client/ui/widgets/track_tile.dart';
import 'package:ytmusic_client/ui/widgets/track_multi_select.dart';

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
  late LibraryCategory _activeCategory;
  late final TextEditingController _searchCtrl;
  final Map<LibraryCategory, ScrollController> _scrollControllers = {};
  final TrackMultiSelectionController _selection =
      TrackMultiSelectionController();
  double _preSearchScrollOffset = 0.0;
  bool _hadSearchQuery = false;

  ScrollController _controllerFor(LibraryCategory cat) {
    return _scrollControllers.putIfAbsent(cat, () {
      final saved = widget.appState.library.libraryScrollOffsets[cat] ?? 0.0;
      final ctrl = ScrollController(initialScrollOffset: saved > 0 ? saved : 0);
      ctrl.addListener(() {
        if (ctrl.hasClients) {
          widget.appState.library.libraryScrollOffsets[cat] = ctrl.offset;
        }
      });
      return ctrl;
    });
  }

  @override
  void initState() {
    super.initState();
    final lib = widget.appState.library;
    final layout = widget.appState.settings.libraryLayout;
    final initial = lib.activeLibraryCategory ?? layout.initialCategory;
    _activeCategory = layout.visibleCategories.contains(initial)
        ? initial
        : layout.visibleCategories.first;
    lib.activeLibraryCategory = _activeCategory;
    _searchCtrl = TextEditingController(
      text: lib.librarySearchQuery.isNotEmpty
          ? lib.librarySearchQuery
          : widget.filterQuery,
    );
    _hadSearchQuery = _searchCtrl.text.trim().isNotEmpty;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureCategoryLoaded(_activeCategory);
      final app = widget.appState;
      if (app.settings.authStatus.isAuthenticated &&
          app.library.libraryFeed == null &&
          !app.library.libraryLoading) {
        unawaited(app.library.refreshLibrary());
      }
    });
  }

  @override
  void dispose() {
    for (final c in _scrollControllers.values) {
      c.dispose();
    }
    _searchCtrl.dispose();
    _selection.dispose();
    super.dispose();
  }

  void _ensureCategoryLoaded(LibraryCategory cat) {
    final app = widget.appState;
    if (!app.settings.authStatus.isAuthenticated) {
      if (cat == LibraryCategory.local && app.localMusic.tracks.isEmpty) {
        unawaited(app.localMusic.reloadFromDb());
      }
      return;
    }
    final lib = app.library;
    switch (cat) {
      case LibraryCategory.all:
        if (lib.listeningHistory == null &&
            !lib.loadingHistory &&
            !lib.historyFailed) {
          unawaited(lib.refreshListeningHistory());
        }
        if (lib.libraryFeed == null && !lib.libraryLoading) {
          unawaited(lib.refreshLibrary());
        }
        if (lib.libraryAlbums.isEmpty && !lib.libraryAlbumsLoading) {
          unawaited(lib.refreshLibraryAlbums());
        }
        if (lib.allLibraryArtists.isEmpty && !lib.libraryArtistsLoading) {
          unawaited(lib.refreshLibraryArtists());
        }
      case LibraryCategory.playlists:
        if (lib.playlists.isEmpty && !lib.playlistsLoading) {
          unawaited(lib.refreshPlaylists());
        }
      case LibraryCategory.albums:
        if (lib.libraryAlbums.isEmpty && !lib.libraryAlbumsLoading) {
          unawaited(lib.refreshLibraryAlbums());
        }
      case LibraryCategory.artists:
        if (lib.allLibraryArtists.isEmpty && !lib.libraryArtistsLoading) {
          unawaited(lib.refreshLibraryArtists());
        }
      case LibraryCategory.songs:
        if (lib.librarySongs.isEmpty && !lib.librarySongsLoading) {
          unawaited(lib.refreshLibrarySongs());
        }
      case LibraryCategory.liked:
        if (lib.likedTracks.isEmpty && !lib.hydratingLikes) {
          unawaited(lib.hydrateLikedTracks());
        }
      case LibraryCategory.downloads:
        if (app.downloads.items.isEmpty) {
          unawaited(app.downloads.refresh());
        }
      case LibraryCategory.local:
        if (app.localMusic.tracks.isEmpty) {
          unawaited(app.localMusic.reloadFromDb());
        }
    }
  }

  void _selectCategory(LibraryCategory cat) {
    if (cat == _activeCategory) return;
    _selection.clear();
    setState(() => _activeCategory = cat);
    widget.appState.library.activeLibraryCategory = cat;
    unawaited(
      widget.appState.settings.updateLibraryLayout(
        (cur) => cur.copyWith(lastOpenedCategory: cat),
      ),
    );
    _ensureCategoryLoaded(cat);
  }

  void _onSearchChanged(String raw) {
    final trimmed = raw.trim();
    if (!_hadSearchQuery && trimmed.isNotEmpty) {
      final ctrl = _scrollControllers[_activeCategory];
      _preSearchScrollOffset = (ctrl != null && ctrl.hasClients)
          ? ctrl.offset
          : 0.0;
    }
    _hadSearchQuery = trimmed.isNotEmpty;
    widget.appState.library.librarySearchQuery = raw;
    setState(() {});
  }

  void _clearSearch() {
    _searchCtrl.clear();
    widget.appState.library.librarySearchQuery = '';
    _hadSearchQuery = false;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctrl = _scrollControllers[_activeCategory];
      if (ctrl != null && ctrl.hasClients) {
        final max = ctrl.position.maxScrollExtent;
        ctrl.jumpTo(_preSearchScrollOffset.clamp(0.0, max));
      }
    });
  }

  Future<void> _updateCategoryPrefs(
    LibraryCategoryViewPrefs Function(LibraryCategoryViewPrefs cur) fn,
  ) {
    final cat = _activeCategory;
    return widget.appState.settings.updateLibraryLayout((layout) {
      final updated = fn(layout.prefsFor(cat));
      final nextMap = Map<LibraryCategory, LibraryCategoryViewPrefs>.of(
        layout.perCategory,
      )..[cat] = updated;
      return layout.copyWith(perCategory: nextMap);
    });
  }

  String get _effectiveQuery {
    final local = _searchCtrl.text.trim();
    return local.isNotEmpty ? local : widget.filterQuery.trim();
  }

  Map<String, ({int plays, int ms, int lastMs})> _trackStatsMap() {
    final map = <String, ({int plays, int ms, int lastMs})>{};
    for (final t in widget.appState.analytics.current.topTracks) {
      map[t.videoId] = (
        plays: t.plays,
        ms: t.totalListenedMs,
        lastMs: t.lastPlayedMs ?? 0,
      );
    }
    return map;
  }

  Map<String, ({int plays, int ms})> _artistStatsMap() {
    final map = <String, ({int plays, int ms})>{};
    for (final a in widget.appState.analytics.current.topArtists) {
      map[a.artistName.trim().toLowerCase()] = (
        plays: a.plays,
        ms: a.totalListenedMs,
      );
    }
    return map;
  }

  Future<void> _openAlbumDetail(LibraryAlbum album) async {
    await widget.appState.links.resolveAndPlay(
      'https://music.youtube.com/browse/${album.browseId}',
    );
  }

  Future<void> _promptAddLocalFolder(
    BuildContext context,
    AppStrings strings,
    Color accent,
  ) async {
    final picked = await widget.appState.localMusic.pickAndAddFolder();
    if (picked != null || !context.mounted) return;
    // Fallback manual path input when native picker is cancelled or unavailable
    final pathCtrl = TextEditingController();
    final entered = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.borderHover),
        ),
        title: Text(strings.libLocalAddFolder),
        content: SizedBox(
          width: 380,
          child: TextField(
            controller: pathCtrl,
            autofocus: true,
            decoration: InputDecoration(
              hintText: strings.libLocalEnterFolderPath,
              filled: true,
              fillColor: AppColors.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(strings.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: AppColors.bg,
            ),
            onPressed: () => Navigator.of(ctx).pop(pathCtrl.text.trim()),
            child: Text(strings.createAction),
          ),
        ],
      ),
    );
    pathCtrl.dispose();
    if (entered != null && entered.isNotEmpty) {
      await widget.appState.localMusic.addFolder(entered);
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
        app.localMusic,
        app.analytics,
        app.playback.transport,
        app.palette,
        _selection,
      ]),
      builder: (context, _) {
        final auth = app.settings.authStatus;
        final lib = app.library;
        final layout = app.settings.libraryLayout;
        final visibleCategories = layout.visibleCategories;
        if (!visibleCategories.contains(_activeCategory)) {
          _activeCategory = visibleCategories.first;
        }
        final palette = AppPaletteColors.of(context, app.palette.palette);
        final accent = palette.accent;
        final width = MediaQuery.sizeOf(context).width;
        final isCompact = width < 720;
        final horizontalPad = isCompact ? 14.0 : 28.0;

        // Offline/Local categories remain accessible even while signed out;
        // cloud categories show the sign-in prompt cleanly.
        final isOfflineCapableCategory =
            _activeCategory == LibraryCategory.downloads ||
            _activeCategory == LibraryCategory.local;
        if (!auth.isAuthenticated && !isOfflineCapableCategory) {
          return _buildSignedOutGate(
            context,
            app,
            strings,
            accent,
            visibleCategories,
          );
        }

        final viewPrefs = layout.prefsFor(_activeCategory);
        final scrollCtrl = _controllerFor(_activeCategory);
        final query = _effectiveQuery;

        final subFilterWidget = _buildSubFilters(lib, strings, accent);

        Widget buildContent({bool isLocalDropHovering = false}) {
          final (slivers, selectedTracksResolver) = _buildCategorySlivers(
            context: context,
            app: app,
            strings: strings,
            accent: accent,
            viewPrefs: viewPrefs,
            query: query,
            width: width,
            isLocalDropHovering: isLocalDropHovering,
          );

          return Stack(
            children: [
              ScrollConfiguration(
                behavior: const NoMouseDragScrollBehavior(),
                child: CustomScrollView(
                  key: ValueKey('library_scroll_${_activeCategory.name}'),
                  controller: scrollCtrl,
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPad,
                        6,
                        horizontalPad,
                        14,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Library Header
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
                                    const SizedBox(height: 3),
                                    Text(
                                      strings.librarySubtitle,
                                      style: const TextStyle(
                                        fontSize: 13.5,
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
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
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
                            const SizedBox(height: 18),

                            // 2. Animated Sliding Category Bar
                            LibraryCategoryBar(
                              categories: visibleCategories,
                              selected: _activeCategory,
                              strings: strings,
                              accentColor: accent,
                              onSelected: _selectCategory,
                              onOpenCustomize: () => unawaited(
                                showLibraryCustomizeDialog(
                                  context: context,
                                  appState: app,
                                  strings: strings,
                                  accentColor: accent,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // 3–5. Search, Sub-filters, Sort & View options
                            LibraryToolbar(
                              category: _activeCategory,
                              searchController: _searchCtrl,
                              strings: strings,
                              accentColor: accent,
                              viewPrefs: viewPrefs,
                              subFilterWidget: subFilterWidget,
                              onSearchChanged: _onSearchChanged,
                              onClearSearch: _clearSearch,
                              onSortChanged: (sort) => unawaited(
                                _updateCategoryPrefs(
                                  (c) => c.copyWith(sortMode: sort),
                                ),
                              ),
                              onViewModeChanged: (mode) => unawaited(
                                _updateCategoryPrefs(
                                  (c) => c.copyWith(
                                    viewMode: mode,
                                    cardWidth: mode.defaultCardWidth,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // 6 & 7. Selected Category Content & Pagination
                    for (final sliver in slivers)
                      SliverPadding(
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPad,
                        ),
                        sliver: sliver,
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 88)),
                  ],
                ),
              ),

              // Native OS file/folder drag overlay on Local Music tab
              if (isLocalDropHovering)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      key: const Key('library_local_drop_overlay'),
                      margin: EdgeInsets.all(isCompact ? 10 : 18),
                      decoration: BoxDecoration(
                        color: AppColors.bg.withValues(alpha: 0.82),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.85),
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Icon(
                                  SonaIcons.folderPlus,
                                  size: 30,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                strings.libLocalDropOverlayTitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                strings.libLocalDropOverlaySubtitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // Transient multi-select floating batch bar (`§13.5`, `§13.6`)
              if (_selection.isActive)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: Center(
                    child: MultiSelectActionBar(
                      count: _selection.count,
                      strings: strings,
                      accentColor: accent,
                      onAddToPlaylist: () async {
                        final tracks = selectedTracksResolver();
                        if (tracks.isEmpty) return;
                        await showAddTracksToPlaylistPicker(
                          context: context,
                          appState: app,
                          strings: strings,
                          tracks: tracks,
                        );
                        _selection.clear();
                      },
                      onAddToQueue: () async {
                        final tracks = selectedTracksResolver();
                        if (tracks.isEmpty) return;
                        await app.queue.addTracksToQueue(
                          tracks,
                          origin: QueueOrigin.home,
                        );
                        if (context.mounted) {
                          AppToastHost.show(
                            context,
                            message: strings.toastAddedTracksToQueue(
                              tracks.length,
                            ),
                          );
                        }
                        _selection.clear();
                      },
                      onCancel: _selection.clear,
                    ),
                  ),
                ),
            ],
          );
        }

        if (_activeCategory == LibraryCategory.local) {
          return FileDropZone(
            key: const Key('library_local_drop_zone'),
            dropKind: FileDropKind.localAudioAndFolders,
            onFilesDropped: (paths) => unawaited(() async {
              final res = await app.localMusic.addDroppedPaths(paths);
              if (!context.mounted) return;
              if (res.addedFolders > 0 || res.addedFiles > 0) {
                AppToastHost.show(
                  context,
                  message: strings.libLocalDropAddedToast(
                    res.addedFolders,
                    res.addedFiles,
                  ),
                );
              } else {
                AppToastHost.show(
                  context,
                  message: strings.libLocalDropUnsupportedToast,
                );
              }
            }()),
            onUnsupportedFile: () {
              if (!context.mounted) return;
              AppToastHost.show(
                context,
                message: strings.libLocalDropUnsupportedToast,
              );
            },
            builder: (context, isHovering) =>
                buildContent(isLocalDropHovering: isHovering),
          );
        }

        return buildContent();
      },
    );
  }

  Widget _buildSignedOutGate(
    BuildContext context,
    AppState app,
    AppStrings strings,
    Color accent,
    List<LibraryCategory> visibleCategories,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: LibraryCategoryBar(
            categories: visibleCategories,
            selected: _activeCategory,
            strings: strings,
            accentColor: accent,
            onSelected: _selectCategory,
            onOpenCustomize: () => unawaited(
              showLibraryCustomizeDialog(
                context: context,
                appState: app,
                strings: strings,
                accentColor: accent,
              ),
            ),
          ),
        ),
        Expanded(
          child: Center(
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
          ),
        ),
      ],
    );
  }

  Widget? _buildSubFilters(dynamic lib, AppStrings strings, Color accent) {
    final library = widget.appState.library;
    return switch (_activeCategory) {
      LibraryCategory.playlists => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final f in LibraryPlaylistSubFilter.values)
            LibrarySubFilterPill(
              label: switch (f) {
                LibraryPlaylistSubFilter.all => strings.libFilterAll,
                LibraryPlaylistSubFilter.created => strings.libFilterCreated,
                LibraryPlaylistSubFilter.saved => strings.libFilterSaved,
                LibraryPlaylistSubFilter.downloaded =>
                  strings.libFilterDownloaded,
              },
              selected: library.playlistSubFilter == f,
              accent: accent,
              onTap: () => setState(() => library.playlistSubFilter = f),
            ),
        ],
      ),
      LibraryCategory.albums => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final f in LibraryAlbumSubFilter.values)
            LibrarySubFilterPill(
              label: switch (f) {
                LibraryAlbumSubFilter.all => strings.libFilterAll,
                LibraryAlbumSubFilter.album => strings.libFilterAlbums,
                LibraryAlbumSubFilter.single => strings.libFilterSingles,
                LibraryAlbumSubFilter.ep => strings.libFilterEps,
                LibraryAlbumSubFilter.downloaded => strings.libFilterDownloaded,
              },
              selected: library.albumSubFilter == f,
              accent: accent,
              onTap: () => setState(() => library.albumSubFilter = f),
            ),
        ],
      ),
      LibraryCategory.artists => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final f in LibraryArtistSubFilter.values)
            LibrarySubFilterPill(
              label: switch (f) {
                LibraryArtistSubFilter.all => strings.libFilterAll,
                LibraryArtistSubFilter.followed => strings.libFilterFollowed,
                LibraryArtistSubFilter.library =>
                  strings.libFilterLibraryArtists,
                LibraryArtistSubFilter.mostPlayed =>
                  strings.libFilterMostPlayed,
              },
              selected: library.artistSubFilter == f,
              accent: accent,
              onTap: () => setState(() => library.artistSubFilter = f),
            ),
        ],
      ),
      LibraryCategory.downloads => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final f in LibraryDownloadsSubFilter.values)
            LibrarySubFilterPill(
              label: switch (f) {
                LibraryDownloadsSubFilter.all => strings.libFilterAll,
                LibraryDownloadsSubFilter.songs => strings.libCatSongs,
                LibraryDownloadsSubFilter.albums => strings.libCatAlbums,
                LibraryDownloadsSubFilter.playlists => strings.libCatPlaylists,
                LibraryDownloadsSubFilter.artists => strings.libCatArtists,
              },
              selected: library.downloadsSubFilter == f,
              accent: accent,
              onTap: () => setState(() => library.downloadsSubFilter = f),
            ),
        ],
      ),
      LibraryCategory.local => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final g in LibraryLocalGrouping.values)
            LibrarySubFilterPill(
              label: switch (g) {
                LibraryLocalGrouping.songs => strings.libLocalGroupSongs,
                LibraryLocalGrouping.artists => strings.libLocalGroupArtists,
                LibraryLocalGrouping.albums => strings.libLocalGroupAlbums,
              },
              selected: library.localGrouping == g,
              accent: accent,
              onTap: () => setState(() => library.localGrouping = g),
            ),
        ],
      ),
      _ => null,
    };
  }

  (List<Widget> slivers, List<Track> Function() selectedTracks)
  _buildCategorySlivers({
    required BuildContext context,
    required AppState app,
    required AppStrings strings,
    required Color accent,
    required LibraryCategoryViewPrefs viewPrefs,
    required String query,
    required double width,
    bool isLocalDropHovering = false,
  }) {
    return switch (_activeCategory) {
      LibraryCategory.all => (
        _buildAllOverviewSlivers(context, app, strings, accent, query),
        () => const [],
      ),
      LibraryCategory.playlists => (
        _buildPlaylistsSlivers(context, app, strings, accent, viewPrefs, query),
        () => const [],
      ),
      LibraryCategory.albums => (
        _buildAlbumsSlivers(context, app, strings, accent, viewPrefs, query),
        () => const [],
      ),
      LibraryCategory.artists => (
        _buildArtistsSlivers(context, app, strings, accent, viewPrefs, query),
        () => const [],
      ),
      LibraryCategory.songs => _buildSongsSlivers(
        context: context,
        app: app,
        strings: strings,
        accent: accent,
        viewPrefs: viewPrefs,
        query: query,
        width: width,
      ),
      LibraryCategory.liked => _buildLikedSlivers(
        context: context,
        app: app,
        strings: strings,
        accent: accent,
        viewPrefs: viewPrefs,
        query: query,
        width: width,
      ),
      LibraryCategory.downloads => _buildDownloadsSlivers(
        context: context,
        app: app,
        strings: strings,
        accent: accent,
        viewPrefs: viewPrefs,
        query: query,
        width: width,
      ),
      LibraryCategory.local => _buildLocalSlivers(
        context: context,
        app: app,
        strings: strings,
        accent: accent,
        viewPrefs: viewPrefs,
        query: query,
        width: width,
        isDropHovering: isLocalDropHovering,
      ),
    };
  }

  // ── §13.1. ALL (Hepsi) Overview ───────────────────────────────────────────

  List<Widget> _buildAllOverviewSlivers(
    BuildContext context,
    AppState app,
    AppStrings strings,
    Color accent,
    String query,
  ) {
    final lib = app.library;
    final playlists = ytCollections(app)
        .where(
          (p) =>
              query.isEmpty ||
              matchesFoldedSearch(
                '${p.title} ${p.subtitle} ${strings.localizeSubtitle(p.subtitle)}',
                query,
              ),
        )
        .toList(growable: false);
    final albums = lib.libraryAlbums
        .where(
          (a) =>
              query.isEmpty ||
              matchesFoldedSearch('${a.title} ${a.artistName}', query),
        )
        .toList(growable: false);
    final artists = lib.allLibraryArtists
        .where((a) => query.isEmpty || matchesFoldedSearch(a.name, query))
        .toList(growable: false);
    final localTracks = app.localMusic.tracks
        .where(
          (t) =>
              query.isEmpty ||
              matchesFoldedSearch(
                '${t.title} ${t.artist ?? ''} ${t.album ?? ''} ${t.filePath}',
                query,
              ),
        )
        .take(8)
        .toList(growable: false);

    final sections = <Widget>[];

    // Quick Access (pinned tracks)
    final pinnedTracks = app.settings.pinnedTracks
        .where(
          (t) =>
              query.isEmpty ||
              matchesFoldedSearch('${t.title} ${t.artistLabel}', query),
        )
        .toList(growable: false);
    if (pinnedTracks.isNotEmpty) {
      sections.addAll([
        LibrarySectionHeader(
          title: strings.libSectionQuickAccess,
          showAllLabel: strings.showAllAction,
          onShowAll: () => _selectCategory(LibraryCategory.songs),
        ),
        SizedBox(
          height: 68,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: pinnedTracks.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final t = pinnedTracks[i];
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => unawaited(app.queue.startRadio(t, autoPlay: true)),
                child: Container(
                  width: 240,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      TrackArtwork(
                        url: pickBestThumbnailUrl(
                          t.thumbnails,
                          videoId: t.videoId,
                        ),
                        size: 48,
                        borderRadius: 6,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              strings.localizeArtist(t.artistLabel),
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
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
      ]);
    }

    // Playlists (always includes trailing Import Playlist card when query is empty)
    if (playlists.isNotEmpty || query.isEmpty) {
      sections.addAll([
        LibrarySectionHeader(
          title: strings.libSectionPlaylists,
          showAllLabel: strings.showAllAction,
          onShowAll: () => _selectCategory(LibraryCategory.playlists),
        ),
        LibraryGrid(
          ids: playlists.map((p) => p.playlistId).toList(),
          pinned: lib.isPinnedToSidebar,
          accent: accent,
          onMove: playlists.isEmpty
              ? null
              : (a, b) => app.settings.reorderLibrary(
                  playlists.map((p) => p.playlistId).toList(),
                  a,
                  b,
                ),
          cards: [
            for (final pl in playlists)
              LibraryPlaylistTileCard(
                appState: app,
                playlist: pl,
                strings: strings,
                accentColor: accent,
                onTap: () => widget.onOpenPlaylist(pl),
              ),
          ],
          trailingCard: query.isEmpty
              ? _LibraryImportPlaylistCard(
                  strings: strings,
                  accentColor: accent,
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
        const SizedBox(height: 24),
      ]);
    }

    // Saved Albums
    if (albums.isNotEmpty) {
      sections.addAll([
        LibrarySectionHeader(
          title: strings.libSectionAlbums,
          showAllLabel: strings.showAllAction,
          onShowAll: () => _selectCategory(LibraryCategory.albums),
        ),
        SizedBox(
          height: 238,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: albums.take(12).length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => SizedBox(
              width: 176,
              child: LibraryAlbumCard(
                appState: app,
                album: albums[i],
                strings: strings,
                accentColor: accent,
                onOpen: () => unawaited(_openAlbumDetail(albums[i])),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ]);
    }

    // Followed Artists
    if (artists.isNotEmpty) {
      final aStats = _artistStatsMap();
      sections.addAll([
        LibrarySectionHeader(
          title: strings.libSectionArtists,
          showAllLabel: strings.showAllAction,
          onShowAll: () => _selectCategory(LibraryCategory.artists),
        ),
        SizedBox(
          height: 220,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: artists.take(12).length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final st = aStats[artists[i].name.trim().toLowerCase()];
              return SizedBox(
                width: 164,
                child: LibraryArtistCard(
                  appState: app,
                  artist: artists[i],
                  strings: strings,
                  accentColor: accent,
                  listenedDuration: st != null
                      ? Duration(milliseconds: st.ms)
                      : null,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
      ]);
    }

    // Local Music preview
    if (localTracks.isNotEmpty) {
      sections.addAll([
        LibrarySectionHeader(
          title: strings.libSectionLocal,
          showAllLabel: strings.showAllAction,
          onShowAll: () => _selectCategory(LibraryCategory.local),
        ),
        for (final lt in localTracks.take(5))
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              leading: TrackArtwork(
                url: lt.coverPath != null
                    ? Uri.file(lt.coverPath!).toString()
                    : null,
                size: 40,
                borderRadius: 6,
              ),
              title: Text(
                lt.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              subtitle: Text(
                strings.localizeArtist(
                  lt.artistLabel,
                  fallback: strings.unknownArtist,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
              onTap: () => unawaited(
                app.queue.loadTracks(
                  [lt.toTrack()],
                  origin: QueueOrigin.download,
                  autoPlay: true,
                  sourceLabel: strings.libSectionLocal,
                ),
              ),
            ),
          ),
      ]);
    }

    final history = [
      for (final row in lib.listeningHistory?.rows ?? const <FeedRow>[])
        for (final item in row.items.whereType<FeedTrack>())
          if (query.isEmpty ||
              matchesFoldedSearch(
                '${item.track.title} ${item.track.artistLabel} ${item.track.album?.name ?? ''}',
                query,
              ))
            item,
    ];
    final showHistory = query.isEmpty || history.isNotEmpty;
    if (showHistory) {
      sections.add(
        LibrarySectionHeader(
          title: strings.youtubeListeningHistory,
          showAllLabel: strings.showAllAction,
          onShowAll: null,
        ),
      );
    } else if (sections.isEmpty) {
      sections.add(_EmptyStateCard(message: strings.libEmptyCategory));
    }

    return [
      SliverList(delegate: SliverChildListDelegate(sections)),
      if (showHistory)
        SliverList.builder(
          key: const ValueKey('library_youtube_history'),
          itemCount: history.length + 1,
          itemBuilder: (context, index) {
            if (index < history.length) {
              final item = history[index];
              return TrackTile(
                key: ValueKey('history-${item.track.videoId}-$index'),
                track: item.track,
                strings: strings,
                accentColor: accent,
                isCurrent:
                    app.playback.snapshot.track?.videoId == item.track.videoId,
                isPlaying: app.playback.snapshot.phase == PlaybackPhase.playing,
                onTap: () => app.home.playFromItem(item),
              );
            }
            if (lib.historyFailed) {
              return Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.refresh, size: 16),
                  label: Text(strings.retry),
                  onPressed: () => unawaited(lib.retryHistory()),
                ),
              );
            }
            // The sliver only builds this footer near the end of the viewport.
            // Never drain the entire remote history to satisfy a local search.
            if (lib.hasMoreHistory && !lib.loadingHistory && query.isEmpty) {
              final token = lib.listeningHistory?.continuation;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted &&
                    _activeCategory == LibraryCategory.all &&
                    _effectiveQuery.isEmpty &&
                    !lib.historyFailed &&
                    lib.listeningHistory?.continuation == token) {
                  unawaited(lib.loadMoreHistory());
                }
              });
            }
            if (lib.loadingHistory || (lib.hasMoreHistory && query.isEmpty)) {
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: Text(
                    strings.loading,
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                ),
              );
            }
            if (history.isEmpty) {
              return _EmptyStateCard(message: strings.libEmptyCategory);
            }
            return const SizedBox.shrink();
          },
        ),
    ];
  }
  // ── §13.2. PLAYLISTS ──────────────────────────────────────────────────────

  List<Widget> _buildPlaylistsSlivers(
    BuildContext context,
    AppState app,
    AppStrings strings,
    Color accent,
    LibraryCategoryViewPrefs prefs,
    String query,
  ) {
    final lib = app.library;
    var list = ytCollections(app).where((pl) {
      if (query.isNotEmpty &&
          !matchesFoldedSearch(
            '${pl.title} ${pl.subtitle} ${strings.localizeSubtitle(pl.subtitle)}',
            query,
          )) {
        return false;
      }
      return switch (lib.playlistSubFilter) {
        LibraryPlaylistSubFilter.all => true,
        LibraryPlaylistSubFilter.created => pl.canManage,
        LibraryPlaylistSubFilter.saved => !pl.canManage && !pl.isLikedMusic,
        LibraryPlaylistSubFilter.downloaded => lib.isPlaylistFullyDownloaded(
          pl.playlistId,
          app.downloads.isDownloaded,
        ),
      };
    }).toList();

    switch (prefs.sortMode) {
      case LibrarySortMode.alphaAsc:
        list.sort(
          (a, b) => foldSearchText(a.title).compareTo(foldSearchText(b.title)),
        );
      case LibrarySortMode.alphaDesc:
        list.sort(
          (a, b) => foldSearchText(b.title).compareTo(foldSearchText(a.title)),
        );
      case LibrarySortMode.trackCount:
        int countOf(LibraryPlaylist p) =>
            int.tryParse(
              RegExp(r'\d+').firstMatch(p.subtitle)?.group(0) ?? '',
            ) ??
            0;
        list.sort((a, b) => countOf(b).compareTo(countOf(a)));
      default:
        break;
    }

    if (lib.playlistsLoading && list.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: BeatIndicator(
                color: accent,
                label: strings.loading,
                showTimer: true,
              ),
            ),
          ),
        ),
      ];
    }

    if (list.isEmpty && query.isNotEmpty) {
      return [
        SliverToBoxAdapter(
          child: _EmptyStateCard(message: strings.libraryNoMatchingPlaylists),
        ),
      ];
    }

    final importCard = query.isEmpty
        ? _LibraryImportPlaylistCard(
            strings: strings,
            accentColor: accent,
            onTap: () => unawaited(
              showPlaylistImportDialog(
                context,
                appState: app,
                strings: strings,
                onOpenPlaylist: widget.onOpenPlaylist,
              ),
            ),
          )
        : null;

    if (!prefs.viewMode.isGrid) {
      return [
        SliverList.builder(
          itemCount: list.length + (importCard != null ? 1 : 0),
          itemBuilder: (_, i) {
            if (i == list.length) {
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: importCard!,
              );
            }
            return LibraryPlaylistTileCard(
              appState: app,
              playlist: list[i],
              strings: strings,
              accentColor: accent,
              listView: prefs.viewMode == LibraryViewMode.list,
              onTap: () => widget.onOpenPlaylist(list[i]),
            );
          },
        ),
      ];
    }

    if (prefs.sortMode == LibrarySortMode.custom) {
      return [
        SliverToBoxAdapter(
          child: LibraryGrid(
            ids: list.map((p) => p.playlistId).toList(),
            pinned: lib.isPinnedToSidebar,
            accent: accent,
            onMove: list.isEmpty
                ? null
                : (a, b) => app.settings.reorderLibrary(
                    list.map((p) => p.playlistId).toList(),
                    a,
                    b,
                  ),
            cards: [
              for (final pl in list)
                LibraryPlaylistTileCard(
                  appState: app,
                  playlist: pl,
                  strings: strings,
                  accentColor: accent,
                  cardWidth: prefs.cardWidth,
                  onTap: () => widget.onOpenPlaylist(pl),
                ),
            ],
            trailingCard: importCard,
          ),
        ),
      ];
    }

    return [
      SliverGrid.builder(
        itemCount: list.length + (importCard != null ? 1 : 0),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: prefs.cardWidth + 16,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.78,
        ),
        itemBuilder: (_, i) {
          if (i == list.length) return importCard!;
          return LibraryPlaylistTileCard(
            appState: app,
            playlist: list[i],
            strings: strings,
            accentColor: accent,
            cardWidth: prefs.cardWidth,
            onTap: () => widget.onOpenPlaylist(list[i]),
          );
        },
      ),
    ];
  }

  // ── §13.3. ALBUMS ─────────────────────────────────────────────────────────

  List<Widget> _buildAlbumsSlivers(
    BuildContext context,
    AppState app,
    AppStrings strings,
    Color accent,
    LibraryCategoryViewPrefs prefs,
    String query,
  ) {
    final lib = app.library;
    var list = lib.libraryAlbums.where((al) {
      if (query.isNotEmpty &&
          !matchesFoldedSearch('${al.title} ${al.artistName}', query)) {
        return false;
      }
      return switch (lib.albumSubFilter) {
        LibraryAlbumSubFilter.all => true,
        LibraryAlbumSubFilter.album => al.albumType == LibraryAlbumType.album,
        LibraryAlbumSubFilter.single => al.albumType == LibraryAlbumType.single,
        LibraryAlbumSubFilter.ep => al.albumType == LibraryAlbumType.ep,
        LibraryAlbumSubFilter.downloaded => lib.isPlaylistFullyDownloaded(
          al.browseId,
          app.downloads.isDownloaded,
        ),
      };
    }).toList();

    switch (prefs.sortMode) {
      case LibrarySortMode.oldestAdded:
        list.sort((a, b) => b.addedOrder.compareTo(a.addedOrder));
      case LibrarySortMode.alphaAsc:
        list.sort(
          (a, b) => foldSearchText(a.title).compareTo(foldSearchText(b.title)),
        );
      case LibrarySortMode.alphaDesc:
        list.sort(
          (a, b) => foldSearchText(b.title).compareTo(foldSearchText(a.title)),
        );
      case LibrarySortMode.releaseYear:
        list.sort((a, b) => (b.year ?? 0).compareTo(a.year ?? 0));
      case LibrarySortMode.trackCount:
        list.sort((a, b) => (b.trackCount ?? 0).compareTo(a.trackCount ?? 0));
      default:
        break;
    }

    if (lib.libraryAlbumsLoading && list.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: BeatIndicator(
                color: accent,
                label: strings.loading,
                showTimer: true,
              ),
            ),
          ),
        ),
      ];
    }

    if (list.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _EmptyStateCard(
            message:
                lib.libraryAlbumsError?.userMessage ?? strings.libEmptyCategory,
            onRetry: lib.libraryAlbumsError != null
                ? () => unawaited(lib.refreshLibraryAlbums())
                : null,
            retryLabel: strings.retry,
          ),
        ),
      ];
    }

    return [
      if (prefs.viewMode.isGrid)
        SliverGrid.builder(
          itemCount: list.length,
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: prefs.cardWidth + 16,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.78,
          ),
          itemBuilder: (_, i) => LibraryAlbumCard(
            appState: app,
            album: list[i],
            strings: strings,
            accentColor: accent,
            onOpen: () => unawaited(_openAlbumDetail(list[i])),
          ),
        )
      else
        SliverList.builder(
          itemCount: list.length,
          itemBuilder: (_, i) => LibraryAlbumCard(
            appState: app,
            album: list[i],
            strings: strings,
            accentColor: accent,
            listView: prefs.viewMode == LibraryViewMode.list,
            onOpen: () => unawaited(_openAlbumDetail(list[i])),
          ),
        ),
      if (lib.libraryAlbumsHasMore)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Center(
              child: OutlinedButton(
                onPressed: lib.libraryAlbumsLoadingMore
                    ? null
                    : () => unawaited(lib.loadMoreLibraryAlbums()),
                child: Text(
                  lib.libraryAlbumsLoadingMore
                      ? strings.loadingMore
                      : strings.loadMore,
                ),
              ),
            ),
          ),
        ),
    ];
  }

  // ── §13.4. ARTISTS ────────────────────────────────────────────────────────

  List<Widget> _buildArtistsSlivers(
    BuildContext context,
    AppState app,
    AppStrings strings,
    Color accent,
    LibraryCategoryViewPrefs prefs,
    String query,
  ) {
    final lib = app.library;
    final aStats = _artistStatsMap();

    var list = lib.allLibraryArtists.where((ar) {
      if (query.isNotEmpty && !matchesFoldedSearch(ar.name, query)) {
        return false;
      }
      final st = aStats[ar.name.trim().toLowerCase()];
      return switch (lib.artistSubFilter) {
        LibraryArtistSubFilter.all => true,
        LibraryArtistSubFilter.followed =>
          lib.isSubscribed(ar.browseId) ?? ar.isFollowed,
        LibraryArtistSubFilter.library =>
          (ar.libraryTrackCount ?? 0) > 0 || !ar.isFollowed,
        LibraryArtistSubFilter.mostPlayed => (st?.ms ?? 0) > 0,
      };
    }).toList();

    switch (prefs.sortMode) {
      case LibrarySortMode.alphaAsc:
        list.sort(
          (a, b) => foldSearchText(a.name).compareTo(foldSearchText(b.name)),
        );
      case LibrarySortMode.alphaDesc:
        list.sort(
          (a, b) => foldSearchText(b.name).compareTo(foldSearchText(a.name)),
        );
      case LibrarySortMode.mostPlayed:
        list.sort((a, b) {
          final pa = aStats[a.name.trim().toLowerCase()]?.plays ?? 0;
          final pb = aStats[b.name.trim().toLowerCase()]?.plays ?? 0;
          return pb.compareTo(pa);
        });
      case LibrarySortMode.longestListening:
        list.sort((a, b) {
          final ma = aStats[a.name.trim().toLowerCase()]?.ms ?? 0;
          final mb = aStats[b.name.trim().toLowerCase()]?.ms ?? 0;
          return mb.compareTo(ma);
        });
      case LibrarySortMode.trackCount:
        list.sort(
          (a, b) =>
              (b.libraryTrackCount ?? 0).compareTo(a.libraryTrackCount ?? 0),
        );
      default:
        if (lib.artistSubFilter == LibraryArtistSubFilter.mostPlayed) {
          list.sort((a, b) {
            final ma = aStats[a.name.trim().toLowerCase()]?.ms ?? 0;
            final mb = aStats[b.name.trim().toLowerCase()]?.ms ?? 0;
            return mb.compareTo(ma);
          });
        }
    }

    if (lib.libraryArtistsLoading && list.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: BeatIndicator(
                color: accent,
                label: strings.loading,
                showTimer: true,
              ),
            ),
          ),
        ),
      ];
    }

    if (list.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _EmptyStateCard(
            message:
                lib.libraryArtistsError?.userMessage ??
                strings.libEmptyCategory,
            onRetry: lib.libraryArtistsError != null
                ? () => unawaited(lib.refreshLibraryArtists())
                : null,
            retryLabel: strings.retry,
          ),
        ),
      ];
    }

    return [
      if (prefs.viewMode.isGrid)
        SliverGrid.builder(
          itemCount: list.length,
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: prefs.cardWidth + 16,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.78,
          ),
          itemBuilder: (_, i) {
            final st = aStats[list[i].name.trim().toLowerCase()];
            return LibraryArtistCard(
              appState: app,
              artist: list[i],
              strings: strings,
              accentColor: accent,
              listenedDuration: st != null
                  ? Duration(milliseconds: st.ms)
                  : null,
            );
          },
        )
      else
        SliverList.builder(
          itemCount: list.length,
          itemBuilder: (_, i) {
            final st = aStats[list[i].name.trim().toLowerCase()];
            return LibraryArtistCard(
              appState: app,
              artist: list[i],
              strings: strings,
              accentColor: accent,
              listenedDuration: st != null
                  ? Duration(milliseconds: st.ms)
                  : null,
              listView: prefs.viewMode == LibraryViewMode.list,
            );
          },
        ),
      if (lib.libraryArtistsHasMore)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Center(
              child: OutlinedButton(
                onPressed: lib.libraryArtistsLoadingMore
                    ? null
                    : () => unawaited(lib.loadMoreLibraryArtists()),
                child: Text(
                  lib.libraryArtistsLoadingMore
                      ? strings.loadingMore
                      : strings.loadMore,
                ),
              ),
            ),
          ),
        ),
    ];
  }

  // ── §13.5. SONGS ──────────────────────────────────────────────────────────

  (List<Widget>, List<Track> Function()) _buildSongsSlivers({
    required BuildContext context,
    required AppState app,
    required AppStrings strings,
    required Color accent,
    required LibraryCategoryViewPrefs viewPrefs,
    required String query,
    required double width,
  }) {
    final lib = app.library;
    final tStats = _trackStatsMap();
    // Combine explicit Library Songs with Liked Tracks as graceful fallback
    // when FEmusic_liked_videos returns empty.
    final source = lib.librarySongs.isNotEmpty
        ? lib.librarySongs
        : [
            for (var i = 0; i < lib.likedTracks.length; i++)
              LibrarySong(track: lib.likedTracks[i], addedOrder: i),
          ];

    var list = source
        .where(
          (s) =>
              query.isEmpty ||
              matchesFoldedSearch(
                '${s.track.title} ${s.track.artistLabel} ${s.track.album?.name ?? ''}',
                query,
              ),
        )
        .toList();

    _sortSongs(list, viewPrefs.sortMode, tStats);

    if (lib.librarySongsLoading && list.isEmpty) {
      return (
        [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: BeatIndicator(
                  color: accent,
                  label: strings.loading,
                  showTimer: true,
                ),
              ),
            ),
          ),
        ],
        () => const [],
      );
    }

    if (list.isEmpty) {
      return (
        [
          SliverToBoxAdapter(
            child: _EmptyStateCard(
              message:
                  lib.librarySongsError?.userMessage ??
                  strings.libEmptyCategory,
              onRetry: lib.librarySongsError != null
                  ? () => unawaited(lib.refreshLibrarySongs())
                  : null,
              retryLabel: strings.retry,
            ),
          ),
        ],
        () => const [],
      );
    }

    final tracks = [for (final s in list) s.track];
    final orderedKeys = [for (final t in tracks) t.videoId];
    final showAlbum = width >= 820;
    final showDate = width >= 1060;
    final activeVid = app.playback.snapshot.track?.videoId;
    final isPlaying = app.playback.snapshot.phase == PlaybackPhase.playing;

    return (
      [
        SliverToBoxAdapter(
          child: _SongsTableHeader(
            strings: strings,
            showAlbumColumn: showAlbum,
            showDateColumn: showDate,
          ),
        ),
        SliverList.builder(
          itemCount: list.length,
          itemBuilder: (_, i) {
            final song = list[i];
            return LibrarySongTableRow(
              index: i,
              track: song.track,
              appState: app,
              strings: strings,
              accentColor: accent,
              selection: _selection,
              orderedKeys: orderedKeys,
              compact: false,
              showAlbumColumn: showAlbum,
              showDateColumn: showDate,
              addedDateLabel: song.addedDateLabel,
              isActive: activeVid == song.track.videoId,
              isPlaying: isPlaying,
              onPlay: () => unawaited(
                app.queue.loadTracks(
                  tracks,
                  initialIndex: i,
                  origin: QueueOrigin.home,
                  autoPlay: true,
                  sourceLabel: strings.libCatSongs,
                ),
              ),
              onRemoveFromLibrary: song.removeFeedbackToken != null
                  ? () => unawaited(lib.removeSongFromLibrary(song))
                  : null,
            );
          },
        ),
        if (lib.librarySongsHasMore)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Center(
                child: OutlinedButton(
                  onPressed: lib.librarySongsLoadingMore
                      ? null
                      : () => unawaited(lib.loadMoreLibrarySongs()),
                  child: Text(
                    lib.librarySongsLoadingMore
                        ? strings.loadingMore
                        : strings.loadMore,
                  ),
                ),
              ),
            ),
          ),
      ],
      () => [
        for (final t in tracks)
          if (_selection.isSelected(t.videoId)) t,
      ],
    );
  }

  void _sortSongs(
    List<LibrarySong> list,
    LibrarySortMode mode,
    Map<String, ({int plays, int ms, int lastMs})> tStats,
  ) {
    switch (mode) {
      case LibrarySortMode.oldestAdded:
        list.sort((a, b) => b.addedOrder.compareTo(a.addedOrder));
      case LibrarySortMode.recentlyPlayed:
        list.sort(
          (a, b) => (tStats[b.track.videoId]?.lastMs ?? 0).compareTo(
            tStats[a.track.videoId]?.lastMs ?? 0,
          ),
        );
      case LibrarySortMode.mostPlayed:
        list.sort(
          (a, b) => (tStats[b.track.videoId]?.plays ?? 0).compareTo(
            tStats[a.track.videoId]?.plays ?? 0,
          ),
        );
      case LibrarySortMode.longestListening:
        list.sort(
          (a, b) => (tStats[b.track.videoId]?.ms ?? 0).compareTo(
            tStats[a.track.videoId]?.ms ?? 0,
          ),
        );
      case LibrarySortMode.alphaAsc:
        list.sort(
          (a, b) =>
              foldSearchText(a.track.title)
                  .compareTo(foldSearchText(b.track.title)),
        );
      case LibrarySortMode.alphaDesc:
        list.sort(
          (a, b) =>
              foldSearchText(b.track.title)
                  .compareTo(foldSearchText(a.track.title)),
        );
      case LibrarySortMode.totalDuration:
        list.sort((a, b) => b.track.duration.compareTo(a.track.duration));
      default:
        break;
    }
  }

  // ── §13.6. LIKED (Beğenilenler) ───────────────────────────────────────────

  (List<Widget>, List<Track> Function()) _buildLikedSlivers({
    required BuildContext context,
    required AppState app,
    required AppStrings strings,
    required Color accent,
    required LibraryCategoryViewPrefs viewPrefs,
    required String query,
    required double width,
  }) {
    final lib = app.library;
    final tStats = _trackStatsMap();
    final filtered = [
      for (var i = 0; i < lib.likedTracks.length; i++)
        if (query.isEmpty ||
            matchesFoldedSearch(
              '${lib.likedTracks[i].title} ${lib.likedTracks[i].artistLabel} ${lib.likedTracks[i].album?.name ?? ''}',
              query,
            ))
          LibrarySong(track: lib.likedTracks[i], addedOrder: i),
    ];
    _sortSongs(filtered, viewPrefs.sortMode, tStats);
    final tracks = [for (final s in filtered) s.track];
    final totalDur = tracks.fold<Duration>(
      Duration.zero,
      (acc, t) => acc + t.duration,
    );

    if (lib.hydratingLikes && tracks.isEmpty) {
      return (
        [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: BeatIndicator(
                  color: accent,
                  label: strings.loading,
                  showTimer: true,
                ),
              ),
            ),
          ),
        ],
        () => const [],
      );
    }

    if (tracks.isEmpty) {
      return (
        [
          SliverToBoxAdapter(
            child: _EmptyStateCard(message: strings.libEmptyCategory),
          ),
        ],
        () => const [],
      );
    }

    final orderedKeys = [for (final t in tracks) t.videoId];
    final showAlbum = width >= 820;
    final activeVid = app.playback.snapshot.track?.videoId;
    final isPlaying = app.playback.snapshot.phase == PlaybackPhase.playing;

    return (
      [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  [
                    strings.trackCountLabel(tracks.length),
                    if (totalDur > Duration.zero)
                      strings.formatDurationDetailed(totalDur),
                  ].join(' · '),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: AppColors.bg,
                  ),
                  onPressed: () => unawaited(
                    app.queue.loadTracks(
                      tracks,
                      origin: QueueOrigin.home,
                      autoPlay: true,
                      sourceLabel: strings.likedMusicTitle,
                    ),
                  ),
                  icon: const Icon(SonaIcons.play, size: 14),
                  label: Text(strings.playAll),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    final shuffled = List<Track>.of(tracks)..shuffle();
                    unawaited(
                      app.queue.loadTracks(
                        shuffled,
                        origin: QueueOrigin.home,
                        autoPlay: true,
                        sourceLabel: strings.likedMusicTitle,
                      ),
                    );
                  },
                  icon: const Icon(SonaIcons.shuffle, size: 14),
                  label: Text(strings.shufflePlay),
                ),
                OutlinedButton.icon(
                  onPressed: () => app.downloads.downloadTracks(tracks),
                  icon: const Icon(SonaIcons.download, size: 14),
                  label: Text(strings.downloadAll),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: _SongsTableHeader(
            strings: strings,
            showAlbumColumn: showAlbum,
            showDateColumn: false,
          ),
        ),
        SliverList.builder(
          itemCount: tracks.length,
          itemBuilder: (_, i) => LibrarySongTableRow(
            index: i,
            track: tracks[i],
            appState: app,
            strings: strings,
            accentColor: accent,
            selection: _selection,
            orderedKeys: orderedKeys,
            compact: false,
            showAlbumColumn: showAlbum,
            showDateColumn: false,
            isActive: activeVid == tracks[i].videoId,
            isPlaying: isPlaying,
            onPlay: () => unawaited(
              app.queue.loadTracks(
                tracks,
                initialIndex: i,
                origin: QueueOrigin.home,
                autoPlay: true,
                sourceLabel: strings.likedMusicTitle,
              ),
            ),
            onRemoveFromLibrary: () =>
                unawaited(lib.setTrackRating(tracks[i], TrackRating.none)),
          ),
        ),
      ],
      () => [
        for (final t in tracks)
          if (_selection.isSelected(t.videoId)) t,
      ],
    );
  }

  // ── §13.7. DOWNLOADS (İndirilenler — 100% offline capable) ────────────────

  (List<Widget>, List<Track> Function()) _buildDownloadsSlivers({
    required BuildContext context,
    required AppState app,
    required AppStrings strings,
    required Color accent,
    required LibraryCategoryViewPrefs viewPrefs,
    required String query,
    required double width,
  }) {
    final lib = app.library;
    final sub = lib.downloadsSubFilter;
    final items = app.downloads.items.where((d) {
      if (d.status == DownloadStatus.deleted ||
          d.status == DownloadStatus.canceled) {
        return false;
      }
      if (query.isNotEmpty &&
          !matchesFoldedSearch('${d.title} ${d.artistLabel}', query)) {
        return false;
      }
      return true;
    }).toList();

    if (sub == LibraryDownloadsSubFilter.playlists) {
      final downloadedPlaylists = ytCollections(app)
          .where(
            (pl) =>
                lib.isPlaylistFullyDownloaded(
                  pl.playlistId,
                  app.downloads.isDownloaded,
                ) &&
                (query.isEmpty || matchesFoldedSearch(pl.title, query)),
          )
          .toList(growable: false);
      if (downloadedPlaylists.isEmpty) {
        return (
          [
            SliverToBoxAdapter(
              child: _EmptyStateCard(message: strings.libEmptyCategory),
            ),
          ],
          () => const [],
        );
      }
      return (
        [
          SliverGrid.builder(
            itemCount: downloadedPlaylists.length,
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: viewPrefs.cardWidth + 16,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (_, i) => LibraryPlaylistTileCard(
              appState: app,
              playlist: downloadedPlaylists[i],
              strings: strings,
              accentColor: accent,
              onTap: () => widget.onOpenPlaylist(downloadedPlaylists[i]),
            ),
          ),
        ],
        () => const [],
      );
    }

    if (sub == LibraryDownloadsSubFilter.artists) {
      final byArtist = <String, List<DownloadItem>>{};
      for (final d in items) {
        final name = d.artistLabel.trim().isNotEmpty
            ? d.artistLabel.trim()
            : strings.unknownArtist;
        (byArtist[name] ??= []).add(d);
      }
      final entries = byArtist.entries.toList()
        ..sort((a, b) => b.value.length.compareTo(a.value.length));
      if (entries.isEmpty) {
        return (
          [
            SliverToBoxAdapter(
              child: _EmptyStateCard(message: strings.libEmptyCategory),
            ),
          ],
          () => const [],
        );
      }
      return (
        [
          SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (_, i) {
              final e = entries[i];
              return Material(
                type: MaterialType.transparency,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.card,
                    child: Icon(SonaIcons.artist, size: 18, color: accent),
                  ),
                  title: Text(
                    e.key,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    strings.trackCountLabel(e.value.length),
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                  onTap: () => unawaited(
                    app.queue.loadTracks(
                      [
                        for (final d in e.value)
                          Track(
                            videoId: d.videoId,
                            title: d.title.isNotEmpty ? d.title : d.videoId,
                            artists: [ArtistRef(name: e.key)],
                            duration: Duration(milliseconds: d.durationMs),
                          ),
                      ],
                      origin: QueueOrigin.download,
                      autoPlay: true,
                      sourceLabel: e.key,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
        () => const [],
      );
    }

    if (sub == LibraryDownloadsSubFilter.albums) {
      final dlAlbums = lib.libraryAlbums
          .where(
            (a) =>
                lib.isPlaylistFullyDownloaded(
                  a.browseId,
                  app.downloads.isDownloaded,
                ) &&
                (query.isEmpty ||
                    matchesFoldedSearch('${a.title} ${a.artistName}', query)),
          )
          .toList(growable: false);
      if (dlAlbums.isEmpty) {
        return (
          [
            SliverToBoxAdapter(
              child: _EmptyStateCard(message: strings.libEmptyCategory),
            ),
          ],
          () => const [],
        );
      }
      return (
        [
          SliverGrid.builder(
            itemCount: dlAlbums.length,
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: viewPrefs.cardWidth + 16,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (_, i) => LibraryAlbumCard(
              appState: app,
              album: dlAlbums[i],
              strings: strings,
              accentColor: accent,
              onOpen: () => unawaited(_openAlbumDetail(dlAlbums[i])),
            ),
          ),
        ],
        () => const [],
      );
    }

    if (items.isEmpty) {
      return (
        [
          SliverToBoxAdapter(
            child: _EmptyStateCard(message: strings.downloadsEmptyTitle),
          ),
        ],
        () => const [],
      );
    }

    final tracks = [
      for (final d in items)
        Track(
          videoId: d.videoId,
          title: d.title.isNotEmpty ? d.title : d.videoId,
          artists: d.artistLabel.isNotEmpty
              ? [ArtistRef(name: d.artistLabel)]
              : const [],
          duration: Duration(milliseconds: d.durationMs),
        ),
    ];
    final orderedKeys = [for (final t in tracks) t.videoId];
    final activeVid = app.playback.snapshot.track?.videoId;
    final isPlaying = app.playback.snapshot.phase == PlaybackPhase.playing;

    return (
      [
        SliverList.builder(
          itemCount: tracks.length,
          itemBuilder: (_, i) => LibrarySongTableRow(
            index: i,
            track: tracks[i],
            appState: app,
            strings: strings,
            accentColor: accent,
            selection: _selection,
            orderedKeys: orderedKeys,
            compact: false,
            showAlbumColumn: width >= 820,
            showDateColumn: false,
            isActive: activeVid == tracks[i].videoId,
            isPlaying: isPlaying,
            onPlay: () => unawaited(
              app.queue.loadTracks(
                tracks,
                initialIndex: i,
                origin: QueueOrigin.download,
                autoPlay: true,
                sourceLabel: strings.navDownloads,
              ),
            ),
          ),
        ),
      ],
      () => [
        for (final t in tracks)
          if (_selection.isSelected(t.videoId)) t,
      ],
    );
  }

  // ── §13.8. LOCAL MUSIC (Yerel) ────────────────────────────────────────────

  (List<Widget>, List<Track> Function()) _buildLocalSlivers({
    required BuildContext context,
    required AppState app,
    required AppStrings strings,
    required Color accent,
    required LibraryCategoryViewPrefs viewPrefs,
    required String query,
    required double width,
    bool isDropHovering = false,
  }) {
    final lm = app.localMusic;
    final lib = app.library;
    final folders = lm.folders;
    var filtered = lm.tracks.where((t) {
      if (query.isEmpty) return true;
      return matchesFoldedSearch(
        '${t.title} ${t.artist ?? ''} ${t.album ?? ''} ${t.filePath}',
        query,
      );
    }).toList();

    switch (viewPrefs.sortMode) {
      case LibrarySortMode.oldestAdded:
        filtered.sort((a, b) => a.addedAtMs.compareTo(b.addedAtMs));
      case LibrarySortMode.alphaAsc:
        filtered.sort(
          (a, b) => foldSearchText(a.title).compareTo(foldSearchText(b.title)),
        );
      case LibrarySortMode.alphaDesc:
        filtered.sort(
          (a, b) => foldSearchText(b.title).compareTo(foldSearchText(a.title)),
        );
      case LibrarySortMode.totalDuration:
        filtered.sort((a, b) => b.durationMs.compareTo(a.durationMs));
      default:
        filtered.sort((a, b) => b.addedAtMs.compareTo(a.addedAtMs));
    }

    final headerSliver = SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  key: const Key('library_local_add_folder_btn'),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: AppColors.bg,
                  ),
                  onPressed: () => unawaited(
                    _promptAddLocalFolder(context, strings, accent),
                  ),
                  icon: const Icon(SonaIcons.folderPlus, size: 15),
                  label: Text(strings.libLocalAddFolder),
                ),
                if (lm.hasSources)
                  OutlinedButton.icon(
                    key: const Key('library_local_rescan_btn'),
                    onPressed: lm.scanning
                        ? null
                        : () => unawaited(lm.rescan()),
                    icon: const Icon(SonaIcons.refresh, size: 15),
                    label: Text(
                      lm.scanning
                          ? strings.libLocalScanning
                          : strings.libLocalRescan,
                    ),
                  ),
              ],
            ),
            if (folders.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final f in folders)
                    InputChip(
                      backgroundColor: AppColors.card,
                      avatar: const Icon(
                        SonaIcons.folder,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                      label: Text(
                        f,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      onDeleted: () => unawaited(lm.removeFolder(f)),
                    ),
                ],
              ),
            ],
            if (lm.hasSources) ...[
              const SizedBox(height: 6),
              Text(
                strings.libLocalRemoveSafeNote,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (!lm.hasSources && filtered.isEmpty) {
      return (
        [
          headerSliver,
          SliverToBoxAdapter(
            child: AnimatedContainer(
              key: const Key('library_local_drop_card'),
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: isDropHovering
                    ? accent.withValues(alpha: 0.08)
                    : AppColors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDropHovering
                      ? accent.withValues(alpha: 0.75)
                      : AppColors.border,
                  width: isDropHovering ? 1.5 : 1,
                ),
              ),
              child: Column(
                children: [
                  Icon(SonaIcons.hardDrive, size: 36, color: accent),
                  const SizedBox(height: 10),
                  Text(
                    strings.libLocalNoFoldersTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.libLocalNoFoldersBody,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    strings.libLocalDropHint,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        () => const [],
      );
    }

    if (filtered.isEmpty) {
      return (
        [
          headerSliver,
          SliverToBoxAdapter(
            child: _EmptyStateCard(message: strings.libEmptyCategory),
          ),
        ],
        () => const [],
      );
    }

    // Grouped by Album (shared provenance & multi-artist album resolver)
    if (lib.localGrouping == LibraryLocalGrouping.albums) {
      final albumGroups = lm.groupTracksByAlbum(
        filtered,
        untitledAlbumLabel: strings.itemAlbum,
      );
      return (
        [
          headerSliver,
          SliverList.builder(
            itemCount: albumGroups.length,
            itemBuilder: (_, i) {
              final g = albumGroups[i];
              final subtitleParts = <String>[
                if (g.artistName.isNotEmpty)
                  strings.localizeArtist(g.artistName),
                strings.trackCountLabel(g.tracks.length),
              ];
              return Material(
                type: MaterialType.transparency,
                child: ListTile(
                  leading: TrackArtwork(
                    url: g.coverPath != null
                        ? Uri.file(g.coverPath!).toString()
                        : null,
                    size: 46,
                    borderRadius: 6,
                  ),
                  title: Text(
                    g.albumName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    subtitleParts.join(' · '),
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                  trailing: IconButton(
                    icon: Icon(SonaIcons.play, size: 16, color: accent),
                    onPressed: () => unawaited(
                      app.queue.loadTracks(
                        [for (final lt in g.tracks) lt.toTrack()],
                        origin: QueueOrigin.download,
                        autoPlay: true,
                        sourceLabel: g.albumName,
                      ),
                    ),
                  ),
                  onTap: () => unawaited(
                    app.queue.loadTracks(
                      [for (final lt in g.tracks) lt.toTrack()],
                      origin: QueueOrigin.download,
                      autoPlay: true,
                      sourceLabel: g.albumName,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
        () => const [],
      );
    }

    // Grouped by Artist
    if (lib.localGrouping == LibraryLocalGrouping.artists) {
      final groups = <String, List<LocalMusicTrack>>{};
      for (final t in filtered) {
        final key = strings.localizeArtist(t.artistLabel);
        (groups[key] ??= []).add(t);
      }
      final entries = groups.entries.toList()
        ..sort(
          (a, b) => foldSearchText(a.key).compareTo(foldSearchText(b.key)),
        );

      return (
        [
          headerSliver,
          SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (_, i) {
              final g = entries[i];
              final firstCover = g.value
                  .map((t) => t.coverPath)
                  .firstWhere(
                    (c) => c != null && c.isNotEmpty,
                    orElse: () => null,
                  );
              return Material(
                type: MaterialType.transparency,
                child: ListTile(
                  leading: TrackArtwork(
                    url: firstCover != null
                        ? Uri.file(firstCover).toString()
                        : null,
                    size: 46,
                    borderRadius: 23,
                  ),
                  title: Text(
                    g.key,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    strings.trackCountLabel(g.value.length),
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                  trailing: IconButton(
                    icon: Icon(SonaIcons.play, size: 16, color: accent),
                    onPressed: () => unawaited(
                      app.queue.loadTracks(
                        [for (final lt in g.value) lt.toTrack()],
                        origin: QueueOrigin.download,
                        autoPlay: true,
                        sourceLabel: g.key,
                      ),
                    ),
                  ),
                  onTap: () => unawaited(
                    app.queue.loadTracks(
                      [for (final lt in g.value) lt.toTrack()],
                      origin: QueueOrigin.download,
                      autoPlay: true,
                      sourceLabel: g.key,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
        () => const [],
      );
    }

    final tracks = [for (final lt in filtered) lt.toTrack()];
    final orderedKeys = [for (final t in tracks) t.videoId];
    final activeVid = app.playback.snapshot.track?.videoId;
    final isPlaying = app.playback.snapshot.phase == PlaybackPhase.playing;

    return (
      [
        headerSliver,
        SliverToBoxAdapter(
          child: _SongsTableHeader(
            strings: strings,
            showAlbumColumn: width >= 820,
            showDateColumn: false,
          ),
        ),
        SliverList.builder(
          itemCount: filtered.length,
          itemBuilder: (_, i) {
            final lt = filtered[i];
            return LibrarySongTableRow(
              index: i,
              track: tracks[i],
              appState: app,
              strings: strings,
              accentColor: accent,
              selection: _selection,
              orderedKeys: orderedKeys,
              compact: false,
              showAlbumColumn: width >= 820,
              showDateColumn: false,
              localFilePath: lt.filePath,
              isActive: activeVid == lt.videoId,
              isPlaying: isPlaying,
              onPlay: () => unawaited(
                app.queue.loadTracks(
                  tracks,
                  initialIndex: i,
                  origin: QueueOrigin.download,
                  autoPlay: true,
                  sourceLabel: strings.libSectionLocal,
                ),
              ),
              onRemoveFromLibrary: () =>
                  unawaited(lm.removeTrackFromLibraryOnly(lt.videoId)),
            );
          },
        ),
      ],
      () => [
        for (final t in tracks)
          if (_selection.isSelected(t.videoId)) t,
      ],
    );
  }
}

final class _SongsTableHeader extends StatelessWidget {
  const _SongsTableHeader({
    required this.strings,
    required this.showAlbumColumn,
    required this.showDateColumn,
  });

  final AppStrings strings;
  final bool showAlbumColumn;
  final bool showDateColumn;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: AppColors.textMuted,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 30, child: Text('#', style: style)),
          const SizedBox(width: 52),
          Expanded(flex: 4, child: Text(strings.libColTitle, style: style)),
          if (showAlbumColumn) ...[
            const SizedBox(width: 10),
            Expanded(flex: 3, child: Text(strings.libColArtist, style: style)),
            const SizedBox(width: 10),
            Expanded(flex: 3, child: Text(strings.libColAlbum, style: style)),
          ],
          if (showDateColumn) ...[
            const SizedBox(width: 10),
            SizedBox(
              width: 86,
              child: Text(strings.libColDateAdded, style: style),
            ),
          ],
          const SizedBox(width: 10),
          SizedBox(
            width: 52,
            child: Text(
              strings.libColDuration,
              textAlign: TextAlign.right,
              style: style,
            ),
          ),
          const SizedBox(width: 32),
        ],
      ),
    );
  }
}

final class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard({required this.message, this.onRetry, this.retryLabel});

  final String message;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted),
          ),
          if (onRetry != null && retryLabel != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: Text(retryLabel!)),
          ],
        ],
      ),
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

class _LibraryImportPlaylistCardState
    extends State<_LibraryImportPlaylistCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth.clamp(120.0, 220.0)
            : 184.0;
        final artSize = (cardWidth - 20).clamp(96.0, 200.0);
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            key: const Key('library_import_playlist_card'),
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: cardWidth,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _hovered
                    ? AppColors.card
                    : Colors.white.withValues(alpha: 0.02),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _hovered
                      ? widget.accentColor.withValues(alpha: 0.45)
                      : Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: artSize,
                    height: artSize,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.07),
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        SonaIcons.addToPlaylist,
                        size: 36,
                        color: _hovered
                            ? widget.accentColor
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    widget.strings.importPlaylistCardTitle,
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
                    widget.strings.importPlaylistCardSubtitle,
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
