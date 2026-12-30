/// Stable shelf identity, discovered YouTube Music shelf catalog, and
/// persistent Home screen layout preferences (including mood filter chips).
///
/// Ownership: `lib/state/models/`. Pure Dart / Foundation-only value types.
library;

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';

/// Resolves language-independent canonical keys for Home shelves so user layout
/// preferences survive app locale changes and YouTube Music title localization.
abstract final class HomeShelfKey {
  /// Stable key for Sona's Quick Access 3x3 top section.
  static const String quickAccess = 'builtin:quick_access';

  // Smart local shelves fed by listening history, analytics, and pins.
  static const String localHighlights = 'local:highlights';
  static const String localRecentCollections = 'local:recent_collections';
  static const String localWeeklyArtists = 'local:weekly_artists';
  static const String localHeavyRotation = 'local:heavy_rotation';
  static const String localNewFromArtists = 'local:new_from_artists';
  static const String localTimeOfDay = 'local:time_of_day';
  static const String localShortcuts = 'local:shortcuts';

  /// Default ordered list of Sona's smart local shelves.
  static const List<String> allLocalShelfKeys = <String>[
    localHighlights,
    localRecentCollections,
    localWeeklyArtists,
    localHeavyRotation,
    localNewFromArtists,
    localTimeOfDay,
    localShortcuts,
  ];

  static bool isLocalShelfKey(String key) => key.startsWith('local:');

  static bool isBuiltInOrLocalKey(String key) =>
      key == quickAccess || isLocalShelfKey(key);

  static const Map<String, String> _exactAliasToCanonical = {
    // Quick Access
    'quick access': quickAccess,
    'hızlı erişim': quickAccess,
    'acceso rápido': quickAccess,
    'schnellzugriff': quickAccess,
    'acesso rápido': quickAccess,
    'accès rapide': quickAccess,
    'быстрый доступ': quickAccess,

    // Listen again
    'listen again': 'shelf:listen_again',
    'tekrar dinle': 'shelf:listen_again',
    'yeniden dinleyin': 'shelf:listen_again',
    'volver a escuchar': 'shelf:listen_again',
    'nochmal anhören': 'shelf:listen_again',
    'noch einmal anhören': 'shelf:listen_again',
    'ouvir novamente': 'shelf:listen_again',
    'écouter à nouveau': 'shelf:listen_again',
    'послушать снова': 'shelf:listen_again',

    // Quick picks
    'quick picks': 'shelf:quick_picks',
    'hızlı seçimler': 'shelf:quick_picks',
    'selecciones rápidas': 'shelf:quick_picks',
    'schnellauswahl': 'shelf:quick_picks',
    'escolhas rápidas': 'shelf:quick_picks',
    'sélections rapides': 'shelf:quick_picks',
    'быстрая подборка': 'shelf:quick_picks',

    // Forgotten favorites
    'forgotten favorites': 'shelf:forgotten_favorites',
    'unutulan favoriler': 'shelf:forgotten_favorites',
    'favoritos olvidados': 'shelf:forgotten_favorites',
    'vergessene favoriten': 'shelf:forgotten_favorites',
    'favoritos esquecidos': 'shelf:forgotten_favorites',
    'favoris oubliés': 'shelf:forgotten_favorites',
    'забытые хиты': 'shelf:forgotten_favorites',

    // Mixed for you / Curated for you
    'mixed for you': 'shelf:mixed_for_you',
    'senin için miksler': 'shelf:mixed_for_you',
    'sizin için derlenenler': 'shelf:mixed_for_you',
    'mixes para ti': 'shelf:mixed_for_you',
    'für dich gemixt': 'shelf:mixed_for_you',
    'mixagens para você': 'shelf:mixed_for_you',
    'mix pour vous': 'shelf:mixed_for_you',
    'миксы для вас': 'shelf:mixed_for_you',

    // Song mixes
    'song mixes': 'shelf:song_mixes',
    'şarkı miksleri': 'shelf:song_mixes',
    'mixes de canciones': 'shelf:song_mixes',
    'song-mixe': 'shelf:song_mixes',
    'mixes de músicas': 'shelf:song_mixes',
    'mix de titres': 'shelf:song_mixes',
    'миксы треков': 'shelf:song_mixes',

    // Discover mixes / Daily discovery
    'discover mixes': 'shelf:discover_mixes',
    'keşif miksleri': 'shelf:discover_mixes',
    'daily discovery': 'shelf:daily_discovery',
    'günlük keşif': 'shelf:daily_discovery',

    // Recommended albums / playlists / music videos / radios / shows
    'recommended albums': 'shelf:recommended_albums',
    'önerilen albümler': 'shelf:recommended_albums',
    'sizin için önerilen albümler': 'shelf:recommended_albums',
    'álbumes recomendados': 'shelf:recommended_albums',
    'empfohlene alben': 'shelf:recommended_albums',
    'álbuns recomendados': 'shelf:recommended_albums',
    'albums recommandés': 'shelf:recommended_albums',
    'рекомендуемые альбомы': 'shelf:recommended_albums',

    'recommended playlists': 'shelf:recommended_playlists',
    'önerilen çalma listeleri': 'shelf:recommended_playlists',
    'playlists recomendadas': 'shelf:recommended_playlists',
    'empfohlene playlists': 'shelf:recommended_playlists',
    'playlists recommandées': 'shelf:recommended_playlists',
    'рекомендуемые плейлисты': 'shelf:recommended_playlists',

    'featured playlists for you': 'shelf:featured_playlists',
    'sizin için öne çıkan oynatma listeleri': 'shelf:featured_playlists',

    'recommended music videos': 'shelf:recommended_music_videos',
    'önerilen müzik videoları': 'shelf:recommended_music_videos',
    'sizin için önerilen müzik videoları': 'shelf:recommended_music_videos',
    'recommended videos': 'shelf:recommended_music_videos',
    'music videos for you': 'shelf:music_videos_for_you',
    'senin için müzik videoları': 'shelf:music_videos_for_you',
    'recommended radios': 'shelf:recommended_radios',
    'önerilen radyolar': 'shelf:recommended_radios',
    'recommended artists': 'shelf:recommended_artists',
    'önerilen sanatçılar': 'shelf:recommended_artists',
    'artistas recomendados': 'shelf:recommended_artists',
    'empfohlene künstler': 'shelf:recommended_artists',
    'artistes recommandés': 'shelf:recommended_artists',
    'рекомендуемые исполнители': 'shelf:recommended_artists',
    'recommended shows': 'shelf:recommended_shows',
    'shows for you': 'shelf:recommended_shows',
    'sizin için önerilen programlar': 'shelf:recommended_shows',

    // New releases & Charts
    'new releases': 'shelf:new_releases',
    'yeni çıkanlar': 'shelf:new_releases',
    'novedades': 'shelf:new_releases',
    'neuerscheinungen': 'shelf:new_releases',
    'lançamentos': 'shelf:new_releases',
    'nouveautés': 'shelf:new_releases',
    'новинки': 'shelf:new_releases',
    'new release albums': 'shelf:new_release_albums',
    'new music videos': 'shelf:new_music_videos',

    'charts': 'shelf:charts',
    'listeler': 'shelf:charts',
    'éxitos': 'shelf:charts',
    'paradas': 'shelf:charts',
    'classements': 'shelf:charts',
    'чарты': 'shelf:charts',

    // Community / Recaps / Moods / Relaxing / Long / Misc
    'community playlists': 'shelf:community_playlists',
    'topluluk çalma listeleri': 'shelf:community_playlists',
    'from the community': 'shelf:from_the_community',
    'topluluktan': 'shelf:from_the_community',
    'recaps': 'shelf:recaps',
    'özetler': 'shelf:recaps',
    'from your library': 'shelf:from_your_library',
    'kitaplığından': 'shelf:from_your_library',
    'moods and genres': 'shelf:moods_and_genres',
    'moods & genres': 'shelf:moods_and_genres',
    'ruh halleri ve türler': 'shelf:moods_and_genres',
    'trending': 'shelf:trending',
    'trendler': 'shelf:trending',
    'trending songs': 'shelf:trending_songs',
    'trend şarkılar': 'shelf:trending_songs',
    'trending songs for you': 'shelf:trending_songs_for_you',
    'sizin için seçilen trend şarkılar': 'shelf:trending_songs_for_you',
    'live performances': 'shelf:live_performances',
    'canlı performanslar': 'shelf:live_performances',
    'covers and remixes': 'shelf:covers_and_remixes',
    'covers & remixes': 'shelf:covers_and_remixes',
    'cover ve remiksler': 'shelf:covers_and_remixes',
    "cover'lar ve remiksler": 'shelf:covers_and_remixes',
    'cover’lar ve remiksler': 'shelf:covers_and_remixes',
    'soothing tunes': 'shelf:soothing_tunes',
    'dingin melodiler': 'shelf:soothing_tunes',
    'relaxing songs': 'shelf:relaxing_songs',
    'dinlendirici şarkılar': 'shelf:relaxing_songs',
    'favorites': 'shelf:favorites',
    'your favorites': 'shelf:favorites',
    'favorilerin': 'shelf:favorites',
    'keep listening': 'shelf:keep_listening',
    'dinlemeye devam et': 'shelf:keep_listening',
    'jump back in': 'shelf:jump_back_in',
    'kaldığın yerden devam et': 'shelf:jump_back_in',
    'replay': 'shelf:replay',
    'tekrar çal': 'shelf:replay',
    'long listening': 'shelf:long_listening',
    'uzun dinlemeler': 'shelf:long_listening',
    'uzun parçalar': 'shelf:long_listening',
    'albums for you': 'shelf:albums_for_you',
    'artists for you': 'shelf:artists_for_you',
    'playlists for you': 'shelf:playlists_for_you',
    'podcasts': 'shelf:podcasts',
    'podcast’ler': 'shelf:podcasts',
    'episodes for later': 'shelf:episodes_for_later',
    'today’s biggest hits': 'shelf:todays_biggest_hits',
    "today's biggest hits": 'shelf:todays_biggest_hits',
  };

  static final List<(String prefix, RegExp pattern)> _dynamicPatterns = [
    ('similar_to', RegExp(r'^similar to (.+)$', caseSensitive: false)),
    (
      'because_listened',
      RegExp(r'^because you listened to (.+)$', caseSensitive: false),
    ),
    ('more_from', RegExp(r'^more from (.+)$', caseSensitive: false)),
    ('more_like', RegExp(r'^more like (.+)$', caseSensitive: false)),
    ('start_radio', RegExp(r'^start radio from (.+)$', caseSensitive: false)),
    ('trending_in', RegExp(r'^trending in (.+)$', caseSensitive: false)),
    ('top_songs_in', RegExp(r'^top songs in (.+)$', caseSensitive: false)),
    ('inspired_by', RegExp(r'^inspired by (.+)$', caseSensitive: false)),
    (
      'playlists_featuring',
      RegExp(r'^playlists featuring (.+)$', caseSensitive: false),
    ),
    ('genre_mixes', RegExp(r'^(.+?)\s+mixes$', caseSensitive: false)),
  ];

  static String _normalizeToken(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Computes a canonical, language-independent key for a shelf title.
  static String canonicalKeyForTitle(String rawTitle) {
    final normalized = _normalizeToken(rawTitle);
    if (normalized.isEmpty) return 'custom:untitled';

    final exact = _exactAliasToCanonical[normalized];
    if (exact != null) return exact;

    for (final (prefix, regex) in _dynamicPatterns) {
      final match = regex.firstMatch(rawTitle.trim());
      if (match != null) {
        final target = _normalizeToken(match.group(1) ?? '');
        if (target.isNotEmpty) {
          return 'pattern:$prefix:$target';
        }
      }
    }

    return 'custom:$normalized';
  }

  /// Computes a unique, deterministic list of keys for [rows] in feed order.
  static List<String> keysForFeedRows(List<FeedRow> rows) {
    final seen = <String, int>{};
    return [
      for (final row in rows)
        () {
          final base = canonicalKeyForTitle(row.title);
          final count = (seen[base] ?? 0) + 1;
          seen[base] = count;
          return count == 1 ? base : '$base#$count';
        }(),
    ];
  }
}

/// Locally remembered metadata for a YouTube Music Home shelf discovered in a
/// user's feed so it stays configurable in "Edit Home" even on days when
/// YouTube Music omits it from the live response.
@immutable
final class DiscoveredHomeShelf {
  const DiscoveredHomeShelf({
    required this.key,
    required this.rawTitle,
    this.previewThumbs = const <String>[],
    this.isArtistShelf = false,
    this.lastSeenMs = 0,
  });

  static const int maxPreviewThumbs = 4;

  final String key;
  final String rawTitle;
  final List<String> previewThumbs;
  final bool isArtistShelf;
  final int lastSeenMs;

  static String? bestItemThumbUrl(FeedItem item) {
    final List<Thumbnail> thumbs = switch (item) {
      FeedTrack(:final track) => track.thumbnails,
      FeedAlbum(:final thumbnails) => thumbnails,
      FeedArtist(:final thumbnails) => thumbnails,
      FeedPlaylist(:final thumbnails) => thumbnails,
    };
    if (thumbs.isNotEmpty) {
      final sorted = List<Thumbnail>.of(thumbs)
        ..sort((a, b) => b.width.compareTo(a.width));
      final url = sorted.first.url.trim();
      if (url.isNotEmpty) return url;
    }
    if (item case FeedTrack(:final track) when track.videoId.isNotEmpty) {
      return 'https://i.ytimg.com/vi/${track.videoId}/mqdefault.jpg';
    }
    return null;
  }

  static List<String> extractPreviewThumbs(Iterable<FeedItem> items) {
    final urls = <String>[];
    final seen = <String>{};
    for (final item in items) {
      if (urls.length >= maxPreviewThumbs) break;
      final url = bestItemThumbUrl(item);
      if (url != null && url.isNotEmpty && seen.add(url)) {
        urls.add(url);
      }
    }
    return List<String>.unmodifiable(urls);
  }

  static bool detectIsArtistShelf(List<FeedItem> items) =>
      items.isNotEmpty && items.every((item) => item is FeedArtist);

  Map<String, dynamic> toJson() => <String, dynamic>{
    'k': key,
    't': rawTitle,
    if (previewThumbs.isNotEmpty) 'p': previewThumbs,
    if (isArtistShelf) 'a': true,
    if (lastSeenMs > 0) 's': lastSeenMs,
  };

  static DiscoveredHomeShelf? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final key = raw['k']?.toString().trim() ?? '';
    final title = raw['t']?.toString().trim() ?? '';
    if (key.isEmpty || title.isEmpty) return null;
    final thumbs = <String>[];
    if (raw['p'] case final List rawThumbs) {
      for (final entry in rawThumbs) {
        if (thumbs.length >= maxPreviewThumbs) break;
        final url = entry?.toString().trim() ?? '';
        if (url.isNotEmpty) thumbs.add(url);
      }
    }
    final isArtist = raw['a'] == true;
    final lastSeen = raw['s'] is num ? (raw['s'] as num).toInt() : 0;
    return DiscoveredHomeShelf(
      key: key,
      rawTitle: title,
      previewThumbs: List<String>.unmodifiable(thumbs),
      isArtistShelf: isArtist,
      lastSeenMs: lastSeen,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DiscoveredHomeShelf &&
        other.key == key &&
        other.rawTitle == rawTitle &&
        listEquals(other.previewThumbs, previewThumbs) &&
        other.isArtistShelf == isArtistShelf &&
        other.lastSeenMs == lastSeenMs;
  }

  @override
  int get hashCode => Object.hash(
    key,
    rawTitle,
    Object.hashAll(previewThumbs),
    isArtistShelf,
    lastSeenMs,
  );
}

/// Persisted per-profile Home screen shelf ordering, visibility, mood filter
/// preference, and discovered YouTube Music shelf catalog.
///
/// Hidden shelves remain inside [order] so toggling a shelf off and back on
/// restores it to its exact previous slot.
@immutable
final class HomeLayoutPreferences {
  const HomeLayoutPreferences({
    this.showMoodFilters = false,
    this.order = const <String>[],
    this.hidden = const <String>{},
    this.discoveredShelves = const <String, DiscoveredHomeShelf>{},
  });

  static const HomeLayoutPreferences defaults = HomeLayoutPreferences();

  /// Whether the mood/genre filter chips bar is shown at the top of Home.
  /// Strictly `false` by default.
  final bool showMoodFilters;

  /// Canonical shelf keys in preferred display order (including hidden shelves).
  final List<String> order;

  /// Canonical shelf keys currently hidden on Home.
  final Set<String> hidden;

  /// Remembered YouTube Music shelves discovered in past or current sessions.
  final Map<String, DiscoveredHomeShelf> discoveredShelves;

  bool get isDefault => !showMoodFilters && order.isEmpty && hidden.isEmpty;

  bool isHidden(String key) => hidden.contains(key);

  /// Orders [items] according to [order], preserving original relative order
  /// for any shelves not yet present in [order].
  List<T> applyOrder<T>(List<T> items, String Function(T item) keyOf) {
    if (order.isEmpty || items.length <= 1) return List<T>.of(items);
    final rank = <String, int>{
      for (var i = 0; i < order.length; i++) order[i]: i,
    };
    final indexed = items.indexed.toList(growable: false);
    indexed.sort((a, b) {
      final ra = rank[keyOf(a.$2)] ?? (order.length + a.$1);
      final rb = rank[keyOf(b.$2)] ?? (order.length + b.$1);
      return ra.compareTo(rb);
    });
    return [for (final entry in indexed) entry.$2];
  }

  HomeLayoutPreferences withMoodFilters(bool enabled) {
    if (enabled == showMoodFilters) return this;
    return HomeLayoutPreferences(
      showMoodFilters: enabled,
      order: order,
      hidden: hidden,
      discoveredShelves: discoveredShelves,
    );
  }

  /// Toggles visibility of [key] while freezing its current position in [order].
  HomeLayoutPreferences withVisibility(
    String key, {
    required bool visible,
    required List<String> displayedOrder,
  }) {
    final mergedOrder = _mergeOrderWithDisplayed(displayedOrder);
    final nextHidden = Set<String>.of(hidden);
    if (visible) {
      nextHidden.remove(key);
    } else {
      nextHidden.add(key);
    }
    return HomeLayoutPreferences(
      showMoodFilters: showMoodFilters,
      order: List<String>.unmodifiable(mergedOrder),
      hidden: Set<String>.unmodifiable(nextHidden),
      discoveredShelves: discoveredShelves,
    );
  }

  /// Reorders [displayedOrder] by moving the item at [from] to [to] (0-based
  /// index after removing from [from]), preserving hidden and off-feed keys.
  HomeLayoutPreferences withReorder(
    List<String> displayedOrder,
    int from,
    int to,
  ) {
    if (from < 0 ||
        from >= displayedOrder.length ||
        to < 0 ||
        to >= displayedOrder.length ||
        from == to) {
      return this;
    }
    final nextDisplayed = List<String>.of(displayedOrder);
    final moved = nextDisplayed.removeAt(from);
    nextDisplayed.insert(to, moved);

    final merged = _mergeOrderWithDisplayed(displayedOrder);
    final displayedSet = displayedOrder.toSet();
    var cursor = 0;
    final updatedOrder = <String>[
      for (final key in merged)
        if (displayedSet.contains(key)) nextDisplayed[cursor++] else key,
    ];

    return HomeLayoutPreferences(
      showMoodFilters: showMoodFilters,
      order: List<String>.unmodifiable(updatedOrder),
      hidden: Set<String>.unmodifiable(hidden),
      discoveredShelves: discoveredShelves,
    );
  }

  /// Records newly observed YouTube Music feed rows into [discoveredShelves]
  /// without ever deleting previously remembered shelves.
  HomeLayoutPreferences mergeDiscoveredYouTubeShelves(
    List<FeedRow> rows, {
    int? seenAtMs,
  }) {
    if (rows.isEmpty) return this;
    final rowKeys = HomeShelfKey.keysForFeedRows(rows);
    final timestamp = seenAtMs ?? DateTime.now().millisecondsSinceEpoch;
    final nextDiscovered = Map<String, DiscoveredHomeShelf>.of(
      discoveredShelves,
    );
    var changed = false;

    for (var i = 0; i < rows.length; i++) {
      final key = rowKeys[i];
      if (HomeShelfKey.isBuiltInOrLocalKey(key)) continue;
      final row = rows[i];
      final rawTitle = row.title.trim();
      if (rawTitle.isEmpty) continue;
      final thumbs = DiscoveredHomeShelf.extractPreviewThumbs(row.items);
      final isArtist = DiscoveredHomeShelf.detectIsArtistShelf(row.items);
      final prev = nextDiscovered[key];
      final effectiveThumbs = thumbs.isNotEmpty
          ? thumbs
          : (prev?.previewThumbs ?? const <String>[]);
      final updated = DiscoveredHomeShelf(
        key: key,
        rawTitle: rawTitle,
        previewThumbs: effectiveThumbs,
        isArtistShelf: isArtist,
        lastSeenMs: timestamp,
      );
      if (prev == null ||
          prev.rawTitle != updated.rawTitle ||
          !listEquals(prev.previewThumbs, updated.previewThumbs) ||
          prev.isArtistShelf != updated.isArtistShelf) {
        nextDiscovered[key] = updated;
        changed = true;
      }
    }

    if (!changed) return this;
    return HomeLayoutPreferences(
      showMoodFilters: showMoodFilters,
      order: order,
      hidden: hidden,
      discoveredShelves: Map<String, DiscoveredHomeShelf>.unmodifiable(
        nextDiscovered,
      ),
    );
  }

  /// Resets mood filter toggle, custom shelf order, and hidden shelves while
  /// keeping the remembered [discoveredShelves] catalog intact.
  HomeLayoutPreferences resetToDefault() {
    if (isDefault) return this;
    return HomeLayoutPreferences(
      showMoodFilters: false,
      order: const <String>[],
      hidden: const <String>{},
      discoveredShelves: discoveredShelves,
    );
  }

  List<String> _mergeOrderWithDisplayed(List<String> displayedOrder) {
    final merged = <String>[];
    final seen = <String>{};
    for (final key in order) {
      if (key.trim().isNotEmpty && seen.add(key)) {
        merged.add(key);
      }
    }
    for (final key in displayedOrder) {
      if (key.trim().isNotEmpty && seen.add(key)) {
        merged.add(key);
      }
    }
    return merged;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'showMoodFilters': showMoodFilters,
    'order': order,
    'hidden': hidden.toList(growable: false)..sort(),
    if (discoveredShelves.isNotEmpty)
      'discovered': [
        for (final shelf in discoveredShelves.values) shelf.toJson(),
      ],
  };

  factory HomeLayoutPreferences.fromJson(Object? raw) {
    if (raw is! Map) return defaults;
    final showMood = raw['showMoodFilters'] == true;
    final rawOrder = raw['order'];
    final rawHidden = raw['hidden'];
    final parsedOrder = <String>[];
    final seenOrder = <String>{};
    if (rawOrder is List) {
      for (final item in rawOrder) {
        final key = item?.toString().trim() ?? '';
        if (key.isNotEmpty && seenOrder.add(key)) {
          parsedOrder.add(key);
        }
      }
    }
    final parsedHidden = <String>{};
    if (rawHidden is List) {
      for (final item in rawHidden) {
        final key = item?.toString().trim() ?? '';
        if (key.isNotEmpty) {
          parsedHidden.add(key);
        }
      }
    }
    final parsedDiscovered = <String, DiscoveredHomeShelf>{};
    if (raw['discovered'] case final List rawDiscovered) {
      for (final entry in rawDiscovered) {
        final shelf = DiscoveredHomeShelf.fromJson(entry);
        if (shelf != null) {
          parsedDiscovered[shelf.key] = shelf;
        }
      }
    }
    if (!showMood &&
        parsedOrder.isEmpty &&
        parsedHidden.isEmpty &&
        parsedDiscovered.isEmpty) {
      return defaults;
    }
    return HomeLayoutPreferences(
      showMoodFilters: showMood,
      order: List<String>.unmodifiable(parsedOrder),
      hidden: Set<String>.unmodifiable(parsedHidden),
      discoveredShelves: Map<String, DiscoveredHomeShelf>.unmodifiable(
        parsedDiscovered,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HomeLayoutPreferences &&
        other.showMoodFilters == showMoodFilters &&
        listEquals(other.order, order) &&
        setEquals(other.hidden, hidden) &&
        mapEquals(other.discoveredShelves, discoveredShelves);
  }

  @override
  int get hashCode => Object.hash(
    showMoodFilters,
    Object.hashAll(order),
    Object.hashAll(hidden),
    Object.hashAllUnordered(
      discoveredShelves.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );
}
