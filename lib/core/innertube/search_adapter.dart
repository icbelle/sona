/// InnerTube `search`, `music/get_search_suggestions`, and `feedback` adapter for live
/// YouTube Music global search, full categorized `"All"` results, continuation paging,
/// live autocomplete suggestions, and YouTube-synced search history.
///
/// Ownership: `lib/core/innertube/`. Pure Dart; confines raw InnerTube JSON parsing to core.
library;

import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/home_adapter.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';

final class SearchAdapter {
  const SearchAdapter(this._client);

  final InnerTubeClient _client;

  /// Canonical YouTube Music `WEB_REMIX` search category protobuf `params`.
  static String? paramsForFilter(SearchFilter filter) => switch (filter) {
    SearchFilter.all => null,
    SearchFilter.songs => 'EgWKAQIIAWoMEAMQBBAJEAoQBRAV',
    SearchFilter.videos => 'EgWKAQIQAWoMEAMQBBAJEAoQBRAV',
    SearchFilter.albums => 'EgWKAQIYAWoMEAMQBBAJEAoQBRAV',
    SearchFilter.artists => 'EgWKAQIgAWoMEAMQBBAJEAoQBRAV',
    SearchFilter.playlists => 'EgeKAQQoAEABagwQAxAEEAkQChAFEBU=',
  };

  /// Maps localized shelf titles from the English feed to their corresponding [SearchFilter].
  static SearchFilter? inferFilterFromTitle(String title) {
    final lower = title.trim().toLowerCase();
    if (lower.isEmpty) return null;
    if (lower == 'songs' || lower == 'şarkılar') return SearchFilter.songs;
    if (lower == 'videos' || lower.contains('music video')) {
      return SearchFilter.videos;
    }
    if (lower == 'albums') return SearchFilter.albums;
    if (lower == 'artists') return SearchFilter.artists;
    if (lower.contains('playlist')) return SearchFilter.playlists;
    return null;
  }

  Future<SearchResults> search(
    String query, {
    SearchFilter filter = SearchFilter.all,
    String? customParams,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return SearchResults(query: '', filter: filter);
    }
    final params = (customParams != null && customParams.isNotEmpty)
        ? customParams
        : paramsForFilter(filter);
    final json = await _client.post('search', {
      'query': trimmed,
      'params': ?params,
    });
    final results = parseSearchResponse(json, query: trimmed, filter: filter);
    if (filter != SearchFilter.all) return results;
    // One optional lookup for the whole page when a song has no parsed artist
    // credit at all. Never match by title or ranking.
    final missing = _items(results)
        .whereType<FeedTrack>()
        .map((item) => item.track)
        .where((t) => !t.isVideo && t.artists.isEmpty)
        .map((t) => t.videoId)
        .toSet();
    if (missing.isEmpty) return results;
    try {
      final songs = await search(
        trimmed,
        filter: SearchFilter.songs,
      ).timeout(const Duration(seconds: 2));
      final byId = {
        for (final item in _items(songs).whereType<FeedTrack>())
          if (missing.contains(item.track.videoId) &&
              item.track.artists.isNotEmpty)
            item.track.videoId: item.track.artists,
      };
      if (byId.isEmpty) return results;
      FeedItem complete(FeedItem item) {
        if (item is! FeedTrack) return item;
        final track = item.track;
        final artists = byId[track.videoId];
        if (artists == null || track.artists.firstOrNull?.id != null) {
          return item;
        }
        return FeedTrack(
          track: track.withCredits(
            artists,
            creditedSubtitle(track.subtitle, artists),
          ),
        );
      }

      return SearchResults(
        query: results.query,
        filter: filter,
        spellCorrection: results.spellCorrection,
        continuation: results.continuation,
        topResult: results.topResult == null
            ? null
            : complete(results.topResult!),
        topResultSubItems: List.unmodifiable(
          results.topResultSubItems.map(complete),
        ),
        shelves: List.unmodifiable(
          results.shelves.map(
            (s) => SearchShelf(
              title: s.title,
              isVideoShelf: s.isVideoShelf,
              showAllParams: s.showAllParams,
              showAllFilter: s.showAllFilter,
              continuation: s.continuation,
              items: List.unmodifiable(s.items.map(complete)),
            ),
          ),
        ),
      );
    } catch (_) {
      return results;
    }
  }

  static Iterable<FeedItem> _items(SearchResults results) sync* {
    if (results.topResult case final item?) yield item;
    yield* results.topResultSubItems;
    for (final shelf in results.shelves) {
      yield* shelf.items;
    }
  }

  /// Fetches the next page of results for a search continuation token.
  Future<SearchResults> fetchContinuation(
    String continuation, {
    required String query,
    required SearchFilter filter,
  }) async {
    final token = continuation.trim();
    if (token.isEmpty) {
      return SearchResults(query: query, filter: filter);
    }
    // Send continuation in the JSON body (modern WEB_REMIX format) rather than
    // duplicating it in queryParams, which can double-encode tokens ending in %3D.
    final json = await _client.post('search', {'continuation': token});
    return parseSearchResponse(json, query: query, filter: filter);
  }

  /// Fetches live YouTube Music search suggestions AND authenticated search history
  /// via `POST /youtubei/v1/music/get_search_suggestions`.
  Future<SearchSuggestionsResult> fetchSearchSuggestions(String input) async {
    final json = await _client.post('music/get_search_suggestions', {
      'input': input,
    });
    return parseSearchSuggestionsResponse(json, input: input);
  }

  /// Removes a YouTube-synced search history item via `POST /youtubei/v1/feedback`.
  Future<bool> deleteSearchHistoryItem(String feedbackToken) async {
    final clean = feedbackToken.trim();
    if (clean.isEmpty) return false;
    try {
      await _client.post('feedback', {
        'feedbackTokens': [clean],
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Resolves an artist's `browseId` and circular `avatarUrl` via an Artists search.
  Future<ArtistProfileCacheEntry?> resolveArtistProfile(
    String artistName,
  ) async {
    final primary = BrowseAdapter.extractPrimaryArtistName(artistName);
    if (primary.isEmpty) return null;
    try {
      final results = await search(primary, filter: SearchFilter.artists);
      final exact = <String, FeedArtist>{
        for (final item in _items(results).whereType<FeedArtist>())
          if (item.name.trim().toLowerCase() == primary.toLowerCase() &&
              item.browseId.isNotEmpty)
            item.browseId: item,
      };
      if (exact.length != 1) return null;
      final match = exact.values.single;
      String? avatarUrl;
      if (match.thumbnails.isNotEmpty) {
        final sorted = List<Thumbnail>.of(match.thumbnails)
          ..sort((a, b) => b.width.compareTo(a.width));
        final raw = sorted.first.url.trim();
        avatarUrl = raw.startsWith('//') ? 'https:$raw' : raw;
      }
      return ArtistProfileCacheEntry(
        artistName: primary,
        browseId: match.browseId,
        avatarUrl: avatarUrl,
      );
    } catch (_) {
      return null;
    }
  }

  /// Pure defensive parser for InnerTube `/youtubei/v1/search` responses (initial + continuation).
  static SearchResults parseSearchResponse(
    Map<String, dynamic> json, {
    required String query,
    SearchFilter filter = SearchFilter.all,
  }) {
    // 1. Continuation payload (`musicShelfContinuation`, `musicPlaylistShelfContinuation`,
    // `gridContinuation`, or `onResponseReceivedCommands`).
    final contContents = asJsonMap(json['continuationContents']);
    final shelfCont =
        asJsonMap(contContents?['musicShelfContinuation']) ??
        asJsonMap(contContents?['musicPlaylistShelfContinuation']) ??
        asJsonMap(contContents?['gridContinuation']);
    if (shelfCont != null) {
      final isVideoShelf = filter == SearchFilter.videos;
      final rawItems = asJsonList(shelfCont['contents']).isNotEmpty
          ? asJsonList(shelfCont['contents'])
          : asJsonList(shelfCont['items']);
      final items = _deduplicateItems(
        HomeAdapter.parseShelfItems(rawItems, forceVideo: isVideoShelf),
      );
      final nextToken =
          extractContinuationToken(shelfCont['continuations']) ??
          extractContinuationItemToken(rawItems);
      return SearchResults(
        query: query,
        filter: filter,
        shelves: items.isEmpty
            ? const []
            : [
                SearchShelf(
                  title: _fallbackTitleForFilter(filter),
                  items: items,
                  isVideoShelf: isVideoShelf,
                  continuation: nextToken,
                ),
              ],
        continuation: nextToken,
      );
    }

    final commandItems = _extractResponseCommandContinuationItems(json);
    if (commandItems.isNotEmpty) {
      return _parseSectionContents(
        commandItems,
        query: query,
        filter: filter,
        initialContinuation: extractContinuationItemToken(commandItems),
      );
    }

    final sectionListCont = asJsonMap(contContents?['sectionListContinuation']);
    final sectionList = sectionListCont ?? _findSectionList(json);
    if (sectionList == null) {
      return SearchResults(query: query, filter: filter);
    }

    final sectionContents = asJsonList(sectionList['contents']);
    final initialContinuation =
        extractContinuationToken(sectionList['continuations']) ??
        extractContinuationItemToken(sectionContents);
    return _parseSectionContents(
      sectionContents,
      query: query,
      filter: filter,
      initialContinuation: initialContinuation,
    );
  }

  static List<dynamic> _extractResponseCommandContinuationItems(
    Map<String, dynamic> json,
  ) {
    final out = <dynamic>[];
    for (final rawCmd in asJsonList(json['onResponseReceivedCommands'])) {
      final cmd = asJsonMap(rawCmd);
      if (cmd == null) continue;
      final append = asJsonMap(cmd['appendContinuationItemsAction']);
      if (append != null) {
        out.addAll(asJsonList(append['continuationItems']));
      }
      final reload = asJsonMap(cmd['reloadContinuationItemsCommand']);
      if (reload != null) {
        out.addAll(asJsonList(reload['continuationItems']));
      }
    }
    return out;
  }

  // A zero-result response may still contain playable recommendation shelves.
  // Inspect notice containers only, never track titles or descriptions.
  static bool _emptyNotice(Map<String, dynamic> section) {
    if (section.containsKey('musicNoResultsRenderer') ||
        section.containsKey('noResultsRenderer')) {
      return true;
    }
    for (final key in [
      'messageRenderer',
      'musicMessageRenderer',
      'backgroundPromoRenderer',
      'musicDescriptionShelfRenderer',
    ]) {
      final message = asJsonMap(section[key]);
      if (message == null) continue;
      for (final field in [
        'text',
        'title',
        'bodyText',
        'description',
        'message',
      ]) {
        final value =
            extractRunsText(message[field])?.toLowerCase().trim() ?? '';
        if (value.startsWith('no results') ||
            value.startsWith('no matches') ||
            value.startsWith("we couldn't find") ||
            value.contains('did not match any')) {
          return true;
        }
      }
    }
    for (final key in [
      'itemSectionRenderer',
      'musicCardShelfRenderer',
      'musicShelfRenderer',
    ]) {
      final container = asJsonMap(section[key]);
      if (container == null) continue;
      for (final child in asJsonList(container['contents'])) {
        final nested = asJsonMap(child);
        if (nested != null && _emptyNotice(nested)) return true;
      }
    }
    return false;
  }

  static bool _suggestionShelf(String name) => const {
    'recently played',
    'listen again',
    'suggestions',
    'recommended',
    'recommended for you',
    'you might also like',
    'you may also like',
    'you might like',
    'people also listen to',
    'popular right now',
    'related searches',
    'similar results',
    'recent searches',
  }.contains(name.trim().toLowerCase());

  static SearchResults _parseSectionContents(
    List<dynamic> rawSections, {
    required String query,
    required SearchFilter filter,
    String? initialContinuation,
  }) {
    FeedItem? topResult;
    SearchSpellCorrection? spellCorrection;
    final topResultSubItems = <FeedItem>[];
    final seenInlineKeys = <String>{};
    final shelves = <SearchShelf>[];
    final menuArtistIdsByVideoId = <String, String>{};
    String? topLevelContinuation = initialContinuation;
    String? firstShelfContinuation;

    ArtistRef? cardOwnerArtist(FeedItem? hero) => switch (hero) {
      FeedArtist(:final browseId, :final name)
          when browseId.trim().isNotEmpty && name.trim().isNotEmpty =>
        ArtistRef(id: browseId, name: name),
      FeedAlbum(:final artistBrowseId, :final artistName)
          when (artistBrowseId ?? '').trim().isNotEmpty &&
              (artistName ?? '').trim().isNotEmpty =>
        ArtistRef(id: artistBrowseId, name: artistName!),
      _ => null,
    };

    void addInlineItems(List<FeedItem> parsed) {
      for (final item in parsed) {
        if (seenInlineKeys.add(_itemIdentityKey(item))) {
          topResultSubItems.add(item);
        }
      }
    }

    void addMusicShelf(Map<String, dynamic> musicShelf) {
      final title = extractRunsText(musicShelf['title']) ?? '';
      if (_suggestionShelf(title)) return;
      final resolvedTitle = title.isEmpty
          ? _fallbackTitleForFilter(filter)
          : title;
      final isVideoShelf =
          filter == SearchFilter.videos ||
          HomeAdapter.isVideoShelfTitle(resolvedTitle);
      final rawShelfItems = asJsonList(musicShelf['contents']);
      final items = _deduplicateItems(
        HomeAdapter.parseShelfItems(
          rawShelfItems,
          shelfTitle: resolvedTitle,
          forceVideo: isVideoShelf,
          menuArtistIdsByVideoId: menuArtistIdsByVideoId,
        ),
      );
      final bottomSearch = asJsonMap(
        asJsonMap(musicShelf['bottomEndpoint'])?['searchEndpoint'],
      );
      final showAllParams = asNonEmptyString(bottomSearch?['params']);
      final showAllFilter = inferFilterFromTitle(resolvedTitle);
      final shelfContToken =
          extractContinuationToken(musicShelf['continuations']) ??
          extractContinuationItemToken(rawShelfItems);
      firstShelfContinuation ??= shelfContToken;

      if (items.isNotEmpty) {
        shelves.add(
          SearchShelf(
            title: resolvedTitle,
            items: items,
            isVideoShelf: isVideoShelf,
            showAllParams: showAllParams,
            showAllFilter: showAllFilter,
            continuation: shelfContToken,
          ),
        );
      }
    }

    for (final rawSection in rawSections) {
      final section = asJsonMap(rawSection);
      if (section == null) continue;
      if (_emptyNotice(section)) {
        return SearchResults(query: query, filter: filter);
      }

      if (section.containsKey('continuationItemRenderer')) {
        topLevelContinuation ??= extractContinuationItemToken([section]);
        continue;
      }

      if (section.containsKey('musicResponsiveListItemRenderer') ||
          section.containsKey('musicTwoRowItemRenderer')) {
        addInlineItems(
          HomeAdapter.parseShelfItems(
            [section],
            forceVideo: filter == SearchFilter.videos,
            menuArtistIdsByVideoId: menuArtistIdsByVideoId,
          ),
        );
        continue;
      }

      // A. Hero Top Result + inline mixed contents (`musicCardShelfRenderer`)
      final cardShelf = asJsonMap(section['musicCardShelfRenderer']);
      if (cardShelf != null) {
        final parsedHero = _parseTopResultCard(cardShelf, filter: filter);
        if (topResult == null && parsedHero != null) {
          topResult = parsedHero;
          seenInlineKeys.add(_itemIdentityKey(parsedHero));
        }
        final subContents = asJsonList(cardShelf['contents']);
        if (subContents.isNotEmpty) {
          addInlineItems(
            HomeAdapter.parseShelfItems(
              subContents,
              forceVideo: filter == SearchFilter.videos,
              fallbackArtist: cardOwnerArtist(parsedHero),
              menuArtistIdsByVideoId: menuArtistIdsByVideoId,
            ),
          );
        }
        continue;
      }

      // B. Categorized shelf (`musicShelfRenderer`) — keep ALL localized & untitled shelves
      final musicShelf = asJsonMap(section['musicShelfRenderer']);
      if (musicShelf != null) {
        addMusicShelf(musicShelf);
        continue;
      }

      // C. `itemSectionRenderer` — can contain spell-correction banners, inline
      // mixed `musicResponsiveListItemRenderer` items (YouTube Music 2026 All-tab
      // layout), nested `musicShelfRenderer` blocks, or `continuationItemRenderer`.
      final itemSection = asJsonMap(section['itemSectionRenderer']);
      if (itemSection != null) {
        final children = asJsonList(itemSection['contents']);
        topLevelContinuation ??=
            extractContinuationToken(itemSection['continuations']) ??
            extractContinuationItemToken(children);
        for (final rawChild in children) {
          final child = asJsonMap(rawChild);
          if (child == null) continue;

          final showingFor = asJsonMap(child['showingResultsForRenderer']);
          if (showingFor != null) {
            spellCorrection ??= _parseShowingResultsFor(showingFor);
            continue;
          }

          final didYouMean = asJsonMap(child['didYouMeanRenderer']);
          if (didYouMean != null) {
            spellCorrection ??= _parseDidYouMean(didYouMean, query: query);
            continue;
          }

          final nestedShelf = asJsonMap(child['musicShelfRenderer']);
          if (nestedShelf != null) {
            addMusicShelf(nestedShelf);
            continue;
          }

          final nestedCard = asJsonMap(child['musicCardShelfRenderer']);
          if (nestedCard != null) {
            final parsedHero = _parseTopResultCard(nestedCard, filter: filter);
            if (topResult == null && parsedHero != null) {
              topResult = parsedHero;
              seenInlineKeys.add(_itemIdentityKey(parsedHero));
            }
            addInlineItems(
              HomeAdapter.parseShelfItems(
                asJsonList(nestedCard['contents']),
                forceVideo: filter == SearchFilter.videos,
                fallbackArtist: cardOwnerArtist(parsedHero),
                menuArtistIdsByVideoId: menuArtistIdsByVideoId,
              ),
            );
            continue;
          }

          if (child.containsKey('musicResponsiveListItemRenderer') ||
              child.containsKey('musicTwoRowItemRenderer')) {
            addInlineItems(
              HomeAdapter.parseShelfItems(
                [child],
                forceVideo: filter == SearchFilter.videos,
                menuArtistIdsByVideoId: menuArtistIdsByVideoId,
              ),
            );
          }
        }
      }
    }

    // Resolve remaining uncredited tracks whose menu "Go to artist" browseId
    // matches an explicitly verified artist present on the same search page.
    if (menuArtistIdsByVideoId.isNotEmpty) {
      final knownArtistsById = <String, ArtistRef>{};
      void registerArtist(String? rawId, String? rawName) {
        final normalized = BrowseAdapter.normalizeArtistChannelId(rawId);
        final name = rawName?.trim() ?? '';
        if (normalized.isEmpty || name.isEmpty) return;
        knownArtistsById.putIfAbsent(
          normalized,
          () => ArtistRef(id: rawId?.trim(), name: name),
        );
      }

      void collectFromItem(FeedItem item) {
        switch (item) {
          case FeedArtist(:final browseId, :final name):
            registerArtist(browseId, name);
          case FeedAlbum(:final artistBrowseId, :final artistName):
            registerArtist(artistBrowseId, artistName);
          case FeedTrack(:final track):
            for (final a in track.artists) {
              registerArtist(a.id, a.name);
            }
          case FeedPlaylist():
            break;
        }
      }

      if (topResult != null) collectFromItem(topResult);
      for (final item in topResultSubItems) {
        collectFromItem(item);
      }
      for (final shelf in shelves) {
        for (final item in shelf.items) {
          collectFromItem(item);
        }
      }

      if (knownArtistsById.isNotEmpty) {
        FeedItem fillFromMenu(FeedItem item) {
          if (item is! FeedTrack || item.track.artists.isNotEmpty) return item;
          final rawMenuId = menuArtistIdsByVideoId[item.track.videoId];
          if (rawMenuId == null) return item;
          final matched =
              knownArtistsById[BrowseAdapter.normalizeArtistChannelId(
                rawMenuId,
              )];
          if (matched == null) return item;
          final credits = [matched];
          return FeedTrack(
            track: item.track.withCredits(
              credits,
              creditedSubtitle(item.track.subtitle, credits),
            ),
          );
        }

        if (topResult != null) topResult = fillFromMenu(topResult);
        for (var i = 0; i < topResultSubItems.length; i++) {
          topResultSubItems[i] = fillFromMenu(topResultSubItems[i]);
        }
        for (var i = 0; i < shelves.length; i++) {
          final shelf = shelves[i];
          shelves[i] = SearchShelf(
            title: shelf.title,
            items: List<FeedItem>.unmodifiable(shelf.items.map(fillFromMenu)),
            isVideoShelf: shelf.isVideoShelf,
            showAllParams: shelf.showAllParams,
            showAllFilter: shelf.showAllFilter,
            continuation: shelf.continuation,
          );
        }
      }
    }

    // Unlabelled fallback for long identifier-like queries. Do not apply
    // literal matching to ordinary searches or corrected queries.
    if (spellCorrection == null &&
        RegExp(r'^[A-Za-z0-9]{16,}$').hasMatch(query) &&
        RegExp('[0-9]').hasMatch(query) &&
        RegExp('[a-zA-Z]').hasMatch(query)) {
      final token = query.toLowerCase();
      bool matches(FeedItem item) {
        final fields = switch (item) {
          FeedTrack(:final track) => [
            track.videoId,
            track.title,
            track.artistLabel,
            track.album?.name,
            track.subtitle,
          ],
          FeedAlbum(:final album, :final browseId, :final subtitle) => [
            browseId,
            album.name,
            subtitle,
          ],
          FeedArtist(:final name, :final browseId) => [browseId, name],
          FeedPlaylist(:final title, :final browseId) => [browseId, title],
        };
        return fields.nonNulls
            .join()
            .toLowerCase()
            .replaceAll(RegExp('[^a-z0-9]'), '')
            .contains(token);
      }

      if (![
        ?topResult,
        ...topResultSubItems,
        for (final shelf in shelves) ...shelf.items,
      ].any(matches)) {
        return SearchResults(query: query, filter: filter);
      }
    }

    // Only promote a shelf-level continuation to page-level continuation on filtered
    // tabs or single-shelf responses so multi-shelf "All" results never splice one
    // category's continuation into an unrelated shelf.
    if (topLevelContinuation == null &&
        (filter != SearchFilter.all || shelves.length == 1)) {
      topLevelContinuation = firstShelfContinuation;
    }

    // For filtered category tabs (or sectionListContinuation) where YouTube returns
    // flat `itemSectionRenderer` items without a `musicShelfRenderer`, expose them
    // inside a shelf so filtered tabs & loadMore keep working uniformly.
    final List<FeedItem> finalSubItems;
    if (filter != SearchFilter.all &&
        shelves.isEmpty &&
        topResultSubItems.isNotEmpty) {
      shelves.add(
        SearchShelf(
          title: _fallbackTitleForFilter(filter),
          items: List<FeedItem>.unmodifiable(topResultSubItems),
          isVideoShelf: filter == SearchFilter.videos,
          continuation: topLevelContinuation,
        ),
      );
      finalSubItems = const [];
    } else {
      finalSubItems = List<FeedItem>.unmodifiable(topResultSubItems);
    }

    return SearchResults(
      query: query,
      filter: filter,
      topResult: topResult,
      topResultSubItems: finalSubItems,
      shelves: List<SearchShelf>.unmodifiable(shelves),
      spellCorrection: spellCorrection,
      continuation: topLevelContinuation,
    );
  }

  static String _itemIdentityKey(FeedItem item) => switch (item) {
    FeedTrack(:final track) => 'track:${track.videoId}',
    FeedAlbum(:final browseId) => 'album:$browseId',
    FeedArtist(:final browseId) => 'artist:$browseId',
    FeedPlaylist(:final browseId) => 'playlist:$browseId',
  };

  static List<FeedItem> _deduplicateItems(List<FeedItem> items) {
    final seen = <String>{};
    final out = <FeedItem>[];
    for (final item in items) {
      if (seen.add(_itemIdentityKey(item))) {
        out.add(item);
      }
    }
    return List<FeedItem>.unmodifiable(out);
  }

  static SearchSpellCorrection? _parseShowingResultsFor(
    Map<String, dynamic> renderer,
  ) {
    final corrected =
        asNonEmptyString(
          asJsonMap(
            asJsonMap(renderer['correctedQueryEndpoint'])?['searchEndpoint'],
          )?['query'],
        ) ??
        extractRunsText(renderer['correctedQuery']);
    if (corrected == null || corrected.trim().isEmpty) return null;

    final original =
        asNonEmptyString(
          asJsonMap(
            asJsonMap(renderer['originalQueryEndpoint'])?['searchEndpoint'],
          )?['query'],
        ) ??
        extractRunsText(renderer['originalQuery']);

    return SearchSpellCorrection(
      correctedQuery: corrected.trim(),
      originalQuery: original?.trim().isEmpty == true ? null : original?.trim(),
      showingResultsForLabel: extractRunsText(renderer['showingResultsFor']),
      searchInsteadForLabel: extractRunsText(renderer['searchInsteadFor']),
      isDidYouMean: false,
    );
  }

  static SearchSpellCorrection? _parseDidYouMean(
    Map<String, dynamic> renderer, {
    required String query,
  }) {
    final corrected =
        asNonEmptyString(
          asJsonMap(
            asJsonMap(renderer['correctedQueryEndpoint'])?['searchEndpoint'],
          )?['query'],
        ) ??
        extractRunsText(renderer['correctedQuery']);
    if (corrected == null || corrected.trim().isEmpty) return null;

    return SearchSpellCorrection(
      correctedQuery: corrected.trim(),
      originalQuery: query.trim().isEmpty ? null : query.trim(),
      showingResultsForLabel: extractRunsText(renderer['didYouMean']),
      isDidYouMean: true,
    );
  }

  /// Pure defensive parser for `POST /youtubei/v1/music/get_search_suggestions`.
  static SearchSuggestionsResult parseSearchSuggestionsResponse(
    Map<String, dynamic> json, {
    required String input,
  }) {
    final items = <SearchSuggestionItem>[];
    final seenQueries = <String>{};

    for (final rawSection in asJsonList(json['contents'])) {
      final section = asJsonMap(
        asJsonMap(rawSection)?['searchSuggestionsSectionRenderer'],
      );
      if (section == null) continue;

      for (final rawEntry in asJsonList(section['contents'])) {
        final entry = asJsonMap(rawEntry);
        if (entry == null) continue;

        final hist = asJsonMap(entry['historySuggestionRenderer']);
        if (hist != null) {
          final parsed = _parseTextSuggestion(hist, isHistory: true);
          if (parsed != null &&
              seenQueries.add('h:${parsed.query.toLowerCase()}')) {
            items.add(parsed);
          }
          continue;
        }

        final sugg = asJsonMap(entry['searchSuggestionRenderer']);
        if (sugg != null) {
          final parsed = _parseTextSuggestion(sugg, isHistory: false);
          if (parsed != null &&
              seenQueries.add('s:${parsed.query.toLowerCase()}')) {
            items.add(parsed);
          }
          continue;
        }

        final entity = asJsonMap(entry['musicResponsiveListItemRenderer']);
        if (entity != null) {
          final feedItem = HomeAdapter.parseResponsiveListItem(entity);
          if (feedItem != null) {
            final label = switch (feedItem) {
              FeedTrack(:final track) => track.title,
              FeedAlbum(:final album) => album.name,
              FeedArtist(:final name) => name,
              FeedPlaylist(:final title) => title,
            };
            items.add(SearchSuggestionItem(query: label, entity: feedItem));
          }
        }
      }
    }

    return SearchSuggestionsResult(
      input: input,
      items: List<SearchSuggestionItem>.unmodifiable(items),
    );
  }

  static SearchSuggestionItem? _parseTextSuggestion(
    Map<String, dynamic> renderer, {
    required bool isHistory,
  }) {
    final suggestionObj = asJsonMap(renderer['suggestion']);
    final rawRuns = asJsonList(suggestionObj?['runs']);
    final runs = <SearchSuggestionRun>[];
    final buf = StringBuffer();
    for (final r in rawRuns) {
      final m = asJsonMap(r);
      final text = m?['text']?.toString() ?? '';
      if (text.isEmpty) continue;
      buf.write(text);
      runs.add(SearchSuggestionRun(text: text, bold: m?['bold'] == true));
    }

    final navQuery = asNonEmptyString(
      asJsonMap(
        asJsonMap(renderer['navigationEndpoint'])?['searchEndpoint'],
      )?['query'],
    );
    final query = navQuery ?? buf.toString().trim();
    if (query.isEmpty) return null;

    final feedbackToken = asNonEmptyString(
      asJsonMap(
        asJsonMap(renderer['serviceEndpoint'])?['feedbackEndpoint'],
      )?['feedbackToken'],
    );

    return SearchSuggestionItem(
      query: query,
      runs: runs.isEmpty
          ? [SearchSuggestionRun(text: query)]
          : List<SearchSuggestionRun>.unmodifiable(runs),
      isHistory: isHistory,
      feedbackToken: feedbackToken,
    );
  }

  static Map<String, dynamic>? _findSectionList(Map<String, dynamic> json) {
    final contents = asJsonMap(json['contents']);
    final direct = asJsonMap(contents?['sectionListRenderer']);
    if (direct != null) return direct;

    final tabbed = asJsonMap(contents?['tabbedSearchResultsRenderer']);
    final tabs = asJsonList(tabbed?['tabs']);
    for (final rawTab in tabs) {
      final tab = asJsonMap(asJsonMap(rawTab)?['tabRenderer']);
      if (tab == null) continue;
      final tabContent = asJsonMap(tab['content']);
      final sl = asJsonMap(tabContent?['sectionListRenderer']);
      if (sl != null) return sl;
    }

    final singleCol = asJsonMap(contents?['singleColumnBrowseResultsRenderer']);
    final singleTabs = asJsonList(singleCol?['tabs']);
    if (singleTabs.isNotEmpty) {
      final firstTab = asJsonMap(asJsonMap(singleTabs.first)?['tabRenderer']);
      final sl = asJsonMap(
        asJsonMap(firstTab?['content'])?['sectionListRenderer'],
      );
      if (sl != null) return sl;
    }

    return null;
  }

  static FeedItem? _parseTopResultCard(
    Map<String, dynamic> card, {
    required SearchFilter filter,
  }) {
    final titleObj = asJsonMap(card['title']);
    final title = extractRunsText(titleObj);
    if (title == null) return null;

    final thumbnails = extractThumbnails(card['thumbnail']);
    final rawSubtitle = extractRunsText(card['subtitle']);
    final onTap = asJsonMap(card['onTap']);
    final titleRuns = asJsonList(titleObj?['runs']);
    final firstRunNav = titleRuns.isNotEmpty
        ? asJsonMap(asJsonMap(titleRuns.first)?['navigationEndpoint'])
        : null;

    final nav = onTap ?? firstRunNav;
    var watch = asJsonMap(nav?['watchEndpoint']);

    if (watch == null) {
      final overlay = asJsonMap(card['thumbnailOverlay']);
      final thumbOverlay = asJsonMap(
        overlay?['musicItemThumbnailOverlayRenderer'],
      );
      final playBtn = asJsonMap(
        asJsonMap(thumbOverlay?['content'])?['musicPlayButtonRenderer'],
      );
      watch = asJsonMap(
        asJsonMap(playBtn?['playNavigationEndpoint'])?['watchEndpoint'],
      );
    }

    final browse = asJsonMap(nav?['browseEndpoint']);
    final browseId = asNonEmptyString(browse?['browseId']);
    final pageType = extractMusicPageType(browse);

    if (browseId != null &&
        (pageType == 'MUSIC_PAGE_TYPE_ARTIST' ||
            pageType == 'MUSIC_PAGE_TYPE_USER_CHANNEL' ||
            browseId.startsWith('UC') ||
            browseId.startsWith('MPLA'))) {
      return FeedArtist(
        browseId: browseId,
        name: title,
        thumbnails: thumbnails,
        subtitle: rawSubtitle,
      );
    }
    if (browseId != null &&
        (pageType == 'MUSIC_PAGE_TYPE_ALBUM' || browseId.startsWith('MPREb'))) {
      final byline = parseBylineRuns(card['subtitle']);
      final primaryArtist = byline.artists.firstOrNull;
      return FeedAlbum(
        browseId: browseId,
        album: AlbumRef(id: browseId, name: title, year: byline.year),
        thumbnails: thumbnails,
        subtitle: rawSubtitle,
        artistName: primaryArtist?.name,
        artistBrowseId: primaryArtist?.id,
      );
    }

    final videoId = asNonEmptyString(watch?['videoId']);
    if (videoId != null) {
      final byline = parseTrackByline(card);
      final subtitleLower = (rawSubtitle ?? '').toLowerCase();
      final videoType = extractMusicVideoType(watch);
      final isVideo =
          HomeAdapter.detectIsVideo(
            thumbnails: thumbnails,
            videoType: videoType,
            forceVideo: filter == SearchFilter.videos,
          ) ||
          subtitleLower.startsWith('video') ||
          subtitleLower.startsWith('music video');

      return FeedTrack(
        track: Track(
          videoId: videoId,
          title: title,
          artists: byline.artists,
          album: byline.album,
          duration: byline.duration,
          thumbnails: thumbnails,
          explicit: hasExplicitBadge(card['subtitleBadges']),
          videoType: videoType,
          isVideo: isVideo,
          subtitle: creditedSubtitle(rawSubtitle, byline.artists),
        ),
      );
    }

    if (browseId != null) {
      return FeedPlaylist(
        browseId: browseId,
        title: title,
        thumbnails: thumbnails,
        subtitle: rawSubtitle,
      );
    }

    return null;
  }

  static String _fallbackTitleForFilter(SearchFilter filter) =>
      switch (filter) {
        SearchFilter.all => 'Results',
        SearchFilter.songs => 'Songs',
        SearchFilter.videos => 'Videos',
        SearchFilter.albums => 'Albums',
        SearchFilter.artists => 'Artists',
        SearchFilter.playlists => 'Playlists',
      };
}
