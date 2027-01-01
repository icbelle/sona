/// Explore (`FEmusic_explore`), Library (`FEmusic_library_landing`), Sidebar Playlists
/// (`FEmusic_liked_playlists`), Playlist Detail, `playlist/create`, and bidirectional
/// YouTube Music Likes (`VLLM`) sync state.
///
/// Ownership: `lib/state/`. Foundation-only reactivity (`ChangeNotifier`).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/models/models.dart';

final class LibraryState extends ChangeNotifier {
  LibraryState({
    required this._browseAdapter,
    this._onTrackDisliked,
    this._resolveArtistProfile,
    this._fetchTrackMetadata,
    this._onDiagnosticLog,
    SettingsStore? settingsStore,
    Future<CommandResult> Function(
      List<Track> tracks, {
      required bool enqueueOnly,
      String? sourceLabel,
    })?
    playOrEnqueueTracks,
  }) {
    _settingsStore = settingsStore;
    _playOrEnqueueTracks = playOrEnqueueTracks;
  }

  static const String _pinnedSidebarKey = 'pinnedSidebarPlaylists';
  static const String _cachedSidebarPlaylistsKey = 'cachedSidebarPlaylists';
  static const String _legacyPinOwnerKey = 'pinnedSidebarPlaylistsLegacyOwner';
  static const String _playlistTrackIdsKey = 'playlistTrackIdsCache';

  String? _sidebarAccountId;

  String get _accountPinsKey => _sidebarAccountId == null
      ? _pinnedSidebarKey
      : '$_pinnedSidebarKey.$_sidebarAccountId';

  String get _accountCachedPlaylistsKey => _sidebarAccountId == null
      ? _cachedSidebarPlaylistsKey
      : '$_cachedSidebarPlaylistsKey.$_sidebarAccountId';

  String get _accountPlaylistTrackIdsKey => _sidebarAccountId == null
      ? _playlistTrackIdsKey
      : '$_playlistTrackIdsKey.$_sidebarAccountId';

  final BrowseAdapter _browseAdapter;
  Future<void> Function(Track track)? _onTrackDisliked;
  final Future<ArtistProfileCacheEntry?> Function(String artistName)?
  _resolveArtistProfile;
  final Future<Track?> Function(String videoId)? _fetchTrackMetadata;
  final void Function(String line)? _onDiagnosticLog;
  late final SettingsStore? _settingsStore;
  late final Future<CommandResult> Function(
    List<Track> tracks, {
    required bool enqueueOnly,
    String? sourceLabel,
  })?
  _playOrEnqueueTracks;
  bool _disposed = false;
  int _accountGeneration = 0;
  HomeFeed? _listeningHistory;
  final _consumedHistoryTokens = <String>{};
  bool _loadingHistory = false;
  bool _historyFailed = false;
  String? _failedHistoryToken;
  int _historyRequest = 0;

  HomeFeed? get listeningHistory => _listeningHistory;
  bool get loadingHistory => _loadingHistory;
  bool get historyFailed => _historyFailed;
  bool get hasMoreHistory =>
      _listeningHistory?.continuation?.isNotEmpty == true;

  Future<void> refreshListeningHistory() => _loadHistory(null);
  Future<void> retryHistory() async {
    if (_historyFailed && !_loadingHistory) {
      await _loadHistory(_failedHistoryToken);
    }
  }

  Future<void> loadMoreHistory() async {
    if (_loadingHistory || !hasMoreHistory) return;
    await _loadHistory(_listeningHistory!.continuation);
  }

  Future<void> _loadHistory(String? token) async {
    if (_disposed) return;
    final generation = _accountGeneration;
    final request = ++_historyRequest;
    bool stale() =>
        _disposed ||
        generation != _accountGeneration ||
        request != _historyRequest;
    _loadingHistory = true;
    _historyFailed = false;
    _notify();
    try {
      final page = await _browseAdapter.fetchListeningHistory(
        continuation: token,
      );
      if (stale()) return;
      if (token == null) {
        _consumedHistoryTokens.clear();
      } else {
        _consumedHistoryTokens.add(token);
      }
      final next = page.continuation?.trim();
      // Multiple listens to the same recording are distinct history entries.
      _listeningHistory = HomeFeed(
        rows: List.unmodifiable([
          if (token != null) ...?_listeningHistory?.rows,
          ...page.rows,
        ]),
        continuation: _consumedHistoryTokens.contains(next) ? null : next,
      );
    } catch (_) {
      if (!stale()) {
        _historyFailed = true;
        _failedHistoryToken = token;
      }
    } finally {
      if (!stale()) {
        _loadingHistory = false;
        _notify();
      }
    }
  }

  // Explore feed
  HomeFeed? _exploreFeed;
  bool _exploreLoading = false;
  bool _exploreLoadingMore = false;
  AppFailure? _exploreError;

  // Library landing feed
  HomeFeed? _libraryFeed;
  bool _libraryLoading = false;
  AppFailure? _libraryError;

  // Library category collections (Albums, Artists, Songs) with pagination & race guards
  List<LibraryAlbum> _libraryAlbums = const [];
  bool _libraryAlbumsLoading = false;
  bool _libraryAlbumsLoadingMore = false;
  String? _libraryAlbumsContinuation;
  AppFailure? _libraryAlbumsError;
  int _libraryAlbumsGeneration = 0;

  List<LibraryArtist> _libraryArtists = const [];
  List<LibraryArtist> _followedArtists = const [];
  bool _libraryArtistsLoading = false;
  bool _libraryArtistsLoadingMore = false;
  String? _libraryArtistsContinuation;
  AppFailure? _libraryArtistsError;
  int _libraryArtistsGeneration = 0;

  List<LibrarySong> _librarySongs = const [];
  bool _librarySongsLoading = false;
  bool _librarySongsLoadingMore = false;
  String? _librarySongsContinuation;
  AppFailure? _librarySongsError;
  int _librarySongsGeneration = 0;

  // Preserved Library navigation & interaction state (`§18`)
  LibraryCategory? activeLibraryCategory;
  String librarySearchQuery = '';
  LibraryPlaylistSubFilter playlistSubFilter = LibraryPlaylistSubFilter.all;
  LibraryAlbumSubFilter albumSubFilter = LibraryAlbumSubFilter.all;
  LibraryArtistSubFilter artistSubFilter = LibraryArtistSubFilter.all;
  LibraryDownloadsSubFilter downloadsSubFilter = LibraryDownloadsSubFilter.all;
  LibraryLocalGrouping localGrouping = LibraryLocalGrouping.songs;
  final Map<LibraryCategory, double> libraryScrollOffsets = {};

  // Sidebar / saved playlists + user-pinned sidebar playlists
  List<LibraryPlaylist> _playlists = const [];
  int _playlistRevision = 0;
  final _playlistDescriptions = <String, String>{};
  String? playlistDescription(String id) => _playlistDescriptions[id];
  final _playlistPrivacies = <String, String>{};
  String? playlistPrivacy(String id) => _playlistPrivacies[id];
  final _writingPlaylists = <String>{};
  bool writingPlaylist(String id) => _writingPlaylists.contains(id);
  final Map<String, List<String>> _playlistTrackIds = <String, List<String>>{};
  Future<void>? _trackIdsWriteChain;
  Future<void>? _cachedPlaylistsWriteChain;
  bool _hasPersistedCachedPlaylists = false;
  bool _playlistsLoading = false;
  AppFailure? _playlistsError;
  final List<PinnedSidebarPlaylist> _pinnedSidebarPlaylists = [];
  String? _loadingPlayPlaylistId;
  int _pinEventCount = 0;
  ({LibraryPlaylist playlist, bool pinned})? _lastPinEvent;

  // Active opened playlist detail (instant page 1 + background continuation)
  LibraryPlaylist? _activePlaylist;
  List<Track> _activePlaylistTracks = const [];
  bool _activePlaylistLoading = false;
  bool _activePlaylistLoadingMore = false;
  AppFailure? _activePlaylistError;
  int _activePlaylistGeneration = 0;
  String? _activePlaylistContinuation;
  bool _activePlaylistContinuationUsesNext = false;
  int _activePlaylistPagesFetched = 0;
  final Set<String> _activePlaylistSeenTokens = <String>{};
  final Set<String> _activePlaylistSeenSetVideoIds = <String>{};
  final Set<String> _activePlaylistSeenVideoIds = <String>{};
  Future<CommandResult>? _activePlaylistFirstPageFuture;
  Future<void>? _activePlaylistContinuationFuture;

  // Bidirectional YouTube Music likes (`VLLM`) + session dislikes
  final Set<String> _likedVideoIds = <String>{};
  final Set<String> _dislikedVideoIds = <String>{};
  List<Track> _likedTracksCache = const [];
  bool _hydratingLikes = false;
  String? _lastRatingError;
  int _dislikeEventCount = 0;
  Track? _lastDislikedTrack;

  // Active opened artist page (`ArtistDetailScreen`)
  ArtistPage? _activeArtist;
  bool _activeArtistLoading = false;
  AppFailure? _activeArtistError;
  String? _activeArtistRequestedName;
  String? _requestedArtistId;
  int _artistOpenRequestCount = 0;
  int _artistGeneration = 0;
  String? _lastArtistSearchFallbackQuery;
  final Map<String, ArtistProfileCacheEntry> _artistLookupCache = {};

  bool _creatingPlaylist = false;
  CommandResult? _lastResult;

  void attachDislikeHandler(Future<void> Function(Track track) handler) {
    _onTrackDisliked = handler;
  }

  Set<String> get likedVideoIds => Set<String>.unmodifiable(_likedVideoIds);
  List<Track> get likedTracks => List<Track>.unmodifiable(_likedTracksCache);
  Set<String> get dislikedVideoIds =>
      Set<String>.unmodifiable(_dislikedVideoIds);
  bool get hydratingLikes => _hydratingLikes;
  String? get lastRatingError => _lastRatingError;
  int get dislikeEventCount => _dislikeEventCount;
  Track? get lastDislikedTrack => _lastDislikedTrack;

  bool isLiked(String videoId) => _likedVideoIds.contains(videoId);
  bool isDisliked(String videoId) => _dislikedVideoIds.contains(videoId);

  TrackRating ratingFor(String videoId) {
    if (_likedVideoIds.contains(videoId)) return TrackRating.liked;
    if (_dislikedVideoIds.contains(videoId)) return TrackRating.disliked;
    return TrackRating.none;
  }

  HomeFeed? get exploreFeed => _exploreFeed;
  bool get exploreLoading => _exploreLoading;
  bool get exploreLoadingMore => _exploreLoadingMore;
  AppFailure? get exploreError => _exploreError;

  HomeFeed? get libraryFeed => _libraryFeed;
  bool get libraryLoading => _libraryLoading;
  AppFailure? get libraryError => _libraryError;

  List<LibraryAlbum> get libraryAlbums => _libraryAlbums;
  bool get libraryAlbumsLoading => _libraryAlbumsLoading;
  bool get libraryAlbumsLoadingMore => _libraryAlbumsLoadingMore;
  bool get libraryAlbumsHasMore =>
      _libraryAlbumsContinuation != null &&
      _libraryAlbumsContinuation!.isNotEmpty;
  AppFailure? get libraryAlbumsError => _libraryAlbumsError;

  List<LibraryArtist> get libraryArtists => _libraryArtists;
  List<LibraryArtist> get followedArtists => _followedArtists;
  bool get libraryArtistsLoading => _libraryArtistsLoading;
  bool get libraryArtistsLoadingMore => _libraryArtistsLoadingMore;
  bool get libraryArtistsHasMore =>
      _libraryArtistsContinuation != null &&
      _libraryArtistsContinuation!.isNotEmpty;
  AppFailure? get libraryArtistsError => _libraryArtistsError;

  /// Combined deduplicated library & followed artists with up-to-date follow flag.
  List<LibraryArtist> get allLibraryArtists {
    final byKey = <String, LibraryArtist>{};
    for (final a in _followedArtists) {
      final k = a.browseId.isNotEmpty
          ? a.browseId.toLowerCase()
          : a.name.toLowerCase();
      final sub = isSubscribed(a.browseId);
      byKey[k] = a.copyWith(isFollowed: sub ?? true);
    }
    for (final a in _libraryArtists) {
      final k = a.browseId.isNotEmpty
          ? a.browseId.toLowerCase()
          : a.name.toLowerCase();
      final existing = byKey[k];
      final sub = isSubscribed(a.browseId);
      if (existing != null) {
        byKey[k] = existing.copyWith(
          isFollowed: sub ?? existing.isFollowed,
          libraryTrackCount: a.libraryTrackCount ?? existing.libraryTrackCount,
          thumbnails: existing.thumbnails.isNotEmpty
              ? existing.thumbnails
              : a.thumbnails,
        );
      } else {
        byKey[k] = a.copyWith(isFollowed: sub ?? a.isFollowed);
      }
    }
    return List<LibraryArtist>.unmodifiable(byKey.values);
  }

  List<LibrarySong> get librarySongs => _librarySongs;
  bool get librarySongsLoading => _librarySongsLoading;
  bool get librarySongsLoadingMore => _librarySongsLoadingMore;
  bool get librarySongsHasMore =>
      _librarySongsContinuation != null &&
      _librarySongsContinuation!.isNotEmpty;
  AppFailure? get librarySongsError => _librarySongsError;

  List<LibraryPlaylist> get playlists => _playlists;
  bool get playlistsLoading => _playlistsLoading;
  AppFailure? get playlistsError => _playlistsError;
  List<PinnedSidebarPlaylist> get pinnedSidebarPlaylists =>
      List<PinnedSidebarPlaylist>.unmodifiable(_pinnedSidebarPlaylists);
  String? get loadingPlayPlaylistId => _loadingPlayPlaylistId;
  int get pinEventCount => _pinEventCount;
  ({LibraryPlaylist playlist, bool pinned})? get lastPinEvent => _lastPinEvent;

  static String _canonicalPlaylistKey(String id) {
    final trimmed = id.trim();
    if (trimmed == 'VLLM' || trimmed == 'LM') return 'LM';
    return trimmed.startsWith('VL') ? trimmed.substring(2) : trimmed;
  }

  bool isPinnedToSidebar(String browseIdOrPlaylistId) {
    final key = _canonicalPlaylistKey(browseIdOrPlaylistId);
    return _pinnedSidebarPlaylists.any(
      (p) => _canonicalPlaylistKey(p.browseId) == key,
    );
  }

  bool isUserPinnedToSidebar(String browseIdOrPlaylistId) =>
      isPinnedToSidebar(browseIdOrPlaylistId);

  /// Returns `true` when [playlistIdOrBrowseId] has at least one known track
  /// and every known track satisfies [isTrackDownloaded].
  bool isPlaylistFullyDownloaded(
    String playlistIdOrBrowseId,
    bool Function(String videoId) isTrackDownloaded,
  ) {
    final key = _canonicalPlaylistKey(playlistIdOrBrowseId);
    if (key.isEmpty) return false;
    if (_activePlaylist != null &&
        _canonicalPlaylistKey(_activePlaylist!.browseId) == key &&
        activePlaylistHasMore) {
      return false;
    }
    List<String>? ids = _playlistTrackIds[key];
    if ((ids == null || ids.isEmpty) &&
        _activePlaylist != null &&
        _canonicalPlaylistKey(_activePlaylist!.browseId) == key &&
        _activePlaylistTracks.isNotEmpty) {
      ids = _activePlaylistTracks
          .map((t) => t.videoId.trim())
          .where((id) => id.isNotEmpty)
          .toList(growable: false);
    } else if ((ids == null || ids.isEmpty) &&
        key == 'LM' &&
        _likedTracksCache.isNotEmpty) {
      ids = _likedTracksCache
          .map((t) => t.videoId.trim())
          .where((id) => id.isNotEmpty)
          .toList(growable: false);
    }
    if (ids == null || ids.isEmpty) return false;
    return ids.every(isTrackDownloaded);
  }

  Future<void> _recordPlaylistTrackIds(
    String playlistIdOrBrowseId,
    Iterable<Track> tracks,
  ) async {
    final key = _canonicalPlaylistKey(playlistIdOrBrowseId);
    if (key.isEmpty) return;
    final next = <String>[];
    final seen = <String>{};
    for (final track in tracks) {
      final vid = track.videoId.trim();
      if (vid.isNotEmpty && seen.add(vid)) {
        next.add(vid);
      }
    }
    final prev = _playlistTrackIds[key];
    if (prev == null && next.isEmpty) {
      return;
    }
    if (prev != null &&
        prev.length == next.length &&
        List.generate(prev.length, (i) => prev[i] == next[i]).every((e) => e)) {
      return;
    }
    if (next.isEmpty) {
      _playlistTrackIds.remove(key);
    } else {
      _playlistTrackIds[key] = List<String>.unmodifiable(next);
    }
    await _persistPlaylistTrackIds();
  }

  Future<void> _persistPlaylistTrackIds() {
    final store = _settingsStore;
    if (store == null || _disposed) return Future<void>.value();
    final storageKey = _accountPlaylistTrackIdsKey;
    final snapshot = <String, List<String>>{
      for (final entry in _playlistTrackIds.entries)
        entry.key: List<String>.of(entry.value),
    };
    Future<void> write() async {
      if (_disposed) return;
      try {
        await store.writeAll({storageKey: snapshot});
      } catch (_) {
        // Best-effort offline cache persistence.
      }
    }

    final previous = _trackIdsWriteChain;
    late final Future<void> next;
    next =
        (previous == null
                ? write()
                : previous.catchError((_) {}).then((_) => write()))
            .whenComplete(() {
              if (identical(_trackIdsWriteChain, next)) {
                _trackIdsWriteChain = null;
              }
            });
    _trackIdsWriteChain = next;
    return next;
  }

  /// Sidebar ordering:
  /// 1. Explicitly user-pinned playlists at the top (marked `isPinned: true`).
  /// 2. Remaining unpinned playlists underneath (marked `isPinned: false`),
  ///    deduplicated by canonical `playlistId`.
  List<LibraryPlaylist> get orderedSidebarPlaylists {
    final out = <LibraryPlaylist>[];
    final seen = <String>{};

    // 1. User-pinned playlists at the top
    for (final pinned in _pinnedSidebarPlaylists) {
      final key = _canonicalPlaylistKey(pinned.browseId);
      if (key.isEmpty || !seen.add(key)) continue;
      // Prefer richer live metadata if this playlist is also in `_playlists`.
      LibraryPlaylist? live;
      for (final pl in _playlists) {
        if (_canonicalPlaylistKey(pl.browseId) == key) {
          live = pl;
          break;
        }
      }
      if (live != null) {
        out.add(live.copyWith(isPinned: true));
      } else {
        out.add(pinned.toLibraryPlaylist());
      }
    }

    // 2. Remaining unpinned playlists underneath (including Liked Music when unpinned)
    for (final pl in _playlists) {
      final key = _canonicalPlaylistKey(pl.browseId);
      if (seen.add(key)) {
        out.add(pl.copyWith(isPinned: false));
      }
    }

    return List<LibraryPlaylist>.unmodifiable(out);
  }

  /// Restores user-pinned sidebar playlists from `SqliteSettingsStore` (no schema bump).
  Future<void> restorePinnedSidebarPlaylists({
    String? accountId,
    bool migrateLegacy = false,
  }) async {
    final generation = _accountGeneration;
    _sidebarAccountId = accountId;
    final key = _accountPinsKey;
    final store = _settingsStore;
    if (store == null || _disposed) return;
    try {
      final stored = await store.readAll();
      if (_disposed || generation != _accountGeneration) return;
      final owner = stored[_legacyPinOwnerKey];
      final migrating = migrateLegacy && accountId != null && owner == null;
      final raw = key == _pinnedSidebarKey && owner != null
          ? stored['$_pinnedSidebarKey.anonymous']
          : stored[key] ?? (migrating ? stored[_pinnedSidebarKey] : null);
      _pinnedSidebarPlaylists.clear();
      if (raw is List) {
        final seen = <String>{};
        for (final entry in raw) {
          if (entry is! Map) continue;
          final parsed = PinnedSidebarPlaylist.fromJson(
            Map<String, dynamic>.from(entry),
          );
          final key = _canonicalPlaylistKey(parsed.browseId);
          if (key.isNotEmpty && seen.add(key)) {
            _pinnedSidebarPlaylists.add(parsed);
          }
        }
      }
      _playlistTrackIds.clear();
      final rawTrackMap = stored[_accountPlaylistTrackIdsKey];
      if (rawTrackMap is Map) {
        for (final entry in rawTrackMap.entries) {
          final plKey = _canonicalPlaylistKey(entry.key.toString());
          if (plKey.isEmpty || entry.value is! List) continue;
          final ids = <String>[];
          final seenIds = <String>{};
          for (final item in entry.value as List) {
            final vid = item?.toString().trim() ?? '';
            if (vid.isNotEmpty && seenIds.add(vid)) {
              ids.add(vid);
            }
          }
          if (ids.isNotEmpty) {
            _playlistTrackIds[plKey] = List<String>.unmodifiable(ids);
          }
        }
      }
      if (_playlists.isEmpty && accountId != null && accountId.isNotEmpty) {
        final rawCached = stored[_accountCachedPlaylistsKey];
        if (rawCached is List) {
          final restored = <LibraryPlaylist>[];
          final seenCached = <String>{};
          for (final entry in rawCached) {
            if (entry is! Map) continue;
            final pl = _decodeCachedPlaylist(entry);
            if (pl == null) continue;
            final key = _canonicalPlaylistKey(pl.browseId);
            if (key.isNotEmpty && seenCached.add(key)) {
              restored.add(pl);
            }
          }
          if (restored.isNotEmpty) {
            _playlists = List<LibraryPlaylist>.unmodifiable(restored);
            _hasPersistedCachedPlaylists = true;
          }
        }
      }
      _notify();
      if (migrating) {
        await store.writeAll({
          _legacyPinOwnerKey: accountId,
          if (raw is List) key: raw,
        });
      }
    } catch (_) {
      // Best-effort restore; never blocks startup.
    }
  }

  static Map<String, dynamic> _encodeCachedPlaylist(LibraryPlaylist pl) {
    String? thumbUrl;
    if (pl.thumbnails.isNotEmpty) {
      final sorted = List<Thumbnail>.of(pl.thumbnails)
        ..sort((a, b) => b.width.compareTo(a.width));
      thumbUrl = sorted.first.url;
    }
    return {
      'browseId': pl.browseId,
      'title': pl.title,
      'subtitle': pl.subtitle,
      if (thumbUrl != null && thumbUrl.isNotEmpty) 'thumbnailUrl': thumbUrl,
      if (pl.isEditable != null) 'isEditable': pl.isEditable,
    };
  }

  static LibraryPlaylist? _decodeCachedPlaylist(Map raw) {
    final browseId = raw['browseId']?.toString().trim() ?? '';
    final title = raw['title']?.toString().trim() ?? '';
    if (browseId.isEmpty || title.isEmpty) return null;
    final subtitle = raw['subtitle']?.toString() ?? '';
    final thumbUrl = raw['thumbnailUrl']?.toString().trim() ?? '';
    final isEditable = raw['isEditable'] is bool
        ? raw['isEditable'] as bool
        : null;
    return LibraryPlaylist(
      browseId: browseId,
      title: title,
      subtitle: subtitle,
      thumbnails: thumbUrl.isNotEmpty
          ? [Thumbnail(url: thumbUrl, width: 226, height: 226)]
          : const [],
      isEditable: isEditable,
    );
  }

  Future<void> flushPendingCaches() async {
    final writes = <Future<void>>[
      ?_trackIdsWriteChain,
      ?_cachedPlaylistsWriteChain,
    ];
    if (writes.isEmpty) return;
    try {
      await Future.wait<void>(writes);
    } catch (_) {}
  }

  Future<void> _persistCachedSidebarPlaylists() {
    final store = _settingsStore;
    final accountId = _sidebarAccountId;
    if (store == null || _disposed || accountId == null || accountId.isEmpty) {
      return Future<void>.value();
    }
    if (_playlists.isEmpty && !_hasPersistedCachedPlaylists) {
      return Future<void>.value();
    }
    _hasPersistedCachedPlaylists = _playlists.isNotEmpty;
    final storageKey = _accountCachedPlaylistsKey;
    final encoded = _playlists
        .take(60)
        .map(_encodeCachedPlaylist)
        .toList(growable: false);
    Future<void> write() async {
      if (_disposed) return;
      try {
        await store.writeAll({storageKey: encoded});
      } catch (_) {
        // Best-effort offline sidebar cache.
      }
    }

    final previous = _cachedPlaylistsWriteChain;
    late final Future<void> next;
    next =
        (previous == null
                ? write()
                : previous.catchError((_) {}).then((_) => write()))
            .whenComplete(() {
              if (identical(_cachedPlaylistsWriteChain, next)) {
                _cachedPlaylistsWriteChain = null;
              }
            });
    _cachedPlaylistsWriteChain = next;
    return next;
  }

  /// Toggles whether [playlist] is pinned to the left sidebar.
  /// Returns `true` if now pinned, `false` if unpinned.
  Future<bool> togglePinSidebarPlaylist(
    LibraryPlaylist playlist, {
    bool emitToastEvent = true,
  }) async {
    final key = _canonicalPlaylistKey(playlist.browseId);
    if (key.isEmpty) return false;

    final existingIdx = _pinnedSidebarPlaylists.indexWhere(
      (p) => _canonicalPlaylistKey(p.browseId) == key,
    );
    final bool nowPinned;
    if (existingIdx >= 0) {
      _pinnedSidebarPlaylists.removeAt(existingIdx);
      nowPinned = false;
    } else {
      String? thumbUrl;
      if (playlist.thumbnails.isNotEmpty) {
        final sorted = List<Thumbnail>.of(playlist.thumbnails)
          ..sort((a, b) => b.width.compareTo(a.width));
        thumbUrl = sorted.first.url;
      }
      _pinnedSidebarPlaylists.add(
        PinnedSidebarPlaylist(
          browseId: playlist.browseId,
          title: playlist.title,
          subtitle: playlist.subtitle,
          thumbnailUrl: thumbUrl,
          pinnedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      nowPinned = true;
    }

    if (emitToastEvent) {
      _lastPinEvent = (playlist: playlist, pinned: nowPinned);
      _pinEventCount++;
    }
    _notify();
    await _persistPinnedSidebarPlaylists();
    return nowPinned;
  }

  Future<void> _persistPinnedSidebarPlaylists() async {
    final store = _settingsStore;
    if (store == null) return;
    final key = _accountPinsKey;
    final pins = _pinnedSidebarPlaylists.map((p) => p.toJson()).toList();
    try {
      final existing = await store.readAll();
      final storageKey =
          key == _pinnedSidebarKey && existing[_legacyPinOwnerKey] != null
          ? '$_pinnedSidebarKey.anonymous'
          : key;
      await store.writeAll({storageKey: pins});
    } catch (_) {
      // Non-fatal persistence failure.
    }
  }

  /// Fetches (or reuses cached) tracks for [playlist] and immediately starts playing
  /// from track 1 (or enqueues when [enqueueOnly] is true) without navigating away.
  Future<CommandResult> playPlaylistDirect(
    LibraryPlaylist playlist, {
    bool enqueueOnly = false,
  }) async {
    final handler = _playOrEnqueueTracks;
    if (handler == null || _disposed) {
      return const CommandSuccess<void>();
    }
    final generation = _accountGeneration;
    final key = _canonicalPlaylistKey(playlist.browseId);
    _loadingPlayPlaylistId = key;
    _notify();

    try {
      List<Track> tracks;
      if (_activePlaylist != null &&
          _canonicalPlaylistKey(_activePlaylist!.browseId) == key &&
          (_activePlaylistTracks.isNotEmpty || _activePlaylistLoading)) {
        tracks = await ensureActivePlaylistFullyLoaded(
          expectedPlaylistId: _activePlaylist!.playlistId,
        );
        if (_disposed || generation != _accountGeneration) {
          return const CommandSuccess<void>();
        }
        if (tracks.isEmpty) {
          final page = await _browseAdapter.fetchAllPlaylistTracks(
            playlist.browseId,
          );
          if (_disposed || generation != _accountGeneration) {
            return const CommandSuccess<void>();
          }
          tracks = page.tracks;
          if (tracks.isNotEmpty) {
            mergeTrackRatings(tracks);
          }
          await _recordPlaylistTrackIds(playlist.playlistId, tracks);
        }
      } else if (playlist.isLikedMusic && _likedTracksCache.isNotEmpty) {
        tracks = _likedTracksCache;
      } else {
        final page = await _browseAdapter.fetchAllPlaylistTracks(
          playlist.browseId,
        );
        if (_disposed || generation != _accountGeneration) {
          return const CommandSuccess<void>();
        }
        tracks = page.tracks;
        if (tracks.isNotEmpty) {
          mergeTrackRatings(tracks);
        }
        await _recordPlaylistTrackIds(playlist.playlistId, tracks);
      }

      if (_disposed) return const CommandSuccess<void>();
      if (tracks.isEmpty) {
        const res = CommandFailure(
          NotFound('This playlist has no playable tracks.'),
        );
        _lastResult = res;
        return res;
      }

      final res = await handler(
        tracks,
        enqueueOnly: enqueueOnly,
        sourceLabel: playlist.title,
      );
      if (generation == _accountGeneration) _lastResult = res;
      return res;
    } catch (e) {
      final failure = mapInnerTubeException(e);
      final res = CommandFailure(failure);
      if (generation == _accountGeneration) _lastResult = res;
      return res;
    } finally {
      if (generation == _accountGeneration && _loadingPlayPlaylistId == key) {
        _loadingPlayPlaylistId = null;
      }
      _notify();
    }
  }

  LibraryPlaylist? get activePlaylist => _activePlaylist;
  List<Track> get activePlaylistTracks => _activePlaylistTracks;
  bool get activePlaylistLoading => _activePlaylistLoading;
  bool get activePlaylistLoadingMore => _activePlaylistLoadingMore;
  bool get activePlaylistHasMore =>
      _activePlaylistContinuation != null &&
      _activePlaylistContinuation!.isNotEmpty;
  AppFailure? get activePlaylistError => _activePlaylistError;

  ArtistPage? get activeArtist => _activeArtist;
  bool get activeArtistLoading => _activeArtistLoading;
  AppFailure? get activeArtistError => _activeArtistError;
  String? get requestedArtistId => _requestedArtistId;
  String? get activeArtistRequestedName => _activeArtistRequestedName;
  int get artistOpenRequestCount => _artistOpenRequestCount;
  String? get lastArtistSearchFallbackQuery => _lastArtistSearchFallbackQuery;

  ArtistProfileCacheEntry? cachedArtistProfile(String artistName) {
    final key = BrowseAdapter.extractPrimaryArtistName(artistName)
        .toLowerCase();
    return key.isEmpty ? null : _artistLookupCache[key];
  }

  bool get creatingPlaylist => _creatingPlaylist;
  CommandResult? get lastResult => _lastResult;

  /// Hydrates liked video IDs from the signed-in user's YouTube Music `VLLM` playlist.
  ///
  /// Best-effort: never throws or blocks playback/boot.
  Future<CommandResult> hydrateLikedTracks({int maxPages = 25}) async {
    if (_disposed || _hydratingLikes) {
      return CommandSuccess<int>(_likedVideoIds.length);
    }
    _hydratingLikes = true;
    _notify();
    final generation = _accountGeneration;
    try {
      final tracks = await _browseAdapter.fetchLikedMusicTracks(
        maxPages: maxPages,
      );
      if (_disposed || generation != _accountGeneration) {
        return CommandSuccess<int>(tracks.length);
      }

      _likedTracksCache = tracks;
      if (tracks.isNotEmpty) {
        _likedVideoIds
          ..clear()
          ..addAll(tracks.map((t) => t.videoId));
        _dislikedVideoIds.removeAll(_likedVideoIds);
        if (_activePlaylist?.isLikedMusic == true &&
            _activePlaylistTracks.isEmpty) {
          _activePlaylistTracks = tracks;
        }
      }
      _hydratingLikes = false;
      final res = CommandSuccess<int>(_likedVideoIds.length);
      _lastResult = res;
      _notify();
      await _recordPlaylistTrackIds('LM', tracks);
      return res;
    } catch (e) {
      if (_disposed || generation != _accountGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      _hydratingLikes = false;
      final res = CommandFailure(mapInnerTubeException(e));
      _lastResult = res;
      _notify();
      return res;
    }
  }

  /// Merges per-track `likeStatus` hints returned by `/next` or browse endpoints
  /// so older liked tracks beyond the initial `VLLM` hydration pages display accurately.
  void mergeTrackRatings(Iterable<Track> tracks) {
    if (_disposed) return;
    var changed = false;
    for (final track in tracks) {
      final status = track.likeStatus;
      if (status == TrackRating.liked) {
        if (_likedVideoIds.add(track.videoId)) changed = true;
        if (_dislikedVideoIds.remove(track.videoId)) changed = true;
      } else if (status == TrackRating.disliked) {
        if (_dislikedVideoIds.add(track.videoId)) changed = true;
        if (_likedVideoIds.remove(track.videoId)) changed = true;
      }
    }
    if (changed) {
      _notify();
    }
  }

  void _mergeFeedRatings(HomeFeed feed) {
    final tracks = <Track>[];
    for (final row in feed.rows) {
      for (final item in row.items) {
        if (item is FeedTrack) {
          tracks.add(item.track);
        }
      }
    }
    if (tracks.isNotEmpty) {
      mergeTrackRatings(tracks);
    }
  }

  Future<CommandResult> refreshExplore() async {
    if (_disposed) return const CommandSuccess<void>();
    _exploreLoading = true;
    _exploreError = null;
    final generation = _accountGeneration;
    _notify();
    try {
      final feed = await _browseAdapter.fetchExplore();
      if (_disposed || generation != _accountGeneration) {
        return const CommandSuccess<void>();
      }
      _exploreFeed = feed;
      _mergeFeedRatings(feed);
      _exploreLoading = false;
      final res = CommandSuccess<HomeFeed>(feed);
      _lastResult = res;
      _notify();
      return res;
    } catch (e) {
      if (_disposed || generation != _accountGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      final failure = mapInnerTubeException(e);
      _exploreLoading = false;
      _exploreError = failure;
      final res = CommandFailure(failure);
      _lastResult = res;
      _notify();
      return res;
    }
  }

  Future<CommandResult> loadMoreExplore() async {
    final token = _exploreFeed?.continuation;
    if (token == null || token.isEmpty || _exploreLoadingMore || _disposed) {
      return const CommandSuccess<void>();
    }
    _exploreLoadingMore = true;
    final generation = _accountGeneration;
    _notify();
    try {
      final page = await _browseAdapter.fetchContinuation(token);
      if (_disposed || generation != _accountGeneration) {
        return const CommandSuccess<void>();
      }
      _mergeFeedRatings(page);
      final merged = HomeFeed(
        rows: List.unmodifiable([...?_exploreFeed?.rows, ...page.rows]),
        continuation: page.continuation,
      );
      _exploreFeed = merged;
      _exploreLoadingMore = false;
      final res = CommandSuccess<HomeFeed>(merged);
      _lastResult = res;
      _notify();
      return res;
    } catch (e) {
      if (_disposed || generation != _accountGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      final failure = mapInnerTubeException(e);
      _exploreLoadingMore = false;
      final res = CommandFailure(failure);
      _lastResult = res;
      _notify();
      return res;
    }
  }

  Future<CommandResult> refreshLibrary({bool hydrateLikes = true}) async {
    if (_disposed) return const CommandSuccess<void>();
    _libraryLoading = true;
    _libraryError = null;
    _notify();
    final generation = _accountGeneration;
    try {
      final results = await Future.wait([
        _browseAdapter.fetchLibraryLanding(),
        refreshPlaylists(),
      ]);
      if (_disposed || generation != _accountGeneration) {
        return const CommandSuccess<void>();
      }
      _libraryFeed = results[0] as HomeFeed;
      _mergeFeedRatings(_libraryFeed!);
      _libraryLoading = false;
      final res = CommandSuccess<HomeFeed>(_libraryFeed!);
      _lastResult = res;
      _notify();
      if (hydrateLikes) unawaited(hydrateLikedTracks());
      return res;
    } catch (e) {
      if (_disposed || generation != _accountGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      final failure = mapInnerTubeException(e);
      _libraryLoading = false;
      _libraryError = failure;
      final res = CommandFailure(failure);
      _lastResult = res;
      _notify();
      return res;
    }
  }

  Future<CommandResult> refreshPlaylists({bool silent = false}) async {
    if (_disposed) return const CommandSuccess<void>();
    final hadCached = _playlists.isNotEmpty;
    _playlistsLoading = true;
    _playlistsError = null;
    if (!silent || !hadCached) {
      _notify();
    }
    final generation = _accountGeneration;
    try {
      final revision = _playlistRevision;
      final list = await _browseAdapter.fetchLibraryPlaylists();
      if (_disposed || generation != _accountGeneration) {
        return const CommandSuccess<void>();
      }
      final changed = !listEquals(_playlists, list);
      if (revision == _playlistRevision) {
        _playlists = list;
      }
      _playlistsLoading = false;
      final res = CommandSuccess<List<LibraryPlaylist>>(list);
      _lastResult = res;
      if (!silent || !hadCached || changed) {
        _notify();
      }
      if (revision == _playlistRevision && (changed || list.isNotEmpty)) {
        await _persistCachedSidebarPlaylists();
      }
      return res;
    } catch (e) {
      if (_disposed || generation != _accountGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      final failure = mapInnerTubeException(e);
      _playlistsLoading = false;
      _playlistsError = failure;
      final res = CommandFailure(failure);
      _lastResult = res;
      if (!silent || !hadCached) {
        _notify();
      }
      return res;
    }
  }

  void clearUserLibrary() {
    if (_disposed) return;
    _accountGeneration++;
    _subscriptions.clear();
    _subscriptionPending.clear();
    _writingPlaylists.clear();
    _playlistTrackIds.clear();
    _playlistDescriptions.clear();
    _playlistPrivacies.clear();
    _artistGeneration++;
    _listeningHistory = null;
    _failedHistoryToken = null;
    _consumedHistoryTokens.clear();
    _loadingHistory = false;
    _historyFailed = false;
    _exploreFeed = null;
    _exploreLoading = false;
    _exploreLoadingMore = false;
    _exploreError = null;
    _pinnedSidebarPlaylists.clear();
    _lastPinEvent = null;
    _loadingPlayPlaylistId = null;
    _playlists = const [];
    _playlistsLoading = false;
    _libraryLoading = false;
    _hydratingLikes = false;
    _creatingPlaylist = false;
    _activeArtist = null;
    _activeArtistLoading = false;
    _activeArtistError = null;
    _activeArtistRequestedName = null;
    _requestedArtistId = null;
    _lastArtistSearchFallbackQuery = null;
    _lastDislikedTrack = null;
    _lastResult = null;
    _libraryFeed = null;
    _playlistsError = null;
    _libraryError = null;
    _libraryAlbumsGeneration++;
    _libraryAlbums = const [];
    _libraryAlbumsLoading = false;
    _libraryAlbumsLoadingMore = false;
    _libraryAlbumsContinuation = null;
    _libraryAlbumsError = null;
    _libraryArtistsGeneration++;
    _libraryArtists = const [];
    _followedArtists = const [];
    _libraryArtistsLoading = false;
    _libraryArtistsLoadingMore = false;
    _libraryArtistsContinuation = null;
    _libraryArtistsError = null;
    _librarySongsGeneration++;
    _librarySongs = const [];
    _librarySongsLoading = false;
    _librarySongsLoadingMore = false;
    _librarySongsContinuation = null;
    _librarySongsError = null;
    librarySearchQuery = '';
    libraryScrollOffsets.clear();
    _likedVideoIds.clear();
    _dislikedVideoIds.clear();
    _likedTracksCache = const [];
    _lastRatingError = null;
    _activePlaylistGeneration++;
    _activePlaylist = null;
    _activePlaylistTracks = const [];
    _activePlaylistLoading = false;
    _activePlaylistLoadingMore = false;
    _activePlaylistError = null;
    _activePlaylistContinuation = null;
    _activePlaylistContinuationUsesNext = false;
    _activePlaylistPagesFetched = 0;
    _activePlaylistSeenTokens.clear();
    _activePlaylistSeenSetVideoIds.clear();
    _activePlaylistSeenVideoIds.clear();
    _activePlaylistFirstPageFuture = null;
    _activePlaylistContinuationFuture = null;
    _notify();
  }

  void _resetActivePlaylistPaginationState() {
    _activePlaylistContinuation = null;
    _activePlaylistContinuationUsesNext = false;
    _activePlaylistLoadingMore = false;
    _activePlaylistPagesFetched = 0;
    _activePlaylistSeenTokens.clear();
    _activePlaylistSeenSetVideoIds.clear();
    _activePlaylistSeenVideoIds.clear();
    _activePlaylistContinuationFuture = null;
  }

  void _mergeRatingsQuietly(Iterable<Track> tracks) {
    for (final track in tracks) {
      final status = track.likeStatus;
      if (status == TrackRating.liked) {
        _likedVideoIds.add(track.videoId);
        _dislikedVideoIds.remove(track.videoId);
      } else if (status == TrackRating.disliked) {
        _dislikedVideoIds.add(track.videoId);
        _likedVideoIds.remove(track.videoId);
      }
    }
  }

  Future<CommandResult> openPlaylist(LibraryPlaylist playlist) {
    if (_disposed) return Future.value(const CommandSuccess<void>());
    final playlistGen = ++_activePlaylistGeneration;
    final accountGen = _accountGeneration;
    _resetActivePlaylistPaginationState();
    _activePlaylist = playlist;
    _activePlaylistTracks =
        playlist.isLikedMusic && _likedTracksCache.isNotEmpty
        ? _likedTracksCache
        : const [];
    _activePlaylistLoading = true;
    _activePlaylistError = null;
    _notify();

    late final Future<CommandResult> request;
    request =
        _openPlaylistFirstPage(
          playlist: playlist,
          accountGen: accountGen,
          playlistGen: playlistGen,
        ).whenComplete(() {
          if (identical(_activePlaylistFirstPageFuture, request)) {
            _activePlaylistFirstPageFuture = null;
          }
        });
    _activePlaylistFirstPageFuture = request;
    return request;
  }

  Future<CommandResult> _openPlaylistFirstPage({
    required LibraryPlaylist playlist,
    required int accountGen,
    required int playlistGen,
  }) async {
    try {
      final revision = _playlistRevision;
      final page = await _browseAdapter.fetchPlaylist(playlist.browseId);
      if (_disposed ||
          accountGen != _accountGeneration ||
          playlistGen != _activePlaylistGeneration ||
          _activePlaylist?.playlistId != playlist.playlistId) {
        return const CommandSuccess<void>();
      }
      if (revision == _playlistRevision && page.playlistDescription != null) {
        _playlistDescriptions[playlist.playlistId] = page.playlistDescription!;
      }
      if (revision == _playlistRevision && page.playlistPrivacy != null) {
        _playlistPrivacies[playlist.playlistId] = page.playlistPrivacy!;
      }
      if (page.isEditablePlaylist != null &&
          _activePlaylist?.playlistId == playlist.playlistId) {
        final effectiveEditable = playlist
            .copyWith(isEditable: page.isEditablePlaylist)
            .canManage;
        _activePlaylist = _activePlaylist!.copyWith(
          isEditable: effectiveEditable,
        );
        _playlists = List.unmodifiable([
          for (final p in _playlists)
            p.playlistId == playlist.playlistId
                ? p.copyWith(isEditable: effectiveEditable)
                : p,
        ]);
      }

      final page1Tracks = <Track>[];
      _activePlaylistSeenSetVideoIds.clear();
      _activePlaylistSeenVideoIds.clear();
      BrowseAdapter.appendUniquePlaylistTracks(
        target: page1Tracks,
        incoming: page.tracks,
        seenSetVideoIds: _activePlaylistSeenSetVideoIds,
        seenVideoIds: _activePlaylistSeenVideoIds,
      );
      _activePlaylistTracks = List<Track>.unmodifiable(page1Tracks);
      _activePlaylistPagesFetched = 1;

      final nextToken = page.continuation?.trim();
      _activePlaylistContinuation = (nextToken != null && nextToken.isNotEmpty)
          ? nextToken
          : null;
      _activePlaylistContinuationUsesNext = page.continuationUsesNext;

      if (playlist.isLikedMusic) {
        if (!activePlaylistHasMore) {
          _likedTracksCache = _activePlaylistTracks;
        }
        _likedVideoIds.addAll(_activePlaylistTracks.map((t) => t.videoId));
        _dislikedVideoIds.removeAll(_likedVideoIds);
      } else {
        _mergeRatingsQuietly(_activePlaylistTracks);
      }

      _activePlaylistLoading = false;
      final res = CommandSuccess<int>(_activePlaylistTracks.length);
      _lastResult = res;

      if (activePlaylistHasMore) {
        // Show the first 100 tracks immediately and silently complete all
        // remaining continuation pages in the background.
        _startActivePlaylistContinuation(
          playlist: _activePlaylist!,
          accountGen: accountGen,
          playlistGen: playlistGen,
        );
      } else {
        _notify();
        await _recordPlaylistTrackIds(
          playlist.playlistId,
          _activePlaylistTracks,
        );
      }
      return res;
    } catch (e) {
      if (_disposed ||
          accountGen != _accountGeneration ||
          playlistGen != _activePlaylistGeneration ||
          _activePlaylist?.playlistId != playlist.playlistId) {
        return CommandFailure(mapInnerTubeException(e));
      }
      final failure = mapInnerTubeException(e);
      _activePlaylistLoading = false;
      _activePlaylistError = failure;
      final res = CommandFailure(failure);
      _lastResult = res;
      _notify();
      return res;
    }
  }

  Future<void> _startActivePlaylistContinuation({
    required LibraryPlaylist playlist,
    required int accountGen,
    required int playlistGen,
  }) {
    final existing = _activePlaylistContinuationFuture;
    if (existing != null) return existing;
    if (_disposed ||
        accountGen != _accountGeneration ||
        playlistGen != _activePlaylistGeneration ||
        !activePlaylistHasMore) {
      return Future<void>.value();
    }

    _activePlaylistLoadingMore = true;
    _notify();

    late final Future<void> task;
    task =
        _runActivePlaylistContinuationLoop(
          playlist: playlist,
          accountGen: accountGen,
          playlistGen: playlistGen,
        ).whenComplete(() {
          if (identical(_activePlaylistContinuationFuture, task)) {
            _activePlaylistContinuationFuture = null;
          }
        });
    _activePlaylistContinuationFuture = task;
    return task;
  }

  Future<void> _runActivePlaylistContinuationLoop({
    required LibraryPlaylist playlist,
    required int accountGen,
    required int playlistGen,
  }) async {
    bool isStillActive() =>
        !_disposed &&
        accountGen == _accountGeneration &&
        playlistGen == _activePlaylistGeneration &&
        _activePlaylist?.playlistId == playlist.playlistId;

    try {
      while (isStillActive()) {
        final token = _activePlaylistContinuation?.trim();
        if (token == null ||
            token.isEmpty ||
            _activePlaylistPagesFetched >=
                BrowseAdapter.defaultMaxPlaylistPages) {
          _activePlaylistContinuation = null;
          break;
        }
        if (!_activePlaylistSeenTokens.add(token)) {
          // Repeated continuation token — stop to prevent infinite loop.
          _activePlaylistContinuation = null;
          break;
        }
        final useNext = _activePlaylistContinuationUsesNext;
        RadioPage nextPage;
        try {
          nextPage = await _browseAdapter.fetchPlaylistContinuation(
            token,
            useNextEndpoint: useNext,
          );
        } catch (_) {
          // Allow scroll or explicit retry to resume from this token.
          if (isStillActive()) {
            _activePlaylistSeenTokens.remove(token);
          }
          break;
        }

        if (!isStillActive()) return;
        _activePlaylistPagesFetched++;

        final merged = List<Track>.of(_activePlaylistTracks);
        final prevLen = merged.length;
        final added = BrowseAdapter.appendUniquePlaylistTracks(
          target: merged,
          incoming: nextPage.tracks,
          seenSetVideoIds: _activePlaylistSeenSetVideoIds,
          seenVideoIds: _activePlaylistSeenVideoIds,
        );

        final nextToken = nextPage.continuation?.trim();
        final reachedEnd =
            nextToken == null ||
            nextToken.isEmpty ||
            _activePlaylistSeenTokens.contains(nextToken) ||
            (added == 0 && nextPage.tracks.isEmpty);
        _activePlaylistContinuation = reachedEnd ? null : nextToken;
        _activePlaylistContinuationUsesNext = nextPage.continuationUsesNext;

        if (added > 0) {
          _activePlaylistTracks = List<Track>.unmodifiable(merged);
          if (playlist.isLikedMusic) {
            _likedVideoIds.addAll(
              merged.skip(prevLen).map((track) => track.videoId),
            );
            _dislikedVideoIds.removeAll(_likedVideoIds);
          } else {
            _mergeRatingsQuietly(nextPage.tracks);
          }
          _notify();
        }
      }
    } finally {
      if (isStillActive()) {
        _activePlaylistLoadingMore = false;
        if (!activePlaylistHasMore) {
          if (playlist.isLikedMusic) {
            _likedTracksCache = _activePlaylistTracks;
          }
          unawaited(
            _recordPlaylistTrackIds(playlist.playlistId, _activePlaylistTracks),
          );
        }
        _notify();
      }
    }
  }

  /// Resumes fetching remaining continuation pages for the currently open
  /// playlist (called by infinite-scroll listener when near the bottom, or
  /// as a safe no-op if already complete / in flight).
  Future<void> loadMoreActivePlaylistTracks() {
    final playlist = _activePlaylist;
    if (_disposed ||
        playlist == null ||
        _activePlaylistLoading ||
        !activePlaylistHasMore) {
      return Future<void>.value();
    }
    return _startActivePlaylistContinuation(
      playlist: playlist,
      accountGen: _accountGeneration,
      playlistGen: _activePlaylistGeneration,
    );
  }

  /// Guarantees that all continuation pages of the currently active playlist
  /// have finished loading before returning the complete track list.
  ///
  /// Reuses any in-flight initial or background continuation future without
  /// issuing duplicate HTTP requests, and returns an empty list if the user
  /// navigated away to another playlist or switched accounts.
  Future<List<Track>> ensureActivePlaylistFullyLoaded({
    String? expectedPlaylistId,
  }) async {
    if (_disposed) return const [];
    final accountGen = _accountGeneration;
    final playlistGen = _activePlaylistGeneration;

    bool isStillMatching() =>
        !_disposed &&
        accountGen == _accountGeneration &&
        playlistGen == _activePlaylistGeneration &&
        _activePlaylist != null &&
        (expectedPlaylistId == null ||
            _activePlaylist!.playlistId == expectedPlaylistId);

    final firstPage = _activePlaylistFirstPageFuture;
    if (firstPage != null) {
      await firstPage;
    }
    if (!isStillMatching()) return const [];

    final inFlightCont = _activePlaylistContinuationFuture;
    if (inFlightCont != null) {
      await inFlightCont;
    } else if (activePlaylistHasMore) {
      await loadMoreActivePlaylistTracks();
    }
    if (!isStillMatching()) return const [];
    return _activePlaylistTracks;
  }

  int _albumOpenRequestCount = 0;
  int get albumOpenRequestCount => _albumOpenRequestCount;
  int get accountGeneration => _accountGeneration;

  Future<CommandResult> openAlbum(
    AlbumRef album, {
    List<Thumbnail> thumbnails = const [],
    String subtitle = '',
  }) {
    _albumOpenRequestCount++;
    return openPlaylist(
      LibraryPlaylist(
        browseId: album.id!,
        title: album.name,
        subtitle: subtitle,
        thumbnails: thumbnails,
      ),
    );
  }

  Future<bool> deletePlaylist(LibraryPlaylist pl) async {
    final id = pl.playlistId;
    if (_disposed || !pl.canManage || !_writingPlaylists.add(id)) return false;
    final generation = _accountGeneration;
    _notify();
    try {
      if (!await _browseAdapter.deletePlaylist(id) ||
          _disposed ||
          generation != _accountGeneration) {
        return false;
      }
      _playlistRevision++;
      _playlists = List.unmodifiable(
        _playlists.where((p) => p.playlistId != id),
      );
      if (_activePlaylist?.playlistId == id) {
        _activePlaylistGeneration++;
        _resetActivePlaylistPaginationState();
        _activePlaylistFirstPageFuture = null;
        _activePlaylist = null;
        _activePlaylistTracks = const [];
        _activePlaylistLoading = false;
        _activePlaylistError = null;
      }
      _playlistDescriptions.remove(id);
      _playlistPrivacies.remove(id);
      if (_playlistTrackIds.remove(_canonicalPlaylistKey(id)) != null) {
        await _persistPlaylistTrackIds();
      }
      _pinnedSidebarPlaylists.removeWhere((p) => p.playlistId == id);
      await _persistPinnedSidebarPlaylists();
      unawaited(_persistCachedSidebarPlaylists());
      return true;
    } catch (_) {
      return false;
    } finally {
      if (!_disposed && generation == _accountGeneration) {
        _writingPlaylists.remove(id);
        _notify();
      }
    }
  }

  Future<bool> updatePlaylist(
    LibraryPlaylist pl,
    String name,
    String? description, {
    String? privacyStatus,
  }) async {
    if (_disposed ||
        !pl.canManage ||
        name.trim().isEmpty ||
        !_writingPlaylists.add(pl.playlistId)) {
      return false;
    }
    _notify();
    final generation = _accountGeneration;
    try {
      if (!await _browseAdapter.updatePlaylist(
            pl.playlistId,
            name,
            description,
            privacyStatus: privacyStatus,
          ) ||
          _disposed ||
          generation != _accountGeneration) {
        return false;
      }
      LibraryPlaylist updated(LibraryPlaylist item) =>
          item.playlistId == pl.playlistId
          ? item.copyWith(
              title: name.trim(),
              subtitle: description?.trim() ?? item.subtitle,
            )
          : item;
      _playlistRevision++;
      if (description != null) {
        _playlistDescriptions[pl.playlistId] = description.trim();
      }
      if (privacyStatus != null) {
        final normalized = switch (privacyStatus.trim().toUpperCase()) {
          'PUBLIC' => 'PUBLIC',
          'UNLISTED' => 'UNLISTED',
          'PRIVATE' => 'PRIVATE',
          _ => null,
        };
        if (normalized != null) {
          _playlistPrivacies[pl.playlistId] = normalized;
        }
      }
      _playlists = List.unmodifiable(_playlists.map(updated));
      unawaited(_persistCachedSidebarPlaylists());
      if (_activePlaylist != null) _activePlaylist = updated(_activePlaylist!);
      final index = _pinnedSidebarPlaylists.indexWhere(
        (p) => p.playlistId == pl.playlistId,
      );
      if (index >= 0) {
        final pin = _pinnedSidebarPlaylists[index];
        _pinnedSidebarPlaylists[index] = PinnedSidebarPlaylist(
          browseId: pin.browseId,
          title: name.trim(),
          subtitle: description?.trim() ?? pin.subtitle,
          thumbnailUrl: pin.thumbnailUrl,
          pinnedAtMs: pin.pinnedAtMs,
        );
        await _persistPinnedSidebarPlaylists();
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      if (!_disposed && generation == _accountGeneration) {
        _writingPlaylists.remove(pl.playlistId);
        _notify();
      }
    }
  }

  Future<CommandResult> createPlaylist({
    required String title,
    String description = '',
    String privacyStatus = 'PRIVATE',
  }) async {
    if (_disposed) return const CommandSuccess<void>();
    if (_creatingPlaylist || title.trim().isEmpty) {
      return const CommandFailure(InvalidState('Invalid or pending playlist'));
    }
    _creatingPlaylist = true;
    _notify();
    final generation = _accountGeneration;
    try {
      final rawId = await _browseAdapter.createPlaylist(
        title: title,
        description: description,
        privacyStatus: privacyStatus,
      );
      final playlistId = _canonicalPlaylistKey(rawId);
      if (playlistId.isEmpty) {
        throw const FormatException('Missing playlist ID');
      }
      if (_disposed || generation != _accountGeneration) {
        return CommandSuccess<String>(playlistId);
      }
      _creatingPlaylist = false;
      final created = LibraryPlaylist(
        browseId: 'VL$playlistId',
        title: title.trim(),
        subtitle: description.trim(),
        isEditable: true,
      );
      _playlistDescriptions[playlistId] = description.trim();
      _playlistPrivacies[playlistId] = switch (privacyStatus
          .trim()
          .toUpperCase()) {
        'PUBLIC' => 'PUBLIC',
        'UNLISTED' => 'UNLISTED',
        _ => 'PRIVATE',
      };
      // The returned ID is authoritative; library reads may lag behind.
      _playlistRevision++;
      _playlists = List.unmodifiable([
        ..._playlists.where((p) => isPinnedToSidebar(p.browseId)),
        created,
        ..._playlists.where(
          (p) =>
              !isPinnedToSidebar(p.browseId) && p.browseId != created.browseId,
        ),
      ]);
      unawaited(_persistCachedSidebarPlaylists());
      final res = CommandSuccess<String>(playlistId);
      _lastResult = res;
      _notify();
      return res;
    } on FormatException catch (e) {
      if (_disposed || generation != _accountGeneration) {
        return CommandFailure(InvalidState(e.message));
      }
      _creatingPlaylist = false;
      final res = CommandFailure(InvalidState(e.message));
      _lastResult = res;
      _notify();
      return res;
    } catch (e) {
      if (_disposed || generation != _accountGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      final failure = mapInnerTubeException(e);
      _creatingPlaylist = false;
      final res = CommandFailure(failure);
      _lastResult = res;
      _notify();
      return res;
    }
  }

  /// Toggles liked state for [track] optimistically and syncs with YouTube Music
  /// (`like/like` or `like/removelike`), rolling back cleanly on failure.
  Future<CommandResult> toggleLike(Track track) {
    final next = isLiked(track.videoId) ? TrackRating.none : TrackRating.liked;
    return setTrackRating(track, next);
  }

  /// Toggles disliked state for [track] optimistically and syncs with YouTube Music
  /// (`like/dislike` or `like/removelike`), rolling back cleanly on failure.
  Future<CommandResult> toggleDislike(Track track) {
    final next = isDisliked(track.videoId)
        ? TrackRating.none
        : TrackRating.disliked;
    return setTrackRating(track, next);
  }

  final _ratingPending = <(int, String)>{};
  int _ratingErrors = 0;
  int get ratingErrors => _ratingErrors;

  Future<CommandResult> setTrackRating(Track track, TrackRating rating) async {
    final generation = _accountGeneration;
    if (_disposed) return const CommandSuccess<void>();
    final videoId = track.videoId;
    final key = (generation, videoId);
    if (!_ratingPending.add(key)) {
      return CommandFailure(
        mapInnerTubeException(StateError('Rating pending')),
      );
    }
    final alreadyDisliked = isDisliked(videoId);
    _lastRatingError = null;
    try {
      await _browseAdapter.setTrackRating(videoId, rating);
    } catch (e) {
      final failure = mapInnerTubeException(e);
      final res = CommandFailure(failure);
      if (!_disposed && generation == _accountGeneration) {
        _lastRatingError = failure.userMessage;
        _ratingErrors++;
        _lastResult = res;
        _notify();
      }
      return res;
    } finally {
      _ratingPending.remove(key);
    }
    if (_disposed || generation != _accountGeneration) {
      return const CommandSuccess<void>();
    }
    switch (rating) {
      case TrackRating.liked:
        _likedVideoIds.add(videoId);
        _dislikedVideoIds.remove(videoId);
        _likedTracksCache = List<Track>.unmodifiable([
          track,
          ..._likedTracksCache.where((t) => t.videoId != videoId),
        ]);
        if (_activePlaylist?.isLikedMusic == true) {
          _activePlaylistTracks = List<Track>.unmodifiable([
            track,
            ..._activePlaylistTracks.where((t) => t.videoId != videoId),
          ]);
        }
      case TrackRating.disliked:
        final wasDisliked = _dislikedVideoIds.contains(videoId);
        _dislikedVideoIds.add(videoId);
        _likedVideoIds.remove(videoId);
        _likedTracksCache = List<Track>.unmodifiable(
          _likedTracksCache.where((t) => t.videoId != videoId),
        );
        if (_activePlaylist?.isLikedMusic == true) {
          _activePlaylistTracks = List<Track>.unmodifiable(
            _activePlaylistTracks.where((t) => t.videoId != videoId),
          );
        }
        if (!wasDisliked) {
          _dislikeEventCount++;
          _lastDislikedTrack = track;
        }
      case TrackRating.none:
        _likedVideoIds.remove(videoId);
        _dislikedVideoIds.remove(videoId);
        _likedTracksCache = List<Track>.unmodifiable(
          _likedTracksCache.where((t) => t.videoId != videoId),
        );
        if (_activePlaylist?.isLikedMusic == true) {
          _activePlaylistTracks = List<Track>.unmodifiable(
            _activePlaylistTracks.where((t) => t.videoId != videoId),
          );
        }
    }
    if (rating == TrackRating.disliked && !alreadyDisliked) {
      final handler = _onTrackDisliked;
      if (handler != null) {
        await handler(track);
      }
    }

    final res = CommandSuccess<TrackRating>(rating);
    _lastResult = res;
    _notify();
    if (_likedTracksCache.isNotEmpty || _playlistTrackIds.containsKey('LM')) {
      await _recordPlaylistTrackIds('LM', _likedTracksCache);
    }
    return res;
  }

  Future<bool> reorderActivePlaylistTrack(int oldIndex, int newIndex) async {
    final pl = _activePlaylist;
    if (_disposed || pl == null || !pl.canManage) return false;
    final current = _activePlaylistTracks;
    if (oldIndex < 0 ||
        oldIndex >= current.length ||
        newIndex < 0 ||
        newIndex >= current.length ||
        oldIndex == newIndex) {
      return false;
    }
    final moved = current[oldIndex];
    final movedSetId = moved.setVideoId?.trim();
    if (movedSetId == null || movedSetId.isEmpty) return false;

    final reordered = List<Track>.of(current);
    reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);

    String? predecessorSetId;
    if (newIndex > 0) {
      predecessorSetId = reordered[newIndex - 1].setVideoId?.trim();
      if (predecessorSetId == null || predecessorSetId.isEmpty) {
        return false;
      }
    }

    final gen = _accountGeneration;
    final snapshot = current;
    _activePlaylistTracks = List<Track>.unmodifiable(reordered);
    _notify();
    try {
      final ok = await _browseAdapter.moveTrackInPlaylist(
        playlistId: pl.playlistId,
        setVideoId: movedSetId,
        movedSetVideoIdPredecessor: predecessorSetId,
      );
      if (_disposed || gen != _accountGeneration) return false;
      if (!ok) {
        if (_activePlaylist?.playlistId == pl.playlistId) {
          _activePlaylistTracks = snapshot;
          _notify();
        }
        return false;
      }
      return true;
    } catch (_) {
      if (!_disposed &&
          gen == _accountGeneration &&
          _activePlaylist?.playlistId == pl.playlistId) {
        _activePlaylistTracks = snapshot;
        _notify();
      }
      return false;
    }
  }

  Future<bool> removePlaylistTrack(LibraryPlaylist pl, Track track) async {
    if (pl.isLikedMusic) {
      return await setTrackRating(track, TrackRating.none) is CommandSuccess;
    }
    if (!pl.canManage) return false;
    final gen = _accountGeneration;
    try {
      if (!await _browseAdapter.removeTrackFromPlaylist(pl.playlistId, track) ||
          _disposed ||
          gen != _accountGeneration) {
        return false;
      }
      if (_activePlaylist?.playlistId == pl.playlistId) {
        final removedSetId = track.setVideoId?.trim();
        if (removedSetId != null && removedSetId.isNotEmpty) {
          _activePlaylistSeenSetVideoIds.remove(removedSetId);
        }
        _activePlaylistTracks = _activePlaylistTracks
            .where((e) => e.setVideoId != track.setVideoId)
            .toList();
        if (!_activePlaylistTracks.any((e) => e.videoId == track.videoId)) {
          _activePlaylistSeenVideoIds.remove(track.videoId);
        }
        _notify();
        await _recordPlaylistTrackIds(pl.playlistId, _activePlaylistTracks);
      } else {
        final key = _canonicalPlaylistKey(pl.playlistId);
        final cached = _playlistTrackIds[key];
        if (cached != null && cached.contains(track.videoId)) {
          final updated = cached.where((id) => id != track.videoId).toList();
          if (updated.isEmpty) {
            _playlistTrackIds.remove(key);
          } else {
            _playlistTrackIds[key] = List<String>.unmodifiable(updated);
          }
          _notify();
          await _persistPlaylistTrackIds();
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<ArtistPage?> previewArtist(Track track) async {
    final gen = _accountGeneration;
    try {
      String normalize(String name) => name
          .trim()
          .toLowerCase()
          .replaceFirst(RegExp(r' - topic$'), '')
          .trim();
      var artist = track.artists.firstOrNull;
      var name = normalize(artist?.name ?? '');
      if (name == 'unknown artist' || name == 'bilinmeyen sanatçı') name = '';
      if ((artist?.id ?? '').trim().isEmpty) {
        // Channel search rank cannot establish who performed a track.
        final details = await _fetchTrackMetadata?.call(track.videoId);
        if (_disposed ||
            gen != _accountGeneration ||
            details?.videoId != track.videoId) {
          return null;
        }
        artist = details?.artists.firstOrNull;
        final rawAuthor = (artist?.name ?? '').trim();
        final isTopicChannel = RegExp(
          r' - topic$',
          caseSensitive: false,
        ).hasMatch(rawAuthor);
        final author = normalize(rawAuthor);
        if (author.isEmpty || (name.isNotEmpty && name != author)) return null;
        if (name.isEmpty &&
            details?.videoType != 'MUSIC_VIDEO_TYPE_ATV' &&
            !isTopicChannel) {
          return null;
        }
        name = author;
      }
      final id = artist?.id?.trim() ?? '';
      if (id.isEmpty || _disposed || gen != _accountGeneration) return null;
      final page = await _browseAdapter.fetchArtistPage(id);
      if (_disposed ||
          gen != _accountGeneration ||
          page.name == 'Artist' ||
          normalize(page.name).isEmpty) {
        return null;
      }
      // YouTube Music Official Artist Channels legitimately expose a distinct
      // subscribe channelId while browseId matches the requested artist page.
      if (BrowseAdapter.normalizeArtistChannelId(id) !=
          BrowseAdapter.normalizeArtistChannelId(page.browseId)) {
        return null;
      }
      if (name.isNotEmpty && normalize(page.name) != name) return null;
      return page;
    } catch (_) {
      return null;
    }
  }

  final _subscriptions = <String, bool>{};
  final _subscriptionPending = <String>{};
  String? _lastFollowError;
  String? get lastFollowError => _lastFollowError;

  String _channel(ArtistPage page) =>
      BrowseAdapter.normalizeArtistChannelId(page.channelId ?? page.browseId);
  bool? subscriptionStatus(ArtistPage page) =>
      _subscriptions[_channel(page)] ??
      page.subscribed ??
      (_channel(page).startsWith('UC') ? false : null);

  bool? isSubscribed(String browseId) =>
      _subscriptions[BrowseAdapter.normalizeArtistChannelId(browseId)];

  Future<bool> toggleSubscribe(
    String browseId, {
    String? name,
    bool? currentlySubscribed,
  }) {
    final normalized = BrowseAdapter.normalizeArtistChannelId(browseId);
    final current =
        _subscriptions[normalized] ??
        currentlySubscribed ??
        _followedArtists.any(
          (a) =>
              BrowseAdapter.normalizeArtistChannelId(a.browseId) == normalized,
        );
    final page = ArtistPage(
      browseId: browseId,
      name: name ?? '',
      channelId: normalized,
      subscribed: current,
    );
    return followArtist(page, !current);
  }

  bool subscriptionPending(ArtistPage page) =>
      _subscriptionPending.contains(_channel(page));
  Future<bool> followArtist(ArtistPage page, bool enabled) async {
    final gen = _accountGeneration;
    final id = _channel(page);
    if (_disposed || !_subscriptionPending.add(id)) return false;
    _lastFollowError = null;
    notifyListeners();
    try {
      final confirmed = await _browseAdapter.subscribe(
        page,
        enabled,
        onDiagnosticLog: _onDiagnosticLog,
      );
      if (!confirmed || _disposed || gen != _accountGeneration) return false;
      _subscriptions[id] = enabled;
      return true;
    } catch (e) {
      final failure = mapInnerTubeException(e);
      _onDiagnosticLog?.call(
        '[artist:follow] followArtist(enabled=$enabled, id=$id) failed: $e',
      );
      if (failure is AuthRequired) {
        _lastFollowError =
            failure.userMessage.startsWith('InnerTube rejected credentials')
            ? 'YouTube Music session expired. Sign in again to follow artists.'
            : failure.userMessage;
      } else if (e is InnerTubeNetworkException && e.statusCode == 400) {
        _lastFollowError = 'YouTube Music rejected the follow request. Make sure this Google account has a YouTube channel and an active session.';
      }
      return false;
    } finally {
      if (!_disposed && gen == _accountGeneration) {
        _subscriptionPending.remove(id);
        notifyListeners();
      }
    }
  }

  Future<bool?> checkDropPermission(LibraryPlaylist playlist) async {
    if (playlist.isLikedMusic) return true;
    if (!playlist.canManage || playlist.isEditable != null) {
      return playlist.canManage;
    }
    final generation = _accountGeneration;
    try {
      final permission = await _browseAdapter.fetchPlaylistEditability(
        playlist.browseId,
      );
      if (_disposed || generation != _accountGeneration) return false;
      if (permission != null) {
        final effectiveEditable = playlist
            .copyWith(isEditable: permission)
            .canManage;
        var updated = false;
        final nextPlaylists = <LibraryPlaylist>[
          for (final p in _playlists)
            if (p.playlistId == playlist.playlistId &&
                p.isEditable != effectiveEditable) ...[
              (() {
                updated = true;
                return p.copyWith(isEditable: effectiveEditable);
              })(),
            ] else
              p,
        ];
        if (updated) {
          _playlists = List<LibraryPlaylist>.unmodifiable(nextPlaylists);
        }
        if (_activePlaylist?.playlistId == playlist.playlistId &&
            _activePlaylist!.isEditable != effectiveEditable) {
          _activePlaylist = _activePlaylist!.copyWith(
            isEditable: effectiveEditable,
          );
          updated = true;
        }
        if (updated) _notify();
        return effectiveEditable;
      }
      return permission;
    } catch (_) {
      // An inconclusive read does not grant access. The write still needs server confirmation.
      return null;
    }
  }

  Future<CommandResult> addTrackToPlaylist({
    required LibraryPlaylist playlist,
    required String videoId,
  }) async {
    if (_disposed) return const CommandSuccess<void>();
    if (!playlist.canManage) {
      return const CommandFailure(InvalidState('Playlist is read-only.'));
    }
    final generation = _accountGeneration;
    try {
      await _browseAdapter.addTrackToPlaylist(
        playlistId: playlist.playlistId,
        videoId: videoId,
      );
      if (_disposed || generation != _accountGeneration) {
        return const CommandSuccess<void>();
      }
      if (_activePlaylist?.playlistId == playlist.playlistId) {
        final playlistGen = _activePlaylistGeneration;
        try {
          final page = await _browseAdapter.fetchAllPlaylistTracks(
            playlist.browseId,
          );
          if (_disposed ||
              generation != _accountGeneration ||
              playlistGen != _activePlaylistGeneration) {
            return const CommandSuccess<void>();
          }
          if (_activePlaylist?.playlistId == playlist.playlistId) {
            _resetActivePlaylistPaginationState();
            final refreshed = <Track>[];
            BrowseAdapter.appendUniquePlaylistTracks(
              target: refreshed,
              incoming: page.tracks,
              seenSetVideoIds: _activePlaylistSeenSetVideoIds,
              seenVideoIds: _activePlaylistSeenVideoIds,
            );
            _activePlaylistTracks = List<Track>.unmodifiable(refreshed);
            await _recordPlaylistTrackIds(
              playlist.playlistId,
              _activePlaylistTracks,
            );
          }
        } catch (_) {
          /* The accepted write is independent of refreshing the view. */
        }
      } else {
        final key = _canonicalPlaylistKey(playlist.playlistId);
        final cached = _playlistTrackIds[key];
        final cleanVid = videoId.trim();
        if (cached != null &&
            cleanVid.isNotEmpty &&
            !cached.contains(cleanVid)) {
          _playlistTrackIds[key] = List<String>.unmodifiable([
            ...cached,
            cleanVid,
          ]);
          await _persistPlaylistTrackIds();
        }
      }
      final res = CommandSuccess<String>(playlist.title);
      _lastResult = res;
      _notify();
      return res;
    } catch (e) {
      if (_disposed || generation != _accountGeneration) {
        return const CommandSuccess<void>();
      }
      final code = switch (e) {
        InnerTubeAuthException(:final statusCode) => statusCode,
        InnerTubeNetworkException(:final statusCode) => statusCode,
        _ => null,
      };
      final reason = e is InnerTubeShapeException
          ? e.message
          : e.runtimeType.toString();
      _onDiagnosticLog?.call('[playlist:add] $reason HTTP=$code');
      final failure = mapInnerTubeException(e);
      final res = CommandFailure(failure);
      _lastResult = res;
      _notify();
      return res;
    }
  }

  /// Adds multiple tracks to [playlist] in batches and refreshes local caches.
  /// Returns [CommandSuccess<int>] with the number of tracks added.
  Future<CommandResult> addTracksToPlaylist({
    required LibraryPlaylist playlist,
    required List<String> videoIds,
  }) async {
    if (_disposed) return const CommandSuccess<int>(0);
    final cleanIds = videoIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    if (cleanIds.isEmpty) return const CommandSuccess<int>(0);

    final generation = _accountGeneration;
    try {
      final added = await _browseAdapter.addTracksToPlaylist(
        playlistId: playlist.playlistId,
        videoIds: cleanIds,
      );
      if (_disposed || generation != _accountGeneration) {
        return CommandSuccess<int>(added);
      }
      final key = _canonicalPlaylistKey(playlist.playlistId);
      final existing = _playlistTrackIds[key] ?? const <String>[];
      final merged = <String>[...existing];
      final seen = existing.toSet();
      for (final vid in cleanIds) {
        if (seen.add(vid)) merged.add(vid);
      }
      _playlistTrackIds[key] = List<String>.unmodifiable(merged);
      await _persistPlaylistTrackIds();

      if (added > 0) {
        final countSubtitle = '${merged.length} songs';
        var changedList = false;
        _playlists = List<LibraryPlaylist>.unmodifiable(
          _playlists.map((item) {
            if (item.playlistId == playlist.playlistId &&
                item.subtitle.trim().isEmpty) {
              changedList = true;
              return item.copyWith(subtitle: countSubtitle);
            }
            return item;
          }),
        );
        if (changedList) {
          unawaited(_persistCachedSidebarPlaylists());
        }
      }

      if (_activePlaylist?.playlistId == playlist.playlistId) {
        final playlistGen = _activePlaylistGeneration;
        try {
          final page = await _browseAdapter.fetchAllPlaylistTracks(
            playlist.browseId,
          );
          if (!_disposed &&
              generation == _accountGeneration &&
              playlistGen == _activePlaylistGeneration &&
              _activePlaylist?.playlistId == playlist.playlistId) {
            _resetActivePlaylistPaginationState();
            final refreshed = <Track>[];
            BrowseAdapter.appendUniquePlaylistTracks(
              target: refreshed,
              incoming: page.tracks,
              seenSetVideoIds: _activePlaylistSeenSetVideoIds,
              seenVideoIds: _activePlaylistSeenVideoIds,
            );
            _activePlaylistTracks = List<Track>.unmodifiable(refreshed);
            await _recordPlaylistTrackIds(
              playlist.playlistId,
              _activePlaylistTracks,
            );
          }
        } catch (_) {}
      }

      final res = CommandSuccess<int>(added);
      _lastResult = res;
      _notify();
      return res;
    } catch (e) {
      if (_disposed || generation != _accountGeneration) {
        return const CommandSuccess<int>(0);
      }
      final failure = mapInnerTubeException(e);
      final res = CommandFailure(failure);
      _lastResult = res;
      _notify();
      return res;
    }
  }

  /// Opens a dedicated YouTube Music Artist Page (`UC...` / `MPLA...`).
  ///
  /// If [browseId] is missing, resolves the primary artist name cleanly via search,
  /// caches `{browseId, avatarUrl}`, and loads the full artist page. Signals `AppShell`
  /// via [artistOpenRequestCount] to collapse any open Now Playing curtain and navigate.
  /// Returns `null` when no channel `browseId` could be resolved (setting
  /// [lastArtistSearchFallbackQuery] so the shell can fall back to `SearchScreen`).
  Future<ArtistPage?> openArtist({
    String? browseId,
    required String artistName,
  }) async {
    if (_disposed) return null;
    final primaryName = BrowseAdapter.extractPrimaryArtistName(artistName);
    final cacheKey = primaryName.toLowerCase();
    final gen = ++_artistGeneration;

    _requestedArtistId = browseId?.trim();
    if (_requestedArtistId == '') _requestedArtistId = null;
    _activeArtist = null;
    _activeArtistRequestedName = primaryName.isNotEmpty
        ? primaryName
        : artistName.trim();
    _activeArtistLoading = true;
    _activeArtistError = null;
    _lastArtistSearchFallbackQuery = null;
    _artistOpenRequestCount++;
    _notify();

    try {
      var targetId = browseId?.trim();
      if (targetId == null || targetId.isEmpty) {
        final cached = cacheKey.isEmpty ? null : _artistLookupCache[cacheKey];
        if (cached?.browseId != null && cached!.browseId!.isNotEmpty) {
          targetId = cached.browseId;
        } else if (_resolveArtistProfile != null && primaryName.isNotEmpty) {
          final resolved = await _resolveArtistProfile(primaryName);
          if (_disposed || gen != _artistGeneration) return null;
          if (resolved != null &&
              resolved.browseId != null &&
              resolved.browseId!.isNotEmpty) {
            targetId = resolved.browseId;
            if (cacheKey.isNotEmpty) {
              _artistLookupCache[cacheKey] = resolved;
            }
          }
        }
      }

      if (targetId == null || targetId.isEmpty) {
        if (_disposed || gen != _artistGeneration) return null;
        _activeArtistLoading = false;
        _lastArtistSearchFallbackQuery = primaryName.isNotEmpty
            ? primaryName
            : artistName.trim();
        _notify();
        return null;
      }

      final page = await _browseAdapter.fetchArtistPage(targetId);
      if (_disposed || gen != _artistGeneration) return null;

      _activeArtist = page;
      _activeArtistLoading = false;
      _activeArtistError = null;

      if (page.topSongs.isNotEmpty) {
        mergeTrackRatings(page.topSongs);
      }
      if (cacheKey.isNotEmpty) {
        String? avatarUrl;
        if (page.thumbnails.isNotEmpty) {
          final sorted = List<Thumbnail>.of(page.thumbnails)
            ..sort((a, b) => b.width.compareTo(a.width));
          final raw = sorted.first.url.trim();
          avatarUrl = raw.startsWith('//') ? 'https:$raw' : raw;
        }
        _artistLookupCache[cacheKey] = ArtistProfileCacheEntry(
          artistName: page.name,
          browseId: page.browseId,
          avatarUrl: avatarUrl ?? _artistLookupCache[cacheKey]?.avatarUrl,
        );
      }

      _lastResult = CommandSuccess<ArtistPage>(page);
      _notify();
      return page;
    } catch (e) {
      if (_disposed || gen != _artistGeneration) return null;
      final failure = mapInnerTubeException(e);
      _activeArtistLoading = false;
      _activeArtistError = failure;
      _lastResult = CommandFailure(failure);
      _notify();
      return null;
    }
  }

  /// Refreshes saved albums (`FEmusic_liked_albums`) with race protection.
  Future<CommandResult> refreshLibraryAlbums() async {
    if (_disposed) return const CommandSuccess<void>();
    final accGen = _accountGeneration;
    final gen = ++_libraryAlbumsGeneration;
    _libraryAlbumsLoading = true;
    _libraryAlbumsError = null;
    _notify();
    try {
      final page = await _browseAdapter.fetchLibraryAlbums();
      if (_disposed ||
          accGen != _accountGeneration ||
          gen != _libraryAlbumsGeneration) {
        return const CommandSuccess<void>();
      }
      _libraryAlbums = page.items;
      _libraryAlbumsContinuation = page.continuation;
      _libraryAlbumsLoading = false;
      final res = CommandSuccess<List<LibraryAlbum>>(page.items);
      _lastResult = res;
      _notify();
      return res;
    } catch (e) {
      if (_disposed ||
          accGen != _accountGeneration ||
          gen != _libraryAlbumsGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      final failure = mapInnerTubeException(e);
      _libraryAlbumsLoading = false;
      _libraryAlbumsError = failure;
      final res = CommandFailure(failure);
      _lastResult = res;
      _notify();
      return res;
    }
  }

  Future<CommandResult> loadMoreLibraryAlbums() async {
    final token = _libraryAlbumsContinuation;
    if (_disposed ||
        token == null ||
        token.isEmpty ||
        _libraryAlbumsLoadingMore) {
      return const CommandSuccess<void>();
    }
    final accGen = _accountGeneration;
    final gen = _libraryAlbumsGeneration;
    _libraryAlbumsLoadingMore = true;
    _notify();
    try {
      final page = await _browseAdapter.fetchLibraryAlbums(continuation: token);
      if (_disposed ||
          accGen != _accountGeneration ||
          gen != _libraryAlbumsGeneration) {
        return const CommandSuccess<void>();
      }
      final existingIds = {for (final a in _libraryAlbums) a.browseId};
      final merged = [
        ..._libraryAlbums,
        for (final a in page.items)
          if (existingIds.add(a.browseId))
            LibraryAlbum(
              browseId: a.browseId,
              title: a.title,
              artistName: a.artistName,
              artistBrowseId: a.artistBrowseId,
              year: a.year,
              albumType: a.albumType,
              trackCount: a.trackCount,
              subtitle: a.subtitle,
              thumbnails: a.thumbnails,
              removeFeedbackToken: a.removeFeedbackToken,
              addedOrder: _libraryAlbums.length + a.addedOrder,
            ),
      ];
      _libraryAlbums = List<LibraryAlbum>.unmodifiable(merged);
      _libraryAlbumsContinuation = page.continuation != token
          ? page.continuation
          : null;
      _libraryAlbumsLoadingMore = false;
      _notify();
      return CommandSuccess<int>(page.items.length);
    } catch (e) {
      if (_disposed || accGen != _accountGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      _libraryAlbumsLoadingMore = false;
      _notify();
      return CommandFailure(mapInnerTubeException(e));
    }
  }

  Future<CommandResult> removeAlbumFromLibrary(LibraryAlbum album) async {
    if (_disposed) return const CommandSuccess<void>();
    final accGen = _accountGeneration;
    try {
      if (album.removeFeedbackToken != null &&
          album.removeFeedbackToken!.isNotEmpty) {
        await _browseAdapter.sendFeedbackToken(album.removeFeedbackToken!);
      }
      if (_disposed || accGen != _accountGeneration) {
        return const CommandSuccess<void>();
      }
      _libraryAlbums = _libraryAlbums
          .where((a) => a.browseId != album.browseId)
          .toList(growable: false);
      _notify();
      return const CommandSuccess<void>();
    } catch (e) {
      return CommandFailure(mapInnerTubeException(e));
    }
  }

  /// Refreshes followed and library artists with race protection.
  Future<CommandResult> refreshLibraryArtists() async {
    if (_disposed) return const CommandSuccess<void>();
    final accGen = _accountGeneration;
    final gen = ++_libraryArtistsGeneration;
    _libraryArtistsLoading = true;
    _libraryArtistsError = null;
    _notify();
    try {
      final results = await Future.wait<LibrarySectionPage<LibraryArtist>>([
        _browseAdapter
            .fetchLibraryArtists(subscribedOnly: true)
            .catchError(
              (_) => const LibrarySectionPage<LibraryArtist>(items: []),
            ),
        _browseAdapter
            .fetchLibraryArtists(subscribedOnly: false)
            .catchError(
              (_) => const LibrarySectionPage<LibraryArtist>(items: []),
            ),
      ]);
      if (_disposed ||
          accGen != _accountGeneration ||
          gen != _libraryArtistsGeneration) {
        return const CommandSuccess<void>();
      }
      _followedArtists = results[0].items;
      _libraryArtists = results[1].items;
      _libraryArtistsContinuation =
          results[1].continuation ?? results[0].continuation;
      _libraryArtistsLoading = false;
      final res = CommandSuccess<int>(allLibraryArtists.length);
      _lastResult = res;
      _notify();
      return res;
    } catch (e) {
      if (_disposed ||
          accGen != _accountGeneration ||
          gen != _libraryArtistsGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      final failure = mapInnerTubeException(e);
      _libraryArtistsLoading = false;
      _libraryArtistsError = failure;
      _notify();
      return CommandFailure(failure);
    }
  }

  Future<CommandResult> loadMoreLibraryArtists() async {
    final token = _libraryArtistsContinuation;
    if (_disposed ||
        token == null ||
        token.isEmpty ||
        _libraryArtistsLoadingMore) {
      return const CommandSuccess<void>();
    }
    final accGen = _accountGeneration;
    final gen = _libraryArtistsGeneration;
    _libraryArtistsLoadingMore = true;
    _notify();
    try {
      final page = await _browseAdapter.fetchLibraryArtists(
        continuation: token,
      );
      if (_disposed ||
          accGen != _accountGeneration ||
          gen != _libraryArtistsGeneration) {
        return const CommandSuccess<void>();
      }
      final existingIds = {for (final a in _libraryArtists) a.browseId};
      _libraryArtists = List<LibraryArtist>.unmodifiable([
        ..._libraryArtists,
        for (final a in page.items)
          if (existingIds.add(a.browseId)) a,
      ]);
      _libraryArtistsContinuation = page.continuation != token
          ? page.continuation
          : null;
      _libraryArtistsLoadingMore = false;
      _notify();
      return CommandSuccess<int>(page.items.length);
    } catch (e) {
      if (_disposed || accGen != _accountGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      _libraryArtistsLoadingMore = false;
      _notify();
      return CommandFailure(mapInnerTubeException(e));
    }
  }

  /// Refreshes Library Songs (`FEmusic_liked_videos`) with race protection.
  Future<CommandResult> refreshLibrarySongs() async {
    if (_disposed) return const CommandSuccess<void>();
    final accGen = _accountGeneration;
    final gen = ++_librarySongsGeneration;
    _librarySongsLoading = true;
    _librarySongsError = null;
    _notify();
    try {
      final page = await _browseAdapter.fetchLibrarySongs();
      if (_disposed ||
          accGen != _accountGeneration ||
          gen != _librarySongsGeneration) {
        return const CommandSuccess<void>();
      }
      _librarySongs = page.items;
      _librarySongsContinuation = page.continuation;
      _librarySongsLoading = false;
      mergeTrackRatings([for (final s in page.items) s.track]);
      final res = CommandSuccess<List<LibrarySong>>(page.items);
      _lastResult = res;
      _notify();
      return res;
    } catch (e) {
      if (_disposed ||
          accGen != _accountGeneration ||
          gen != _librarySongsGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      final failure = mapInnerTubeException(e);
      _librarySongsLoading = false;
      _librarySongsError = failure;
      _notify();
      return CommandFailure(failure);
    }
  }

  Future<CommandResult> loadMoreLibrarySongs() async {
    final token = _librarySongsContinuation;
    if (_disposed ||
        token == null ||
        token.isEmpty ||
        _librarySongsLoadingMore) {
      return const CommandSuccess<void>();
    }
    final accGen = _accountGeneration;
    final gen = _librarySongsGeneration;
    _librarySongsLoadingMore = true;
    _notify();
    try {
      final page = await _browseAdapter.fetchLibrarySongs(continuation: token);
      if (_disposed ||
          accGen != _accountGeneration ||
          gen != _librarySongsGeneration) {
        return const CommandSuccess<void>();
      }
      final existingIds = {for (final s in _librarySongs) s.track.videoId};
      final base = _librarySongs.length;
      _librarySongs = List<LibrarySong>.unmodifiable([
        ..._librarySongs,
        for (final s in page.items)
          if (existingIds.add(s.track.videoId))
            LibrarySong(
              track: s.track,
              addedOrder: base + s.addedOrder,
              addedDateLabel: s.addedDateLabel,
              removeFeedbackToken: s.removeFeedbackToken,
            ),
      ]);
      _librarySongsContinuation = page.continuation != token
          ? page.continuation
          : null;
      _librarySongsLoadingMore = false;
      mergeTrackRatings([for (final s in page.items) s.track]);
      _notify();
      return CommandSuccess<int>(page.items.length);
    } catch (e) {
      if (_disposed || accGen != _accountGeneration) {
        return CommandFailure(mapInnerTubeException(e));
      }
      _librarySongsLoadingMore = false;
      _notify();
      return CommandFailure(mapInnerTubeException(e));
    }
  }

  Future<CommandResult> removeSongFromLibrary(LibrarySong song) async {
    if (_disposed) return const CommandSuccess<void>();
    final accGen = _accountGeneration;
    try {
      if (song.removeFeedbackToken != null &&
          song.removeFeedbackToken!.isNotEmpty) {
        await _browseAdapter.sendFeedbackToken(song.removeFeedbackToken!);
      }
      if (_disposed || accGen != _accountGeneration) {
        return const CommandSuccess<void>();
      }
      _librarySongs = _librarySongs
          .where((s) => s.track.videoId != song.track.videoId)
          .toList(growable: false);
      _notify();
      return const CommandSuccess<void>();
    } catch (e) {
      return CommandFailure(mapInnerTubeException(e));
    }
  }

  /// Plays or enqueues an album or artist's tracks directly from Library cards.
  Future<CommandResult> playAlbumById(
    String browseId, {
    String? title,
    bool shuffle = false,
    bool enqueueOnly = false,
  }) async {
    final playOrEnqueue = _playOrEnqueueTracks;
    if (playOrEnqueue == null || _disposed) {
      return const CommandFailure(InvalidState('Playback not attached.'));
    }
    try {
      final page = await _browseAdapter.fetchAllPlaylistTracks(browseId);
      if (_disposed) return const CommandSuccess<void>();
      var tracks = List<Track>.of(page.tracks);
      if (tracks.isEmpty) {
        return const CommandFailure(
          InvalidState('Album has no playable tracks.'),
        );
      }
      if (shuffle && tracks.length > 1) {
        tracks.shuffle();
      }
      return await playOrEnqueue(
        tracks,
        enqueueOnly: enqueueOnly,
        sourceLabel: title ?? page.playlistTitle,
      );
    } catch (e) {
      return CommandFailure(mapInnerTubeException(e));
    }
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
