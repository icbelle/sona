/// User settings, EQ, loudness normalization, watchtime gate, and `WEB_REMIX` cookie auth (`CONTRACTS.md` §6.9).
///
/// Ownership: `lib/state/`. Foundation-only reactivity (`ChangeNotifier`).
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/models/models.dart';

final class SettingsState extends ChangeNotifier {
  SettingsState({
    required this._auth,
    SettingsStore? settingsStore,
    this._googleSignInLauncher,
    this._fetchAccountProfile,
    this._fetchImportedAccountProfile,
    this._onAuthChanged,
    this._onAccountIdAdopted,
    this._onSigningOutLastAccount,
    this._onThemeColorChanged,
    this._onEqualizerChanged,
    this._onEqualizerPreview,
    this._onLoudnessChanged,
    this._onSmoothPauseFadeChanged,
    this._onDiscordRpcSettingsChanged,
    this._onGlobalHotkeysChanged,
    this._onWatchtimeGateChanged,
    this._onLocaleChanged,
    this._onPlayerPreferencesLoaded,
    this._onSettingsPersisted,
  }) : _settingsStore = settingsStore ?? InMemorySettingsStore();

  static const bool defaultWatchtimeReportingEnabled = false;
  static const bool defaultReportYouTubeHistory = true;
  static const bool defaultSmoothPauseFadeEnabled = true;
  static const bool defaultResonanceEnabled = true;
  static const bool defaultReducedMotion = false;
  static const int defaultCacheBudgetBytes = 512 * 1024 * 1024;
  static const String defaultLocaleCode = 'en';
  static const List<String> supportedLocaleCodes = [
    'en',
    'tr',
    'es',
    'de',
    'pt',
    'fr',
    'ru',
  ];

  static String normalizeLocaleCode(Object? raw) {
    final text = raw?.toString().trim().toLowerCase() ?? '';
    if (text.isEmpty) return defaultLocaleCode;
    final base = text.split(RegExp(r'[-_]')).first;
    return supportedLocaleCodes.contains(base) ? base : defaultLocaleCode;
  }

  final SapisidHashAuth _auth;
  final SettingsStore _settingsStore;
  final GoogleSignInLauncher? _googleSignInLauncher;
  final Future<AccountProfile?> Function()? _fetchAccountProfile;
  final Future<AccountProfile?> Function(
    String cookieHeader, {
    String authUser,
    String? pageId,
  })?
  _fetchImportedAccountProfile;
  final void Function(AuthStatus status)? _onAuthChanged;
  final Future<void> Function(String fromAccountId, String toAccountId)?
  _onAccountIdAdopted;
  final Future<void> Function()? _onSigningOutLastAccount;
  final void Function(TrackPalette? staticPalette)? _onThemeColorChanged;
  final Future<void> Function(EqualizerSettings eq)? _onEqualizerChanged;
  final void Function(EqualizerSettings eq)? _onEqualizerPreview;
  final Future<void> Function(bool enabled)? _onLoudnessChanged;
  final void Function(bool enabled)? _onSmoothPauseFadeChanged;
  final void Function(DiscordRpcSettings settings)?
  _onDiscordRpcSettingsChanged;
  final void Function(HotkeyBindingsConfig config)? _onGlobalHotkeysChanged;
  final void Function(bool enabled)? _onWatchtimeGateChanged;
  final Future<void> Function(String localeCode)? _onLocaleChanged;
  final Future<void> Function()? _onPlayerPreferencesLoaded;
  final void Function()? _onSettingsPersisted;

  AuthStatus _authStatus = AuthStatus.anonymous;
  bool _isSwitchingAccount = false;
  bool _signingOutLastAccount = false;
  bool _isSigningInWithGoogle = false;
  bool _disposed = false;
  int _profileRequest = 0;
  Future<void>? _profileWrite;

  List<SavedAccount> get accounts => _auth.accounts;
  SavedAccount? get activeAccount => _auth.activeAccount;
  Set<String> get knownAccountIds => Set<String>.unmodifiable({
    for (final account in accounts)
      if (account.id.trim().isNotEmpty) account.id,
    for (final id in _accountIdentities.values)
      if (id.trim().isNotEmpty) id,
  });
  bool get isSwitchingAccount => _isSwitchingAccount;
  bool get isSigningOutLastAccount => _signingOutLastAccount;
  bool get hasSignedInSession => accounts.isNotEmpty && !_signingOutLastAccount;
  bool get isSigningInWithGoogle => _isSigningInWithGoogle;
  bool get supportsGoogleSignIn => _googleSignInLauncher != null;

  AccountProfile? get _googleProfile {
    final account = activeAccount;
    if (account == null || account.displayName.isEmpty) return null;
    return AccountProfile(
      displayName: account.displayName,
      accountHandle: account.handleOrEmail,
      avatarUrl: account.avatarUrl,
    );
  }

  bool _loadingAccountProfile = false;
  String? _customDisplayName;
  String? _customAvatarPath;
  EqualizerSettings _equalizer = EqualizerSettings.flat;
  int _cacheBudgetBytes = defaultCacheBudgetBytes;
  bool _loudnessNormalizationEnabled = true;
  bool _smoothPauseFadeEnabled = defaultSmoothPauseFadeEnabled;
  DiscordRpcSettings _discordRpcSettings = const DiscordRpcSettings();
  HotkeyBindingsConfig _globalHotkeysConfig = HotkeyBindingsConfig.defaults();
  bool _watchtimeReportingEnabled = defaultWatchtimeReportingEnabled;
  bool _reportYouTubeHistory = defaultReportYouTubeHistory;
  final _liveBackdrop = ValueNotifier(defaultResonanceEnabled);
  static const int fixedQueueNoticeMs = 2500;
  bool _reducedMotion = defaultReducedMotion;
  PlayerBarLayout _playerBarLayout = PlayerBarLayout.youtubeMusic;
  SidebarPlaylistLayout _sidebarPlaylistLayout = SidebarPlaylistLayout.artwork;

  static const _deviceFlags = {
    'hasSeenAccountOnboarding',
    'hasSeenSettingsOnboarding',
  };
  final _preferences = <String, bool>{
    'ytmLyricsPreviewEnabled': false,
    'hasSeenAccountOnboarding': false,
    'hasSeenSettingsOnboarding': false,
  };
  static const String _accountIdentityRegistryKey = 'accountIdentityRegistry';
  final _records = <String, dynamic>{};
  final _accountIdentities = <String, String>{};
  bool _recordsLoaded = false;
  Future<void>? _backgroundPersistChain;

  Future<void> flushPendingPersistence() async {
    while (true) {
      final pending = _backgroundPersistChain;
      if (pending == null) break;
      try {
        await pending;
      } catch (_) {
        // Non-fatal persistence flush.
      }
      if (identical(_backgroundPersistChain, pending)) {
        _backgroundPersistChain = null;
        break;
      }
    }
  }

  Future<void> _enqueueBackgroundWrite(
    Map<String, dynamic> values, {
    bool waitForWrite = false,
  }) async {
    final previous = _backgroundPersistChain;
    Future<void> run() async {
      try {
        await _settingsStore.writeAll(values);
      } catch (_) {
        // Non-fatal persistence failure; keep in-memory state active.
      }
    }

    final next = previous == null ? run() : previous.then((_) => run());
    late final Future<void> tail;
    tail = next.catchError((_) {}).whenComplete(() {
      if (identical(_backgroundPersistChain, tail)) {
        _backgroundPersistChain = null;
      }
    });
    _backgroundPersistChain = tail;
    if (waitForWrite) {
      await tail;
    } else {
      unawaited(tail);
    }
  }

  static String _normalizeAvatarIdentity(String? rawUrl) {
    final trimmed = rawUrl?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return trimmed.toLowerCase();
    // Strip Google's dynamic photo sizing suffix (e.g. `=s96-c` or `=w120-h120`)
    // so identical profile photos hash consistently across sessions.
    final strippedPath = uri.path.replaceFirst(RegExp(r'=[^/]+$'), '');
    return '${uri.host.toLowerCase()}$strippedPath';
  }

  static List<String> _primaryIdentityKeysFor({
    String? handleOrEmail,
    String? pageId,
  }) {
    final keys = <String>[];
    final normalizedHandle = handleOrEmail?.trim().toLowerCase() ?? '';
    if (normalizedHandle.isNotEmpty) {
      keys.add(
        sha256
            .convert(utf8.encode('youtubeMusic:handle:$normalizedHandle'))
            .toString(),
      );
    }
    final normalizedPageId = SavedAccount.normalizePageId(pageId)
        ?.toLowerCase();
    if (normalizedPageId != null) {
      keys.add(
        sha256
            .convert(utf8.encode('youtubeMusic:page:$normalizedPageId'))
            .toString(),
      );
    }
    return keys;
  }

  static List<String> _fallbackIdentityKeysFor({
    String? displayName,
    String? avatarUrl,
    bool allowNameOnly = false,
  }) {
    final normalizedName = displayName?.trim().toLowerCase() ?? '';
    final normalizedAvatar = _normalizeAvatarIdentity(avatarUrl);
    final keys = <String>[];
    if (normalizedName.isNotEmpty && normalizedAvatar.isNotEmpty) {
      keys.add(
        sha256
            .convert(
              utf8.encode(
                'youtubeMusic:profile:$normalizedName|$normalizedAvatar',
              ),
            )
            .toString(),
      );
    } else if (allowNameOnly && normalizedName.isNotEmpty) {
      keys.add(
        sha256
            .convert(utf8.encode('youtubeMusic:name:$normalizedName'))
            .toString(),
      );
    }
    return keys;
  }

  void _loadAccountIdentitiesFromRecords() {
    _accountIdentities.clear();
    if (_records[_accountIdentityRegistryKey] case final Map raw) {
      for (final entry in raw.entries) {
        final key = entry.key.toString().trim();
        final value = entry.value?.toString().trim() ?? '';
        if (key.isNotEmpty && value.isNotEmpty) {
          _accountIdentities[key] = value;
        }
      }
    }
  }

  Future<void> _ensureRecordsLoaded() async {
    if (_recordsLoaded) return;
    try {
      final stored = await _settingsStore.readAll();
      if (_disposed) return;
      _records
        ..clear()
        ..addAll(stored);
      _loadAccountIdentitiesFromRecords();
    } catch (_) {
      // Keep existing in-memory state if settings store is temporarily unavailable.
    } finally {
      _recordsLoaded = true;
    }
  }

  String? _lookupRememberedAccountId(
    SavedAccount account, {
    Set<String> excludedIds = const {},
  }) {
    final primaryKeys = _primaryIdentityKeysFor(
      handleOrEmail: account.handleOrEmail,
      pageId: account.pageId,
    );
    for (final key in primaryKeys) {
      final remembered = _accountIdentities[key];
      if (remembered != null &&
          remembered.isNotEmpty &&
          !excludedIds.contains(remembered)) {
        return remembered;
      }
    }
    final fallbackKeys = _fallbackIdentityKeysFor(
      displayName: account.displayName,
      avatarUrl: account.avatarUrl,
      allowNameOnly: primaryKeys.isEmpty,
    );
    for (final key in fallbackKeys) {
      final remembered = _accountIdentities[key];
      if (remembered != null &&
          remembered.isNotEmpty &&
          !excludedIds.contains(remembered)) {
        return remembered;
      }
    }
    return null;
  }

  Future<void> _rememberAccountIdentities(
    Iterable<SavedAccount> list, {
    bool waitForWrite = false,
  }) async {
    var changed = false;
    for (final account in list) {
      if (account.id.trim().isEmpty) continue;
      final primaryKeys = _primaryIdentityKeysFor(
        handleOrEmail: account.handleOrEmail,
        pageId: account.pageId,
      );
      final allKeys = <String>[
        ...primaryKeys,
        ..._fallbackIdentityKeysFor(
          displayName: account.displayName,
          avatarUrl: account.avatarUrl,
          allowNameOnly: primaryKeys.isEmpty,
        ),
      ];
      for (final key in allKeys) {
        if (_accountIdentities[key] != account.id) {
          _accountIdentities[key] = account.id;
          changed = true;
        }
      }
    }
    if (!changed) return;
    final snapshot = Map<String, String>.from(_accountIdentities);
    _records[_accountIdentityRegistryKey] = snapshot;
    await _enqueueBackgroundWrite({
      _accountIdentityRegistryKey: snapshot,
    }, waitForWrite: waitForWrite);
  }

  String _prefixFor(SavedAccount? account) =>
      account == null ? '' : 'profile.${_scopeFor(account)}.';
  String get profilePrefix => _prefixFor(activeAccount);
  String? _overrideFor(SavedAccount account, String key) {
    final value = _records['${_prefixFor(account)}$key'];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  String? profileName(SavedAccount account) => account.id == activeAccount?.id
      ? _customDisplayName
      : _overrideFor(account, 'customDisplayName');
  String? profileAvatar(SavedAccount account) => account.id == activeAccount?.id
      ? _customAvatarPath
      : _overrideFor(account, 'customAvatarPath');

  double localVolume = 1;
  bool localAutoplay = true;
  Future<void> saveLocalPlayback({double? volume, bool? autoplay}) async {
    if (volume != null) localVolume = volume;
    if (autoplay != null) localAutoplay = autoplay;
    await _savePlaybackValues({
      'localVolume': ?volume,
      'localAutoplay': ?autoplay,
    });
  }

  // Slider changes only update the playback keys of the originating account.
  Future<void> _savePlaybackValues(Map<String, dynamic> changes) async {
    final prefix = profilePrefix;
    final values = <String, dynamic>{
      'profileSettingsVersion': 1,
      for (final e in changes.entries) '$prefix${e.key}': e.value,
    };
    _records.addAll(values);
    try {
      await _enqueueBackgroundWrite(values, waitForWrite: true);
    } catch (e) {
      if (!_disposed && prefix == profilePrefix) {
        _lastResult = CommandFailure(
          StorageFailure('Could not save playback preferences: $e'),
        );
      }
    }
  }

  String? playlistCover(String id) {
    final value = _records['${profilePrefix}playlistCover.$id'];
    return value is String && value.startsWith('file:') ? value : null;
  }

  Future<void> setPlaylistCover(String id, String? uri) async {
    final key = '${profilePrefix}playlistCover.$id';
    await _settingsStore.writeAll({key: uri ?? ''});
    _records[key] = uri;
    if (!_disposed) notifyListeners();
  }

  bool get ytmLyricsPreviewEnabled => _preferences['ytmLyricsPreviewEnabled']!;
  bool get lyricsPreview => _preferences[previewKey]!;
  String get previewKey => 'ytmLyricsPreviewEnabled';
  bool get hasSeenAccountOnboarding =>
      _preferences['hasSeenAccountOnboarding']!;
  bool get hasSeenSettingsOnboarding =>
      _preferences['hasSeenSettingsOnboarding']!;
  Future<void> setPreference(String key, bool value) async {
    if (!_preferences.containsKey(key)) return;
    _preferences[key] = value;
    notifyListeners();
    if (_deviceFlags.contains(key)) {
      await _persistChangedKeys(deviceChanges: {key: value});
    } else {
      await _persistChangedKeys(profileChanges: {key: value});
    }
  }

  final _orders = <String, List<String>>{};
  String get libraryScope => _scopeFor(activeAccount);
  static String _scopeFor(SavedAccount? account) => sha256
      .convert(utf8.encode('youtubeMusic:${account?.id ?? "guest"}'))
      .toString();
  List<T> ordered<T>(
    Iterable<T> items,
    String Function(T) id,
    bool Function(T) pinned,
  ) {
    final keys = _orders[libraryScope] ?? const [];
    final rank = {for (final (i, k) in keys.indexed) k: i};
    final list = items.indexed.toList();
    list.sort((a, b) {
      final first = pinned(a.$2), second = pinned(b.$2);
      if (first != second) return first ? -1 : 1;
      return (rank[id(a.$2)] ?? keys.length + a.$1).compareTo(
        rank[id(b.$2)] ?? keys.length + b.$1,
      );
    });
    return list.map((v) => v.$2).toList();
  }

  Future<void> reorderLibrary(List<String> ids, int from, int to) async {
    final next = List.of(ids);
    next.insert(to, next.removeAt(from));
    final old = _orders[libraryScope] ?? const [];
    final visible = ids.toSet();
    final merged = [...old, ...ids.where((k) => !old.contains(k))];
    int j = 0;
    _orders[libraryScope] = [
      for (final k in merged)
        if (visible.contains(k)) next[j++] else k,
    ];
    notifyListeners();
    await _persistChangedKeys(
      deviceChanges: {
        'libraryOrders': {
          for (final entry in _orders.entries)
            entry.key: List<String>.of(entry.value),
        },
      },
    );
  }

  bool _performanceMode = false;
  bool _pauseAnimationsWhenUnfocused = true;
  bool _startupAnimationEnabled = true;
  ThemeColorMode _themeColorMode = ThemeColorMode.dynamicAlbumArt;
  String _staticThemeColorId = kDefaultStaticThemeColorId;
  int? _customStaticThemeArgb;
  String _localeCode = defaultLocaleCode;
  HomeLayoutPreferences _homeLayout = HomeLayoutPreferences.defaults;
  LibraryLayoutPreferences _libraryLayout = LibraryLayoutPreferences.defaults;
  List<Track> _pinnedTracks = const [];
  Track? _lastPlayedTrack;
  CommandResult? _lastResult;

  AuthStatus get authStatus => _authStatus;
  String? get googleDisplayName => _googleProfile?.displayName;
  String? get googleAccountHandle => _googleProfile?.accountHandle;
  String? get googleAvatarUrl => _googleProfile?.avatarUrl;
  String? get customDisplayName => _customDisplayName;
  String? get customAvatarPath => _customAvatarPath;
  bool get loadingAccountProfile => _loadingAccountProfile;

  bool get hasCustomProfile =>
      (_customDisplayName != null && _customDisplayName!.isNotEmpty) ||
      (_customAvatarPath != null && _customAvatarPath!.isNotEmpty);

  /// Effective user display name: custom override first, then live Google name.
  String? get effectiveDisplayName {
    final custom = _customDisplayName?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    final google = _googleProfile?.displayName.trim();
    if (google != null && google.isNotEmpty) return google;
    return null;
  }

  /// Effective avatar source (local file path or `http(s)://` URL): custom first, then Google photo.
  String? get effectiveAvatarSource {
    final custom = _customAvatarPath?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    final google = _googleProfile?.avatarUrl?.trim();
    if (google != null && google.isNotEmpty) return google;
    return null;
  }

  EqualizerSettings get equalizer => _equalizer;
  int get cacheBudgetBytes => _cacheBudgetBytes;
  bool get loudnessNormalizationEnabled => _loudnessNormalizationEnabled;
  bool get smoothPauseFadeEnabled => _smoothPauseFadeEnabled;
  DiscordRpcSettings get discordRpcSettings => _discordRpcSettings;

  /// Disabled by default (`false`) until live-capture parity verification completes.
  bool get watchtimeReportingEnabled => _watchtimeReportingEnabled;

  /// Reports played tracks to YouTube Music watch history (`playbackTracking`) so Home & mixes adapt.
  bool get reportYouTubeHistory => _reportYouTubeHistory;

  /// Interactive GPU Resonance fragment shader backdrop behind `NowPlayingScreen`.
  bool get heatwaveEnabled => _liveBackdrop.value;
  ValueListenable<bool> get liveBackdrop => _liveBackdrop;
  Duration get queueNoticeDuration =>
      const Duration(milliseconds: fixedQueueNoticeMs);

  PlayerBarLayout get playerBarLayout => _playerBarLayout;
  bool get isCenteredPlayerBarLayout =>
      _playerBarLayout == PlayerBarLayout.centered;

  SidebarPlaylistLayout get sidebarPlaylistLayout =>
      SidebarPlaylistLayout.artwork;
  bool get showSidebarPlaylistArtwork => true;

  /// Performance / Reduced Motion mode: simplifies spring animations and disables live GPU backdrop.
  bool get reducedMotion => _reducedMotion;
  bool get performanceMode => _performanceMode;
  bool get reduceVisualMotion => _performanceMode || _reducedMotion;
  bool get pauseAnimationsWhenUnfocused => _pauseAnimationsWhenUnfocused;
  bool get startupAnimationEnabled => _startupAnimationEnabled;

  /// Active theme color mode (`Dynamic (Album Art)` or `Static Color`).
  ThemeColorMode get themeColorMode => _themeColorMode;
  bool get isStaticThemeColor => _themeColorMode == ThemeColorMode.staticColor;
  String get staticThemeColorId => _staticThemeColorId;
  int? get customStaticThemeArgb => _customStaticThemeArgb;
  StaticThemeColor get staticThemeColor =>
      staticThemeColorById(_staticThemeColorId);
  TrackPalette? get activeStaticThemePalette {
    if (!isStaticThemeColor) return null;
    if (_customStaticThemeArgb != null) {
      return buildPaletteFromSeedArgb(
        _customStaticThemeArgb!,
        sourceUrl: 'custom:${_customStaticThemeArgb!.toRadixString(16)}',
      );
    }
    return buildStaticThemePalette(staticThemeColor);
  }

  /// Persisted per-account Library category order, visibility, view mode, card
  /// size, sorting, custom orders, pinned albums/artists, and local folders.
  LibraryLayoutPreferences get libraryLayout => _libraryLayout;

  Future<void> updateLibraryLayout(
    LibraryLayoutPreferences Function(LibraryLayoutPreferences current) update,
  ) async {
    final next = update(_libraryLayout);
    if (next == _libraryLayout) return;
    _libraryLayout = next;
    notifyListeners();
    await _persistChangedKeys(profileChanges: {'libraryLayout': next.toJson()});
  }

  Future<void> resetLibraryLayout() async {
    final next = LibraryLayoutPreferences.defaults.copyWith(
      pinnedAlbumIds: _libraryLayout.pinnedAlbumIds,
      pinnedArtistIds: _libraryLayout.pinnedArtistIds,
      localMusicFolders: _libraryLayout.localMusicFolders,
      localMusicFiles: _libraryLayout.localMusicFiles,
    );
    _libraryLayout = next;
    notifyListeners();
    await _persistChangedKeys(profileChanges: {'libraryLayout': next.toJson()});
  }

  Future<void> togglePinAlbum(String browseId) async {
    final id = browseId.trim();
    if (id.isEmpty) return;
    final list = List<String>.of(_libraryLayout.pinnedAlbumIds);
    if (!list.remove(id)) {
      list.insert(0, id);
    }
    await updateLibraryLayout((c) => c.copyWith(pinnedAlbumIds: list));
  }

  Future<void> togglePinArtist(String browseIdOrName) async {
    final key = browseIdOrName.trim().toLowerCase();
    if (key.isEmpty) return;
    final list = List<String>.of(_libraryLayout.pinnedArtistIds);
    if (!list.remove(key)) {
      list.insert(0, key);
    }
    await updateLibraryLayout((c) => c.copyWith(pinnedArtistIds: list));
  }

  /// The bundled locale overrides legacy account preferences.
  String get localeCode => _localeCode;

  /// Persisted per-profile Home screen shelf order, visibility, mood filter
  /// toggle, and remembered YouTube Music shelf catalog.
  HomeLayoutPreferences get homeLayout => _homeLayout;

  Future<void> setHomeMoodFiltersEnabled(bool enabled) async {
    final next = _homeLayout.withMoodFilters(enabled);
    if (next == _homeLayout) return;
    _homeLayout = next;
    notifyListeners();
    await _persistChangedKeys(profileChanges: {'homeLayout': next.toJson()});
  }

  Future<void> setHomeShelfVisible(
    String shelfKey, {
    required bool visible,
    required List<String> displayedOrder,
  }) async {
    final next = _homeLayout.withVisibility(
      shelfKey,
      visible: visible,
      displayedOrder: displayedOrder,
    );
    if (next == _homeLayout) return;
    _homeLayout = next;
    notifyListeners();
    await _persistChangedKeys(profileChanges: {'homeLayout': next.toJson()});
  }

  Future<void> reorderHomeShelves(
    List<String> displayedOrder,
    int from,
    int to,
  ) async {
    final next = _homeLayout.withReorder(displayedOrder, from, to);
    if (next == _homeLayout) return;
    _homeLayout = next;
    notifyListeners();
    await _persistChangedKeys(profileChanges: {'homeLayout': next.toJson()});
  }

  Future<void> recordDiscoveredHomeShelves(List<FeedRow> rows) async {
    if (_disposed || rows.isEmpty) return;
    final next = _homeLayout.mergeDiscoveredYouTubeShelves(rows);
    if (next == _homeLayout) return;
    _homeLayout = next;
    notifyListeners();
    await _persistChangedKeys(profileChanges: {'homeLayout': next.toJson()});
  }

  Future<void> resetHomeLayout() async {
    final next = _homeLayout.resetToDefault();
    if (next == _homeLayout) return;
    _homeLayout = next;
    notifyListeners();
    await _persistChangedKeys(profileChanges: {'homeLayout': next.toJson()});
  }

  /// Tracks pinned to "Listen again" / Quick Access (persisted in SettingsStore).
  static const quickAccessLimit = 9;
  List<Track> get pinnedTracks => _pinnedTracks;

  /// Most recently played track for the active account profile (persisted in SettingsStore).
  Track? get lastPlayedTrack => _lastPlayedTrack;

  static Map<String, dynamic> _encodeStoredTrack(Track track) => {
    'videoId': track.videoId,
    'title': track.title,
    'artist': track.artistLabel,
    'durationMs': track.duration.inMilliseconds,
    'thumbnailUrl': track.thumbnails.isNotEmpty
        ? track.thumbnails.last.url
        : '',
  };

  static Track? _decodeStoredTrack(Object? raw) {
    if (raw is! Map) return null;
    final vid = raw['videoId']?.toString().trim() ?? '';
    final title = raw['title']?.toString().trim() ?? '';
    if (vid.isEmpty || title.isEmpty) return null;
    final artistName = raw['artist']?.toString().trim() ?? '';
    final thumbUrl = raw['thumbnailUrl']?.toString().trim() ?? '';
    final durMs = raw['durationMs'] is num
        ? (raw['durationMs'] as num).toInt()
        : 0;
    return Track(
      videoId: vid,
      title: title,
      artists: artistName.isNotEmpty ? [ArtistRef(name: artistName)] : const [],
      duration: Duration(milliseconds: durMs < 0 ? 0 : durMs),
      thumbnails: thumbUrl.isNotEmpty
          ? [Thumbnail(url: thumbUrl, width: 226, height: 226)]
          : const [],
    );
  }

  /// Records the active account's most recently played track without blocking UI transitions.
  void recordLastPlayedTrack(Track track) {
    if (_disposed || !hasSignedInSession) return;
    final videoId = track.videoId.trim();
    final title = track.title.trim();
    if (videoId.isEmpty || title.isEmpty) return;
    final nextThumb = track.thumbnails.isNotEmpty
        ? track.thumbnails.last.url
        : '';
    final prev = _lastPlayedTrack;
    final prevThumb = prev != null && prev.thumbnails.isNotEmpty
        ? prev.thumbnails.last.url
        : '';
    if (prev != null &&
        prev.videoId == videoId &&
        prev.title == title &&
        prev.artistLabel == track.artistLabel &&
        prev.duration == track.duration &&
        prevThumb == nextThumb) {
      return;
    }
    _lastPlayedTrack = track;
    final prefix = profilePrefix;
    final encoded = _encodeStoredTrack(track);
    final key = '${prefix}lastPlayedTrack';
    _records['profileSettingsVersion'] = 1;
    _records[key] = encoded;
    unawaited(
      _enqueueBackgroundWrite({'profileSettingsVersion': 1, key: encoded}),
    );
  }

  /// Clears stored last-played track entries (used when clearing local history).
  Future<void> clearLastPlayedTrack() async {
    _lastPlayedTrack = null;
    final updates = <String, dynamic>{};
    for (final key in _records.keys.toList()) {
      if (key == 'lastPlayedTrack' || key.endsWith('.lastPlayedTrack')) {
        _records[key] = '';
        updates[key] = '';
      }
    }
    if (updates.isNotEmpty) {
      await _enqueueBackgroundWrite(updates, waitForWrite: true);
    }
  }

  bool isTrackPinned(String videoId) =>
      _pinnedTracks.any((t) => t.videoId == videoId);

  String get phaseLabel =>
      'Phase 1-2 (Cookie auth, 10-band EQ, loudness trim, watchtime dev gate)';
  CommandResult? get lastResult => _lastResult;

  Future<void> restoreAll({bool deferProfileRefresh = false}) async {
    await restoreAuth(deferProfileRefresh: deferProfileRefresh);
    await reloadFromStore();
  }

  /// Reloads syncable user settings from [SettingsStore] and re-applies DSP/gate hooks
  /// (used both at startup and after remote LWW settings are pulled by `SyncEngine`).
  Future<void> reloadFromStore() async {
    try {
      final stored = await _settingsStore.readAll();
      if (_disposed) return;
      _records
        ..clear()
        ..addAll(stored);
      _loadAccountIdentitiesFromRecords();
      _recordsLoaded = true;
      for (final key in _deviceFlags) {
        _preferences[key] = stored[key] == true;
      }
      _orders.clear();
      if (stored['libraryOrders'] case final Map orders) {
        for (final entry in orders.entries) {
          if (entry.value case final List values) {
            _orders[entry.key.toString()] = values
                .whereType<String>()
                .toSet()
                .toList();
          }
        }
      }
      // Assign the old device-wide preferences to the account that was
      // already signed in at upgrade. A newly added account always starts clean.
      if (stored['profileSettingsVersion'] == null && activeAccount != null) {
        final defaults = _defaults();
        final migrated = <String, dynamic>{'profileSettingsVersion': 1};
        for (final key in [...defaults.keys, 'localSearchHistory']) {
          if (!stored.containsKey(key)) continue;
          migrated['$profilePrefix$key'] = stored[key];
          migrated[key] = key == 'localSearchHistory'
              ? <String>[]
              : defaults[key];
        }
        _records.addAll(migrated);
        await _settingsStore.writeAll(migrated);
      }
      if (accounts.isNotEmpty) {
        await _rememberAccountIdentities(accounts, waitForWrite: true);
      }
    } catch (e) {
      _lastResult = CommandFailure(
        StorageFailure('Failed to restore persisted settings: $e'),
      );
    }
    if (!_disposed) await _activateProfile();
  }

  Map<String, dynamic> _defaults() => {
    'ytmLyricsPreviewEnabled': false,
    'equalizer': EqualizerSettings.flat.toJson(),
    'loudnessNormalizationEnabled': true,
    'smoothPauseFadeEnabled': defaultSmoothPauseFadeEnabled,
    'discordRpcEnabled': false,
    'discordRpcShowWhenPaused': false,
    'discordRpcShowListenButton': true,
    'discordRpcCustomAppId': '',
    'globalHotkeys': HotkeyBindingsConfig.defaults().toJson(),
    'watchtimeReportingEnabled': defaultWatchtimeReportingEnabled,
    'reportYouTubeHistory': defaultReportYouTubeHistory,
    'localVolume': 1.0,
    'localAutoplay': true,
    'heatwaveEnabled': defaultResonanceEnabled,
    'playerBarLayout': PlayerBarLayout.youtubeMusic.storageValue,
    'sidebarPlaylistLayout': SidebarPlaylistLayout.artwork.storageValue,
    'reducedMotion': defaultReducedMotion,
    'performanceMode': false,
    'pauseAnimationsWhenUnfocused': true,
    'startupAnimationEnabled': true,
    'themeColorMode': ThemeColorMode.dynamicAlbumArt.storageValue,
    'staticThemeColorId': kDefaultStaticThemeColorId,
    'customStaticThemeArgb': null,
    'cacheBudgetBytes': defaultCacheBudgetBytes,
    'localeCode': defaultLocaleCode,
    'customDisplayName': '',
    'customAvatarPath': '',
    'homeLayout': HomeLayoutPreferences.defaults.toJson(),
    'libraryLayout': LibraryLayoutPreferences.defaults.toJson(),
    'pinnedTracks': const [],
  };

  Future<void> _activateProfile() async {
    final prefix = profilePrefix;
    final defaults = _defaults();
    T value<T>(String key) {
      final saved = _records['$prefix$key'];
      return saved is T ? saved : defaults[key] as T;
    }

    String? optionalText(String key) {
      final text = value<String>(key).trim();
      return text.isEmpty ? null : text;
    }

    for (final key in _preferences.keys) {
      if (!_deviceFlags.contains(key)) _preferences[key] = value<bool>(key);
    }
    _loudnessNormalizationEnabled = value<bool>('loudnessNormalizationEnabled');
    _smoothPauseFadeEnabled = value<bool>('smoothPauseFadeEnabled');
    _discordRpcSettings = DiscordRpcSettings(
      enabled: value<bool>('discordRpcEnabled'),
      showWhenPaused: value<bool>('discordRpcShowWhenPaused'),
      showListenButton: value<bool>('discordRpcShowListenButton'),
      customApplicationId: value<String>('discordRpcCustomAppId').trim(),
    );
    _globalHotkeysConfig = HotkeyBindingsConfig.fromJson(
      _records['${prefix}globalHotkeys'],
    );
    _watchtimeReportingEnabled = value<bool>('watchtimeReportingEnabled');
    _reportYouTubeHistory = value<bool>('reportYouTubeHistory');
    _liveBackdrop.value = value<bool>('heatwaveEnabled');
    _playerBarLayout = PlayerBarLayout.fromStorage(
      _records['${prefix}playerBarLayout'] ?? defaults['playerBarLayout'],
    );
    // Sidebar playlists always display cover art layout.
    _sidebarPlaylistLayout = SidebarPlaylistLayout.artwork;
    _reducedMotion = value<bool>('reducedMotion');
    _performanceMode = value<bool>('performanceMode') || _reducedMotion;
    _pauseAnimationsWhenUnfocused = value<bool>('pauseAnimationsWhenUnfocused');
    _startupAnimationEnabled = value<bool>('startupAnimationEnabled');
    _themeColorMode = ThemeColorMode.fromStorage(
      _records['${prefix}themeColorMode'] ?? defaults['themeColorMode'],
    );
    _staticThemeColorId = staticThemeColorById(
      (_records['${prefix}staticThemeColorId'] ??
              defaults['staticThemeColorId'])
          ?.toString(),
    ).id;
    final rawCustomArgb = _records['${prefix}customStaticThemeArgb'];
    _customStaticThemeArgb = rawCustomArgb is num
        ? rawCustomArgb.toInt()
        : null;
    final budget = value<int>('cacheBudgetBytes');
    _cacheBudgetBytes = budget > 0 ? budget : defaultCacheBudgetBytes;
    final rawLocale =
        _records['${prefix}localeCode'] ??
        (prefix.isEmpty ? _records['lastLocaleCode'] : null);
    _localeCode = normalizeLocaleCode(rawLocale);
    _customDisplayName = optionalText('customDisplayName');
    _customAvatarPath = optionalText('customAvatarPath');
    _homeLayout = HomeLayoutPreferences.fromJson(
      _records['${prefix}homeLayout'],
    );
    _libraryLayout = LibraryLayoutPreferences.fromJson(
      _records['${prefix}libraryLayout'],
    );
    localVolume = value<num>('localVolume').clamp(0, 1).toDouble();
    localAutoplay = value<bool>('localAutoplay');
    _pinnedTracks = const [];
    _lastPlayedTrack = null;
    _equalizer = EqualizerSettings.flat;
    try {
      _equalizer = EqualizerSettings.fromJson(
        Map<String, dynamic>.from(value<Map>('equalizer')),
      );
      final parsed = <Track>[];
      for (final entry in value<List>('pinnedTracks')) {
        final track = _decodeStoredTrack(entry);
        if (track != null) parsed.add(track);
      }
      _pinnedTracks = List<Track>.unmodifiable(parsed);
      _lastPlayedTrack = _decodeStoredTrack(
        _records['${prefix}lastPlayedTrack'],
      );
    } catch (e) {
      _lastResult = CommandFailure(
        StorageFailure('Failed to restore persisted settings: $e'),
      );
    }

    await _onEqualizerChanged?.call(_equalizer);
    await _onLoudnessChanged?.call(_loudnessNormalizationEnabled);
    _onSmoothPauseFadeChanged?.call(_smoothPauseFadeEnabled);
    _onDiscordRpcSettingsChanged?.call(_discordRpcSettings);
    _onGlobalHotkeysChanged?.call(_globalHotkeysConfig);
    _onWatchtimeGateChanged?.call(_watchtimeReportingEnabled);
    _onThemeColorChanged?.call(activeStaticThemePalette);
    await _onLocaleChanged?.call(_localeCode);
    await _onPlayerPreferencesLoaded?.call();
    if (!_disposed) notifyListeners();
  }

  Future<void> restoreAuth({bool deferProfileRefresh = false}) async {
    try {
      await _auth.restoreAccounts();
    } catch (_) {
      _lastResult = const CommandFailure(
        StorageFailure('Failed to restore accounts.'),
      );
    }
    if (_disposed) return;
    _authStatus = _auth.status;
    notifyListeners();
    if (!deferProfileRefresh &&
        _authStatus.isAuthenticated &&
        _googleProfile == null) {
      unawaited(refreshAccountProfile());
    }
  }

  Future<CommandResult> refreshAccountProfile() async {
    final account = activeAccount;
    final fetcher = _fetchAccountProfile;
    if (account == null ||
        fetcher == null ||
        _isSwitchingAccount ||
        _disposed) {
      return CommandSuccess<AccountProfile?>(_googleProfile);
    }
    final request = ++_profileRequest;
    _loadingAccountProfile = true;
    notifyListeners();

    try {
      final profile = await fetcher();
      await _profileWrite;
      if (profile != null && request == _profileRequest && !_disposed) {
        await _ensureRecordsLoaded();
        final resolvedHandle = profile.accountHandle ?? account.handleOrEmail;
        final otherIds = accounts
            .where((saved) => saved.id != account.id)
            .map((saved) => saved.id)
            .toSet();
        final probe = SavedAccount(
          id: account.id,
          displayName: profile.displayName,
          handleOrEmail: resolvedHandle,
          avatarUrl: profile.avatarUrl,
          authCredentials: account.authCredentials,
          visitorData: account.visitorData,
          authUser: account.authUser,
          pageId: account.pageId,
          addedAt: account.addedAt,
        );
        final rememberedId = _lookupRememberedAccountId(
          probe,
          excludedIds: otherIds,
        );
        final targetId = rememberedId ?? account.id;
        final adoptedPreviousProfile = targetId != account.id;
        final updated = SavedAccount(
          id: targetId,
          displayName: profile.displayName,
          handleOrEmail: resolvedHandle,
          avatarUrl: profile.avatarUrl,
          authCredentials: account.authCredentials,
          visitorData: account.visitorData,
          authUser: account.authUser,
          pageId: account.pageId,
          addedAt: account.addedAt,
        );
        final pending = _auth.saveAccounts([
          for (final saved in accounts)
            saved.id == account.id ? updated : saved,
        ], updated);
        _profileWrite = pending;
        try {
          await pending;
        } finally {
          if (identical(_profileWrite, pending)) _profileWrite = null;
        }
        await _rememberAccountIdentities([updated]);
        if (adoptedPreviousProfile && !_disposed) {
          await _onAccountIdAdopted?.call(account.id, targetId);
          await _activateProfile();
          _onAuthChanged?.call(_authStatus);
        }
      }
    } catch (_) {
      // Keep cached profile metadata when offline or when the secure store is unavailable.
    } finally {
      if (request == _profileRequest && !_disposed) {
        _loadingAccountProfile = false;
        notifyListeners();
      }
    }
    return CommandSuccess<AccountProfile?>(_googleProfile);
  }

  /// Saves custom display name and/or avatar path/URL overrides into `SettingsStore`.
  Future<CommandResult> setCustomProfile({
    String? displayName,
    String? avatarPath,
    bool updateDisplayName = true,
    bool updateAvatarPath = true,
  }) async {
    if (updateDisplayName) {
      final cleanName = displayName?.trim() ?? '';
      _customDisplayName = cleanName.isEmpty ? null : cleanName;
    }
    if (updateAvatarPath) {
      final cleanAvatar = avatarPath?.trim() ?? '';
      _customAvatarPath = cleanAvatar.isEmpty ? null : cleanAvatar;
    }
    const optimistic = CommandSuccess<void>();
    _lastResult = optimistic;
    notifyListeners();
    try {
      await _persistChangedKeys(
        profileChanges: {
          if (updateDisplayName) 'customDisplayName': _customDisplayName ?? '',
          if (updateAvatarPath) 'customAvatarPath': _customAvatarPath ?? '',
        },
      );
      return optimistic;
    } catch (e) {
      final result = CommandFailure(
        StorageFailure('Failed to persist profile override: $e'),
      );
      _lastResult = result;
      if (!_disposed) notifyListeners();
      return result;
    }
  }

  /// Clears custom profile overrides and reverts to the live Google account name and photo.
  Future<CommandResult> resetCustomProfile() async {
    _customDisplayName = null;
    _customAvatarPath = null;
    const optimistic = CommandSuccess<void>();
    _lastResult = optimistic;
    notifyListeners();
    try {
      await _persistChangedKeys(
        profileChanges: const {'customDisplayName': '', 'customAvatarPath': ''},
      );
      return optimistic;
    } catch (e) {
      final result = CommandFailure(
        StorageFailure('Failed to reset profile override: $e'),
      );
      _lastResult = result;
      if (!_disposed) notifyListeners();
      return result;
    }
  }

  /// Launches the native Google Account Chooser & Sign-In flow.
  ///
  /// Returns `CommandSuccess<bool>(true)` if an account was added/signed in,
  /// `CommandSuccess<bool>(false)` if the user closed the window (cancelled)
  /// without modifying the active account, or `CommandFailure` on error.
  Future<CommandResult> signInWithGoogle({String? windowTitle}) async {
    if (_disposed || _isSwitchingAccount || _isSigningInWithGoogle) {
      return const CommandFailure(
        InvalidState('A sign-in or account change is already in progress.'),
      );
    }
    final launcher = _googleSignInLauncher;
    if (launcher == null) {
      return const CommandFailure(
        InvalidState('Google sign-in is unavailable on this platform.'),
      );
    }

    _isSigningInWithGoogle = true;
    notifyListeners();
    GoogleSignInResult? captured;
    try {
      captured = await launcher.signIn(windowTitle: windowTitle);
    } on GoogleSignInException catch (e) {
      final result = CommandFailure(AuthRequired(e.message));
      if (!_disposed) {
        _lastResult = result;
      }
      return result;
    } catch (e) {
      final result = CommandFailure(AuthRequired('Google sign-in failed: $e'));
      if (!_disposed) {
        _lastResult = result;
      }
      return result;
    } finally {
      _isSigningInWithGoogle = false;
      if (!_disposed) {
        notifyListeners();
      }
    }

    if (_disposed || captured == null) {
      const cancelled = CommandSuccess<bool>(false);
      if (!_disposed) {
        _lastResult = cancelled;
        notifyListeners();
      }
      return cancelled;
    }

    final importResult = await importCookieHeader(
      captured.cookieHeader,
      authUser: captured.authUser,
      pageId: captured.pageId,
    );
    if (!importResult.ok) {
      if (importResult case CommandFailure(:final failure)) {
        debugPrint(
          '[SonaGoogleAuth] account_save_failed ${failure.userMessage}',
        );
      }
      return importResult;
    }
    debugPrint('[SonaGoogleAuth] account_saved');
    const signedIn = CommandSuccess<bool>(true);
    if (!_disposed) {
      _lastResult = signedIn;
      notifyListeners();
    }
    return signedIn;
  }

  Future<CommandResult> importCookieHeader(
    String rawCookieHeader, {
    String authUser = '0',
    String? pageId,
  }) => _changeAccounts(() async {
    final normalizedAuthUser = SavedAccount.normalizeAuthUser(authUser);
    final normalizedPageId = SavedAccount.normalizePageId(pageId);
    final candidate = _auth.newAccount(
      rawCookieHeader,
      authUser: normalizedAuthUser,
      pageId: normalizedPageId,
    );
    final profile = await _fetchImportedAccountProfile?.call(
      candidate.authCredentials,
      authUser: normalizedAuthUser,
      pageId: normalizedPageId,
    );
    await _saveAccount(
      SavedAccount(
        id: candidate.id,
        displayName: profile?.displayName ?? '',
        handleOrEmail: profile?.accountHandle,
        avatarUrl: profile?.avatarUrl,
        authCredentials: candidate.authCredentials,
        visitorData: candidate.visitorData,
        authUser: candidate.authUser,
        pageId: candidate.pageId,
        addedAt: candidate.addedAt,
      ),
    );
  });

  Future<CommandResult> addAccount(SavedAccount account) =>
      _changeAccounts(() => _saveAccount(account));

  Future<void> _saveAccount(SavedAccount account) async {
    await _ensureRecordsLoaded();
    final identity = account.handleOrEmail?.trim().toLowerCase();
    final signingCookie = CookieJar.parse(account.authCredentials).sapisid;
    final incomingAuthUser = SavedAccount.normalizeAuthUser(account.authUser);
    final incomingPageId = SavedAccount.normalizePageId(account.pageId);
    final existing = accounts.where((saved) {
      if (saved.id == account.id) return true;
      final savedIdentity = saved.handleOrEmail?.trim().toLowerCase();
      if (identity != null &&
          identity.isNotEmpty &&
          savedIdentity != null &&
          savedIdentity.isNotEmpty) {
        return savedIdentity == identity;
      }
      if (signingCookie == null) {
        return false;
      }
      final sameCookie =
          CookieJar.parse(saved.authCredentials).sapisid == signingCookie;
      if (!sameCookie) return false;
      final sameSlot =
          SavedAccount.normalizeAuthUser(saved.authUser) == incomingAuthUser &&
          SavedAccount.normalizePageId(saved.pageId) == incomingPageId;
      return sameSlot;
    }).firstOrNull;
    if (existing == null) {
      final rememberedId = _lookupRememberedAccountId(
        account,
        excludedIds: accounts.map((saved) => saved.id).toSet(),
      );
      final target = rememberedId != null && rememberedId != account.id
          ? SavedAccount(
              id: rememberedId,
              displayName: account.displayName,
              handleOrEmail: account.handleOrEmail,
              avatarUrl: account.avatarUrl,
              authCredentials: account.authCredentials,
              visitorData: account.visitorData,
              authUser: incomingAuthUser,
              pageId: incomingPageId,
              addedAt: account.addedAt,
            )
          : account;
      await _auth.saveAccounts([...accounts, target], target);
      await _rememberAccountIdentities([target]);
      return;
    }

    final updated = SavedAccount(
      id: existing.id,
      displayName: account.displayName.isEmpty
          ? existing.displayName
          : account.displayName,
      handleOrEmail: account.handleOrEmail ?? existing.handleOrEmail,
      avatarUrl: account.avatarUrl ?? existing.avatarUrl,
      authCredentials: account.authCredentials,
      visitorData: account.visitorData,
      authUser: incomingAuthUser,
      pageId: incomingPageId,
      addedAt: existing.addedAt,
    );
    await _auth.saveAccounts([
      for (final saved in accounts) saved.id == existing.id ? updated : saved,
    ], updated);
    await _rememberAccountIdentities([updated]);
  }

  Future<CommandResult> switchAccount(String accountId) async {
    return await _changeAccounts(() async {
      final account = accounts
          .where((account) => account.id == accountId)
          .firstOrNull;
      if (account == null) {
        throw const FormatException('Account is no longer saved.');
      }
      if (account.id != activeAccount?.id) {
        await _auth.saveAccounts(accounts, account);
      }
    });
  }

  Future<CommandResult> removeAccount(String accountId) {
    final removingLast =
        !_disposed &&
        !_isSwitchingAccount &&
        accounts.length == 1 &&
        accounts.single.id == accountId;
    if (removingLast) {
      _signingOutLastAccount = true;
    }
    return _changeAccounts(() async {
      final removing = accounts
          .where((account) => account.id == accountId)
          .firstOrNull;
      if (removing == null) return;
      // Persist the identity -> accountId mapping before sign-out so signing
      // back into the same Google account later restores local covers,
      // custom profile overrides, preferences, pinned playlists, and stats.
      await _ensureRecordsLoaded();
      await _rememberAccountIdentities([removing]);
      final remaining = accounts
          .where((account) => account.id != accountId)
          .toList();
      // Halt active playback and background players immediately at 0ms before
      // persisting sign-out and triggering the sign-out UI transition.
      if (remaining.isEmpty) {
        await _onSigningOutLastAccount?.call();
      }
      final next = activeAccount?.id == accountId
          ? remaining.firstOrNull
          : activeAccount;
      await _auth.saveAccounts(remaining, next);
    });
  }

  Future<CommandResult> clearAuth() {
    final id = activeAccount?.id;
    return id == null
        ? Future.value(const CommandSuccess<AuthStatus>(AuthStatus.anonymous))
        : removeAccount(id);
  }

  Future<CommandResult> _changeAccounts(Future<void> Function() action) async {
    if (_disposed || _isSwitchingAccount) {
      return const CommandFailure(
        InvalidState('An account change is unavailable.'),
      );
    }
    _isSwitchingAccount = true;
    _profileRequest++;
    _loadingAccountProfile = false;
    final previousPrefix = profilePrefix;
    final previousRevision = _auth.sessionRevision;
    notifyListeners();
    CommandResult result;
    try {
      try {
        await _profileWrite;
      } catch (_) {
        // A failed profile refresh does not prevent account management.
      }
      await action();
      _authStatus = _auth.status;
      if (!_disposed && previousRevision != _auth.sessionRevision) {
        if (previousPrefix != profilePrefix) {
          await _activateProfile();
        }
        _onAuthChanged?.call(_authStatus);
      }
      result = CommandSuccess<AuthStatus>(_authStatus);
    } on FormatException catch (e) {
      result = CommandFailure(InvalidState(e.message));
    } catch (_) {
      result = const CommandFailure(StorageFailure('Failed to save accounts.'));
    } finally {
      _isSwitchingAccount = false;
      _signingOutLastAccount = false;
    }
    if (!_disposed) {
      _lastResult = result;
      notifyListeners();
      if (result.ok && _authStatus.isAuthenticated && _googleProfile == null) {
        unawaited(refreshAccountProfile());
      }
    }
    return result;
  }

  @override
  void dispose() {
    _disposed = true;
    _liveBackdrop.dispose();
    super.dispose();
  }

  /// Live EQ drag preview: forwards throttled bands to the audio engine with
  /// ZERO SQLite writes and ZERO broad UI `notifyListeners()`.
  void previewEqualizer(EqualizerSettings eq) {
    _equalizer = eq;
    _onEqualizerPreview?.call(eq);
  }

  /// Convenience preview for a single EQ band drag tick (no SQLite write, no UI broadcast).
  void previewBandGain(int index, double gainDb) {
    previewEqualizer(
      _equalizer.copyWith(enabled: true).withBandGain(index, gainDb),
    );
  }

  /// Convenience preview for all 10 EQ bands (no SQLite write, no UI broadcast).
  void previewEqualizerBands(List<double> bands) {
    previewEqualizer(
      EqualizerSettings(enabled: true, bandGainsDb: bands, presetName: null),
    );
  }

  /// Commits final EQ state (on drag end, preset click, double-tap reset, or toggle):
  /// performs one single SQLite write, applies immediately to `libmpv`, and notifies listeners.
  Future<CommandResult> commitEqualizer(EqualizerSettings eq) =>
      setEqualizer(eq);

  /// Commits final 10-band gains with one single SQLite write.
  Future<CommandResult> commitEqualizerBands(List<double> bands) =>
      setEqualizer(
        EqualizerSettings(enabled: true, bandGainsDb: bands, presetName: null),
      );

  Future<CommandResult> setEqualizer(EqualizerSettings eq) async {
    _equalizer = eq;
    final optimistic = CommandSuccess<EqualizerSettings>(_equalizer);
    _lastResult = optimistic;
    notifyListeners();
    try {
      await Future.wait<void>([
        _persistChangedKeys(profileChanges: {'equalizer': _equalizer.toJson()}),
        if (_onEqualizerChanged != null) _onEqualizerChanged(_equalizer),
      ]);
      return optimistic;
    } catch (e) {
      final result = CommandFailure(
        EngineFailure('Failed to apply equalizer: $e'),
      );
      _lastResult = result;
      if (!_disposed) notifyListeners();
      return result;
    }
  }

  Future<CommandResult> setLoudnessNormalization(bool enabled) async {
    _loudnessNormalizationEnabled = enabled;
    final optimistic = CommandSuccess<bool>(enabled);
    _lastResult = optimistic;
    notifyListeners();
    try {
      await Future.wait<void>([
        _persistChangedKeys(
          profileChanges: {'loudnessNormalizationEnabled': enabled},
        ),
        if (_onLoudnessChanged != null) _onLoudnessChanged(enabled),
      ]);
      return optimistic;
    } catch (e) {
      final result = CommandFailure(
        EngineFailure('Failed to apply loudness normalization: $e'),
      );
      _lastResult = result;
      if (!_disposed) notifyListeners();
      return result;
    }
  }

  Future<CommandResult> setSmoothPauseFadeEnabled(bool enabled) async {
    if (_smoothPauseFadeEnabled == enabled) {
      return CommandSuccess<bool>(enabled);
    }
    _smoothPauseFadeEnabled = enabled;
    final result = CommandSuccess<bool>(enabled);
    _lastResult = result;
    _onSmoothPauseFadeChanged?.call(enabled);
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {'smoothPauseFadeEnabled': enabled},
    );
    return result;
  }

  HotkeyBindingsConfig get globalHotkeysConfig => _globalHotkeysConfig;

  Future<CommandResult> setGlobalHotkeysConfig(
    HotkeyBindingsConfig config,
  ) async {
    if (_globalHotkeysConfig == config) {
      return CommandSuccess<HotkeyBindingsConfig>(config);
    }
    _globalHotkeysConfig = config;
    final result = CommandSuccess<HotkeyBindingsConfig>(config);
    _lastResult = result;
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {'globalHotkeys': _globalHotkeysConfig.toJson()},
    );
    return result;
  }

  Future<CommandResult> updateDiscordRpcSettings({
    bool? enabled,
    bool? showWhenPaused,
    bool? showListenButton,
    String? customApplicationId,
  }) async {
    final next = _discordRpcSettings.copyWith(
      enabled: enabled,
      showWhenPaused: showWhenPaused,
      showListenButton: showListenButton,
      customApplicationId: customApplicationId?.trim(),
    );
    _discordRpcSettings = next;
    final result = CommandSuccess<DiscordRpcSettings>(next);
    _lastResult = result;
    _onDiscordRpcSettingsChanged?.call(next);
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {
        'discordRpcEnabled': next.enabled,
        'discordRpcShowWhenPaused': next.showWhenPaused,
        'discordRpcShowListenButton': next.showListenButton,
        'discordRpcCustomAppId': next.customApplicationId,
      },
    );
    return result;
  }

  Future<CommandResult> setCacheBudget(int bytes) async {
    if (bytes <= 0) {
      const result = CommandFailure(
        InvalidState('Cache budget must be positive.'),
      );
      _lastResult = result;
      notifyListeners();
      return result;
    }
    _cacheBudgetBytes = bytes;
    final result = CommandSuccess<int>(bytes);
    _lastResult = result;
    notifyListeners();
    await _persistChangedKeys(profileChanges: {'cacheBudgetBytes': bytes});
    return result;
  }

  Future<CommandResult> setWatchtimeReporting(bool enabled) async {
    _watchtimeReportingEnabled = enabled;
    final result = CommandSuccess<bool>(enabled);
    _lastResult = result;
    _onWatchtimeGateChanged?.call(enabled);
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {'watchtimeReportingEnabled': enabled},
    );
    return result;
  }

  Future<CommandResult> setReportYouTubeHistory(bool enabled) async {
    _reportYouTubeHistory = enabled;
    final result = CommandSuccess<bool>(enabled);
    _lastResult = result;
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {'reportYouTubeHistory': enabled},
    );
    return result;
  }

  Future<CommandResult> setPlayerBarLayout(PlayerBarLayout layout) async {
    if (_playerBarLayout == layout) {
      return CommandSuccess<PlayerBarLayout>(_playerBarLayout);
    }
    _playerBarLayout = layout;
    notifyListeners();
    return _saveAppearance({'playerBarLayout': layout.storageValue}, layout);
  }

  Future<CommandResult> setSidebarPlaylistLayout(
    SidebarPlaylistLayout layout,
  ) async {
    // Cover art layout is permanently active for sidebar playlists.
    _sidebarPlaylistLayout = SidebarPlaylistLayout.artwork;
    return CommandSuccess<SidebarPlaylistLayout>(_sidebarPlaylistLayout);
  }

  Future<CommandResult> setResonanceEnabled(bool enabled) async {
    final resetMotion = enabled && (_performanceMode || _reducedMotion);
    if (resetMotion) {
      _performanceMode = false;
      _reducedMotion = false;
    }
    _liveBackdrop.value = enabled;
    if (resetMotion) notifyListeners();
    return _saveAppearance({
      'heatwaveEnabled': enabled,
      if (resetMotion) 'performanceMode': false,
      if (resetMotion) 'reducedMotion': false,
    }, enabled);
  }

  // Keep simple visual switches off the full shell rebuild and profile write path.
  Future<CommandResult> _saveAppearance<T>(
    Map<String, dynamic> changes,
    T value,
  ) async {
    final prefix = profilePrefix;
    final values = {
      'profileSettingsVersion': 1,
      for (final e in changes.entries) '$prefix${e.key}': e.value,
    };
    _records.addAll(values);
    CommandResult result;
    try {
      await _enqueueBackgroundWrite(values, waitForWrite: true);
      if (!_disposed) _onSettingsPersisted?.call();
      result = CommandSuccess<T>(value);
    } catch (e) {
      result = CommandFailure(
        StorageFailure('Could not save appearance preferences: $e'),
      );
    }
    if (!_disposed && prefix == profilePrefix) _lastResult = result;
    return result;
  }

  Future<CommandResult> setReducedMotion(bool enabled) async {
    _reducedMotion = enabled;
    final result = CommandSuccess<bool>(enabled);
    _lastResult = result;
    notifyListeners();
    await _persistChangedKeys(profileChanges: {'reducedMotion': enabled});
    return result;
  }

  Future<CommandResult> setPerformanceMode(bool enabled) async {
    _performanceMode = enabled;
    // An explicit choice now supersedes the legacy preference.
    _reducedMotion = false;
    final result = CommandSuccess<bool>(enabled);
    _lastResult = result;
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {'performanceMode': enabled, 'reducedMotion': false},
    );
    return result;
  }

  Future<CommandResult> setPauseAnimationsWhenUnfocused(bool enabled) async {
    _pauseAnimationsWhenUnfocused = enabled;
    final result = CommandSuccess<bool>(enabled);
    _lastResult = result;
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {'pauseAnimationsWhenUnfocused': enabled},
    );
    return result;
  }

  Future<CommandResult> setStartupAnimationEnabled(bool enabled) async {
    if (_startupAnimationEnabled == enabled) {
      return CommandSuccess<bool>(_startupAnimationEnabled);
    }
    _startupAnimationEnabled = enabled;
    final result = CommandSuccess<bool>(enabled);
    _lastResult = result;
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {'startupAnimationEnabled': enabled},
    );
    return result;
  }

  Future<CommandResult> setThemeColorMode(ThemeColorMode mode) async {
    if (_themeColorMode == mode) {
      return CommandSuccess<ThemeColorMode>(_themeColorMode);
    }
    _themeColorMode = mode;
    final result = CommandSuccess<ThemeColorMode>(_themeColorMode);
    _lastResult = result;
    _onThemeColorChanged?.call(activeStaticThemePalette);
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {'themeColorMode': _themeColorMode.storageValue},
    );
    return result;
  }

  Future<CommandResult> setStaticThemeColor(String colorId) async {
    final resolved = staticThemeColorById(colorId);
    _themeColorMode = ThemeColorMode.staticColor;
    _staticThemeColorId = resolved.id;
    _customStaticThemeArgb = null;
    final result = CommandSuccess<String>(_staticThemeColorId);
    _lastResult = result;
    _onThemeColorChanged?.call(activeStaticThemePalette);
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {
        'themeColorMode': _themeColorMode.storageValue,
        'staticThemeColorId': _staticThemeColorId,
        'customStaticThemeArgb': null,
      },
    );
    return result;
  }

  /// Sets an arbitrary custom ARGB color (e.g., from Statistics "Your Colors")
  /// as the persistent static app theme color (`§10`).
  Future<CommandResult> setCustomStaticThemeColor(int argb) async {
    final opaque = 0xFF000000 | (argb & 0x00FFFFFF);
    _themeColorMode = ThemeColorMode.staticColor;
    _customStaticThemeArgb = opaque;
    final result = CommandSuccess<int>(opaque);
    _lastResult = result;
    _onThemeColorChanged?.call(activeStaticThemePalette);
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {
        'themeColorMode': _themeColorMode.storageValue,
        'customStaticThemeArgb': opaque,
      },
    );
    return result;
  }

  Future<CommandResult> setLocaleCode(String code) async {
    final normalized = normalizeLocaleCode(code);
    if (_localeCode == normalized) {
      return CommandSuccess<String>(_localeCode);
    }
    _localeCode = normalized;
    final result = CommandSuccess<String>(_localeCode);
    _lastResult = result;
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {'localeCode': _localeCode},
      deviceChanges: {'lastLocaleCode': _localeCode},
    );
    await _onLocaleChanged?.call(_localeCode);
    return result;
  }

  Future<CommandResult> togglePinTrack(Track track) async {
    final existingIdx = _pinnedTracks.indexWhere(
      (t) => t.videoId == track.videoId,
    );
    final updated = List<Track>.of(_pinnedTracks);
    final bool nowPinned;
    if (existingIdx >= 0) {
      updated.removeAt(existingIdx);
      nowPinned = false;
    } else {
      updated.insert(0, track);
      if (updated.length > quickAccessLimit) {
        updated.removeRange(quickAccessLimit, updated.length);
      }
      nowPinned = true;
    }
    _pinnedTracks = List<Track>.unmodifiable(updated);
    final res = CommandSuccess<bool>(nowPinned);
    _lastResult = res;
    notifyListeners();
    await _persistChangedKeys(
      profileChanges: {
        'pinnedTracks': _pinnedTracks.map(_encodeStoredTrack).toList(),
      },
    );
    return res;
  }

  /// Writes only the modified profile/device setting keys through the serialized
  /// persistence queue instead of re-writing all ~35 profile keys on every tap.
  Future<void> _persistChangedKeys({
    Map<String, dynamic> profileChanges = const {},
    Map<String, dynamic> deviceChanges = const {},
  }) async {
    if (profileChanges.isEmpty && deviceChanges.isEmpty) return;
    final prefix = profilePrefix;
    final values = <String, dynamic>{
      if (_records['profileSettingsVersion'] != 1) 'profileSettingsVersion': 1,
      ...deviceChanges,
      for (final e in profileChanges.entries) '$prefix${e.key}': e.value,
    };
    _records.addAll(values);
    await _enqueueBackgroundWrite(values, waitForWrite: true);
    if (!_disposed) {
      _onSettingsPersisted?.call();
    }
  }
}
