/// Library animated sliding category bar (`§12`), category customization dialog
/// (`§17`), library-scoped search (`§16`), sub-filters, sort & view/slider
/// controls (`§14`–`§15`).
///
/// Ownership: `lib/ui/widgets/library/`. Imports `lib/state/` and `lib/ui/` only.
library;

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';

String libraryCategoryLabel(AppStrings s, LibraryCategory c) => switch (c) {
  LibraryCategory.all => s.libCatAll,
  LibraryCategory.playlists => s.libCatPlaylists,
  LibraryCategory.albums => s.libCatAlbums,
  LibraryCategory.artists => s.libCatArtists,
  LibraryCategory.songs => s.libCatSongs,
  LibraryCategory.liked => s.libCatLiked,
  LibraryCategory.downloads => s.libCatDownloads,
  LibraryCategory.local => s.libCatLocal,
};

IconData libraryCategoryIcon(LibraryCategory c) => switch (c) {
  LibraryCategory.all => SonaIcons.gridFour,
  LibraryCategory.playlists => SonaIcons.playlist,
  LibraryCategory.albums => SonaIcons.album,
  LibraryCategory.artists => SonaIcons.artist,
  LibraryCategory.songs => SonaIcons.musicNote,
  LibraryCategory.liked => SonaIcons.heartActive,
  LibraryCategory.downloads => SonaIcons.downloads,
  LibraryCategory.local => SonaIcons.hardDrive,
};

String librarySortLabel(AppStrings s, LibrarySortMode m) => switch (m) {
  LibrarySortMode.custom => s.libSortCustom,
  LibrarySortMode.recentlyAdded => s.libSortRecentAdded,
  LibrarySortMode.oldestAdded => s.libSortOldestAdded,
  LibrarySortMode.recentlyPlayed => s.libSortRecentPlayed,
  LibrarySortMode.mostPlayed => s.libSortMostPlayed,
  LibrarySortMode.longestListening => s.libSortLongestListening,
  LibrarySortMode.alphaAsc => s.libSortAlphaAsc,
  LibrarySortMode.alphaDesc => s.libSortAlphaDesc,
  LibrarySortMode.releaseYear => s.libSortReleaseYear,
  LibrarySortMode.trackCount => s.libSortTrackCount,
  LibrarySortMode.totalDuration => s.libSortTotalDuration,
};

List<LibrarySortMode> supportedSortsForCategory(LibraryCategory c) =>
    switch (c) {
      LibraryCategory.playlists => const [
        LibrarySortMode.custom,
        LibrarySortMode.recentlyAdded,
        LibrarySortMode.alphaAsc,
        LibrarySortMode.alphaDesc,
        LibrarySortMode.trackCount,
      ],
      LibraryCategory.albums => const [
        LibrarySortMode.custom,
        LibrarySortMode.recentlyAdded,
        LibrarySortMode.oldestAdded,
        LibrarySortMode.releaseYear,
        LibrarySortMode.alphaAsc,
        LibrarySortMode.alphaDesc,
        LibrarySortMode.trackCount,
      ],
      LibraryCategory.artists => const [
        LibrarySortMode.custom,
        LibrarySortMode.alphaAsc,
        LibrarySortMode.alphaDesc,
        LibrarySortMode.mostPlayed,
        LibrarySortMode.longestListening,
        LibrarySortMode.trackCount,
      ],
      LibraryCategory.songs || LibraryCategory.liked => const [
        LibrarySortMode.recentlyAdded,
        LibrarySortMode.oldestAdded,
        LibrarySortMode.recentlyPlayed,
        LibrarySortMode.mostPlayed,
        LibrarySortMode.longestListening,
        LibrarySortMode.alphaAsc,
        LibrarySortMode.alphaDesc,
        LibrarySortMode.totalDuration,
      ],
      LibraryCategory.downloads || LibraryCategory.local => const [
        LibrarySortMode.recentlyAdded,
        LibrarySortMode.oldestAdded,
        LibrarySortMode.alphaAsc,
        LibrarySortMode.alphaDesc,
        LibrarySortMode.totalDuration,
      ],
      LibraryCategory.all => const [LibrarySortMode.custom],
    };

// ── §12. Animated Sliding Category Bar ──────────────────────────────────────

final class LibraryCategoryBar extends StatefulWidget {
  const LibraryCategoryBar({
    super.key,
    required this.categories,
    required this.selected,
    required this.strings,
    required this.accentColor,
    required this.onSelected,
    required this.onOpenCustomize,
  });

  final List<LibraryCategory> categories;
  final LibraryCategory selected;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<LibraryCategory> onSelected;
  final VoidCallback onOpenCustomize;

  @override
  State<LibraryCategoryBar> createState() => _LibraryCategoryBarState();
}

class _LibraryCategoryBarState extends State<LibraryCategoryBar> {
  final ScrollController _scrollCtrl = ScrollController();
  final GlobalKey _stackKey = GlobalKey();
  final Map<LibraryCategory, GlobalKey> _tabKeys = {};
  double? _pillLeft;
  double? _pillWidth;
  bool _canScrollLeft = false;
  bool _canScrollRight = false;
  bool _hasOverflow = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_syncScrollButtons);
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant LibraryCategoryBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected ||
        oldWidget.categories.length != widget.categories.length) {
      _scheduleMeasure();
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_syncScrollButtons);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _syncScrollButtons() {
    if (!_scrollCtrl.hasClients || !mounted) return;
    final maxExtent = _scrollCtrl.position.maxScrollExtent;
    final overflow = maxExtent > 2;
    final left = _scrollCtrl.offset > 2;
    final right = _scrollCtrl.offset < maxExtent - 2;
    if (left != _canScrollLeft ||
        right != _canScrollRight ||
        overflow != _hasOverflow) {
      setState(() {
        _hasOverflow = overflow;
        _canScrollLeft = left;
        _canScrollRight = right;
      });
    }
  }

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncScrollButtons();
      final stackBox =
          _stackKey.currentContext?.findRenderObject() as RenderBox?;
      final tabKey = _tabKeys[widget.selected];
      final tabBox = tabKey?.currentContext?.findRenderObject() as RenderBox?;
      if (stackBox == null || tabBox == null || !tabBox.hasSize) return;
      final local = tabBox.localToGlobal(Offset.zero, ancestor: stackBox);
      if ((_pillLeft != local.dx) || (_pillWidth != tabBox.size.width)) {
        setState(() {
          _pillLeft = local.dx;
          _pillWidth = tabBox.size.width;
        });
      }
      if (tabKey?.currentContext != null) {
        Scrollable.ensureVisible(
          tabKey!.currentContext!,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  void _stepCategory(int delta) {
    final idx = widget.categories.indexOf(widget.selected);
    if (idx < 0) return;
    final next = (idx + delta).clamp(0, widget.categories.length - 1);
    if (next != idx) {
      widget.onSelected(widget.categories[next]);
    }
  }

  void _scrollStrip(double delta) {
    if (!_scrollCtrl.hasClients) return;
    final target = (_scrollCtrl.offset + delta).clamp(
      0.0,
      _scrollCtrl.position.maxScrollExtent,
    );
    _scrollCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final strings = widget.strings;

    return Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            _stepCategory(1);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            _stepCategory(-1);
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: Row(
        children: [
          if (_hasOverflow)
            IconButton(
              icon: const Icon(SonaIcons.back, size: 15),
              padding: EdgeInsets.zero,
              style: const ButtonStyle(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              constraints: const BoxConstraints(minWidth: 28, minHeight: 34),
              onPressed: _canScrollLeft ? () => _scrollStrip(-180) : null,
            ),
          Expanded(
            child: Listener(
              onPointerSignal: (event) {
                if (event is PointerScrollEvent && _scrollCtrl.hasClients) {
                  final delta = event.scrollDelta.dx.abs() > 0.1
                      ? event.scrollDelta.dx
                      : event.scrollDelta.dy;
                  final target = (_scrollCtrl.offset + delta).clamp(
                    0.0,
                    _scrollCtrl.position.maxScrollExtent,
                  );
                  _scrollCtrl.jumpTo(target);
                }
              },
              child: Container(
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF13141A),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
                child: SingleChildScrollView(
                  controller: _scrollCtrl,
                  scrollDirection: Axis.horizontal,
                  child: Stack(
                    key: _stackKey,
                    children: [
                      if (_pillLeft != null && _pillWidth != null)
                        AnimatedPositioned(
                          key: const Key('library_category_sliding_pill'),
                          duration: reducedMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 225),
                          curve: Curves.easeOutCubic,
                          left: _pillLeft!,
                          top: 0,
                          bottom: 0,
                          width: _pillWidth!,
                          child: Container(
                            decoration: BoxDecoration(
                              color: widget.accentColor.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: widget.accentColor.withValues(
                                  alpha: 0.42,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final cat in widget.categories)
                            () {
                              final tabKey = _tabKeys.putIfAbsent(
                                cat,
                                () => GlobalKey(),
                              );
                              final isActive = cat == widget.selected;
                              return InkWell(
                                key: Key('library_cat_${cat.name}'),
                                borderRadius: BorderRadius.circular(9),
                                onTap: () => widget.onSelected(cat),
                                child: Container(
                                  key: tabKey,
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                  ),
                                  alignment: Alignment.center,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        libraryCategoryIcon(cat),
                                        size: 15,
                                        color: isActive
                                            ? widget.accentColor
                                            : AppColors.textMuted,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        libraryCategoryLabel(strings, cat),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isActive
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: isActive
                                              ? AppColors.textPrimary
                                              : AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }(),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_hasOverflow)
            IconButton(
              icon: const Icon(SonaIcons.forward, size: 15),
              padding: EdgeInsets.zero,
              style: const ButtonStyle(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              constraints: const BoxConstraints(minWidth: 28, minHeight: 34),
              onPressed: _canScrollRight ? () => _scrollStrip(180) : null,
            ),
          const SizedBox(width: 8),
          Tooltip(
            message: strings.libCustomizeTitle,
            child: InkWell(
              key: const Key('library_customize_categories_btn'),
              borderRadius: BorderRadius.circular(11),
              onTap: widget.onOpenCustomize,
              child: Container(
                width: 40,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF13141A),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
                child: const Icon(
                  SonaIcons.settings,
                  size: 16,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── §14–§16. Search, Sub-filters, Sort, View Modes & Card Size Slider ───────

final class LibraryToolbar extends StatelessWidget {
  const LibraryToolbar({
    super.key,
    required this.category,
    required this.searchController,
    required this.strings,
    required this.accentColor,
    required this.viewPrefs,
    required this.subFilterWidget,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onSortChanged,
    required this.onViewModeChanged,
  });

  final LibraryCategory category;
  final TextEditingController searchController;
  final AppStrings strings;
  final Color accentColor;
  final LibraryCategoryViewPrefs viewPrefs;
  final Widget? subFilterWidget;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<LibrarySortMode> onSortChanged;
  final ValueChanged<LibraryViewMode> onViewModeChanged;

  @override
  Widget build(BuildContext context) {
    final sorts = supportedSortsForCategory(category);
    final showViewControls = category != LibraryCategory.all;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 3. Library-only search field
        SizedBox(
          height: 38,
          child: TextField(
            key: const Key('library_search_field'),
            controller: searchController,
            onChanged: onSearchChanged,
            style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 9,
              ),
              prefixIcon: const Icon(
                SonaIcons.search,
                size: 15,
                color: AppColors.textMuted,
              ),
              suffixIcon: searchController.text.isNotEmpty
                  ? IconButton(
                      key: const Key('library_search_clear'),
                      icon: const Icon(SonaIcons.close, size: 15),
                      onPressed: onClearSearch,
                    )
                  : null,
              hintText: strings.libSearchHint,
              hintStyle: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textMuted,
              ),
              filled: true,
              fillColor: const Color(0xFF13141A),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide(
                  color: accentColor.withValues(alpha: 0.55),
                ),
              ),
            ),
          ),
        ),

        // 4. Category sub-filters
        if (subFilterWidget != null) ...[
          const SizedBox(height: 12),
          subFilterWidget!,
        ],

        // 5. Sort & View options + Card size slider
        if (showViewControls) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Sort selector
              PopupMenuButton<LibrarySortMode>(
                key: const Key('library_sort_menu'),
                color: AppColors.panel,
                onSelected: onSortChanged,
                itemBuilder: (_) => [
                  for (final m in sorts)
                    PopupMenuItem<LibrarySortMode>(
                      value: m,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 18,
                            child: m == viewPrefs.sortMode
                                ? Icon(
                                    SonaIcons.check,
                                    size: 14,
                                    color: accentColor,
                                  )
                                : null,
                          ),
                          Text(librarySortLabel(strings, m)),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  decoration: BoxDecoration(
                    color: const Color(0xFF13141A),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        SonaIcons.sortAscending,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        librarySortLabel(strings, viewPrefs.sortMode),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        SonaIcons.collapseDown,
                        size: 13,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),

              // View mode toggle (Large cards / List)
              Container(
                height: 32,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: const Color(0xFF13141A),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ViewIconBtn(
                      key: const Key('library_view_largeCards'),
                      icon: SonaIcons.gridFour,
                      tooltip: strings.libViewLargeCards,
                      selected:
                          viewPrefs.viewMode == LibraryViewMode.largeCards,
                      accent: accentColor,
                      onTap: () =>
                          onViewModeChanged(LibraryViewMode.largeCards),
                    ),
                    _ViewIconBtn(
                      key: const Key('library_view_list'),
                      icon: SonaIcons.listBullets,
                      tooltip: strings.libViewList,
                      selected: viewPrefs.viewMode == LibraryViewMode.list,
                      accent: accentColor,
                      onTap: () => onViewModeChanged(LibraryViewMode.list),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

final class _ViewIconBtn extends StatelessWidget {
  const _ViewIconBtn({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.20)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Icon(
            icon,
            size: 14,
            color: selected ? accent : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

/// Reusable Library sub-filter pill chip.
final class LibrarySubFilterPill extends StatelessWidget {
  const LibrarySubFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : AppColors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? accent.withValues(alpha: 0.50)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.textPrimary : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

// ── §17. Library Category Customization Dialog ──────────────────────────────

Future<void> showLibraryCustomizeDialog({
  required BuildContext context,
  required AppState appState,
  required AppStrings strings,
  required Color accentColor,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _LibraryCustomizeDialog(
      appState: appState,
      strings: strings,
      accentColor: accentColor,
    ),
  );
}

final class _LibraryCustomizeDialog extends StatefulWidget {
  const _LibraryCustomizeDialog({
    required this.appState,
    required this.strings,
    required this.accentColor,
  });

  final AppState appState;
  final AppStrings strings;
  final Color accentColor;

  @override
  State<_LibraryCustomizeDialog> createState() =>
      _LibraryCustomizeDialogState();
}

class _LibraryCustomizeDialogState extends State<_LibraryCustomizeDialog> {
  late List<LibraryCategory> _order;
  late Set<LibraryCategory> _hidden;
  late LibraryCategory _defaultCategory;
  late bool _rememberLast;

  @override
  void initState() {
    super.initState();
    final layout = widget.appState.settings.libraryLayout;
    _order = List<LibraryCategory>.of(layout.normalizedOrder);
    _hidden = Set<LibraryCategory>.of(layout.hiddenCategories);
    _defaultCategory = layout.defaultCategory;
    _rememberLast = layout.rememberLastCategory;
  }

  void _save() {
    unawaited(
      widget.appState.settings.updateLibraryLayout(
        (cur) => cur.copyWith(
          categoryOrder: _order,
          hiddenCategories: _hidden,
          defaultCategory: _defaultCategory,
          rememberLastCategory: _rememberLast,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final visible = _order.where((c) => !_hidden.contains(c)).toList();

    return Dialog(
      key: const Key('library_customize_dialog'),
      backgroundColor: AppColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.borderHover),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.libCustomizeTitle,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          strings.libCustomizeHiddenHint,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(SonaIcons.close, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Remember last opened + Default category
              SwitchListTile.adaptive(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeThumbColor: widget.accentColor,
                title: Text(
                  strings.libCustomizeRememberLast,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                value: _rememberLast,
                onChanged: (v) {
                  setState(() => _rememberLast = v);
                  _save();
                },
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.libCustomizeDefaultCategory,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  DropdownButton<LibraryCategory>(
                    value: visible.contains(_defaultCategory)
                        ? _defaultCategory
                        : visible.first,
                    dropdownColor: AppColors.panel,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final c in visible)
                        DropdownMenuItem(
                          value: c,
                          child: Text(
                            libraryCategoryLabel(strings, c),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _defaultCategory = v);
                      _save();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 8),
              Expanded(
                child: ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  itemCount: _order.length,
                  onReorderItem: (oldIdx, newIdx) {
                    setState(() {
                      final item = _order.removeAt(oldIdx);
                      _order.insert(newIdx, item);
                    });
                    _save();
                  },
                  itemBuilder: (_, idx) {
                    final cat = _order[idx];
                    final isVisible = !_hidden.contains(cat);
                    final canHide = visible.length > 1 || !isVisible;
                    return Container(
                      key: ValueKey('customize_cat_${cat.name}'),
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          ReorderableDragStartListener(
                            index: idx,
                            child: const MouseRegion(
                              cursor: SystemMouseCursors.grab,
                              child: Icon(
                                SonaIcons.dragHandle,
                                size: 16,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            libraryCategoryIcon(cat),
                            size: 16,
                            color: isVisible
                                ? widget.accentColor
                                : AppColors.textMuted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              libraryCategoryLabel(strings, cat),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: isVisible
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            value: isVisible,
                            activeThumbColor: widget.accentColor,
                            onChanged: canHide
                                ? (show) {
                                    setState(() {
                                      if (show) {
                                        _hidden.remove(cat);
                                      } else {
                                        _hidden.add(cat);
                                      }
                                    });
                                    _save();
                                  }
                                : null,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  TextButton(
                    key: const Key('library_customize_reset_btn'),
                    onPressed: () {
                      setState(() {
                        _order = List<LibraryCategory>.of(
                          LibraryCategory.values,
                        );
                        _hidden.clear();
                        _defaultCategory = LibraryCategory.all;
                        _rememberLast = true;
                      });
                      unawaited(widget.appState.settings.resetLibraryLayout());
                    },
                    child: Text(
                      strings.libCustomizeReset,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: widget.accentColor,
                      foregroundColor: AppColors.bg,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(strings.done),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
