/// Live YouTube Music global search, continuation paging, live autocomplete suggestions,
/// and YouTube-synced search history state (`CONTRACTS.md` §6.11).
///
/// Ownership: `lib/state/`. Foundation-only reactivity (`ChangeNotifier`).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/search_adapter.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/models/models.dart';

final class SearchState extends ChangeNotifier {
  final String Function()? _profilePrefix;
  SearchState({
    required this._searchAdapter,
    SettingsStore? settingsStore,
    this._profilePrefix,
  }) {
    _settingsStore = settingsStore;
  }

  static const int _maxLocalHistory = 15;
  String get _localHistoryKey =>
      '${_profilePrefix?.call() ?? ''}localSearchHistory';

  final SearchAdapter _searchAdapter;
  late final SettingsStore? _settingsStore;

  String _query = '';
  SearchFilter _activeFilter = SearchFilter.all;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  AppFailure? _error;
  AppFailure? _loadMoreError;
  FeedItem? _topResult;
  List<FeedItem> _topResultSubItems = const [];
  List<SearchShelf> _shelves = const [];
  SearchSpellCorrection? _spellCorrection;
  String? _continuation;
  final List<String> _recentQueries = [];

  List<SearchSuggestionItem> _suggestions = const [];
  bool _suggestionsLoading = false;

  int _generation = 0;
  int _suggestionGeneration = 0;
  bool _disposed = false;

  String get query => _query;
  SearchFilter get activeFilter => _activeFilter;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  AppFailure? get error => _error;
  AppFailure? get loadMoreError => _loadMoreError;
  FeedItem? get topResult => _topResult;
  List<FeedItem> get topResultSubItems => _topResultSubItems;
  List<SearchShelf> get shelves => _shelves;
  SearchSpellCorrection? get spellCorrection => _spellCorrection;
  String? get continuation => _continuation;
  bool get hasMore => _continuation != null && _continuation!.isNotEmpty;
  List<String> get recentQueries => List<String>.unmodifiable(_recentQueries);
  List<SearchSuggestionItem> get suggestions => _suggestions;
  bool get suggestionsLoading => _suggestionsLoading;
  bool get hasResults =>
      _topResult != null ||
      _topResultSubItems.isNotEmpty ||
      _shelves.isNotEmpty;

  Future<void> restoreLocalHistory() async {
    final store = _settingsStore;
    if (store == null || _disposed) return;
    try {
      final key = _localHistoryKey;
      final generation = _historyGeneration;
      final stored = await store.readAll();
      if (_disposed ||
          key != _localHistoryKey ||
          generation != _historyGeneration) {
        return;
      }
      final raw = stored[key];
      if (raw is List) {
        _recentQueries
          ..clear()
          ..addAll(
            raw
                .map((e) => e.toString().trim())
                .where((s) => s.isNotEmpty)
                .take(_maxLocalHistory),
          );
        _notify();
      }
    } catch (_) {
      // Best-effort local history restore.
    }
  }

  Future<CommandResult> search(
    String query, {
    SearchFilter? filter,
    String? customParams,
  }) async {
    final trimmed = query.trim();
    final targetFilter = filter ?? _activeFilter;
    _activeFilter = targetFilter;

    if (trimmed.isEmpty) {
      clear();
      return const CommandSuccess<void>();
    }

    final gen = ++_generation;
    _query = trimmed;
    _isLoading = true;
    _isLoadingMore = false;
    _error = null;
    _loadMoreError = null;
    _continuation = null;
    _topResult = null;
    _topResultSubItems = const [];
    _shelves = const [];
    _spellCorrection = null;
    _suggestionGeneration++;
    _suggestionsLoading = false;
    _recordRecentQuery(trimmed);
    _prependHistorySuggestion(trimmed);
    _notify();

    try {
      final results = await _searchAdapter.search(
        trimmed,
        filter: targetFilter,
        customParams: customParams,
      );
      if (gen != _generation || _disposed) {
        return const CommandSuccess<void>();
      }
      _topResult = results.topResult;
      _topResultSubItems = results.topResultSubItems;
      _shelves = results.shelves;
      _spellCorrection = results.spellCorrection;
      _continuation = results.continuation;
      _isLoading = false;
      _error = null;
      _notify();
      return CommandSuccess<SearchResults>(results);
    } catch (e) {
      if (gen != _generation || _disposed) {
        return const CommandSuccess<void>();
      }
      final failure = mapInnerTubeException(e);
      _isLoading = false;
      _error = failure;
      _notify();
      return CommandFailure(failure);
    }
  }

  /// Switches to a category tab from a `"All"` shelf's `Show all` button.
  Future<CommandResult> showAllForShelf(SearchShelf shelf) async {
    final targetFilter =
        shelf.showAllFilter ??
        SearchAdapter.inferFilterFromTitle(shelf.title) ??
        SearchFilter.songs;
    return search(
      _query,
      filter: targetFilter,
      customParams: shelf.showAllParams,
    );
  }

  Future<CommandResult> setFilter(SearchFilter filter) async {
    if (_activeFilter == filter && hasResults && !_isLoading) {
      return const CommandSuccess<void>();
    }
    _activeFilter = filter;
    if (_query.isEmpty) {
      _notify();
      return const CommandSuccess<void>();
    }
    return search(_query, filter: filter);
  }

  /// Loads the next continuation page for category and unfiltered search results.
  ///
  /// Deduplicates overlapping items returned across InnerTube pages, merges or
  /// appends shelves cleanly per active filter, and chains through empty
  /// intermediate pages (up to 3 hops) so clicks always produce visible results
  /// or clear exhausted continuation tokens.
  Future<CommandResult> loadMore() async {
    final initialToken = _continuation;
    if (_isLoading ||
        _isLoadingMore ||
        initialToken == null ||
        initialToken.isEmpty ||
        _query.isEmpty) {
      return const CommandSuccess<void>();
    }

    final gen = _generation;
    _isLoadingMore = true;
    _loadMoreError = null;
    _notify();

    try {
      const maxHops = 3;
      final seenTokens = <String>{};
      String? token = initialToken;
      var addedAny = false;
      SearchResults? lastPage;

      for (
        var hop = 0;
        hop < maxHops && token != null && token.isNotEmpty;
        hop++
      ) {
        if (!seenTokens.add(token)) {
          token = null;
          break;
        }
        final page = await _searchAdapter.fetchContinuation(
          token,
          query: _query,
          filter: _activeFilter,
        );
        if (gen != _generation || _disposed) {
          return const CommandSuccess<void>();
        }
        lastPage = page;
        final addedThisHop = _mergeContinuationPage(page);
        addedAny = addedAny || addedThisHop;

        final next = page.continuation?.trim();
        token = (next != null && next.isNotEmpty && !seenTokens.contains(next))
            ? next
            : null;
        if (addedThisHop) {
          break;
        }
      }

      // If no new unique items were found even after chaining, clear the token
      // so the button does not remain stuck on an exhausted continuation.
      _continuation = addedAny ? token : null;
      _isLoadingMore = false;
      _loadMoreError = null;
      _notify();
      return CommandSuccess<SearchResults>(
        lastPage ?? SearchResults(query: _query, filter: _activeFilter),
      );
    } catch (e) {
      if (gen != _generation || _disposed) {
        return const CommandSuccess<void>();
      }
      final failure = mapInnerTubeException(e);
      _isLoadingMore = false;
      _loadMoreError = failure;
      _notify();
      return CommandFailure(failure);
    }
  }

  static String _itemKey(FeedItem item) => switch (item) {
    FeedTrack(:final track) => 'track:${track.videoId}',
    FeedAlbum(:final browseId) => 'album:$browseId',
    FeedArtist(:final browseId) => 'artist:$browseId',
    FeedPlaylist(:final browseId) => 'playlist:$browseId',
  };

  bool _mergeContinuationPage(SearchResults page) {
    var addedCount = 0;

    if (page.topResultSubItems.isNotEmpty) {
      final existingKeys = <String>{
        if (_topResult != null) _itemKey(_topResult!),
        for (final item in _topResultSubItems) _itemKey(item),
      };
      final uniqueIncoming = <FeedItem>[];
      for (final item in page.topResultSubItems) {
        if (existingKeys.add(_itemKey(item))) {
          uniqueIncoming.add(item);
        }
      }
      if (uniqueIncoming.isNotEmpty) {
        _topResultSubItems = List<FeedItem>.unmodifiable([
          ..._topResultSubItems,
          ...uniqueIncoming,
        ]);
        addedCount += uniqueIncoming.length;
      }
    }

    if (page.shelves.isNotEmpty) {
      if (_activeFilter != SearchFilter.all) {
        final incoming = [for (final s in page.shelves) ...s.items];
        if (_shelves.isEmpty) {
          final seen = <String>{};
          final deduped = [
            for (final item in incoming)
              if (seen.add(_itemKey(item))) item,
          ];
          if (deduped.isNotEmpty) {
            final first = page.shelves.first;
            _shelves = List<SearchShelf>.unmodifiable([
              SearchShelf(
                title: first.title,
                items: List<FeedItem>.unmodifiable(deduped),
                isVideoShelf: first.isVideoShelf,
                showAllParams: first.showAllParams,
                showAllFilter: first.showAllFilter,
                continuation: page.continuation,
              ),
            ]);
            addedCount += deduped.length;
          }
        } else {
          final updated = List<SearchShelf>.of(_shelves);
          final last = updated.last;
          final existingKeys = <String>{
            for (final item in last.items) _itemKey(item),
          };
          final uniqueIncoming = <FeedItem>[];
          for (final item in incoming) {
            if (existingKeys.add(_itemKey(item))) {
              uniqueIncoming.add(item);
            }
          }
          if (uniqueIncoming.isNotEmpty) {
            updated[updated.length - 1] = SearchShelf(
              title: last.title,
              items: List<FeedItem>.unmodifiable([
                ...last.items,
                ...uniqueIncoming,
              ]),
              isVideoShelf: last.isVideoShelf,
              showAllParams: last.showAllParams,
              showAllFilter: last.showAllFilter,
              continuation: page.continuation,
            );
            _shelves = List<SearchShelf>.unmodifiable(updated);
            addedCount += uniqueIncoming.length;
          }
        }
      } else {
        // In All mode, preserve distinct new shelves from sectionListContinuation
        // and only merge when a returned shelf matches an existing shelf title.
        final updated = List<SearchShelf>.of(_shelves);
        for (final incomingShelf in page.shelves) {
          final matchIndex = updated.indexWhere(
            (existing) =>
                existing.title.trim().toLowerCase() ==
                incomingShelf.title.trim().toLowerCase(),
          );
          if (matchIndex >= 0) {
            final target = updated[matchIndex];
            final existingKeys = <String>{
              for (final item in target.items) _itemKey(item),
            };
            final uniqueIncoming = [
              for (final item in incomingShelf.items)
                if (existingKeys.add(_itemKey(item))) item,
            ];
            if (uniqueIncoming.isNotEmpty) {
              updated[matchIndex] = SearchShelf(
                title: target.title,
                items: List<FeedItem>.unmodifiable([
                  ...target.items,
                  ...uniqueIncoming,
                ]),
                isVideoShelf: target.isVideoShelf,
                showAllParams:
                    target.showAllParams ?? incomingShelf.showAllParams,
                showAllFilter:
                    target.showAllFilter ?? incomingShelf.showAllFilter,
                continuation: incomingShelf.continuation ?? page.continuation,
              );
              addedCount += uniqueIncoming.length;
            }
          } else {
            final seen = <String>{};
            final uniqueIncoming = [
              for (final item in incomingShelf.items)
                if (seen.add(_itemKey(item))) item,
            ];
            if (uniqueIncoming.isNotEmpty) {
              updated.add(
                SearchShelf(
                  title: incomingShelf.title,
                  items: List<FeedItem>.unmodifiable(uniqueIncoming),
                  isVideoShelf: incomingShelf.isVideoShelf,
                  showAllParams: incomingShelf.showAllParams,
                  showAllFilter: incomingShelf.showAllFilter,
                  continuation: incomingShelf.continuation,
                ),
              );
              addedCount += uniqueIncoming.length;
            }
          }
        }
        if (addedCount > 0) {
          _shelves = List<SearchShelf>.unmodifiable(updated);
        }
      }
    }

    return addedCount > 0;
  }

  bool _hasServerHistory = false;
  bool get hasSearchHistory => _recentQueries.isNotEmpty || _hasServerHistory;

  // Invalidate earlier requests before the shell starts its debounce timer.
  void prepareSuggestions(String input) {
    if (_disposed) return;
    _suggestionGeneration++;
    _suggestions = _buildLocalHistorySuggestions(input.trim());
    _suggestionsLoading = true;
    _notify();
  }

  Future<void> loadSuggestions(String input) async {
    if (_disposed) return;
    prepareSuggestions(input);
    final gen = _suggestionGeneration;
    final trimmed = input.trim();

    try {
      final res = await _searchAdapter.fetchSearchSuggestions(input);
      if (gen != _suggestionGeneration || _disposed) return;

      if (trimmed.isEmpty) {
        _hasServerHistory = res.items.any((item) => item.isHistory);
      }
      final merged = <SearchSuggestionItem>[...res.items];
      final seenLower = <String>{
        for (final item in merged)
          if (!item.isEntity) item.query.toLowerCase(),
      };
      // Append deduplicated local fallback history items when input is empty or matches.
      for (final local in _buildLocalHistorySuggestions(trimmed)) {
        if (seenLower.add(local.query.toLowerCase())) {
          merged.add(local);
        }
      }
      _suggestions = List<SearchSuggestionItem>.unmodifiable(merged);
      _suggestionsLoading = false;
      _notify();
    } catch (_) {
      if (gen != _suggestionGeneration || _disposed) return;
      _suggestions = _buildLocalHistorySuggestions(trimmed);
      _suggestionsLoading = false;
      _notify();
    }
  }

  /// Removes a history entry from both local fallback history and (when authenticated
  /// with a [feedbackToken]) the user's real YouTube Music search history via `/feedback`.
  Future<bool> removeSearchHistoryItem(SearchSuggestionItem item) async {
    final lower = item.query.trim().toLowerCase();
    _recentQueries.removeWhere((q) => q.toLowerCase() == lower);
    _suggestions = List<SearchSuggestionItem>.unmodifiable(
      _suggestions.where(
        (s) => !(s.isHistory && s.query.trim().toLowerCase() == lower),
      ),
    );
    _notify();
    unawaited(_persistLocalHistory());

    final token = item.feedbackToken;
    if (token != null && token.isNotEmpty) {
      return _searchAdapter.deleteSearchHistoryItem(token);
    }
    return true;
  }

  int _historyGeneration = 0;
  void clearAccountResults() {
    _historyGeneration++;
    _recentQueries.clear();
    _hasServerHistory = false;
    _suggestionGeneration++;
    _suggestionsLoading = false;
    _suggestions = const [];
    clear();
  }

  void clear() {
    _generation++;
    _query = '';
    _isLoading = false;
    _isLoadingMore = false;
    _error = null;
    _loadMoreError = null;
    _topResult = null;
    _topResultSubItems = const [];
    _shelves = const [];
    _spellCorrection = null;
    _continuation = null;
    _notify();
  }

  void removeRecentQuery(String query) {
    final lower = query.trim().toLowerCase();
    _recentQueries.removeWhere((q) => q.toLowerCase() == lower);
    _notify();
    unawaited(_persistLocalHistory());
  }

  List<SearchSuggestionItem> _buildLocalHistorySuggestions(String filter) {
    final lower = filter.toLowerCase();
    return _recentQueries
        .where((q) => lower.isEmpty || q.toLowerCase().contains(lower))
        .map(
          (q) => SearchSuggestionItem(
            query: q,
            runs: [SearchSuggestionRun(text: q)],
            isHistory: true,
          ),
        )
        .toList(growable: false);
  }

  void _prependHistorySuggestion(String query) {
    final lower = query.toLowerCase();
    final updated = <SearchSuggestionItem>[
      SearchSuggestionItem(
        query: query,
        runs: [SearchSuggestionRun(text: query)],
        isHistory: true,
      ),
      for (final s in _suggestions)
        if (!(s.isHistory && s.query.toLowerCase() == lower)) s,
    ];
    _suggestions = List<SearchSuggestionItem>.unmodifiable(updated);
  }

  void _recordRecentQuery(String query) {
    _recentQueries.removeWhere((q) => q.toLowerCase() == query.toLowerCase());
    _recentQueries.insert(0, query);
    if (_recentQueries.length > _maxLocalHistory) {
      _recentQueries.removeRange(_maxLocalHistory, _recentQueries.length);
    }
    unawaited(_persistLocalHistory());
  }

  Future<void> _persistLocalHistory() async {
    final store = _settingsStore;
    if (store == null) return;
    try {
      _historyGeneration++;
      await store.writeAll({_localHistoryKey: List<String>.of(_recentQueries)});
    } catch (_) {}
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
