/// Home feed state and pagination commands (`CONTRACTS.md` §6.3).
///
/// Ownership: `lib/state/`. Foundation-only reactivity (`ChangeNotifier`).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/home_adapter.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/queue_state.dart';

final class HomeState extends ChangeNotifier {
  HomeState({
    required this._homeAdapter,
    required this._queueState,
    this._settingsStore,
    this._onRowsDiscovered,
  });

  static const String _cachedHomeFeedKey = 'cachedHomeFeed';
  static const int _maxCachedRows = 5;
  static const int _maxCachedItemsPerRow = 20;
  static const int _maxAutoContinuationPages = 6;
  static const int _quickAccessPageSize = 9;

  /// Tier-1 personal replay shelves (always prioritized ahead of Quick picks
  /// so YouTube Music row shuffling never replaces personal replay tracks).
  static const Set<String> replayQuickAccessShelfKeys = {
    'shelf:listen_again',
    'shelf:replay',
    'shelf:keep_listening',
    'shelf:jump_back_in',
    'shelf:on_repeat',
    'shelf:recently_played',
  };

  /// Tier-2 personal discovery/library shelves used to supplement Tier 1.
  static const Set<String> secondaryQuickAccessShelfKeys = {
    'shelf:quick_picks',
    'shelf:your_top_songs',
    'shelf:favorites',
    'shelf:forgotten_favorites',
    'shelf:from_your_library',
  };

  static bool _hasCompleteQuickAccessPage(List<FeedRow> rows) {
    var count = 0;
    final seen = <String>{};
    for (final row in rows) {
      final canonical = HomeShelfKey.canonicalKeyForTitle(row.title);
      if (!replayQuickAccessShelfKeys.contains(canonical) &&
          !secondaryQuickAccessShelfKeys.contains(canonical)) {
        continue;
      }
      for (final item in row.items) {
        final id = switch (item) {
          FeedTrack(:final track) => track.videoId,
          FeedPlaylist(:final browseId) => browseId,
          FeedAlbum(:final browseId) => browseId,
          FeedArtist() => null,
        };
        if (id == null || id.isEmpty || !seen.add(id)) continue;
        count++;
        if (count >= _quickAccessPageSize) return true;
      }
    }
    return false;
  }

  final HomeAdapter _homeAdapter;
  final QueueState _queueState;
  final SettingsStore? _settingsStore;
  final void Function(List<FeedRow> rows)? _onRowsDiscovered;

  HomeSnapshot _snapshot = HomeSnapshot.initial;
  HomeFeed? _unfilteredFeed;
  List<FeedRow>? _quickAccessPage1Rows;
  CommandResult? _lastResult;
  int _generation = 0;
  int _moodGeneration = 0;
  int _refreshEpoch = 0;
  int _initialPageRowCount = 0;
  String? _cacheAccountId;
  bool _isShowingCachedFeed = false;
  bool _disposed = false;
  Future<void>? _cacheWriteChain;

  String get _accountHomeCacheKey => _cacheAccountId == null
      ? _cachedHomeFeedKey
      : '$_cachedHomeFeedKey.$_cacheAccountId';

  /// True when the current feed was restored from the local startup cache and
  /// has not yet been replaced by a live network fetch in this session.
  bool get isShowingCachedFeed => _isShowingCachedFeed;

  /// Monotonic counter incremented only when a fresh top-level Home feed or
  /// mood filter finishes loading — never on background continuation appends
  /// or silent startup warmups that keep the cached Quick Access anchored.
  int get refreshEpoch => _refreshEpoch;

  /// Row count returned by Page 1 of the current Home feed, before background
  /// continuation shelves are appended.
  int get initialPageRowCount => _initialPageRowCount;

  /// Stable Page-1 rows backing Quick Access.
  ///
  /// When a complete cached Quick Access page was already rendered on Frame 0,
  /// the silent post-splash background refresh keeps these rows anchored so
  /// Quick Access never flashes or swaps tracks right after Sona opens. A
  /// manual refresh, account switch, or mood filter updates them immediately.
  List<FeedRow> get quickAccessPage1Rows {
    final anchored = _quickAccessPage1Rows;
    if (anchored != null && anchored.isNotEmpty) {
      return anchored;
    }
    final feed = _snapshot.feed;
    if (feed == null || feed.rows.isEmpty) return const <FeedRow>[];
    if (_initialPageRowCount > 0 && _initialPageRowCount <= feed.rows.length) {
      return feed.rows.take(_initialPageRowCount).toList(growable: false);
    }
    return feed.rows;
  }

  void clearAccountFeed() {
    _generation++;
    _moodGeneration++;
    _refreshEpoch++;
    _initialPageRowCount = 0;
    _unfilteredFeed = null;
    _quickAccessPage1Rows = null;
    _snapshot = HomeSnapshot.initial;
    _lastResult = null;
    _isShowingCachedFeed = false;
    notifyListeners();
  }

  /// Restores the last persisted Home feed snapshot for [accountId] so
  /// Quick Access and top shelves render on Frame 0 without waiting for
  /// network or blocking the startup splash animation.
  Future<bool> restoreCachedFeed({String? accountId}) async {
    _cacheAccountId = accountId;
    final store = _settingsStore;
    if (store == null ||
        _disposed ||
        accountId == null ||
        accountId.isEmpty ||
        _snapshot.feed != null) {
      return false;
    }
    final generation = _generation;
    try {
      final stored = await store.readAll();
      if (_disposed ||
          generation != _generation ||
          _snapshot.feed != null ||
          _cacheAccountId != accountId) {
        return false;
      }
      final raw = stored[_accountHomeCacheKey];
      if (raw is! Map) return false;
      final restored = _decodeCachedFeed(raw);
      if (restored == null || restored.rows.isEmpty) return false;
      _unfilteredFeed = restored;
      _quickAccessPage1Rows = restored.rows;
      _initialPageRowCount = restored.rows.length;
      _snapshot = HomeSnapshot(
        loading: false,
        feed: restored,
        moodChips: restored.moodChips,
      );
      _isShowingCachedFeed = true;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> flushPendingCache() async {
    final pending = _cacheWriteChain;
    if (pending == null) return;
    try {
      await pending;
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }

  HomeSnapshot get snapshot => _snapshot;
  HomeFeed? get unfilteredFeed => _unfilteredFeed ?? _snapshot.feed;
  String get phaseLabel =>
      'Phase 1-2 (InnerTube WEB_REMIX home feed & playback)';
  CommandResult? get lastResult => _lastResult;

  Future<CommandResult> refresh({bool silent = false}) async {
    final generation = ++_generation;
    _moodGeneration++;
    final hadFeed = _snapshot.feed != null;
    if (!silent || !hadFeed) {
      _snapshot = _snapshot.copyWith(
        loading: true,
        loadingMore: false,
        loadingMoodChip: false,
        clearActiveMoodChip: true,
        clearError: true,
      );
      notifyListeners();
    }

    try {
      final feed = await _homeAdapter.fetchHome();
      if (_disposed || generation != _generation) {
        return const CommandSuccess<void>();
      }
      final wasSilentStartupRefresh = silent && hadFeed && _isShowingCachedFeed;
      final keepAnchoredQuickAccess =
          wasSilentStartupRefresh &&
          _quickAccessPage1Rows != null &&
          _hasCompleteQuickAccessPage(_quickAccessPage1Rows!);

      _unfilteredFeed = feed;
      _initialPageRowCount = feed.rows.length;
      if (!keepAnchoredQuickAccess) {
        _quickAccessPage1Rows = feed.rows;
        _refreshEpoch++;
      }
      _snapshot = HomeSnapshot(
        loading: false,
        feed: feed,
        moodChips: feed.moodChips,
      );
      _isShowingCachedFeed = false;
      final result = CommandSuccess<int>(feed.rows.length);
      _lastResult = result;
      notifyListeners();
      _onRowsDiscovered?.call(feed.rows);
      await _persistCachedFeed(feed);
      if (feed.continuation != null && feed.continuation!.isNotEmpty) {
        unawaited(_autoFetchContinuations(generation, feed));
      }
      return result;
    } catch (e) {
      if (_disposed || generation != _generation) {
        return const CommandSuccess<void>();
      }
      final failure = mapInnerTubeException(e);
      if (!silent || !hadFeed) {
        _snapshot = _snapshot.copyWith(loading: false, error: failure);
        notifyListeners();
      }
      final result = CommandFailure(failure);
      _lastResult = result;
      return result;
    }
  }

  /// Automatically fetches remaining YouTube Music Home continuation pages in
  /// the background so every shelf in the user's feed is discovered and cached.
  ///
  /// Commits accumulated continuation pages in a SINGLE notification once the
  /// background batch finishes so top Home shelves never flicker/rebuild up to
  /// 6 times in a row while the user is browsing.
  Future<void> _autoFetchContinuations(int generation, HomeFeed initial) async {
    var currentFeed = initial;
    var appendedAny = false;
    var clearedContinuation = false;
    final seenTokens = <String>{};
    for (var page = 0; page < _maxAutoContinuationPages; page++) {
      if (_disposed ||
          generation != _generation ||
          _snapshot.activeMoodChipParams != null) {
        return;
      }
      final token = currentFeed.continuation?.trim() ?? '';
      if (token.isEmpty || !seenTokens.add(token)) break;
      try {
        final nextPage = await _homeAdapter.fetchContinuation(token);
        if (_disposed ||
            generation != _generation ||
            _snapshot.activeMoodChipParams != null) {
          return;
        }
        if (nextPage.rows.isEmpty) {
          currentFeed = HomeFeed(
            rows: currentFeed.rows,
            continuation: null,
            moodChips: currentFeed.moodChips,
          );
          clearedContinuation = true;
          break;
        }
        currentFeed = HomeFeed(
          rows: List<FeedRow>.unmodifiable([
            ...currentFeed.rows,
            ...nextPage.rows,
          ]),
          continuation: nextPage.continuation,
          moodChips: currentFeed.moodChips.isNotEmpty
              ? currentFeed.moodChips
              : nextPage.moodChips,
        );
        appendedAny = true;
      } catch (_) {
        // Keep all already-loaded shelves intact if a continuation request fails.
        break;
      }
    }

    if (_disposed ||
        generation != _generation ||
        _snapshot.activeMoodChipParams != null) {
      return;
    }
    if (!appendedAny && !clearedContinuation) return;

    _unfilteredFeed = currentFeed;
    _snapshot = _snapshot.copyWith(
      feed: currentFeed,
      moodChips: currentFeed.moodChips,
    );
    notifyListeners();
    if (appendedAny) {
      _onRowsDiscovered?.call(currentFeed.rows);
    }
  }

  /// Toggles a YouTube Music Home mood/genre filter chip. Clicking the active
  /// chip again clears the filter and restores the normal unfiltered feed.
  Future<CommandResult> selectMoodChip(HomeMoodChip chip) async {
    if (_disposed) return const CommandSuccess<void>();
    if (_snapshot.activeMoodChipParams == chip.params) {
      return clearMoodFilter();
    }

    final moodGen = ++_moodGeneration;
    final currentChips = _snapshot.moodChips.isNotEmpty
        ? _snapshot.moodChips
        : (_unfilteredFeed?.moodChips ?? const <HomeMoodChip>[]);
    final updatedChips = [
      for (final c in currentChips)
        c.copyWith(isSelected: c.params == chip.params),
    ];

    _snapshot = _snapshot.copyWith(
      loadingMoodChip: true,
      activeMoodChipParams: chip.params,
      moodChips: List<HomeMoodChip>.unmodifiable(updatedChips),
      clearError: true,
    );
    notifyListeners();

    try {
      final filtered = await _homeAdapter.fetchHome(params: chip.params);
      if (_disposed || moodGen != _moodGeneration) {
        return const CommandSuccess<void>();
      }
      final nextChips = filtered.moodChips.isNotEmpty
          ? [
              for (final c in filtered.moodChips)
                c.copyWith(isSelected: c.params == chip.params || c.isSelected),
            ]
          : updatedChips;
      _refreshEpoch++;
      _snapshot = HomeSnapshot(
        loading: false,
        loadingMore: false,
        loadingMoodChip: false,
        feed: filtered,
        moodChips: List<HomeMoodChip>.unmodifiable(nextChips),
        activeMoodChipParams: chip.params,
      );
      final result = CommandSuccess<int>(filtered.rows.length);
      _lastResult = result;
      notifyListeners();
      return result;
    } catch (e) {
      if (_disposed || moodGen != _moodGeneration) {
        return const CommandSuccess<void>();
      }
      final failure = mapInnerTubeException(e);
      _snapshot = _snapshot.copyWith(loadingMoodChip: false, error: failure);
      final result = CommandFailure(failure);
      _lastResult = result;
      notifyListeners();
      return result;
    }
  }

  /// Clears any active mood/genre chip filter and restores the normal Home feed.
  Future<CommandResult> clearMoodFilter() async {
    if (_disposed) return const CommandSuccess<void>();
    if (_snapshot.activeMoodChipParams == null && !_snapshot.loadingMoodChip) {
      return const CommandSuccess<void>();
    }
    _moodGeneration++;
    final restored = _unfilteredFeed;
    final clearedChips = [
      for (final c in (restored?.moodChips ?? _snapshot.moodChips))
        c.copyWith(isSelected: false),
    ];
    if (restored != null) {
      _refreshEpoch++;
      _snapshot = HomeSnapshot(
        loading: false,
        loadingMore: false,
        loadingMoodChip: false,
        feed: restored,
        moodChips: List<HomeMoodChip>.unmodifiable(clearedChips),
      );
      notifyListeners();
      return CommandSuccess<int>(restored.rows.length);
    }
    return refresh();
  }

  Future<void> _persistCachedFeed(HomeFeed feed) {
    final store = _settingsStore;
    final accountId = _cacheAccountId;
    if (store == null ||
        _disposed ||
        accountId == null ||
        accountId.isEmpty ||
        feed.rows.isEmpty) {
      return Future<void>.value();
    }
    final storageKey = _accountHomeCacheKey;
    final encoded = _encodeCachedFeed(feed);
    Future<void> write() async {
      if (_disposed) return;
      try {
        await store.writeAll({storageKey: encoded});
      } catch (_) {
        // Best-effort offline startup feed cache.
      }
    }

    final previous = _cacheWriteChain;
    late final Future<void> next;
    next =
        (previous == null
                ? write()
                : previous.catchError((_) {}).then((_) => write()))
            .whenComplete(() {
              if (identical(_cacheWriteChain, next)) {
                _cacheWriteChain = null;
              }
            });
    _cacheWriteChain = next;
    return next;
  }

  static String? _bestThumbUrl(List<Thumbnail> thumbs) {
    if (thumbs.isEmpty) return null;
    final sorted = List<Thumbnail>.of(thumbs)
      ..sort((a, b) => b.width.compareTo(a.width));
    final url = sorted.first.url.trim();
    return url.isEmpty ? null : url;
  }

  static Map<String, dynamic> _encodeCachedFeed(HomeFeed feed) {
    final rows = <Map<String, dynamic>>[];
    for (final row in feed.rows.take(_maxCachedRows)) {
      final items = <Map<String, dynamic>>[];
      for (final item in row.items.take(_maxCachedItemsPerRow)) {
        final encoded = switch (item) {
          FeedTrack(:final track) => {
            'k': 't',
            'v': track.videoId,
            't': track.title,
            'a': track.artists
                .map(
                  (a) => {
                    'n': a.name,
                    if (a.id != null && a.id!.isNotEmpty) 'i': a.id,
                  },
                )
                .toList(growable: false),
            if (track.album != null)
              'al': {
                'n': track.album!.name,
                if (track.album!.id != null && track.album!.id!.isNotEmpty)
                  'i': track.album!.id,
              },
            'd': track.duration.inMilliseconds,
            'u': ?_bestThumbUrl(track.thumbnails),
          },
          FeedAlbum(
            :final browseId,
            :final album,
            :final thumbnails,
            :final subtitle,
            :final artistName,
            :final artistBrowseId,
          ) =>
            {
              'k': 'al',
              'b': browseId,
              'n': album.name,
              if (album.id != null && album.id!.isNotEmpty) 'i': album.id,
              'u': ?_bestThumbUrl(thumbnails),
              if (subtitle != null && subtitle.isNotEmpty) 's': subtitle,
              if (artistName != null && artistName.isNotEmpty) 'an': artistName,
              if (artistBrowseId != null && artistBrowseId.isNotEmpty)
                'ab': artistBrowseId,
            },
          FeedArtist(
            :final browseId,
            :final name,
            :final thumbnails,
            :final subtitle,
          ) =>
            {
              'k': 'ar',
              'b': browseId,
              'n': name,
              'u': ?_bestThumbUrl(thumbnails),
              if (subtitle != null && subtitle.isNotEmpty) 's': subtitle,
            },
          FeedPlaylist(
            :final browseId,
            :final title,
            :final thumbnails,
            :final seedVideoId,
            :final subtitle,
          ) =>
            {
              'k': 'p',
              'b': browseId,
              't': title,
              'u': ?_bestThumbUrl(thumbnails),
              if (seedVideoId != null && seedVideoId.isNotEmpty)
                'sv': seedVideoId,
              if (subtitle != null && subtitle.isNotEmpty) 's': subtitle,
            },
        };
        items.add(encoded);
      }
      if (items.isNotEmpty) {
        rows.add({'t': row.title, 'i': items});
      }
    }
    final chips = [
      for (final c in feed.moodChips)
        {
          'l': c.label,
          'p': c.params,
          if (c.deselectParams != null) 'd': c.deselectParams,
        },
    ];
    return {'v': 1, 'r': rows, if (chips.isNotEmpty) 'c': chips};
  }

  static HomeFeed? _decodeCachedFeed(Map raw) {
    final rawRows = raw['r'];
    if (rawRows is! List) return null;
    final rows = <FeedRow>[];
    for (final rawRow in rawRows) {
      if (rawRow is! Map) continue;
      final title = rawRow['t']?.toString() ?? '';
      final rawItems = rawRow['i'];
      if (rawItems is! List) continue;
      final items = <FeedItem>[];
      for (final rawItem in rawItems) {
        if (rawItem is! Map) continue;
        final kind = rawItem['k']?.toString();
        final thumbUrl = rawItem['u']?.toString().trim() ?? '';
        final thumbs = thumbUrl.isNotEmpty
            ? [Thumbnail(url: thumbUrl, width: 226, height: 226)]
            : const <Thumbnail>[];
        switch (kind) {
          case 't':
            final vid = rawItem['v']?.toString().trim() ?? '';
            final trackTitle = rawItem['t']?.toString().trim() ?? '';
            if (vid.isEmpty || trackTitle.isEmpty) continue;
            final artists = <ArtistRef>[];
            if (rawItem['a'] case final List rawArtists) {
              for (final a in rawArtists) {
                if (a is! Map) continue;
                final name = a['n']?.toString().trim() ?? '';
                if (name.isEmpty) continue;
                final id = a['i']?.toString().trim();
                artists.add(
                  ArtistRef(
                    name: name,
                    id: id == null || id.isEmpty ? null : id,
                  ),
                );
              }
            }
            AlbumRef? album;
            if (rawItem['al'] case final Map rawAlbum) {
              final alName = rawAlbum['n']?.toString().trim() ?? '';
              if (alName.isNotEmpty) {
                final alId = rawAlbum['i']?.toString().trim();
                album = AlbumRef(
                  name: alName,
                  id: alId == null || alId.isEmpty ? null : alId,
                );
              }
            }
            final durMs = rawItem['d'] is num
                ? (rawItem['d'] as num).toInt()
                : 0;
            items.add(
              FeedTrack(
                track: Track(
                  videoId: vid,
                  title: trackTitle,
                  artists: artists,
                  album: album,
                  duration: Duration(milliseconds: durMs < 0 ? 0 : durMs),
                  thumbnails: thumbs,
                ),
              ),
            );
          case 'al':
            final browseId = rawItem['b']?.toString().trim() ?? '';
            final name = rawItem['n']?.toString().trim() ?? '';
            if (browseId.isEmpty || name.isEmpty) continue;
            final id = rawItem['i']?.toString().trim();
            items.add(
              FeedAlbum(
                browseId: browseId,
                album: AlbumRef(
                  name: name,
                  id: id == null || id.isEmpty ? null : id,
                ),
                thumbnails: thumbs,
                subtitle: rawItem['s']?.toString(),
                artistName: rawItem['an']?.toString(),
                artistBrowseId: rawItem['ab']?.toString(),
              ),
            );
          case 'ar':
            final browseId = rawItem['b']?.toString().trim() ?? '';
            final name = rawItem['n']?.toString().trim() ?? '';
            if (browseId.isEmpty || name.isEmpty) continue;
            items.add(
              FeedArtist(
                browseId: browseId,
                name: name,
                thumbnails: thumbs,
                subtitle: rawItem['s']?.toString(),
              ),
            );
          case 'p':
            final browseId = rawItem['b']?.toString().trim() ?? '';
            final plTitle = rawItem['t']?.toString().trim() ?? '';
            if (browseId.isEmpty || plTitle.isEmpty) continue;
            items.add(
              FeedPlaylist(
                browseId: browseId,
                title: plTitle,
                thumbnails: thumbs,
                seedVideoId: rawItem['sv']?.toString(),
                subtitle: rawItem['s']?.toString(),
              ),
            );
        }
      }
      if (items.isNotEmpty) {
        rows.add(
          FeedRow(title: title, items: List<FeedItem>.unmodifiable(items)),
        );
      }
    }
    if (rows.isEmpty) return null;
    final chips = <HomeMoodChip>[];
    if (raw['c'] case final List rawChips) {
      for (final entry in rawChips) {
        if (entry is! Map) continue;
        final label = entry['l']?.toString().trim() ?? '';
        final params = entry['p']?.toString().trim() ?? '';
        if (label.isEmpty || params.isEmpty) continue;
        chips.add(
          HomeMoodChip(
            label: label,
            params: params,
            deselectParams: entry['d']?.toString().trim(),
          ),
        );
      }
    }
    return HomeFeed(
      rows: List<FeedRow>.unmodifiable(rows),
      moodChips: List<HomeMoodChip>.unmodifiable(chips),
    );
  }

  Future<CommandResult> loadMore() async {
    final generation = _generation;
    final currentFeed = _snapshot.feed;
    final token = currentFeed?.continuation;
    if (currentFeed == null || token == null || token.isEmpty) {
      const result = CommandFailure(
        InvalidState('No home feed continuation token available.'),
      );
      _lastResult = result;
      notifyListeners();
      return result;
    }
    if (_snapshot.loadingMore) {
      const result = CommandFailure(
        InvalidState('Home continuation load already in flight.'),
      );
      _lastResult = result;
      notifyListeners();
      return result;
    }

    _snapshot = _snapshot.copyWith(loadingMore: true, clearError: true);
    notifyListeners();

    try {
      final nextPage = await _homeAdapter.fetchContinuation(token);
      if (generation != _generation) return const CommandSuccess<void>();
      final mergedFeed = HomeFeed(
        rows: List<FeedRow>.unmodifiable([
          ...currentFeed.rows,
          ...nextPage.rows,
        ]),
        continuation: nextPage.continuation,
        moodChips: currentFeed.moodChips,
      );
      if (_snapshot.activeMoodChipParams == null) {
        _unfilteredFeed = mergedFeed;
        _onRowsDiscovered?.call(mergedFeed.rows);
      }
      _snapshot = _snapshot.copyWith(
        loading: false,
        loadingMore: false,
        feed: mergedFeed,
      );
      final result = CommandSuccess<int>(nextPage.rows.length);
      _lastResult = result;
      notifyListeners();
      return result;
    } catch (e) {
      if (generation != _generation) return const CommandSuccess<void>();
      final failure = mapInnerTubeException(e);
      _snapshot = _snapshot.copyWith(loadingMore: false, error: failure);
      final result = CommandFailure(failure);
      _lastResult = result;
      notifyListeners();
      return result;
    }
  }

  /// Resolves a tapped home feed item into a seed radio queue and begins playback.
  Future<CommandResult> playFromItem(FeedItem item) async {
    final Track? seedTrack = switch (item) {
      FeedTrack(:final track) => track,
      FeedPlaylist(:final seedVideoId, :final title)
          when seedVideoId != null && seedVideoId.isNotEmpty =>
        Track(videoId: seedVideoId, title: title),
      _ => null,
    };

    if (seedTrack == null) {
      final result = CommandFailure(
        Unsupported(
          'Item type ${item.runtimeType} has no direct videoId seed.',
        ),
      );
      _lastResult = result;
      notifyListeners();
      return result;
    }

    final result = await _queueState.startRadio(seedTrack, autoPlay: true);
    _lastResult = result;
    notifyListeners();
    return result;
  }
}
