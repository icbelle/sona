/// Local SQLite analytics summaries read state + cached top-artist photos/browseIds,
/// dynamic hero palette, listening colors, memories, drill-downs, and filtered
/// recent sessions (`CONTRACTS.md` §6.6, `§1`–`§11`, `§18`–`§20`).
///
/// Ownership: `lib/state/`. Foundation-only reactivity (`ChangeNotifier`).
/// Forwards all aggregation queries to `lib/core/storage/` DAOs; UI holds zero SQL.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/analytics/analytics_models.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/innertube/saved_account.dart';
import 'package:ytmusic_client/core/palette/analytics_color_palette.dart';
import 'package:ytmusic_client/core/palette/palette_models.dart';
import 'package:ytmusic_client/core/palette/palette_service.dart';
import 'package:ytmusic_client/core/storage/analytics_dao.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/listening_session_dao.dart';
import 'package:ytmusic_client/core/storage/track_dao.dart';
import 'package:ytmusic_client/state/commands.dart';

final class AnalyticsState extends ChangeNotifier {
  AnalyticsState({
    DateTime Function()? now,
    SettingsStore? settingsStore,
    Future<ArtistProfileCacheEntry?> Function(String artistName)?
    resolveArtistProfile,
    List<SavedAccount> Function()? getAccounts,
    SavedAccount? Function()? getActiveAccount,
    Set<String> Function()? getKnownAccountIds,
    Future<void> Function()? beforeClearData,
  }) : _now = now ?? DateTime.now {
    _settingsStore = settingsStore;
    _resolveArtistProfile = resolveArtistProfile;
    _getAccounts = getAccounts;
    _getActiveAccount = getActiveAccount;
    _getKnownAccountIds = getKnownAccountIds;
    _beforeClearData = beforeClearData;
  }

  static const int recentSessionsPageSize = 10;
  static const String _artistCacheKey = 'artistProfileCache';
  static const String _accountListeningSecondsKey = 'accountListeningSeconds';
  static const String _savedTimeframeKey = 'analyticsSavedTimeframe';
  static const String _savedCustomFromKey = 'analyticsSavedCustomFromMs';
  static const String _savedCustomToKey = 'analyticsSavedCustomToMs';

  final DateTime Function() _now;
  late final SettingsStore? _settingsStore;
  late final Future<ArtistProfileCacheEntry?> Function(String artistName)?
  _resolveArtistProfile;
  late final List<SavedAccount> Function()? _getAccounts;
  late final SavedAccount? Function()? _getActiveAccount;
  late final Set<String> Function()? _getKnownAccountIds;
  late final Future<void> Function()? _beforeClearData;

  AppDatabase? _database;
  AnalyticsDataSource? _analyticsDao;
  bool Function()? _isStorageOpen;
  TrackDao? _trackDao;
  PaletteService? _paletteService;
  Future<TrackPalette> Function(String url)? _extractPaletteForUrl;
  bool _disposed = false;

  bool get _storageReady =>
      _isStorageOpen?.call() ?? (_database?.isOpen ?? false);

  int _refreshId = 0;
  int _sessionsPageRequestId = 0;
  int _colorHydrateGen = 0;
  int _detailRequestId = 0;
  int _statsRevision = 0;
  int _recentSessionsPage = 0;
  int _totalRecentSessions = 0;
  bool _loadingSessionsPage = false;
  bool _sessionsPageError = false;
  List<ListeningSessionRecord> _pagedRecentSessions = const [];

  // Recent Sessions search & filter state (`§11`)
  SessionOutcomeFilter _sessionOutcomeFilter = SessionOutcomeFilter.all;
  SessionPlaybackOriginFilter _sessionOriginFilter =
      SessionPlaybackOriginFilter.all;
  String _sessionSearchQuery = '';

  // Dynamic hero backdrop palette (tied ONLY to selected timeframe/account — `§1.2`)
  TrackPalette? _heroPalette;
  String? _heroPaletteSourceKey;

  // Memoized color swatch & monthly palette cache (`§10`, `§20`)
  final Map<String, List<ListeningColorSwatch>> _colorPaletteMemo = {};
  List<MonthlyColorPalette> _monthlyColorPalettes = const [];
  String? _monthlyPaletteScopeKey;
  bool _extractingColors = false;

  // Preserved scroll offsets & UI view/sort preferences across navigations (`§6`, `§18`)
  double savedScrollOffset = 0.0;
  double insightsScrollOffset = 0.0;
  double topAlbumsScrollOffset = 0.0;
  double memoriesScrollOffset = 0.0;
  double forgottenScrollOffset = 0.0;
  double colorsScrollOffset = 0.0;

  AnalyticsSortMetric _topTracksSort = AnalyticsSortMetric.time;
  AnalyticsSortMetric _topArtistsSort = AnalyticsSortMetric.time;
  AnalyticsSortMetric _topAlbumsSort = AnalyticsSortMetric.time;
  AnalyticsSortMetric _activityChartMetric = AnalyticsSortMetric.time;
  AnalyticsHabitsViewMode _habitsViewMode = AnalyticsHabitsViewMode.heatmap;
  bool _topTracksExpanded = false;
  int _topTracksVisibleLimit = 50;
  bool _topArtistsExpanded = false;
  int _topArtistsVisibleLimit = 50;
  DateTime? _memoriesCalendarMonth;
  DateTime? _memoriesSelectedDayLocal;
  String? _selectedColorMonthKey;

  AnalyticsSortMetric get topTracksSort => _topTracksSort;
  AnalyticsSortMetric get topArtistsSort => _topArtistsSort;
  AnalyticsSortMetric get topAlbumsSort => _topAlbumsSort;
  AnalyticsSortMetric get activityChartMetric => _activityChartMetric;
  AnalyticsHabitsViewMode get habitsViewMode => _habitsViewMode;
  bool get topTracksExpanded => _topTracksExpanded;
  int get topTracksVisibleLimit => _topTracksVisibleLimit;
  bool get topArtistsExpanded => _topArtistsExpanded;
  int get topArtistsVisibleLimit => _topArtistsVisibleLimit;
  DateTime? get memoriesCalendarMonth => _memoriesCalendarMonth;
  DateTime? get memoriesSelectedDayLocal => _memoriesSelectedDayLocal;
  String? get selectedColorMonthKey => _selectedColorMonthKey;

  void setTopTracksSort(AnalyticsSortMetric metric) {
    if (_topTracksSort == metric) return;
    _topTracksSort = metric;
    _notifyUiPref();
  }

  void setTopArtistsSort(AnalyticsSortMetric metric) {
    if (_topArtistsSort == metric) return;
    _topArtistsSort = metric;
    _notifyUiPref();
  }

  void setTopAlbumsSort(AnalyticsSortMetric metric) {
    if (_topAlbumsSort == metric) return;
    _topAlbumsSort = metric;
    _notifyUiPref();
  }

  void setActivityChartMetric(AnalyticsSortMetric metric) {
    if (_activityChartMetric == metric) return;
    _activityChartMetric = metric;
    _notifyUiPref();
  }

  void setHabitsViewMode(AnalyticsHabitsViewMode mode) {
    if (_habitsViewMode == mode) return;
    _habitsViewMode = mode;
    _notifyUiPref();
  }

  void toggleTopTracksExpanded() {
    _topTracksExpanded = !_topTracksExpanded;
    if (_topTracksExpanded && _topTracksVisibleLimit < 50) {
      _topTracksVisibleLimit = 50;
    }
    _notifyUiPref();
  }

  void showMoreTopTracks({int step = 50}) {
    _topTracksExpanded = true;
    _topTracksVisibleLimit += step;
    _notifyUiPref();
  }

  void toggleTopArtistsExpanded() {
    _topArtistsExpanded = !_topArtistsExpanded;
    if (_topArtistsExpanded && _topArtistsVisibleLimit < 50) {
      _topArtistsVisibleLimit = 50;
    }
    _notifyUiPref();
  }

  void showMoreTopArtists({int step = 50}) {
    _topArtistsExpanded = true;
    _topArtistsVisibleLimit += step;
    _notifyUiPref();
  }

  void setMemoriesCalendarMonth(DateTime month) {
    final normalized = DateTime(month.year, month.month, 1);
    if (_memoriesCalendarMonth == normalized) return;
    _memoriesCalendarMonth = normalized;
    _notifyUiPref();
  }

  void setMemoriesSelectedDay(DateTime? day) {
    final normalized = day != null
        ? DateTime(day.year, day.month, day.day)
        : null;
    if (_memoriesSelectedDayLocal == normalized) return;
    _memoriesSelectedDayLocal = normalized;
    _notifyUiPref();
  }

  void setSelectedColorMonthKey(String? key) {
    if (_selectedColorMonthKey == key) return;
    _selectedColorMonthKey = key;
    _notifyUiPref();
  }

  void _notifyUiPref() {
    if (!_disposed) notifyListeners();
  }

  String? _selectedAccountId;
  String? get selectedAccountId => _selectedAccountId;
  bool get allAccounts => _selectedAccountId == null;
  bool get hasActiveAccount => _getActiveAccount?.call() != null;
  int get statsRevision => _statsRevision;
  int get recentSessionsPage => _recentSessionsPage;
  int get totalRecentSessions => _totalRecentSessions;
  int get totalRecentSessionPages => _totalRecentSessions <= 0
      ? 1
      : ((_totalRecentSessions - 1) ~/ recentSessionsPageSize) + 1;
  bool get hasPreviousSessionsPage => _recentSessionsPage > 0;
  bool get hasNextSessionsPage =>
      _recentSessionsPage + 1 < totalRecentSessionPages;
  bool get loadingSessionsPage => _loadingSessionsPage;
  bool get sessionsPageError => _sessionsPageError;
  bool get hasActiveSessionSearch => _sessionSearchQuery.trim().isNotEmpty;
  bool get hasActiveSessionChipFilters =>
      _sessionOutcomeFilter != SessionOutcomeFilter.all ||
      _sessionOriginFilter != SessionPlaybackOriginFilter.all;
  List<ListeningSessionRecord> get pagedRecentSessions => _pagedRecentSessions;

  SessionOutcomeFilter get sessionOutcomeFilter => _sessionOutcomeFilter;
  SessionPlaybackOriginFilter get sessionOriginFilter => _sessionOriginFilter;
  String get sessionSearchQuery => _sessionSearchQuery;

  TrackPalette? get heroPalette => _heroPalette;
  List<MonthlyColorPalette> get monthlyColorPalettes => _monthlyColorPalettes;
  bool get extractingColors => _extractingColors;

  DateTime? get customFromLocal => _customFromMs != null
      ? DateTime.fromMillisecondsSinceEpoch(
          _customFromMs!,
          isUtc: true,
        ).toLocal()
      : null;
  DateTime? get customToLocal => _customToMs != null
      ? DateTime.fromMillisecondsSinceEpoch(
          _customToMs!,
          isUtc: true,
        ).toLocal().subtract(const Duration(milliseconds: 1))
      : null;

  /// Atomic committed metadata matching the currently rendered [current]
  /// summary so captions, KPIs, charts, and drill-downs never display
  /// mismatched periods or cross-account leaks during rapid switches or
  /// failed queries (`§5`, `§6`, Audit #3).
  AnalyticsLoadStatus get loadStatus => _loadStatus;
  AnalyticsErrorScope get errorScope => _errorScope;
  bool get hasError => _loadStatus == AnalyticsLoadStatus.error;
  bool get isRetrying => _loadStatus == AnalyticsLoadStatus.retrying;
  bool get isEmpty => _loadStatus == AnalyticsLoadStatus.empty;

  AnalyticsTimeframe get displayedTimeframe =>
      _committedTimeframe ?? _current.timeframe;
  String? get displayedAccountId => _committedAccountId;
  DateTime? get displayedCustomFromLocal => _committedCustomFromMs != null
      ? DateTime.fromMillisecondsSinceEpoch(
          _committedCustomFromMs!,
          isUtc: true,
        ).toLocal()
      : null;
  DateTime? get displayedCustomToLocal => _committedCustomToMs != null
      ? DateTime.fromMillisecondsSinceEpoch(
          _committedCustomToMs!,
          isUtc: true,
        ).toLocal().subtract(const Duration(milliseconds: 1))
      : null;
  bool get hasAccountMismatch =>
      _hasLoadedOnce && _committedAccountId != _selectedAccountId;
  bool get hasTimeframeMismatch =>
      _hasLoadedOnce &&
      (_committedTimeframe != _timeframe ||
          _committedCustomFromMs != _customFromMs ||
          _committedCustomToMs != _customToMs);
  bool get isRequestedScopeCommitted =>
      _hasLoadedOnce && !hasAccountMismatch && !hasTimeframeMismatch;
  bool get hidesStaleContent => _hideStaleContentWhileLoading;
  bool get isSwitchingFilter => _loading && _hasLoadedOnce;
  bool get isSwitchingAccount => _switchingAccount;

  /// Request-generation token guard for asynchronous detail modals (`§5` Scenario 4).
  int beginDetailRequest() => ++_detailRequestId;
  void cancelPendingDetailRequests() => ++_detailRequestId;
  bool isDetailRequestCurrent(int token) =>
      !_disposed && token == _detailRequestId;

  String? _lastScope;
  Set<String>? _lastRefreshedAccountIds;
  String? _homeOwner;
  List<ListeningSessionRecord> _homeSessions = const [];
  int _homeSessionsReqId = 0;
  List<ListeningSessionRecord> get homeSessions {
    final active = _getActiveAccount?.call();
    return active != null && _homeOwner == active.id ? _homeSessions : const [];
  }

  /// Fast Frame-0 / account-switch loader for the active account's recent
  /// local listening sessions (`~1-2ms` indexed SQLite query, zero network).
  /// Prevents Home's "Listen again" / smart shelves from jumping across
  /// staggered startup warmup stages.
  Future<void> restoreHomeSessions({int limit = 150}) async {
    if (_disposed || !_storageReady) return;
    final active = _getActiveAccount?.call();
    if (active == null) {
      if (_homeOwner != null || _homeSessions.isNotEmpty) {
        _homeOwner = null;
        _homeSessions = const [];
        notifyListeners();
      }
      return;
    }
    final req = ++_homeSessionsReqId;
    final targetAccountId = active.id;
    try {
      final db = _database;
      final List<ListeningSessionRecord> loaded;
      if (db != null && db.isOpen) {
        loaded = await ListeningSessionDao(db)
            .findRecentSessions(limit: limit, accountId: targetAccountId);
      } else {
        final dao = _analyticsDao;
        if (dao == null) return;
        loaded = await dao
            .forAccount(targetAccountId)
            .recentSessions(limit: limit);
      }
      if (_disposed || req != _homeSessionsReqId) return;
      if (_getActiveAccount?.call()?.id != targetAccountId) return;
      final sameOwner = _homeOwner == targetAccountId;
      final unchanged = sameOwner && listEquals(_homeSessions, loaded);
      _homeOwner = targetAccountId;
      _homeSessions = List<ListeningSessionRecord>.unmodifiable(loaded);
      if (!unchanged) {
        notifyListeners();
      }
    } catch (_) {
      // Best-effort Frame-0 preload; Stage-2 refresh will retry cleanly.
    }
  }

  Future<void> selectAccount(String? id) async {
    if (id != null && !(_getAccounts?.call().any((a) => a.id == id) ?? false)) {
      return;
    }
    if (id == _selectedAccountId) {
      if (hasError) {
        await retry();
      }
      return;
    }
    final prevScopeKey = _currentRequestKey();
    _selectedAccountId = id;
    _recentSessionsPage = 0;
    _switchingAccount = true;
    ++_colorHydrateGen;
    ++_detailRequestId;
    ++_sessionsPageRequestId;
    _heroPalette = null;
    _heroPaletteSourceKey = null;
    _monthlyColorPalettes = const [];
    _monthlyPaletteScopeKey = null;
    // Mark switching state so UI hides prior account's personal stats cleanly
    // without emitting a bogus intermediate all-zero summary snapshot (`§6`).
    _totalRecentSessions = 0;
    _pagedRecentSessions = const [];
    if (!_storageReady) {
      _current = AnalyticsSummary.empty(timeframe: _timeframe);
      _committedAccountId = id;
      _committedTimeframe = _timeframe;
      _committedCustomFromMs = _customFromMs;
      _committedCustomToMs = _customToMs;
      _switchingAccount = false;
      _hideStaleContentWhileLoading = false;
      _loadStatus = AnalyticsLoadStatus.initial;
      if (!_disposed) notifyListeners();
      return;
    }
    final nextScopeKey = _currentRequestKey();
    if (nextScopeKey != prevScopeKey) {
      final restored = _tryRestoreCachedScope(nextScopeKey);
      if (restored != null) {
        return;
      }
    }
    await _refreshInternal(
      isRetry: false,
      failureScope: AnalyticsErrorScope.account,
    );
  }

  AnalyticsSummary _current = AnalyticsSummary.empty();
  AnalyticsTimeframe _timeframe = AnalyticsTimeframe.allTime;
  int? _customFromMs;
  int? _customToMs;
  String? _committedAccountId;
  AnalyticsTimeframe? _committedTimeframe;
  int? _committedCustomFromMs;
  int? _committedCustomToMs;
  int? _committedEffFromMs;
  int? _committedEffToMs;
  AnalyticsLoadStatus _loadStatus = AnalyticsLoadStatus.initial;
  AnalyticsErrorScope _errorScope = AnalyticsErrorScope.account;
  bool _hideStaleContentWhileLoading = false;
  bool _timeframeChoiceDirty = false;
  bool _switchingAccount = false;
  bool _loading = false;
  bool _hasLoadedOnce = false;
  Future<CommandResult>? _inFlightRefresh;
  String? _inFlightRequestKey;
  final Map<String, _CachedScopeSnapshot> _scopeCache = {};
  static const int _maxCachedScopes = 16;
  static const Duration _scopeCacheTtl = Duration(minutes: 2);
  int _cachedTrackCount = 0;
  CommandResult? _lastResult;

  final Map<String, ArtistProfileCacheEntry> _artistProfiles = {};
  final Set<String> _artistLookupInFlight = <String>{};
  final Map<String, int> _accountListeningSeconds = {};
  final Map<String, int> _accountListeningRemainderMs = {};
  bool _accountListeningRestoredFromStore = false;
  bool _hadPersistedAccountListeningKey = false;
  Future<void>? _accountPersistChain;

  AnalyticsSummary get current => _current;
  AnalyticsTimeframe get timeframe => _timeframe;
  bool get loading => _loading;
  bool get hasLoadedOnce => _hasLoadedOnce;
  String? get databasePath => _database?.path;
  int get schemaVersion => _database?.version ?? 0;
  String? get deviceId => _database?.deviceId;
  int get cachedTrackCount => _cachedTrackCount;
  String get phaseLabel =>
      'Phase 3 (SQLite active-listening log, DAO aggregations & summaries)';
  CommandResult? get lastResult => _lastResult;

  /// The comparison card needs at least two saved accounts.
  bool get showPerAccountAnalytics => (_getAccounts?.call().length ?? 0) > 1;

  /// Persisted per-account listening seconds (`accountId -> totalListenedSeconds`).
  Map<String, int> get accountListeningSeconds =>
      Map<String, int>.unmodifiable(_accountListeningSeconds);

  /// UI-ready per-account listening breakdown sorted descending by listened duration.
  List<AccountListeningBreakdown> get accountBreakdowns {
    final accounts = _getAccounts?.call() ?? const <SavedAccount>[];
    if (accounts.isEmpty) return const [];
    final activeId = _getActiveAccount?.call()?.id;

    var totalMs = 0;
    final perAccountMs = <String, int>{};
    for (final account in accounts) {
      final raw =
          _current.plays == 0 && _timeframe == AnalyticsTimeframe.allTime
          ? (_accountListeningSeconds[account.id] ?? 0) * 1000
          : _current
                    .accountDurations[(account.id, 'youtubeMusic')]
                    ?.inMilliseconds ??
                0;
      final clamped = raw < 0 ? 0 : raw;
      perAccountMs[account.id] = clamped;
      totalMs += clamped;
    }

    final remaining = _current.totalListenedMs - totalMs;
    if (remaining > 0) totalMs += remaining;
    final indexed = accounts.indexed.toList();
    indexed.sort((a, b) {
      final secA = perAccountMs[a.$2.id] ?? 0;
      final secB = perAccountMs[b.$2.id] ?? 0;
      final cmp = secB.compareTo(secA);
      if (cmp != 0) return cmp;
      final activeA = a.$2.id == activeId ? 0 : 1;
      final activeB = b.$2.id == activeId ? 0 : 1;
      if (activeA != activeB) return activeA.compareTo(activeB);
      return a.$1.compareTo(b.$1);
    });

    return List<AccountListeningBreakdown>.unmodifiable([
      for (final entry in indexed)
        () {
          final account = entry.$2;
          final ms = perAccountMs[account.id] ?? 0;
          final ratio = totalMs > 0 ? (ms / totalMs).clamp(0.0, 1.0) : 0.0;
          final name = account.displayName.trim().isNotEmpty
              ? account.displayName.trim()
              : (account.handleOrEmail?.trim() ?? '');
          return AccountListeningBreakdown(
            accountId: account.id,
            displayName: name,
            handleOrEmail: account.handleOrEmail,
            avatarUrl: account.avatarUrl,
            listenedDuration: Duration(milliseconds: ms),
            shareRatio: ratio.isFinite ? ratio : 0.0,
            isActive: account.id == activeId,
          );
        }(),
      if (remaining > 0)
        AccountListeningBreakdown(
          accountId: '__unassigned__',
          displayName: '',
          handleOrEmail: null,
          avatarUrl: null,
          listenedDuration: Duration(milliseconds: remaining),
          shareRatio: remaining / totalMs,
          isActive: false,
        ),
    ]);
  }

  /// Restores persisted `accountId -> totalListenedSeconds` and last-used
  /// analytics timeframe filter (`§1.3`) from `SettingsStore`.
  Future<void> restoreAccountListening() async {
    final store = _settingsStore;
    if (store == null || _disposed) return;
    try {
      final stored = await store.readAll();
      final raw = stored[_accountListeningSecondsKey];
      _accountListeningRestoredFromStore = true;
      var changed = false;
      if (raw is Map) {
        _hadPersistedAccountListeningKey = true;
        for (final entry in raw.entries) {
          final id = entry.key.toString().trim();
          final value = entry.value;
          if (id.isEmpty || value is! num) continue;
          final seconds = value.toInt();
          if (seconds < 0) continue;
          if (_accountListeningSeconds[id] != seconds) {
            _accountListeningSeconds[id] = seconds;
            changed = true;
          }
        }
      }
      final savedTf = stored[_savedTimeframeKey];
      if (savedTf is String && savedTf.trim().isNotEmpty) {
        final restoredTf = AnalyticsTimeframe.fromStorageKey(savedTf);
        if (restoredTf == AnalyticsTimeframe.custom) {
          final fromRaw = stored[_savedCustomFromKey];
          final toRaw = stored[_savedCustomToKey];
          if (fromRaw is num &&
              toRaw is num &&
              toRaw.toInt() > fromRaw.toInt()) {
            _timeframe = AnalyticsTimeframe.custom;
            _customFromMs = fromRaw.toInt();
            _customToMs = toRaw.toInt();
            changed = true;
          }
        } else {
          _timeframe = restoredTf;
          changed = true;
        }
      }
      if (changed && !_disposed) {
        notifyListeners();
      }
    } catch (_) {
      // Best-effort restore; never blocks startup.
    }
  }

  Future<void> _persistTimeframeChoice() async {
    final store = _settingsStore;
    if (store == null || _disposed) return;
    try {
      await store.writeAll({
        _savedTimeframeKey: _timeframe.storageKey,
        _savedCustomFromKey: _customFromMs,
        _savedCustomToKey: _customToMs,
      });
    } catch (_) {}
  }

  Future<void> recordAccountListeningMs(String accountId, int deltaMs) {
    final id = accountId.trim();
    if (_disposed || id.isEmpty || deltaMs <= 0) {
      return Future<void>.value();
    }
    final combinedMs = (_accountListeningRemainderMs[id] ?? 0) + deltaMs;
    final wholeSeconds = combinedMs ~/ 1000;
    _accountListeningRemainderMs[id] = combinedMs % 1000;
    if (wholeSeconds <= 0) {
      return Future<void>.value();
    }
    return recordAccountListening(id, Duration(seconds: wholeSeconds));
  }

  Future<void> recordAccountListening(String accountId, Duration delta) {
    final id = accountId.trim();
    final seconds = delta.inSeconds;
    if (_disposed || id.isEmpty || seconds <= 0) {
      return Future<void>.value();
    }
    _accountListeningSeconds[id] =
        (_accountListeningSeconds[id] ?? 0) + seconds;
    _hadPersistedAccountListeningKey = true;
    _scopeCache.clear();
    notifyListeners();
    return _enqueueAccountListeningPersist();
  }

  Future<void> syncSavedAccounts() {
    if (_disposed) return Future<void>.value();
    final scope = _getActiveAccount?.call()?.id;
    var activeScopeChanged = false;
    if (_lastScope != scope) {
      _lastScope = scope;
      activeScopeChanged = true;
      if (_homeOwner != scope) {
        _homeOwner = null;
        _homeSessions = const [];
      }
      // Clear cached palettes when switching accounts so prior account's
      // visuals never leak momentarily (`§18`).
      _heroPalette = null;
      _heroPaletteSourceKey = null;
      _monthlyColorPalettes = const [];
      _monthlyPaletteScopeKey = null;
      _colorPaletteMemo.clear();
    }
    final savedIds = (_getAccounts?.call() ?? const <SavedAccount>[])
        .map((a) => a.id)
        .toSet();
    final lostSelected = !allAccounts && !savedIds.contains(_selectedAccountId);
    final savedSetChanged =
        allAccounts &&
        savedIds.isNotEmpty &&
        _lastRefreshedAccountIds != null &&
        (_lastRefreshedAccountIds!.length != savedIds.length ||
            !_lastRefreshedAccountIds!.containsAll(savedIds));
    if (lostSelected) {
      _selectedAccountId = null;
      _recentSessionsPage = 0;
      _scopeCache.clear();
      ++_colorHydrateGen;
      ++_detailRequestId;
      if (_storageReady) {
        _switchingAccount = true;
        _pagedRecentSessions = const [];
        _totalRecentSessions = 0;
        unawaited(
          _refreshInternal(
            isRetry: false,
            failureScope: AnalyticsErrorScope.account,
          ),
        );
      } else {
        _current = AnalyticsSummary.empty(timeframe: _timeframe);
      }
    } else if (savedSetChanged && _storageReady) {
      _scopeCache.clear();
      ++_colorHydrateGen;
      ++_detailRequestId;
      unawaited(refresh());
    } else if (activeScopeChanged && scope != null && _storageReady) {
      unawaited(restoreHomeSessions());
    }
    notifyListeners();
    return Future<void>.value();
  }

  Future<void> adoptAccountId(String fromAccountId, String toAccountId) async {
    final from = fromAccountId.trim();
    final to = toAccountId.trim();
    if (_disposed || from.isEmpty || to.isEmpty || from == to) return;
    final dao = _analyticsDao;
    if (dao != null && _storageReady) {
      try {
        await dao.reassignAccountId(fromAccountId: from, toAccountId: to);
      } catch (_) {}
    }
    final movedSec = _accountListeningSeconds.remove(from) ?? 0;
    final movedRem = _accountListeningRemainderMs.remove(from) ?? 0;
    if (movedSec > 0 || movedRem > 0) {
      _accountListeningSeconds[to] =
          (_accountListeningSeconds[to] ?? 0) + movedSec;
      _accountListeningRemainderMs[to] =
          (_accountListeningRemainderMs[to] ?? 0) + movedRem;
      if (_accountListeningRemainderMs[to]! >= 1000) {
        _accountListeningSeconds[to] =
            (_accountListeningSeconds[to] ?? 0) +
            (_accountListeningRemainderMs[to]! ~/ 1000);
        _accountListeningRemainderMs[to] =
            _accountListeningRemainderMs[to]! % 1000;
      }
      await _enqueueAccountListeningPersist();
    }
    if (!_disposed && _storageReady) {
      _scopeCache.clear();
      unawaited(refresh());
    }
  }

  AnalyticsDataSource _scopedDao(
    AnalyticsDataSource dao, {
    String? accountOverride,
    bool useOverride = false,
  }) {
    final filter = useOverride ? accountOverride : _selectedAccountId;
    if (filter != null) return dao.forAccount(filter);
    final accounts = _getAccounts?.call() ?? const <SavedAccount>[];
    if (accounts.isEmpty) return dao;
    return dao.forVisibleAccounts(accounts.map((a) => a.id));
  }

  Future<void> _reconcileOrphanedSingleAccount(AnalyticsDataSource dao) async {
    final accounts = _getAccounts?.call() ?? const <SavedAccount>[];
    if (accounts.length != 1) return;
    final activeId = accounts.single.id.trim();
    if (activeId.isEmpty) return;
    final knownIds = _getKnownAccountIds?.call() ?? {activeId};
    if (knownIds.length != 1 || !knownIds.contains(activeId)) return;
    try {
      await dao.reassignOrphanedAccountsTo(
        targetAccountId: activeId,
        protectedAccountIds: knownIds,
      );
    } catch (_) {}
    var mergedSeconds = 0;
    final orphanedKeys = _accountListeningSeconds.keys
        .where((id) => !knownIds.contains(id))
        .toList(growable: false);
    for (final key in orphanedKeys) {
      mergedSeconds += _accountListeningSeconds.remove(key) ?? 0;
      _accountListeningRemainderMs.remove(key);
    }
    if (mergedSeconds > 0) {
      _accountListeningSeconds[activeId] =
          (_accountListeningSeconds[activeId] ?? 0) + mergedSeconds;
      _hadPersistedAccountListeningKey = true;
      await _enqueueAccountListeningPersist();
    }
  }

  Future<void> _maybeSeedLegacyAccountListening(
    AnalyticsSummary summary,
  ) async {
    if (_disposed ||
        !_accountListeningRestoredFromStore ||
        _hadPersistedAccountListeningKey ||
        _accountListeningSeconds.isNotEmpty) {
      return;
    }
    final accounts = _getAccounts?.call() ?? const <SavedAccount>[];
    if (accounts.length != 1) return;
    final legacySeconds = summary.activeListening.inSeconds;
    if (legacySeconds <= 0) return;
    _accountListeningSeconds[accounts.single.id] = legacySeconds;
    _hadPersistedAccountListeningKey = true;
    await _enqueueAccountListeningPersist();
  }

  Future<void> _enqueueAccountListeningPersist() {
    final snapshot = Map<String, int>.from(_accountListeningSeconds);
    Future<void> run() async {
      final store = _settingsStore;
      if (store == null) return;
      try {
        await store.writeAll({_accountListeningSecondsKey: snapshot});
      } catch (_) {}
    }

    final previous = _accountPersistChain;
    final next = previous == null ? run() : previous.then((_) => run());
    late final Future<void> tail;
    tail = next.catchError((_) {}).whenComplete(() {
      if (identical(_accountPersistChain, tail)) {
        _accountPersistChain = null;
      }
    });
    _accountPersistChain = tail;
    return next;
  }

  ArtistProfileCacheEntry? artistProfileFor(String artistName) {
    final key = BrowseAdapter.extractPrimaryArtistName(artistName)
        .toLowerCase();
    if (key.isEmpty) return null;
    return _artistProfiles[key];
  }

  Future<void> restoreArtistCache() async {
    final store = _settingsStore;
    if (store == null || _disposed) return;
    try {
      final stored = await store.readAll();
      final raw = stored[_artistCacheKey];
      if (raw is Map) {
        var changed = false;
        for (final entry in raw.entries) {
          final k = entry.key.toString().trim().toLowerCase();
          if (k.isEmpty || entry.value is! Map) continue;
          final parsed = ArtistProfileCacheEntry.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          if (parsed.browseId != null || parsed.avatarUrl != null) {
            _artistProfiles[k] = parsed;
            changed = true;
          }
        }
        if (changed && !_disposed) {
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<void> hydrateTopArtistProfiles() async {
    final resolver = _resolveArtistProfile;
    if (resolver == null || _disposed) {
      return;
    }

    var persistedAny = false;
    for (final artist in _current.topArtists.take(12)) {
      if (_disposed) break;
      final primary = BrowseAdapter.extractPrimaryArtistName(artist.artistName);
      final key = primary.toLowerCase();
      if (key.isEmpty) continue;
      if (_artistProfiles.containsKey(key) || !_artistLookupInFlight.add(key)) {
        continue;
      }
      try {
        final resolved = await resolver(primary);
        if (_disposed) break;
        if (resolved != null &&
            (resolved.avatarUrl != null || resolved.browseId != null)) {
          _artistProfiles[key] = resolved;
          persistedAny = true;
          notifyListeners();
        }
      } catch (_) {
      } finally {
        _artistLookupInFlight.remove(key);
      }
    }

    if (persistedAny && !_disposed) {
      await _persistArtistCache();
    }
  }

  Future<void> _persistArtistCache() async {
    final store = _settingsStore;
    if (store == null) return;
    try {
      final encoded = <String, dynamic>{
        for (final e in _artistProfiles.entries) e.key: e.value.toJson(),
      };
      await store.writeAll({_artistCacheKey: encoded});
    } catch (_) {}
  }

  void attachDatabase({
    required AppDatabase database,
    required AnalyticsDataSource analyticsDao,
    required TrackDao trackDao,
    PaletteService? paletteService,
  }) {
    _database = database;
    _analyticsDao = analyticsDao;
    _isStorageOpen = null;
    _trackDao = trackDao;
    _scopeCache.clear();
    if (paletteService != null) {
      _paletteService = paletteService;
    }
  }

  /// Attaches a custom [AnalyticsDataSource] (used by deterministic `Completer`
  /// async race-condition tests — `§5`).
  void attachDataSource({
    required AnalyticsDataSource dataSource,
    bool Function()? isOpen,
    TrackDao? trackDao,
    PaletteService? paletteService,
    Future<TrackPalette> Function(String url)? extractPaletteForUrl,
  }) {
    _analyticsDao = dataSource;
    _isStorageOpen = isOpen ?? () => true;
    _scopeCache.clear();
    if (trackDao != null) _trackDao = trackDao;
    if (paletteService != null) _paletteService = paletteService;
    if (extractPaletteForUrl != null) {
      _extractPaletteForUrl = extractPaletteForUrl;
    }
  }

  void attachPaletteService(
    PaletteService? service, {
    Future<TrackPalette> Function(String url)? extractPaletteForUrl,
  }) {
    _paletteService = service;
    if (extractPaletteForUrl != null) {
      _extractPaletteForUrl = extractPaletteForUrl;
    }
  }

  String _scopeKey({
    required String? accountId,
    required AnalyticsTimeframe timeframe,
    required int? customFromMs,
    required int? customToMs,
    required SessionOutcomeFilter outcomeFilter,
    required SessionPlaybackOriginFilter originFilter,
    required String searchQuery,
    required int page,
  }) =>
      '${accountId ?? '__all__'}|${timeframe.name}|$customFromMs|$customToMs|'
      '${outcomeFilter.name}|${originFilter.name}|$searchQuery|$page';

  String _currentRequestKey() => _scopeKey(
    accountId: _selectedAccountId,
    timeframe: _timeframe,
    customFromMs: _customFromMs,
    customToMs: _customToMs,
    outcomeFilter: _sessionOutcomeFilter,
    originFilter: _sessionOriginFilter,
    searchQuery: _sessionSearchQuery,
    page: _recentSessionsPage,
  );

  CommandResult? _tryRestoreCachedScope(String scopeKey) {
    final cached = _scopeCache[scopeKey];
    if (cached == null || _disposed || !_storageReady) return null;
    final nowUtc = _now().toUtc();
    if (nowUtc.difference(cached.cachedAtUtc) > _scopeCacheTtl) {
      _scopeCache.remove(scopeKey);
      return null;
    }
    final savedIds = (_getAccounts?.call() ?? const <SavedAccount>[])
        .map((a) => a.id)
        .toSet();
    if (cached.savedAccountIds.length != savedIds.length ||
        !cached.savedAccountIds.containsAll(savedIds)) {
      _scopeCache.remove(scopeKey);
      return null;
    }
    final (effFromMs, effToMs) = _resolveRangeBoundsFor(
      timeframe: _timeframe,
      customFromMs: _customFromMs,
      customToMs: _customToMs,
    );
    if (cached.effFromMs != effFromMs || cached.effToMs != effToMs) {
      _scopeCache.remove(scopeKey);
      return null;
    }

    final request = ++_refreshId;
    ++_sessionsPageRequestId;
    final colorGen = ++_colorHydrateGen;
    ++_detailRequestId;
    _inFlightRefresh = null;
    _inFlightRequestKey = null;

    _committedAccountId = cached.accountId;
    _committedTimeframe = cached.timeframe;
    _committedCustomFromMs = cached.customFromMs;
    _committedCustomToMs = cached.customToMs;
    _committedEffFromMs = cached.effFromMs;
    _committedEffToMs = cached.effToMs;
    _current = cached.summary.copyWith(
      colorSwatches:
          _colorPaletteMemo['${cached.accountId ?? 'all'}|${cached.timeframe.name}|${cached.customFromMs}|${cached.customToMs}|${cached.summary.plays}|${cached.summary.totalListenedMs}'],
      monthlyColorPalettes: _monthlyColorPalettes,
    );
    _totalRecentSessions = cached.totalRecentSessions;
    _recentSessionsPage = cached.recentSessionsPage;
    _pagedRecentSessions = cached.pagedRecentSessions;
    _heroPalette = cached.heroPalette;
    _heroPaletteSourceKey = cached.heroPaletteSourceKey;
    _hasLoadedOnce = true;
    _loading = false;
    _switchingAccount = false;
    _hideStaleContentWhileLoading = false;
    _loadingSessionsPage = false;
    _loadStatus =
        (cached.summary.plays == 0 && cached.summary.totalListenedMs == 0)
        ? AnalyticsLoadStatus.empty
        : AnalyticsLoadStatus.success;
    _statsRevision++;
    if (_timeframeChoiceDirty) {
      _timeframeChoiceDirty = false;
      unawaited(_persistTimeframeChoice());
    }
    final result = CommandSuccess<AnalyticsSummary>(_current);
    _lastResult = result;
    notifyListeners();
    if (_heroPalette == null) {
      unawaited(
        _hydrateHeroAndColors(
          _current,
          expectedRefreshId: request,
          expectedColorGen: colorGen,
          scopeAccountId: cached.accountId,
          scopeTimeframe: cached.timeframe,
          scopeCustomFromMs: cached.customFromMs,
          scopeCustomToMs: cached.customToMs,
        ),
      );
    }
    return result;
  }

  Future<CommandResult> setTimeframe(AnalyticsTimeframe timeframe) async {
    final prevScopeKey = _currentRequestKey();
    final isSameTimeframe = timeframe == _timeframe;
    final wasError = hasError;
    if (isSameTimeframe && (wasError || isRetrying)) {
      return retry();
    }
    _timeframe = timeframe;
    _recentSessionsPage = 0;
    _timeframeChoiceDirty = true;
    ++_colorHydrateGen;
    ++_detailRequestId;
    if (timeframe != AnalyticsTimeframe.custom) {
      _customFromMs = null;
      _customToMs = null;
    }
    final nextScopeKey = _currentRequestKey();
    if (_storageReady && nextScopeKey != prevScopeKey && !hasAccountMismatch) {
      final restored = _tryRestoreCachedScope(nextScopeKey);
      if (restored != null) {
        return restored;
      }
    }
    if (wasError) {
      _hideStaleContentWhileLoading = true;
    }
    if (hasAccountMismatch) {
      _switchingAccount = true;
    }
    return _refreshInternal(
      isRetry: false,
      failureScope: hasAccountMismatch
          ? AnalyticsErrorScope.account
          : AnalyticsErrorScope.timeframe,
    );
  }

  /// Sets an inclusive local date range `[startLocalDay .. endLocalDay]` (`§1.3`).
  Future<CommandResult> setCustomDateRange({
    required DateTime startLocalDay,
    required DateTime endLocalDay,
  }) async {
    final prevScopeKey = _currentRequestKey();
    final wasError = hasError;
    final s = AnalyticsEngine.localDayStart(startLocalDay);
    final e = AnalyticsEngine.localDayStart(endLocalDay);
    final from = s.isAfter(e) ? e : s;
    final toInclusiveEnd = AnalyticsEngine.addLocalDays(
      s.isAfter(e) ? s : e,
      1,
    );
    _timeframe = AnalyticsTimeframe.custom;
    _recentSessionsPage = 0;
    _timeframeChoiceDirty = true;
    ++_colorHydrateGen;
    ++_detailRequestId;
    _customFromMs = from.toUtc().millisecondsSinceEpoch;
    _customToMs = toInclusiveEnd.toUtc().millisecondsSinceEpoch;
    final nextScopeKey = _currentRequestKey();
    if (_storageReady && nextScopeKey != prevScopeKey && !hasAccountMismatch) {
      final restored = _tryRestoreCachedScope(nextScopeKey);
      if (restored != null) {
        return restored;
      }
    }
    if (wasError) {
      _hideStaleContentWhileLoading = true;
    }
    if (hasAccountMismatch) {
      _switchingAccount = true;
    }
    return _refreshInternal(
      isRetry: false,
      failureScope: hasAccountMismatch
          ? AnalyticsErrorScope.account
          : AnalyticsErrorScope.timeframe,
    );
  }

  Future<CommandResult> clearCustomDateRange() {
    return setTimeframe(AnalyticsTimeframe.last30Days);
  }

  /// Retries the currently requested account + timeframe query without
  /// launching redundant parallel queries when an identical request is
  /// already in flight (Audit #3).
  Future<CommandResult> retry() {
    final reqKey = _currentRequestKey();
    if (_loading && _inFlightRefresh != null && _inFlightRequestKey == reqKey) {
      return _inFlightRefresh!;
    }
    _hideStaleContentWhileLoading = true;
    if (hasAccountMismatch) {
      _switchingAccount = true;
    }
    return _refreshInternal(
      isRetry: true,
      failureScope: hasAccountMismatch
          ? AnalyticsErrorScope.account
          : _errorScope,
    );
  }

  // ── Recent Sessions filtering & search (`§11`) ────────────────────────────

  Future<void> setSessionOutcomeFilter(SessionOutcomeFilter filter) async {
    if (_sessionOutcomeFilter == filter) return;
    _sessionOutcomeFilter = filter;
    _recentSessionsPage = 0;
    await _reloadRecentSessionsPage(0);
  }

  Future<void> setSessionOriginFilter(
    SessionPlaybackOriginFilter filter,
  ) async {
    if (_sessionOriginFilter == filter) return;
    _sessionOriginFilter = filter;
    _recentSessionsPage = 0;
    await _reloadRecentSessionsPage(0);
  }

  Future<void> setSessionSearchQuery(String query) async {
    if (_sessionSearchQuery == query) return;
    _sessionSearchQuery = query;
    _recentSessionsPage = 0;
    await _reloadRecentSessionsPage(0);
  }

  Future<void> clearSessionSearch() async {
    if (_sessionSearchQuery.isEmpty && !_sessionsPageError) return;
    _sessionSearchQuery = '';
    _recentSessionsPage = 0;
    await _reloadRecentSessionsPage(0);
  }

  Future<void> clearSessionChipFilters() async {
    if (_sessionOutcomeFilter == SessionOutcomeFilter.all &&
        _sessionOriginFilter == SessionPlaybackOriginFilter.all &&
        !_sessionsPageError) {
      return;
    }
    _sessionOutcomeFilter = SessionOutcomeFilter.all;
    _sessionOriginFilter = SessionPlaybackOriginFilter.all;
    _recentSessionsPage = 0;
    await _reloadRecentSessionsPage(0);
  }

  Future<void> clearAllSessionFilters() async {
    if (_sessionOutcomeFilter == SessionOutcomeFilter.all &&
        _sessionOriginFilter == SessionPlaybackOriginFilter.all &&
        _sessionSearchQuery.isEmpty &&
        !_sessionsPageError) {
      return;
    }
    _sessionOutcomeFilter = SessionOutcomeFilter.all;
    _sessionOriginFilter = SessionPlaybackOriginFilter.all;
    _sessionSearchQuery = '';
    _recentSessionsPage = 0;
    await _reloadRecentSessionsPage(0);
  }

  Future<void> retryRecentSessionsPage() =>
      _reloadRecentSessionsPage(_recentSessionsPage);

  void resetSessionFilters() {
    unawaited(clearAllSessionFilters());
  }

  (int? fromMs, int? toMs) _resolveRangeBoundsFor({
    required AnalyticsTimeframe timeframe,
    int? customFromMs,
    int? customToMs,
  }) {
    final (_, _, effFromMs, effToMs) = AnalyticsDao.resolveRange(
      timeframe: timeframe,
      nowUtc: _now().toUtc(),
      customFromMs: customFromMs,
      customToMs: customToMs,
    );
    return (effFromMs, effToMs);
  }

  /// Effective UTC bounds matching the **currently displayed** committed
  /// summary (`§6`), so hourly/heatmap drill-downs and session pages NEVER
  /// query an uncommitted pending filter while switching.
  (int? fromMs, int? toMs) _displayedRangeBounds() {
    if (_hasLoadedOnce) {
      return (_committedEffFromMs, _committedEffToMs);
    }
    return _resolveRangeBoundsFor(
      timeframe: _timeframe,
      customFromMs: _customFromMs,
      customToMs: _customToMs,
    );
  }

  Future<void> _reloadRecentSessionsPage(int target) async {
    final dao = _analyticsDao;
    if (dao == null ||
        _disposed ||
        !_storageReady ||
        hasError ||
        isRetrying ||
        _switchingAccount ||
        hasAccountMismatch) {
      return;
    }

    final req = ++_sessionsPageRequestId;
    final targetPage = target < 0 ? 0 : target;
    final reqOutcome = _sessionOutcomeFilter;
    final reqOrigin = _sessionOriginFilter;
    final reqQuery = _sessionSearchQuery;
    final reqAccount = _hasLoadedOnce
        ? _committedAccountId
        : _selectedAccountId;
    _loadingSessionsPage = true;
    _sessionsPageError = false;
    notifyListeners();

    try {
      final scoped = _scopedDao(
        dao,
        accountOverride: reqAccount,
        useOverride: true,
      );
      final (effFromMs, effToMs) = _displayedRangeBounds();
      final pageRes = await scoped.filteredSessionsPage(
        limit: recentSessionsPageSize,
        offset: targetPage * recentSessionsPageSize,
        fromMs: effFromMs,
        toMs: effToMs,
        outcomeFilter: reqOutcome,
        originFilter: reqOrigin,
        searchQuery: reqQuery,
      );
      if (_disposed || req != _sessionsPageRequestId) return;
      final total = pageRes.totalCount;
      final maxPage = total <= 0 ? 0 : ((total - 1) ~/ recentSessionsPageSize);
      if (targetPage > maxPage) {
        final clamped = await scoped.filteredSessionsPage(
          limit: recentSessionsPageSize,
          offset: maxPage * recentSessionsPageSize,
          fromMs: effFromMs,
          toMs: effToMs,
          outcomeFilter: reqOutcome,
          originFilter: reqOrigin,
          searchQuery: reqQuery,
        );
        if (_disposed || req != _sessionsPageRequestId) return;
        _totalRecentSessions = clamped.totalCount;
        _recentSessionsPage = maxPage;
        _pagedRecentSessions = clamped.items;
      } else {
        _totalRecentSessions = total;
        _recentSessionsPage = targetPage;
        _pagedRecentSessions = pageRes.items;
      }
      _loadingSessionsPage = false;
      _sessionsPageError = false;
      notifyListeners();
    } catch (_) {
      if (_disposed || req != _sessionsPageRequestId) return;
      _loadingSessionsPage = false;
      _sessionsPageError = true;
      notifyListeners();
    }
  }

  Future<void> goToRecentSessionsPage(int page) async {
    final maxPage = totalRecentSessionPages - 1;
    final target = page.clamp(0, maxPage);
    if (target == _recentSessionsPage && _pagedRecentSessions.isNotEmpty) {
      return;
    }
    await _reloadRecentSessionsPage(target);
  }

  Future<void> nextRecentSessionsPage() =>
      goToRecentSessionsPage(_recentSessionsPage + 1);

  Future<void> previousRecentSessionsPage() =>
      goToRecentSessionsPage(_recentSessionsPage - 1);

  // ── Drill-downs (`§4`, `§6`, `§8`, `§9.3`) ────────────────────────────────

  Future<PeriodDrillDown?> loadRangeDrillDown({
    required String label,
    required DateTime fromLocal,
    required DateTime toLocal,
  }) async {
    final dao = _analyticsDao;
    if (dao == null ||
        _disposed ||
        !_storageReady ||
        hasError ||
        isRetrying ||
        _switchingAccount ||
        hasAccountMismatch) {
      return null;
    }
    final reqAccount = _hasLoadedOnce
        ? _committedAccountId
        : _selectedAccountId;
    try {
      return await _scopedDao(
        dao,
        accountOverride: reqAccount,
        useOverride: true,
      ).loadRangeDrillDown(
        label: label,
        fromLocal: fromLocal,
        toLocal: toLocal,
      );
    } catch (_) {
      return null;
    }
  }

  Future<PeriodDrillDown?> loadDayDrillDown({
    required String label,
    required DateTime localDate,
  }) {
    final start = AnalyticsEngine.localDayStart(localDate);
    final end = AnalyticsEngine.addLocalDays(start, 1);
    return loadRangeDrillDown(label: label, fromLocal: start, toLocal: end);
  }

  Future<PeriodDrillDown?> loadHourDrillDown({
    required String label,
    required int hour,
    int? weekday,
  }) async {
    final dao = _analyticsDao;
    if (dao == null ||
        _disposed ||
        !_storageReady ||
        hasError ||
        isRetrying ||
        _switchingAccount ||
        hasAccountMismatch) {
      return null;
    }
    final reqAccount = _hasLoadedOnce
        ? _committedAccountId
        : _selectedAccountId;
    final (effFromMs, effToMs) = _displayedRangeBounds();
    try {
      return await _scopedDao(
        dao,
        accountOverride: reqAccount,
        useOverride: true,
      ).loadHourDrillDown(
        label: label,
        hour: hour,
        weekday: weekday,
        fromMs: effFromMs,
        toMs: effToMs,
      );
    } catch (_) {
      return null;
    }
  }

  Future<ArtistAnalyticsDetail?> loadArtistDetail({
    required String artistName,
    String? artistKey,
    String? artistId,
    String? thumbnailUrl,
  }) async {
    final dao = _analyticsDao;
    if (dao == null ||
        _disposed ||
        !_storageReady ||
        hasError ||
        isRetrying ||
        _switchingAccount ||
        hasAccountMismatch) {
      return null;
    }
    final reqAccount = _hasLoadedOnce
        ? _committedAccountId
        : _selectedAccountId;
    try {
      return await _scopedDao(
        dao,
        accountOverride: reqAccount,
        useOverride: true,
      ).loadArtistDetail(
        artistName: artistName,
        artistKey: artistKey,
        artistId: artistId,
        thumbnailUrl: thumbnailUrl,
        timeframe: displayedTimeframe,
        customFromMs: _committedCustomFromMs,
        customToMs: _committedCustomToMs,
      );
    } catch (_) {
      return null;
    }
  }

  Future<TrackAnalyticsDetail?> loadTrackDetail({
    required String videoId,
  }) async {
    final dao = _analyticsDao;
    if (dao == null ||
        _disposed ||
        !_storageReady ||
        hasError ||
        isRetrying ||
        _switchingAccount ||
        hasAccountMismatch) {
      return null;
    }
    final reqAccount = _hasLoadedOnce
        ? _committedAccountId
        : _selectedAccountId;
    try {
      return await _scopedDao(
        dao,
        accountOverride: reqAccount,
        useOverride: true,
      ).loadTrackDetail(
        videoId: videoId,
        timeframe: displayedTimeframe,
        customFromMs: _committedCustomFromMs,
        customToMs: _committedCustomToMs,
      );
    } catch (_) {
      return null;
    }
  }

  // ── Hero Palette (`§1.2`) & Your Colors (`§10`) ───────────────────────────

  Future<void> _hydrateHeroAndColors(
    AnalyticsSummary summary, {
    required int expectedRefreshId,
    required int expectedColorGen,
    required String? scopeAccountId,
    required AnalyticsTimeframe scopeTimeframe,
    required int? scopeCustomFromMs,
    required int? scopeCustomToMs,
  }) async {
    final extract = _extractPaletteForUrl ?? _paletteService?.extractForUrl;
    if (extract == null || _disposed) return;
    bool isStale() =>
        _disposed ||
        expectedColorGen != _colorHydrateGen ||
        expectedRefreshId != _refreshId;
    if (isStale()) return;

    // 1. Hero Shore palette: #1 Album cover -> #1 Track cover -> null (fallback to app theme)
    String? heroUrl;
    String? heroKey;
    if (summary.topAlbums.isNotEmpty) {
      final album = summary.topAlbums.first;
      heroUrl = album.thumbnailUrl;
      if ((heroUrl == null || heroUrl.isEmpty) &&
          album.sampleVideoIds.isNotEmpty) {
        final vid = album.sampleVideoIds.first;
        if (!vid.startsWith('local_') && vid.length == 11) {
          heroUrl = 'https://i.ytimg.com/vi/$vid/hqdefault.jpg';
        }
      }
      heroKey = 'album:${album.albumKey}:$heroUrl';
    }
    if ((heroUrl == null || heroUrl.isEmpty) && summary.topTracks.isNotEmpty) {
      final track = summary.topTracks.first;
      heroUrl = track.thumbnailUrl;
      if ((heroUrl == null || heroUrl.isEmpty) &&
          !track.videoId.startsWith('local_') &&
          track.videoId.length == 11) {
        heroUrl = 'https://i.ytimg.com/vi/${track.videoId}/hqdefault.jpg';
      }
      heroKey = 'track:${track.videoId}:$heroUrl';
    }

    if (heroUrl == null || heroUrl.isEmpty) {
      if (_heroPalette != null) {
        _heroPalette = null;
        _heroPaletteSourceKey = null;
        if (!isStale()) notifyListeners();
      }
    } else if (heroKey != _heroPaletteSourceKey) {
      try {
        final pal = await extract(heroUrl);
        if (isStale()) return;
        _heroPaletteSourceKey = heroKey;
        _heroPalette = pal.isFallback ? null : pal;
        notifyListeners();
      } catch (_) {
        if (isStale()) return;
      }
    }

    // 2. Your Colors swatches from top 10–20 albums (or top tracks if no albums)
    final memoKey =
        '${scopeAccountId ?? 'all'}|${scopeTimeframe.name}|$scopeCustomFromMs|$scopeCustomToMs|${summary.plays}|${summary.totalListenedMs}';
    final cachedSwatches = _colorPaletteMemo[memoKey];
    if (cachedSwatches != null) {
      if (!isStale() && !listEquals(_current.colorSwatches, cachedSwatches)) {
        _current = _current.copyWith(
          colorSwatches: cachedSwatches,
          monthlyColorPalettes: _monthlyColorPalettes,
        );
        notifyListeners();
      }
      return;
    }

    final targets = <({String url, String label, int weightMs})>[];
    final seenUrls = <String>{};
    for (final album in summary.topAlbums.take(18)) {
      var url = album.thumbnailUrl?.trim() ?? '';
      if (url.isEmpty && album.sampleVideoIds.isNotEmpty) {
        final vid = album.sampleVideoIds.first;
        if (!vid.startsWith('local_') && vid.length == 11) {
          url = 'https://i.ytimg.com/vi/$vid/hqdefault.jpg';
        }
      }
      if (url.isNotEmpty && seenUrls.add(url)) {
        targets.add((
          url: url,
          label: album.albumName,
          weightMs: album.totalListenedMs,
        ));
      }
    }
    if (targets.length < 10) {
      for (final track in summary.topTracks.take(18)) {
        if (targets.length >= 18) break;
        var url = track.thumbnailUrl?.trim() ?? '';
        if (url.isEmpty &&
            !track.videoId.startsWith('local_') &&
            track.videoId.length == 11) {
          url = 'https://i.ytimg.com/vi/${track.videoId}/hqdefault.jpg';
        }
        if (url.isNotEmpty && seenUrls.add(url)) {
          targets.add((
            url: url,
            label: (track.albumName != null && track.albumName!.isNotEmpty)
                ? track.albumName!
                : track.title,
            weightMs: track.totalListenedMs,
          ));
        }
      }
    }

    if (targets.isEmpty) return;
    _extractingColors = true;
    try {
      final samples = <WeightedPaletteSample>[];
      for (final t in targets) {
        if (isStale()) return;
        final pal = await extract(t.url);
        if (isStale()) return;
        if (!pal.isFallback) {
          samples.add(
            WeightedPaletteSample(
              palette: pal,
              sourceLabel: t.label,
              weightMs: t.weightMs,
            ),
          );
        }
      }
      if (isStale()) return;
      final swatches = clusterListeningColors(samples);
      _colorPaletteMemo[memoKey] = swatches;
      if (_colorPaletteMemo.length > 16) {
        _colorPaletteMemo.remove(_colorPaletteMemo.keys.first);
      }

      // Monthly palettes cover the full history, independent of the selector.
      // Using the filtered play count here reloaded every event on each switch.
      final historyKey = Object.hashAllUnordered(
        summary.calendarActivity.values.map(
          (day) => Object.hash(day.dayKey, day.plays, day.activeListening),
        ),
      );
      final scopeKey = '${scopeAccountId ?? 'all'}|$historyKey';
      if (_monthlyPaletteScopeKey != scopeKey && _analyticsDao != null) {
        await _hydrateMonthlyColorPalettes(
          expectedColorGen,
          expectedRefreshId,
          scopeKey,
          scopeAccountId,
          extract,
        );
      }
      if (isStale()) return;
      _current = _current.copyWith(
        colorSwatches: swatches,
        monthlyColorPalettes: _monthlyColorPalettes,
      );
      _extractingColors = false;
      notifyListeners();
    } catch (_) {
      if (!isStale()) {
        _extractingColors = false;
      }
    }
  }

  Future<void> _hydrateMonthlyColorPalettes(
    int expectedColorGen,
    int expectedRefreshId,
    String scopeKey,
    String? scopeAccountId,
    Future<TrackPalette> Function(String url) extract,
  ) async {
    final dao = _analyticsDao;
    if (dao == null) return;
    bool isStale() =>
        _disposed ||
        expectedColorGen != _colorHydrateGen ||
        expectedRefreshId != _refreshId;
    try {
      final all = await _scopedDao(
        dao,
        accountOverride: scopeAccountId,
        useOverride: true,
      ).loadAllEnrichedEvents();
      if (isStale()) return;
      final byMonth = <String, List<EnrichedPlayEvent>>{};
      for (final ev in all) {
        final local = DateTime.fromMillisecondsSinceEpoch(
          ev.session.startedAtMs,
          isUtc: true,
        ).toLocal();
        final k = '${local.year}-${local.month.toString().padLeft(2, '0')}';
        (byMonth[k] ??= <EnrichedPlayEvent>[]).add(ev);
      }
      final monthKeys = byMonth.keys.toList()..sort((a, b) => b.compareTo(a));
      final monthly = <MonthlyColorPalette>[];
      for (final key in monthKeys.take(6)) {
        if (isStale()) return;
        final parts = key.split('-');
        final year = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        final events = byMonth[key]!;
        final weights = <String, ({int ms, String label})>{};
        for (final ev in events) {
          var url = ev.thumbnailUrl?.trim() ?? '';
          if (url.isEmpty &&
              !ev.session.videoId.startsWith('local_') &&
              ev.session.videoId.length == 11) {
            url = 'https://i.ytimg.com/vi/${ev.session.videoId}/hqdefault.jpg';
          }
          if (url.isEmpty) continue;
          final label = (ev.albumName != null && ev.albumName!.isNotEmpty)
              ? ev.albumName!
              : ev.session.title;
          final prev = weights[url];
          weights[url] = (
            ms: (prev?.ms ?? 0) + ev.session.activeMs,
            label: label,
          );
        }
        final topEntries = weights.entries.toList()
          ..sort((a, b) => b.value.ms.compareTo(a.value.ms));
        final samples = <WeightedPaletteSample>[];
        for (final e in topEntries.take(8)) {
          if (isStale()) return;
          final pal = await extract(e.key);
          if (isStale()) return;
          if (!pal.isFallback) {
            samples.add(
              WeightedPaletteSample(
                palette: pal,
                sourceLabel: e.value.label,
                weightMs: e.value.ms,
              ),
            );
          }
        }
        final swatches = clusterListeningColors(samples, maxSwatches: 6);
        if (swatches.isNotEmpty) {
          monthly.add(
            MonthlyColorPalette(year: year, month: month, swatches: swatches),
          );
        }
      }
      if (isStale()) return;
      _monthlyColorPalettes = List<MonthlyColorPalette>.unmodifiable(monthly);
      _monthlyPaletteScopeKey = scopeKey;
    } catch (_) {}
  }

  Future<CommandResult> clearAllData() async {
    final dao = _analyticsDao;
    if (dao == null || _disposed || !_storageReady) {
      const result = CommandFailure(
        StorageFailure('Analytics database is not open.'),
      );
      _lastResult = result;
      if (!_disposed) notifyListeners();
      return result;
    }

    final request = ++_refreshId;
    ++_sessionsPageRequestId;
    ++_colorHydrateGen;
    ++_detailRequestId;
    _loading = true;
    _switchingAccount = false;
    _loadingSessionsPage = false;
    if (!_disposed) notifyListeners();

    try {
      await _beforeClearData?.call();
      await dao.clearAllData();
      _accountListeningSeconds.clear();
      _accountListeningRemainderMs.clear();
      _hadPersistedAccountListeningKey = true;
      await _enqueueAccountListeningPersist();
      if (_disposed || request != _refreshId) {
        return const CommandSuccess<void>();
      }
      _recentSessionsPage = 0;
      _totalRecentSessions = 0;
      _pagedRecentSessions = const [];
      _homeSessions = const [];
      _heroPalette = null;
      _heroPaletteSourceKey = null;
      _colorPaletteMemo.clear();
      _monthlyColorPalettes = const [];
      _monthlyPaletteScopeKey = null;
      _scopeCache.clear();
      _sessionOutcomeFilter = SessionOutcomeFilter.all;
      _sessionOriginFilter = SessionPlaybackOriginFilter.all;
      _sessionSearchQuery = '';
      _current = AnalyticsSummary.empty(timeframe: _timeframe);
      _committedAccountId = _selectedAccountId;
      _committedTimeframe = _timeframe;
      _committedCustomFromMs = _customFromMs;
      _committedCustomToMs = _customToMs;
      final (effFromMs, effToMs) = _resolveRangeBoundsFor(
        timeframe: _timeframe,
        customFromMs: _customFromMs,
        customToMs: _customToMs,
      );
      _committedEffFromMs = effFromMs;
      _committedEffToMs = effToMs;
      _hasLoadedOnce = true;
      _hideStaleContentWhileLoading = false;
      _loadStatus = AnalyticsLoadStatus.empty;
      _statsRevision++;
      _loading = false;
      const result = CommandSuccess<void>();
      _lastResult = result;
      notifyListeners();
      return result;
    } catch (e) {
      if (_disposed || request != _refreshId) {
        return CommandFailure(StorageFailure('$e'));
      }
      _loading = false;
      final result = CommandFailure(
        StorageFailure('Failed to clear analytics data: $e'),
      );
      _lastResult = result;
      notifyListeners();
      return result;
    }
  }

  Future<CommandResult> refresh() => _refreshInternal(
    isRetry: false,
    failureScope:
        (_switchingAccount || hasAccountMismatch || _selectedAccountId != null)
        ? AnalyticsErrorScope.account
        : AnalyticsErrorScope.timeframe,
  );

  Future<CommandResult> _refreshInternal({
    required bool isRetry,
    required AnalyticsErrorScope failureScope,
  }) {
    final dao = _analyticsDao;
    final trackDao = _trackDao;
    if (dao == null || _disposed || !_storageReady) {
      const result = CommandFailure(
        StorageFailure('Analytics database is not open.'),
      );
      _lastResult = result;
      if (!_disposed) notifyListeners();
      return Future<CommandResult>.value(result);
    }

    final request = ++_refreshId;
    final pageRequest = ++_sessionsPageRequestId;
    final colorGen = ++_colorHydrateGen;
    ++_detailRequestId;
    final reqAccountId = _selectedAccountId;
    final reqTimeframe = _timeframe;
    final reqCustomFromMs = _customFromMs;
    final reqCustomToMs = _customToMs;
    final reqOutcome = _sessionOutcomeFilter;
    final reqOrigin = _sessionOriginFilter;
    final reqQuery = _sessionSearchQuery;
    final reqPage = _recentSessionsPage;
    final reqScopeKey = _scopeKey(
      accountId: reqAccountId,
      timeframe: reqTimeframe,
      customFromMs: reqCustomFromMs,
      customToMs: reqCustomToMs,
      outcomeFilter: reqOutcome,
      originFilter: reqOrigin,
      searchQuery: reqQuery,
      page: reqPage,
    );
    _loading = true;
    _loadStatus = isRetry
        ? AnalyticsLoadStatus.retrying
        : AnalyticsLoadStatus.loading;
    _inFlightRequestKey = reqScopeKey;

    Future<CommandResult> run() async {
      try {
        await _reconcileOrphanedSingleAccount(dao);
        if (_disposed || request != _refreshId) {
          return const CommandSuccess<void>();
        }
        final active = _getActiveAccount?.call();
        final savedIds = (_getAccounts?.call() ?? const <SavedAccount>[])
            .map((a) => a.id)
            .toSet();
        final scoped = _scopedDao(
          dao,
          accountOverride: reqAccountId,
          useOverride: true,
        );
        final (effFromMs, effToMs) = _resolveRangeBoundsFor(
          timeframe: reqTimeframe,
          customFromMs: reqCustomFromMs,
          customToMs: reqCustomToMs,
        );
        final summary = await scoped.loadSummary(
          timeframe: reqTimeframe,
          fromMs: reqCustomFromMs,
          toMs: reqCustomToMs,
        );
        if (_disposed || request != _refreshId) {
          return const CommandSuccess<void>();
        }
        // The summary already contains the first unfiltered sessions from
        // the same snapshot. Don't read and resolve the entire history twice.
        final useSummaryPage =
            scoped is AnalyticsDao &&
            reqPage == 0 &&
            reqOutcome == SessionOutcomeFilter.all &&
            reqOrigin == SessionPlaybackOriginFilter.all &&
            reqQuery.trim().isEmpty &&
            summary.recentSessions.length >=
                summary.plays.clamp(0, recentSessionsPageSize);
        final pageRes = useSummaryPage
            ? (
                items: summary.recentSessions
                    .take(recentSessionsPageSize)
                    .toList(growable: false),
                totalCount: summary.plays,
              )
            : await scoped.filteredSessionsPage(
                limit: recentSessionsPageSize,
                offset: reqPage * recentSessionsPageSize,
                fromMs: effFromMs,
                toMs: effToMs,
                outcomeFilter: reqOutcome,
                originFilter: reqOrigin,
                searchQuery: reqQuery,
              );
        if (_disposed || request != _refreshId) {
          return const CommandSuccess<void>();
        }
        final totalCount = pageRes.totalCount;
        final maxPage = totalCount <= 0
            ? 0
            : ((totalCount - 1) ~/ recentSessionsPageSize);
        final safePage = reqPage.clamp(0, maxPage);
        final pagedRows = safePage == reqPage
            ? pageRes.items
            : (await scoped.filteredSessionsPage(
                limit: recentSessionsPageSize,
                offset: safePage * recentSessionsPageSize,
                fromMs: effFromMs,
                toMs: effToMs,
                outcomeFilter: reqOutcome,
                originFilter: reqOrigin,
                searchQuery: reqQuery,
              )).items;
        // Switching the reporting period doesn't change Home's all-time feed.
        final reuseHome =
            hasTimeframeMismatch &&
            !hasAccountMismatch &&
            !isRetry &&
            active != null &&
            _homeOwner == active.id;
        final homeSessions = active == null
            ? const <ListeningSessionRecord>[]
            : reuseHome
            ? _homeSessions
            : await dao.forAccount(active.id).recentSessions(limit: 150);
        final trackCount = await trackDao?.countTracks() ?? 0;
        if (_disposed || request != _refreshId) {
          return const CommandSuccess<void>();
        }

        final dataChanged =
            !_hasLoadedOnce ||
            _committedAccountId != reqAccountId ||
            _committedTimeframe != reqTimeframe ||
            _committedCustomFromMs != reqCustomFromMs ||
            _committedCustomToMs != reqCustomToMs ||
            _current.timeframe != summary.timeframe ||
            _current.totalListenedMs != summary.totalListenedMs ||
            _current.plays != summary.plays ||
            _current.from != summary.from ||
            _current.to != summary.to ||
            _hideStaleContentWhileLoading;

        _lastRefreshedAccountIds = savedIds;
        _homeOwner = active?.id;
        _homeSessions = homeSessions;
        _committedAccountId = reqAccountId;
        _committedTimeframe = reqTimeframe;
        _committedCustomFromMs = reqCustomFromMs;
        _committedCustomToMs = reqCustomToMs;
        _committedEffFromMs = effFromMs;
        _committedEffToMs = effToMs;
        _switchingAccount = false;
        _hideStaleContentWhileLoading = false;
        _current = summary.copyWith(
          colorSwatches:
              _colorPaletteMemo['${reqAccountId ?? 'all'}|${reqTimeframe.name}|$reqCustomFromMs|$reqCustomToMs|${summary.plays}|${summary.totalListenedMs}'],
          monthlyColorPalettes: _monthlyColorPalettes,
        );
        _hasLoadedOnce = true;
        if (dataChanged) {
          _statsRevision++;
        }
        if (pageRequest == _sessionsPageRequestId) {
          _totalRecentSessions = totalCount;
          _recentSessionsPage = safePage;
          _pagedRecentSessions = pagedRows;
          _loadingSessionsPage = false;
          _sessionsPageError = false;
        }
        _cachedTrackCount = trackCount;
        _loading = false;
        _loadStatus = (summary.plays == 0 && summary.totalListenedMs == 0)
            ? AnalyticsLoadStatus.empty
            : AnalyticsLoadStatus.success;

        // Cache ONLY valid successful commits, never failed queries.
        final cacheKey = _scopeKey(
          accountId: reqAccountId,
          timeframe: reqTimeframe,
          customFromMs: reqCustomFromMs,
          customToMs: reqCustomToMs,
          outcomeFilter: reqOutcome,
          originFilter: reqOrigin,
          searchQuery: reqQuery,
          page: safePage,
        );
        _scopeCache[cacheKey] = _CachedScopeSnapshot(
          summary: _current,
          accountId: reqAccountId,
          timeframe: reqTimeframe,
          customFromMs: reqCustomFromMs,
          customToMs: reqCustomToMs,
          effFromMs: effFromMs,
          effToMs: effToMs,
          totalRecentSessions: totalCount,
          recentSessionsPage: safePage,
          pagedRecentSessions: pagedRows,
          heroPalette: _heroPalette,
          heroPaletteSourceKey: _heroPaletteSourceKey,
          savedAccountIds: savedIds,
          cachedAtUtc: _now().toUtc(),
        );
        if (_scopeCache.length > _maxCachedScopes) {
          _scopeCache.remove(_scopeCache.keys.first);
        }

        // Persist timeframe preference ONLY after the query succeeds.
        if (_timeframeChoiceDirty) {
          _timeframeChoiceDirty = false;
          unawaited(_persistTimeframeChoice());
        }

        if (reqAccountId == null &&
            reqTimeframe == AnalyticsTimeframe.allTime) {
          await _maybeSeedLegacyAccountListening(summary);
          if (_disposed || request != _refreshId) {
            return const CommandSuccess<void>();
          }
        }
        final result = CommandSuccess<AnalyticsSummary>(_current);
        _lastResult = result;
        notifyListeners();
        unawaited(hydrateTopArtistProfiles());
        unawaited(
          _hydrateHeroAndColors(
            _current,
            expectedRefreshId: request,
            expectedColorGen: colorGen,
            scopeAccountId: reqAccountId,
            scopeTimeframe: reqTimeframe,
            scopeCustomFromMs: reqCustomFromMs,
            scopeCustomToMs: reqCustomToMs,
          ),
        );
        return result;
      } catch (e) {
        if (_disposed || request != _refreshId) {
          return CommandFailure(StorageFailure('$e'));
        }
        // Latest query failed: keep previously committed metadata untouched,
        // NEVER cache or persist the failed scope, clear secondary visuals,
        // and transition explicitly to `AnalyticsLoadStatus.error` so UI hides
        // stale account/period data behind the localized error card.
        _loading = false;
        _switchingAccount = false;
        _hideStaleContentWhileLoading = true;
        _loadStatus = AnalyticsLoadStatus.error;
        _errorScope =
            (failureScope == AnalyticsErrorScope.account || hasAccountMismatch)
            ? AnalyticsErrorScope.account
            : AnalyticsErrorScope.timeframe;
        _heroPalette = null;
        _heroPaletteSourceKey = null;
        _monthlyColorPalettes = const [];
        _monthlyPaletteScopeKey = null;
        _extractingColors = false;
        final result = CommandFailure(
          StorageFailure('Failed to query analytics summary: $e'),
        );
        _lastResult = result;
        notifyListeners();
        return result;
      } finally {
        if (request == _refreshId) {
          _inFlightRefresh = null;
          _inFlightRequestKey = null;
        }
      }
    }

    final future = run();
    _inFlightRefresh = future;
    if (!_disposed) notifyListeners();
    return future;
  }

  Future<CommandResult> loadSummary({
    required DateTime from,
    required DateTime to,
  }) async {
    final wasError = hasError;
    _timeframe = AnalyticsTimeframe.custom;
    _recentSessionsPage = 0;
    _timeframeChoiceDirty = true;
    ++_colorHydrateGen;
    ++_detailRequestId;
    _customFromMs = from.toUtc().millisecondsSinceEpoch;
    _customToMs = to.toUtc().millisecondsSinceEpoch;
    if (wasError) {
      _hideStaleContentWhileLoading = true;
    }
    if (hasAccountMismatch) {
      _switchingAccount = true;
    }
    return _refreshInternal(
      isRetry: false,
      failureScope: hasAccountMismatch
          ? AnalyticsErrorScope.account
          : AnalyticsErrorScope.timeframe,
    );
  }

  Future<CommandResult> loadPeriod(PeriodMonth month) {
    final from = DateTime.utc(month.year, month.month, 1);
    final to = month.month == 12
        ? DateTime.utc(month.year + 1, 1, 1)
        : DateTime.utc(month.year, month.month + 1, 1);
    return loadSummary(from: from, to: to);
  }

  Future<CommandResult> loadYear(int year) {
    return loadSummary(
      from: DateTime.utc(year, 1, 1),
      to: DateTime.utc(year + 1, 1, 1),
    );
  }

  Future<CommandResult> loadAllTime() {
    _customFromMs = null;
    _customToMs = null;
    return setTimeframe(AnalyticsTimeframe.allTime);
  }

  /// Invalidates memoized scope snapshots after local audio tags or cached
  /// track metadata change so Statistics immediately reflects updated album
  /// and track metadata without requiring manual restart.
  void invalidateMetadataCache({bool triggerRefresh = true}) {
    if (_disposed) return;
    _scopeCache.clear();
    _heroPaletteSourceKey = null;
    _monthlyPaletteScopeKey = null;
    ++_colorHydrateGen;
    _statsRevision++;
    if (triggerRefresh && _hasLoadedOnce && !_loading && _storageReady) {
      unawaited(refresh());
    } else {
      notifyListeners();
    }
  }

  DateTime currentUtc() => _now().toUtc();

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final class _CachedScopeSnapshot {
  const _CachedScopeSnapshot({
    required this.summary,
    required this.accountId,
    required this.timeframe,
    required this.customFromMs,
    required this.customToMs,
    required this.effFromMs,
    required this.effToMs,
    required this.totalRecentSessions,
    required this.recentSessionsPage,
    required this.pagedRecentSessions,
    required this.heroPalette,
    required this.heroPaletteSourceKey,
    required this.savedAccountIds,
    required this.cachedAtUtc,
  });

  final AnalyticsSummary summary;
  final String? accountId;
  final AnalyticsTimeframe timeframe;
  final int? customFromMs;
  final int? customToMs;
  final int? effFromMs;
  final int? effToMs;
  final int totalRecentSessions;
  final int recentSessionsPage;
  final List<ListeningSessionRecord> pagedRecentSessions;
  final TrackPalette? heroPalette;
  final String? heroPaletteSourceKey;
  final Set<String> savedAccountIds;
  final DateTime cachedAtUtc;
}
