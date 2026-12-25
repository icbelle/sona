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
  });

  static const String _cachedHomeFeedKey = 'cachedHomeFeed';
  static const int _maxCachedRows = 5;
  static const int _maxCachedItemsPerRow = 12;

  final HomeAdapter _homeAdapter;
  final QueueState _queueState;
  final SettingsStore? _settingsStore;

  HomeSnapshot _snapshot = HomeSnapshot.initial;
  CommandResult? _lastResult;
  int _generation = 0;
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

  void clearAccountFeed() {
    _generation++;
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
      _snapshot = HomeSnapshot(loading: false, feed: restored);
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
  String get phaseLabel =>
      'Phase 1-2 (InnerTube WEB_REMIX home feed & playback)';
  CommandResult? get lastResult => _lastResult;

  Future<CommandResult> refresh({bool silent = false}) async {
    final generation = ++_generation;
    final hadFeed = _snapshot.feed != null;
    if (!silent || !hadFeed) {
      _snapshot = _snapshot.copyWith(
        loading: true,
        loadingMore: false,
        clearError: true,
      );
      notifyListeners();
    }

    try {
      final feed = await _homeAdapter.fetchHome();
      if (_disposed || generation != _generation) {
        return const CommandSuccess<void>();
      }
      _snapshot = HomeSnapshot(loading: false, feed: feed);
      _isShowingCachedFeed = false;
      final result = CommandSuccess<int>(feed.rows.length);
      _lastResult = result;
      notifyListeners();
      await _persistCachedFeed(feed);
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
    return {'v': 1, 'r': rows};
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
    return HomeFeed(rows: List<FeedRow>.unmodifiable(rows));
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
      );
      _snapshot = HomeSnapshot(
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
