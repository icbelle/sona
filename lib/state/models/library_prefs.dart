/// Persistent per-account Library category layout, view mode, card size,
/// sorting, custom ordering, pinned albums/artists, and watched local folders
/// (`§12`–`§18`, `§20`).
///
/// Ownership: `lib/state/models/`. Pure Dart / Foundation-only value types.
library;

import 'package:flutter/foundation.dart';

enum LibraryCategory {
  all,
  playlists,
  albums,
  artists,
  songs,
  liked,
  downloads,
  local;

  static LibraryCategory fromStorage(Object? raw) {
    final name = raw?.toString().trim() ?? '';
    for (final cat in LibraryCategory.values) {
      if (cat.name == name) return cat;
    }
    return LibraryCategory.all;
  }
}

enum LibraryViewMode {
  largeCards,
  list;

  bool get isGrid => this == largeCards;

  double get defaultCardWidth => 216.0;

  static LibraryViewMode fromStorage(
    Object? raw, {
    LibraryViewMode fallback = LibraryViewMode.largeCards,
  }) {
    final name = raw?.toString().trim() ?? '';
    return switch (name) {
      'largeCards' ||
      'mediumCards' ||
      'smallCards' => LibraryViewMode.largeCards,
      'list' || 'compactList' => LibraryViewMode.list,
      _ => fallback,
    };
  }
}

enum LibrarySortMode {
  custom,
  recentlyAdded,
  oldestAdded,
  recentlyPlayed,
  mostPlayed,
  longestListening,
  alphaAsc,
  alphaDesc,
  releaseYear,
  trackCount,
  totalDuration;

  static LibrarySortMode fromStorage(
    Object? raw, {
    LibrarySortMode fallback = LibrarySortMode.custom,
  }) {
    final name = raw?.toString().trim() ?? '';
    for (final mode in LibrarySortMode.values) {
      if (mode.name == name) return mode;
    }
    return fallback;
  }
}

enum LibraryPlaylistSubFilter { all, created, saved, downloaded }

enum LibraryAlbumSubFilter { all, album, single, ep, downloaded }

enum LibraryArtistSubFilter { all, followed, library, mostPlayed }

enum LibraryDownloadsSubFilter { all, songs, albums, playlists, artists }

enum LibraryLocalGrouping { songs, artists, albums }

@immutable
final class LibraryCategoryViewPrefs {
  const LibraryCategoryViewPrefs({
    required this.viewMode,
    required this.cardWidth,
    required this.sortMode,
    this.customOrder = const [],
  });

  static LibraryCategoryViewPrefs defaultsFor(LibraryCategory category) {
    return switch (category) {
      LibraryCategory.songs ||
      LibraryCategory.liked => const LibraryCategoryViewPrefs(
        viewMode: LibraryViewMode.list,
        cardWidth: 216.0,
        sortMode: LibrarySortMode.recentlyAdded,
      ),
      LibraryCategory.local => const LibraryCategoryViewPrefs(
        viewMode: LibraryViewMode.list,
        cardWidth: 216.0,
        sortMode: LibrarySortMode.recentlyAdded,
      ),
      LibraryCategory.albums => const LibraryCategoryViewPrefs(
        viewMode: LibraryViewMode.largeCards,
        cardWidth: 216.0,
        sortMode: LibrarySortMode.recentlyAdded,
      ),
      LibraryCategory.artists => const LibraryCategoryViewPrefs(
        viewMode: LibraryViewMode.largeCards,
        cardWidth: 216.0,
        sortMode: LibrarySortMode.alphaAsc,
      ),
      LibraryCategory.playlists => const LibraryCategoryViewPrefs(
        viewMode: LibraryViewMode.largeCards,
        cardWidth: 216.0,
        sortMode: LibrarySortMode.custom,
      ),
      LibraryCategory.downloads ||
      LibraryCategory.all => const LibraryCategoryViewPrefs(
        viewMode: LibraryViewMode.largeCards,
        cardWidth: 216.0,
        sortMode: LibrarySortMode.recentlyAdded,
      ),
    };
  }

  final LibraryViewMode viewMode;
  final double cardWidth;
  final LibrarySortMode sortMode;
  final List<String> customOrder;

  LibraryCategoryViewPrefs copyWith({
    LibraryViewMode? viewMode,
    double? cardWidth,
    LibrarySortMode? sortMode,
    List<String>? customOrder,
  }) {
    return LibraryCategoryViewPrefs(
      viewMode: viewMode ?? this.viewMode,
      cardWidth: (cardWidth ?? this.cardWidth).clamp(120.0, 260.0),
      sortMode: sortMode ?? this.sortMode,
      customOrder: customOrder != null
          ? List<String>.unmodifiable(customOrder)
          : this.customOrder,
    );
  }

  Map<String, dynamic> toJson() => {
    'viewMode': viewMode.name,
    'cardWidth': cardWidth,
    'sortMode': sortMode.name,
    if (customOrder.isNotEmpty) 'customOrder': customOrder,
  };

  factory LibraryCategoryViewPrefs.fromJson(
    Map<String, dynamic> json,
    LibraryCategory category,
  ) {
    final def = defaultsFor(category);
    final rawOrder = json['customOrder'];
    final order = rawOrder is List
        ? rawOrder
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
        : const <String>[];
    return LibraryCategoryViewPrefs(
      viewMode: LibraryViewMode.fromStorage(
        json['viewMode'],
        fallback: def.viewMode,
      ),
      cardWidth: def.cardWidth,
      sortMode: LibrarySortMode.fromStorage(
        json['sortMode'],
        fallback: def.sortMode,
      ),
      customOrder: List<String>.unmodifiable(order),
    );
  }
}

@immutable
final class LibraryLayoutPreferences {
  const LibraryLayoutPreferences({
    this.categoryOrder = LibraryCategory.values,
    this.hiddenCategories = const {},
    this.defaultCategory = LibraryCategory.all,
    this.rememberLastCategory = true,
    this.lastOpenedCategory,
    this.perCategory = const {},
    this.pinnedAlbumIds = const [],
    this.pinnedArtistIds = const [],
    this.localMusicFolders = const [],
    this.localMusicFiles = const [],
  });

  static const LibraryLayoutPreferences defaults = LibraryLayoutPreferences();

  final List<LibraryCategory> categoryOrder;
  final Set<LibraryCategory> hiddenCategories;
  final LibraryCategory defaultCategory;
  final bool rememberLastCategory;
  final LibraryCategory? lastOpenedCategory;
  final Map<LibraryCategory, LibraryCategoryViewPrefs> perCategory;
  final List<String> pinnedAlbumIds;
  final List<String> pinnedArtistIds;
  final List<String> localMusicFolders;
  final List<String> localMusicFiles;

  /// Ordered list of ALL categories (repairing any missing enum values).
  List<LibraryCategory> get normalizedOrder {
    final out = <LibraryCategory>[];
    final seen = <LibraryCategory>{};
    for (final c in categoryOrder) {
      if (seen.add(c)) out.add(c);
    }
    for (final c in LibraryCategory.values) {
      if (seen.add(c)) out.add(c);
    }
    return List<LibraryCategory>.unmodifiable(out);
  }

  /// Visible categories in user order (always guarantees at least 1 visible).
  List<LibraryCategory> get visibleCategories {
    final visible = normalizedOrder
        .where((c) => !hiddenCategories.contains(c))
        .toList(growable: false);
    if (visible.isNotEmpty) return visible;
    return const [LibraryCategory.all];
  }

  LibraryCategory get initialCategory {
    final visible = visibleCategories;
    if (rememberLastCategory &&
        lastOpenedCategory != null &&
        visible.contains(lastOpenedCategory)) {
      return lastOpenedCategory!;
    }
    if (visible.contains(defaultCategory)) {
      return defaultCategory;
    }
    return visible.first;
  }

  LibraryCategoryViewPrefs prefsFor(LibraryCategory category) =>
      perCategory[category] ?? LibraryCategoryViewPrefs.defaultsFor(category);

  bool isAlbumPinned(String browseId) =>
      pinnedAlbumIds.contains(browseId.trim());

  bool isArtistPinned(String browseIdOrName) =>
      pinnedArtistIds.contains(browseIdOrName.trim().toLowerCase());

  LibraryLayoutPreferences copyWith({
    List<LibraryCategory>? categoryOrder,
    Set<LibraryCategory>? hiddenCategories,
    LibraryCategory? defaultCategory,
    bool? rememberLastCategory,
    LibraryCategory? lastOpenedCategory,
    bool clearLastOpenedCategory = false,
    Map<LibraryCategory, LibraryCategoryViewPrefs>? perCategory,
    List<String>? pinnedAlbumIds,
    List<String>? pinnedArtistIds,
    List<String>? localMusicFolders,
    List<String>? localMusicFiles,
  }) {
    return LibraryLayoutPreferences(
      categoryOrder: categoryOrder != null
          ? List<LibraryCategory>.unmodifiable(categoryOrder)
          : this.categoryOrder,
      hiddenCategories: hiddenCategories != null
          ? Set<LibraryCategory>.unmodifiable(hiddenCategories)
          : this.hiddenCategories,
      defaultCategory: defaultCategory ?? this.defaultCategory,
      rememberLastCategory: rememberLastCategory ?? this.rememberLastCategory,
      lastOpenedCategory: clearLastOpenedCategory
          ? null
          : (lastOpenedCategory ?? this.lastOpenedCategory),
      perCategory: perCategory != null
          ? Map<LibraryCategory, LibraryCategoryViewPrefs>.unmodifiable(
              perCategory,
            )
          : this.perCategory,
      pinnedAlbumIds: pinnedAlbumIds != null
          ? List<String>.unmodifiable(pinnedAlbumIds)
          : this.pinnedAlbumIds,
      pinnedArtistIds: pinnedArtistIds != null
          ? List<String>.unmodifiable(pinnedArtistIds)
          : this.pinnedArtistIds,
      localMusicFolders: localMusicFolders != null
          ? List<String>.unmodifiable(localMusicFolders)
          : this.localMusicFolders,
      localMusicFiles: localMusicFiles != null
          ? List<String>.unmodifiable(localMusicFiles)
          : this.localMusicFiles,
    );
  }

  Map<String, dynamic> toJson() => {
    'categoryOrder': [for (final c in normalizedOrder) c.name],
    'hiddenCategories': [for (final c in hiddenCategories) c.name],
    'defaultCategory': defaultCategory.name,
    'rememberLastCategory': rememberLastCategory,
    if (lastOpenedCategory != null)
      'lastOpenedCategory': lastOpenedCategory!.name,
    'perCategory': {
      for (final e in perCategory.entries) e.key.name: e.value.toJson(),
    },
    'pinnedAlbumIds': pinnedAlbumIds,
    'pinnedArtistIds': pinnedArtistIds,
    'localMusicFolders': localMusicFolders,
    if (localMusicFiles.isNotEmpty) 'localMusicFiles': localMusicFiles,
  };

  factory LibraryLayoutPreferences.fromJson(Object? raw) {
    if (raw is! Map) return defaults;
    final map = Map<String, dynamic>.from(raw);
    final rawOrder = map['categoryOrder'];
    final order = rawOrder is List
        ? rawOrder.map(LibraryCategory.fromStorage).toList(growable: false)
        : LibraryCategory.values;
    final rawHidden = map['hiddenCategories'];
    final hidden = rawHidden is List
        ? rawHidden.map(LibraryCategory.fromStorage).toSet()
        : const <LibraryCategory>{};
    final perCat = <LibraryCategory, LibraryCategoryViewPrefs>{};
    final rawPer = map['perCategory'];
    if (rawPer is Map) {
      for (final entry in rawPer.entries) {
        final cat = LibraryCategory.fromStorage(entry.key);
        if (entry.value is Map) {
          perCat[cat] = LibraryCategoryViewPrefs.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
            cat,
          );
        }
      }
    }
    List<String> stringList(Object? v) => v is List
        ? v
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList(growable: false)
        : const <String>[];
    final lastRaw = map['lastOpenedCategory'];
    return LibraryLayoutPreferences(
      categoryOrder: order,
      hiddenCategories: hidden,
      defaultCategory: LibraryCategory.fromStorage(map['defaultCategory']),
      rememberLastCategory: map['rememberLastCategory'] is bool
          ? map['rememberLastCategory'] as bool
          : true,
      lastOpenedCategory: lastRaw != null
          ? LibraryCategory.fromStorage(lastRaw)
          : null,
      perCategory: Map.unmodifiable(perCat),
      pinnedAlbumIds: stringList(map['pinnedAlbumIds']),
      pinnedArtistIds: stringList(map['pinnedArtistIds']),
      localMusicFolders: stringList(map['localMusicFolders']),
      localMusicFiles: stringList(map['localMusicFiles']),
    );
  }
}
