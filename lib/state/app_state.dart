/// Root application state constructed once in `lib/main.dart` outside widget trees (`CONTRACTS.md` §6).
///
/// Ownership: `lib/state/`. Single contract boundary exposed to `lib/ui/` and `lib/ui_debug/`.
/// Allowed imports: `dart:*`, `package:flutter/foundation.dart`, `lib/core/**`, `lib/state/**`.
library;

import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:ytmusic_client/core/analytics/analytics_tracker.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/discord/discord_rpc_transport.dart';
import 'package:ytmusic_client/core/downloads/download_manager.dart';
import 'package:ytmusic_client/core/feedback/feedback_config.dart';
import 'package:ytmusic_client/core/feedback/feedback_models.dart';
import 'package:ytmusic_client/core/feedback/feedback_service.dart';
import 'package:ytmusic_client/core/hotkeys/global_hotkey_models.dart';
import 'package:ytmusic_client/core/hotkeys/global_hotkeys_bridge.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/home_adapter.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/core/innertube/lyrics_adapter.dart';
import 'package:ytmusic_client/core/innertube/playback_reporter.dart';
import 'package:ytmusic_client/core/innertube/playback_tracker.dart';
import 'package:ytmusic_client/core/innertube/player_adapter.dart';
import 'package:ytmusic_client/core/innertube/radio_adapter.dart';
import 'package:ytmusic_client/core/innertube/search_adapter.dart';
import 'package:ytmusic_client/core/links/external_music_service.dart';
import 'package:ytmusic_client/core/links/link_resolver.dart';
import 'package:ytmusic_client/core/local_music/local_music_dao.dart';
import 'package:ytmusic_client/core/lyrics/lrclib_client.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_service.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_translation_service.dart';
import 'package:ytmusic_client/core/palette/palette_service.dart';
import 'package:ytmusic_client/core/playback/audio_engine.dart';
import 'package:ytmusic_client/core/playback/diagnostics_formatter.dart';
import 'package:ytmusic_client/core/playback/mpv_audio_engine.dart';
import 'package:ytmusic_client/core/playback/queue_source.dart';
import 'package:ytmusic_client/core/scrobble/scrobble_secret_store.dart';
import 'package:ytmusic_client/core/storage/analytics_dao.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/download_dao.dart';
import 'package:ytmusic_client/core/storage/listening_session_dao.dart';
import 'package:ytmusic_client/core/storage/lyrics_cache_dao.dart';
import 'package:ytmusic_client/core/storage/lyrics_translation_dao.dart';
import 'package:ytmusic_client/core/storage/palette_cache_dao.dart';
import 'package:ytmusic_client/core/storage/scrobble_dao.dart';
import 'package:ytmusic_client/core/storage/sqlite_settings_store.dart';
import 'package:ytmusic_client/core/storage/sync_dao.dart';
import 'package:ytmusic_client/core/storage/track_dao.dart';
import 'package:ytmusic_client/core/update/update_config.dart';
import 'package:ytmusic_client/core/update/update_service.dart';
import 'package:ytmusic_client/state/update_state.dart';
import 'package:ytmusic_client/core/sync/pocketbase_sync_transport.dart';
import 'package:ytmusic_client/core/sync/sync_engine.dart';
import 'package:ytmusic_client/core/sync/sync_transport.dart';
import 'package:ytmusic_client/state/analytics_state.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/discord_rpc_state.dart';
import 'package:ytmusic_client/state/downloads_state.dart';
import 'package:ytmusic_client/state/feedback_state.dart';
import 'package:ytmusic_client/state/home_state.dart';
import 'package:ytmusic_client/state/hotkeys_state.dart';
import 'package:ytmusic_client/state/library_state.dart';
import 'package:ytmusic_client/state/links_state.dart';
import 'package:ytmusic_client/state/local_music_state.dart';
import 'package:ytmusic_client/state/lyrics_state.dart';
import 'package:ytmusic_client/state/lyrics_translation_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/palette_state.dart';
import 'package:ytmusic_client/state/playback_state.dart';
import 'package:ytmusic_client/state/playlist_import_state.dart';
import 'package:ytmusic_client/state/queue_state.dart';
import 'package:ytmusic_client/state/scrobble_state.dart';
import 'package:ytmusic_client/state/search_state.dart';
import 'package:ytmusic_client/state/settings_state.dart';
import 'package:ytmusic_client/state/sleep_timer_state.dart';
import 'package:ytmusic_client/state/sync_state.dart';

final class _LateBoundSettingsStore implements SettingsStore {
  SettingsStore _delegate = InMemorySettingsStore();

  void bind(SettingsStore target) {
    _delegate = target;
  }

  @override
  Future<Map<String, dynamic>> readAll() => _delegate.readAll();

  @override
  Future<void> writeAll(Map<String, dynamic> values) =>
      _delegate.writeAll(values);
}

final class AppState {
  factory AppState({
    required UiMode uiMode,
    bool watchtimeBuildFlagEnabled = false,
    AppConfig? config,
    CredentialStore? credentialStore,
    SettingsStore? settingsStore,
    SettingsStore? legacySettingsFallbackStore,
    AppDatabase? database,
    Future<AppDatabase> Function()? openDatabase,
    String? downloadsDirectory,
    http.Client? httpClient,
    GoogleSignInLauncher? googleSignInLauncher,
    UpdateService? updateService,
    FeedbackService? feedbackService,
    DiscordRpcTransport? discordRpcTransport,
    ScrobbleSecretStore? scrobbleSecretStore,
    GlobalHotkeysBridge? globalHotkeysBridge,
    Future<void> Function()? beforeUpdateExit,
    List<String> launchArgs = const [],
    AudioEngine? audioEngine,
    SyncTransport? syncTransport,
    LyricsService? lyricsService,
    LyricsTranslationService? lyricsTranslationService,
    PaletteService? paletteService,
    ExternalMusicService? externalMusicService,
    DateTime Function()? now,
  }) {
    final effectiveConfig =
        config ??
        AppConfig(watchtimeBuildFlagEnabled: watchtimeBuildFlagEnabled);
    final effectiveStore = credentialStore ?? InMemoryCredentialStore();
    final ownsHttpClient = httpClient == null;
    final effectiveHttpClient = httpClient ?? http.Client();
    final ownsDatabase = database == null;
    final clock = now ?? DateTime.now;

    _LateBoundSettingsStore? lateSettingsStore;
    final SettingsStore effectiveSettingsStore;
    if (settingsStore != null) {
      effectiveSettingsStore = settingsStore;
    } else if (database != null) {
      effectiveSettingsStore = SqliteSettingsStore(
        database: database,
        legacyFallbackStore: legacySettingsFallbackStore,
        now: clock,
      );
    } else {
      lateSettingsStore = _LateBoundSettingsStore();
      effectiveSettingsStore = lateSettingsStore;
    }

    final auth = SapisidHashAuth(store: effectiveStore);
    final innerTubeClient = InnerTubeClient(
      httpClient: effectiveHttpClient,
      config: effectiveConfig,
      auth: auth,
      credentialStore: effectiveStore,
    );

    final homeAdapter = HomeAdapter(innerTubeClient);
    final radioAdapter = RadioAdapter(innerTubeClient);
    final browseAdapter = BrowseAdapter(innerTubeClient);
    final searchAdapter = SearchAdapter(innerTubeClient);
    final lyricsAdapter = LyricsAdapter(innerTubeClient);
    final playerAdapter = PlayerAdapter(innerTubeClient, now: clock);
    final queueSource = QueueSource(playerAdapter: playerAdapter, now: clock);
    final engine = audioEngine ?? MpvAudioEngine();

    late final SettingsState settings;
    late final PlaybackState playback;
    late final HomeState home;
    late final LibraryState library;
    late final SearchState search;
    late final AnalyticsState analytics;
    late final DiscordRpcState discordRpc;
    late final ScrobbleState scrobble;
    late final HotkeysState hotkeys;
    late final AppState appState;
    final sync = SyncState();
    final palette = PaletteState();
    late final QueueState queue;

    final reporter = PlaybackReporter(
      httpClient: effectiveHttpClient,
      auth: auth,
      config: effectiveConfig,
      isEnabled: () => settings.watchtimeReportingEnabled,
      onStatusChanged: (_) => playback.notifyReportingStatusChanged(),
    );

    final playbackTracker = PlaybackTracker(
      httpClient: effectiveHttpClient,
      auth: auth,
      config: effectiveConfig,
      isEnabled: () => settings.reportYouTubeHistory,
      fetchAuthenticatedTracking:
          playerAdapter.fetchAuthenticatedPlaybackTracking,
      now: clock,
    );

    playback = PlaybackState(
      onVolumeChanged: (v) => settings.saveLocalPlayback(volume: v),
      engine: engine,
      queueSource: queueSource,
      reporter: reporter,
      config: effectiveConfig,
      playbackTracker: playbackTracker,
      resolveVideoStream:
          (videoId, {bool isCounterpart = false, bool forceRefresh = false}) =>
              playerAdapter.resolveVideoStreamUrl(
                videoId,
                isCounterpart: isCounterpart,
                forceRefresh: forceRefresh,
              ),
    );

    settings = SettingsState(
      auth: auth,
      settingsStore: effectiveSettingsStore,
      googleSignInLauncher: googleSignInLauncher,
      fetchAccountProfile: browseAdapter.fetchAccountProfile,
      fetchImportedAccountProfile:
          (header, {String authUser = '0', String? pageId}) async {
            final isolatedStore = InMemoryCredentialStore();
            final isolatedAuth = SapisidHashAuth(store: isolatedStore);
            await isolatedAuth.importCookieHeader(
              header,
              authUser: authUser,
              pageId: pageId,
            );
            final isolatedClient = InnerTubeClient(
              httpClient: effectiveHttpClient,
              config: effectiveConfig,
              auth: isolatedAuth,
              credentialStore: isolatedStore,
            )..setLocale(hl: innerTubeClient.hl, gl: innerTubeClient.gl);
            return BrowseAdapter(isolatedClient)
                .fetchAccountProfile(rejectInvalidCredentials: true);
          },
      onPlayerPreferencesLoaded: () async {
        await appState._bindDownloads?.call();
        await playback.restoreVolume(settings.localVolume);
        await queue.setAutoplayEnabled(settings.localAutoplay, restoring: true);
      },
      onSigningOutLastAccount: () async {
        await playback.resetForProfileChange();
        await queue.clear();
        await discordRpc.clearPresence();
        palette.resetDefault();
      },
      onThemeColorChanged: palette.setStaticOverride,
      onAccountIdAdopted: (fromId, toId) =>
          analytics.adoptAccountId(fromId, toId),
      onAuthChanged: (status) {
        final active = settings.activeAccount;
        final reloadExplore =
            library.exploreFeed != null ||
            library.exploreLoading ||
            library.exploreError != null;
        queueSource.clear();
        home.clearAccountFeed();
        library.clearUserLibrary();
        unawaited(home.restoreCachedFeed(accountId: active?.id));
        unawaited(library.restorePinnedSidebarPlaylists(accountId: active?.id));
        appState._analyticsTracker?.onAccountChanged(active?.id);
        unawaited(analytics.syncSavedAccounts());
        unawaited(scrobble.reloadActiveProfile());
        search.clearAccountResults();
        unawaited(search.restoreLocalHistory());
        appState.playlistImport.reset();

        final ytmTrack = playback.snapshot.track;
        if (ytmTrack != null) {
          unawaited(palette.updateFromTrack(ytmTrack));
        } else {
          palette.resetDefault();
        }
        if (settings.accounts.isEmpty) {
          return;
        }

        unawaited(home.refresh());
        if (reloadExplore) unawaited(library.refreshExplore());
        if (status.isAuthenticated) {
          unawaited(library.refreshLibrary(hydrateLikes: false));
          unawaited(library.hydrateLikedTracks());
          unawaited(library.refreshListeningHistory());
        }
      },
      onEqualizerChanged: (eq) async {
        await playback.applyEqualizer(eq);
      },
      onEqualizerPreview: playback.previewEqualizer,
      onLoudnessChanged: (enabled) async {
        await playback.setLoudnessNormalization(enabled);
      },
      onSmoothPauseFadeChanged: playback.setSmoothPauseFadeEnabled,
      onDiscordRpcSettingsChanged: (cfg) => discordRpc.applySettings(cfg),
      onGlobalHotkeysChanged: (cfg) => unawaited(hotkeys.applyConfig(cfg)),
      onWatchtimeGateChanged: (_) {
        reporter.notifyGateChanged();
        playback.notifyReportingStatusChanged();
      },
      onLocaleChanged: (code) async {
        const nextHl = 'en';
        const nextGl = 'US';
        final changed =
            innerTubeClient.hl != nextHl || innerTubeClient.gl != nextGl;
        innerTubeClient.setLocale(hl: nextHl, gl: nextGl);
        if (changed) {
          if (home.snapshot.feed != null && !home.snapshot.loading) {
            unawaited(home.refresh());
          }
          if (library.exploreFeed != null && !library.exploreLoading) {
            unawaited(library.refreshExplore());
          }
          if (library.playlists.isNotEmpty && !library.playlistsLoading) {
            unawaited(library.refreshPlaylists());
          }
        }
      },
      onSettingsPersisted: () {
        sync.notifyLocalDataChanged(playEventsChanged: false);
      },
    );

    queue = QueueState(
      onAutoplayChanged: (v) => settings.saveLocalPlayback(autoplay: v),
      radioAdapter: radioAdapter,
      browseAdapter: browseAdapter,
    );
    queue.attachPlaybackCallbacks(
      onPlayQueueItem:
          (item, {bool explicitSkip = false, Duration? startPosition}) async {
            return playback.play(
              item.track,
              origin: item.origin,
              explicitSkip: explicitSkip,
              startPosition: startPosition,
            );
          },
      onQueueMutated: playback.clearPreloadedNext,
      onActiveTrackMetadataEnriched: playback.enrichActiveTrackMetadata,
      getCurrentPosition: () => playback.snapshot.position,
      onSeekToStart: () async {
        final res = await playback.seek(Duration.zero);
        if (playback.snapshot.phase == PlaybackPhase.paused ||
            playback.snapshot.phase == PlaybackPhase.stopped) {
          await playback.resume();
        }
        return res;
      },
      isTrackDisliked: (videoId) => library.isDisliked(videoId),
      onQueueEmptyAfterDislike: () async {
        await playback.stop();
      },
    );
    playback.attachQueueHooks(
      peekNextTrack: queue.peekNextTrackForPreload,
      onGaplessAdvance: queue.advanceIndexForGapless,
      onNaturalTrackComplete: queue.handleNaturalTrackComplete,
      peekCurrentTrack: queue.peekCurrentTrack,
      peekUpcomingTracks: queue.peekUpcomingTracksForWarm,
    );

    final sleepTimer = SleepTimerState(
      now: clock,
      isPlaying: () => playback.snapshot.phase == PlaybackPhase.playing,
      onApplyFadeFactor: playback.applySleepFadeFactor,
      onRestoreFadeVolume: playback.restoreSleepFadeVolume,
      onCountdownExpired: playback.pauseImmediateForSleepTimer,
      onEndOfTrackModeChanged: (enabled) async {
        if (enabled) {
          await playback.clearPreloadedNext();
        } else {
          playback.refreshPreloadIfNeeded();
        }
      },
    );
    playback.attachSleepTimerHooks(
      shouldStopAfterCurrentTrack: () => sleepTimer.isEndOfTrack,
      onEndOfTrackIntercept: sleepTimer.handleTrackEnded,
    );

    home = HomeState(
      homeAdapter: homeAdapter,
      queueState: queue,
      settingsStore: effectiveSettingsStore,
      onRowsDiscovered: (rows) {
        if (!appState._disposed) {
          unawaited(settings.recordDiscoveredHomeShelves(rows));
        }
      },
    );
    library = LibraryState(
      browseAdapter: browseAdapter,
      onTrackDisliked: (track) => queue.handleTrackDisliked(track.videoId),
      resolveArtistProfile: searchAdapter.resolveArtistProfile,
      fetchTrackMetadata: playerAdapter.fetchTrackMetadata,
      onDiagnosticLog: playback.recordDiagnosticLog,
      settingsStore: effectiveSettingsStore,
      playOrEnqueueTracks:
          (tracks, {required bool enqueueOnly, String? sourceLabel}) async {
            if (enqueueOnly) {
              return queue.addTracksToQueue(tracks, origin: QueueOrigin.home);
            }
            return queue.loadTracks(
              tracks,
              origin: QueueOrigin.home,
              autoPlay: true,
              sourceLabel: sourceLabel,
            );
          },
    );
    late final void Function() homeRatingsListener;
    homeRatingsListener = () {
      if (appState._disposed) return;
      final feed = home.snapshot.feed;
      if (feed == null) return;
      final tracks = <Track>[];
      for (final row in feed.rows) {
        for (final item in row.items) {
          if (item is FeedTrack) tracks.add(item.track);
        }
      }
      if (tracks.isNotEmpty) {
        library.mergeTrackRatings(tracks);
      }
    };
    home.addListener(homeRatingsListener);

    late final void Function() queueRatingsListener;
    queueRatingsListener = () {
      if (appState._disposed) return;
      final items = queue.snapshot.items;
      if (items.isNotEmpty) {
        library.mergeTrackRatings(items.map((i) => i.track));
      }
    };
    queue.addListener(queueRatingsListener);
    search = SearchState(
      searchAdapter: searchAdapter,
      profilePrefix: () => settings.profilePrefix,
      settingsStore: effectiveSettingsStore,
    );
    analytics = AnalyticsState(
      now: clock,
      settingsStore: effectiveSettingsStore,
      resolveArtistProfile: searchAdapter.resolveArtistProfile,
      getAccounts: () => settings.accounts,
      getActiveAccount: () => settings.activeAccount,
      getKnownAccountIds: () => settings.knownAccountIds,
      beforeClearData: () async {
        await appState._analyticsTracker?.discardActiveSession();
        await settings.clearLastPlayedTrack();
      },
    );
    late final void Function() playbackTrackHistoryListener;
    discordRpc = DiscordRpcState(
      transport: discordRpcTransport ?? const NoopDiscordRpcTransport(),
      syncDebounce: discordRpcTransport == null
          ? Duration.zero
          : const Duration(milliseconds: 350),
      now: clock,
    );
    playbackTrackHistoryListener = () {
      if (appState._disposed) return;
      discordRpc.onPlaybackUpdated(playback.snapshot);
      if (!settings.hasSignedInSession) return;
      final track = playback.snapshot.track;
      if (track == null || track.videoId.trim().isEmpty) return;
      settings.recordLastPlayedTrack(track);
    };
    playback.transport.addListener(playbackTrackHistoryListener);
    var lastAccountSignature = '';
    late final void Function() settingsAccountsListener;
    settingsAccountsListener = () {
      if (appState._disposed) return;
      final sig =
          '${settings.activeAccount?.id ?? ''}|${settings.accounts.map((a) => '${a.id}:${a.displayName}:${a.handleOrEmail ?? ''}').join(',')}';
      if (sig == lastAccountSignature) return;
      lastAccountSignature = sig;
      unawaited(analytics.syncSavedAccounts());
    };
    settings.addListener(settingsAccountsListener);

    final effectiveSyncTransport =
        syncTransport ??
        PocketBaseSyncTransport(sharedHttpClient: effectiveHttpClient);
    final effectiveFeedbackService =
        feedbackService ??
        HttpFeedbackService(
          client: effectiveHttpClient,
          endpoint: kFeedbackEndpoint,
        );
    final feedback = FeedbackState(
      service: effectiveFeedbackService,
      settingsStore: effectiveSettingsStore,
      now: clock,
    );
    scrobble = ScrobbleState(
      httpClient: effectiveHttpClient,
      settingsStore: effectiveSettingsStore,
      secretStore: scrobbleSecretStore ?? InMemoryScrobbleSecretStore(),
      activeProfileId: () => settings.libraryScope,
      now: clock,
    );
    playback.attachScrobbleCoordinator(scrobble.coordinator);
    hotkeys = HotkeysState(
      bridge: globalHotkeysBridge ?? const NoopGlobalHotkeysBridge(),
      persistConfig: settings.setGlobalHotkeysConfig,
      onPlayPause: () async {
        await appState.togglePlayPauseOrResumeLast();
      },
      onNextTrack: () async {
        await queue.next();
      },
      onPreviousTrack: () async {
        await queue.previous();
      },
      onVolumeUp: () async {
        final nextVol = stepVolumeLinear(
          playback.snapshot.volume,
          increase: true,
          keyboard: true,
        );
        await playback.setVolume(nextVol);
      },
      onVolumeDown: () async {
        final nextVol = stepVolumeLinear(
          playback.snapshot.volume,
          increase: false,
          keyboard: true,
        );
        await playback.setVolume(nextVol);
      },
      onMuteToggle: () async {
        await playback.toggleMute();
      },
      onLikeToggle: () async {
        final track = playback.snapshot.track;
        if (track != null) {
          await library.toggleLike(track);
        }
      },
    );

    final effectiveExternalMusicService =
        externalMusicService ??
        ExternalMusicService(
          httpClient: effectiveHttpClient,
          searchAdapter: searchAdapter,
        );
    final playlistImport = PlaylistImportState(
      service: effectiveExternalMusicService,
      library: library,
      settings: settings,
    );
    final localMusic = LocalMusicState(
      settings: settings,
      onMetadataChanged: () {
        if (!appState._disposed) {
          analytics.invalidateMetadataCache();
        }
      },
      coverCacheDirProvider: () {
        final base = downloadsDirectory?.trim();
        if (base != null && base.isNotEmpty) {
          return path.join(base, 'local_covers');
        }
        return null;
      },
    );

    appState = AppState._(
      uiMode: uiMode,
      config: effectiveConfig,
      credentialStore: effectiveStore,
      httpClient: effectiveHttpClient,
      ownsHttpClient: ownsHttpClient,
      database: database,
      ownsDatabase: ownsDatabase,
      openDatabase: openDatabase,
      downloadsDirectory: downloadsDirectory,
      browseAdapter: browseAdapter,
      radioAdapter: radioAdapter,
      lyricsAdapter: lyricsAdapter,
      playerAdapter: playerAdapter,
      searchAdapter: searchAdapter,
      externalMusicService: effectiveExternalMusicService,
      queueSource: queueSource,
      syncTransport: effectiveSyncTransport,
      injectedLyricsService: lyricsService,
      injectedLyricsTranslationService: lyricsTranslationService,
      injectedPaletteService: paletteService,
      lateSettingsStore: lateSettingsStore,
      legacySettingsFallbackStore: legacySettingsFallbackStore,
      usesMpvEngine: engine is MpvAudioEngine,
      now: clock,
      playback: playback,
      sleepTimer: sleepTimer,
      queue: queue,
      home: home,
      library: library,
      search: search,
      lyrics: LyricsState(),
      lyricsTranslation: LyricsTranslationState(),
      palette: palette,
      analytics: analytics,
      downloads: DownloadsState(),
      localMusic: localMusic,
      links: LinksState(),
      playlistImport: playlistImport,
      settings: settings,
      sync: sync,
      feedback: feedback,
      discordRpc: discordRpc,
      scrobble: scrobble,
      hotkeys: hotkeys,
      updates: UpdateState(
        updateService ??
            (Platform.isWindows
                ? GitHubUpdateService(
                    client: effectiveHttpClient,
                    repo: kUpdateRepo,
                    beforeExit: beforeUpdateExit,
                  )
                : null),
        settingsStore: effectiveSettingsStore,
        initialLaunchArgs: launchArgs,
        beforePatchFlush: () => settings.flushPendingPersistence(),
      ),
      homeRatingsListener: homeRatingsListener,
      queueRatingsListener: queueRatingsListener,
      settingsAccountsListener: settingsAccountsListener,
      playbackTrackHistoryListener: playbackTrackHistoryListener,
    );
    return appState;
  }

  AppState._({
    required this.uiMode,
    required this._config,
    required this._credentialStore,
    required this._httpClient,
    required this._ownsHttpClient,
    required this._database,
    required this._ownsDatabase,
    required this._openDatabase,
    required this._downloadsDirectory,
    required this._browseAdapter,
    required this._radioAdapter,
    required this._lyricsAdapter,
    required this._playerAdapter,
    required this._searchAdapter,
    required this._externalMusicService,
    required this._queueSource,
    required this._syncTransport,
    required this._injectedLyricsService,
    required this._injectedLyricsTranslationService,
    required this._injectedPaletteService,
    required this._lateSettingsStore,
    required this._legacySettingsFallbackStore,
    required this._usesMpvEngine,
    required this._now,
    required this.playback,
    required this.sleepTimer,
    required this.queue,
    required this.home,
    required this.library,
    required this.search,
    required this.lyrics,
    required this.lyricsTranslation,
    required this.palette,
    required this.analytics,
    required this.downloads,
    required this.localMusic,
    required this.links,
    required this.playlistImport,
    required this.settings,
    required this.sync,
    required this.feedback,
    required this.discordRpc,
    required this.scrobble,
    required this.hotkeys,
    required this.updates,
    required this._homeRatingsListener,
    required this._queueRatingsListener,
    required this._settingsAccountsListener,
    required this._playbackTrackHistoryListener,
  });

  final UiMode uiMode;
  final AppConfig _config;
  final CredentialStore _credentialStore;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final bool _ownsDatabase;
  final Future<AppDatabase> Function()? _openDatabase;
  final String? _downloadsDirectory;
  final BrowseAdapter _browseAdapter;
  final RadioAdapter _radioAdapter;
  final LyricsAdapter _lyricsAdapter;
  final PlayerAdapter _playerAdapter;
  final SearchAdapter _searchAdapter;
  final ExternalMusicService _externalMusicService;
  final QueueSource _queueSource;
  final SyncTransport _syncTransport;
  final LyricsService? _injectedLyricsService;
  final LyricsTranslationService? _injectedLyricsTranslationService;
  final PaletteService? _injectedPaletteService;
  final _LateBoundSettingsStore? _lateSettingsStore;
  final SettingsStore? _legacySettingsFallbackStore;
  final bool _usesMpvEngine;
  final DateTime Function() _now;
  final void Function() _homeRatingsListener;
  final void Function() _queueRatingsListener;
  final void Function() _settingsAccountsListener;
  final void Function() _playbackTrackHistoryListener;

  AppDatabase? _database;
  AnalyticsTracker? _analyticsTracker;
  DownloadManager? _downloadManager;
  Future<void> Function()? _bindDownloads;
  SyncEngine? _syncEngine;
  Directory? _ephemeralDownloadsDir;
  bool _initialized = false;
  bool _disposed = false;
  bool _resumingLastTrack = false;
  Future<void> Function()? _pendingDeferredWarmup;
  Timer? _deferredWarmupFallbackTimer;

  final PlaybackState playback;
  final SleepTimerState sleepTimer;
  final QueueState queue;
  final HomeState home;
  final LibraryState library;
  final SearchState search;
  final LyricsState lyrics;
  final LyricsTranslationState lyricsTranslation;
  final PaletteState palette;
  final AnalyticsState analytics;
  final DownloadsState downloads;
  final LocalMusicState localMusic;
  final LinksState links;
  final PlaylistImportState playlistImport;
  final SettingsState settings;
  final SyncState sync;
  final FeedbackState feedback;
  final DiscordRpcState discordRpc;
  final ScrobbleState scrobble;
  final HotkeysState hotkeys;
  final UpdateState updates;

  AppBootstrapInfo get bootstrapInfo => AppBootstrapInfo(
    uiMode: uiMode,
    watchtimeBuildFlagEnabled: _config.watchtimeBuildFlagEnabled,
    initialized: _initialized,
  );

  bool get initialized => _initialized;
  AppDatabase? get database => _database;

  /// Resolves the active account's most recently listened track using:
  /// 1. Persisted per-account `lastPlayedTrack`
  /// 2. Local SQLite recent sessions (`analytics.homeSessions`)
  /// 3. Remote YouTube Music listening history (`library.listeningHistory`)
  Track? resolveLastListenedTrack() {
    final stored = settings.lastPlayedTrack;
    if (stored != null && stored.videoId.trim().isNotEmpty) {
      return stored;
    }

    for (final session in analytics.homeSessions) {
      final videoId = session.videoId.trim();
      if (videoId.isEmpty) continue;
      final artist = session.artistLabel?.trim() ?? '';
      return Track(
        videoId: videoId,
        title: session.title.trim().isNotEmpty ? session.title.trim() : videoId,
        artists: artist.isNotEmpty ? [ArtistRef(name: artist)] : const [],
        duration: Duration(
          milliseconds: session.trackDurationMs > 0
              ? session.trackDurationMs
              : 0,
        ),
        thumbnails: [
          Thumbnail(
            url: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
            width: 480,
            height: 360,
          ),
        ],
      );
    }

    final history = library.listeningHistory;
    if (history != null) {
      for (final row in history.rows) {
        for (final item in row.items) {
          if (item is FeedTrack && item.track.videoId.trim().isNotEmpty) {
            return item.track;
          }
        }
      }
    }

    return null;
  }

  /// Toggles play/pause when a track is loaded, or starts the user's last
  /// listened track when idle right after launch or sign-in.
  Future<CommandResult> togglePlayPauseOrResumeLast() async {
    if (_disposed) {
      return const CommandFailure(InvalidState('Application is disposed.'));
    }
    final snap = playback.snapshot;
    if (snap.phase == PlaybackPhase.playing ||
        snap.phase == PlaybackPhase.buffering) {
      return playback.pause();
    }
    if (snap.phase == PlaybackPhase.resolving) {
      return const CommandSuccess<void>();
    }
    if (snap.track != null) {
      return playback.resume();
    }
    final queuedItem = queue.snapshot.currentItem;
    if (queuedItem != null && queue.snapshot.currentIndex >= 0) {
      return queue.jumpTo(queue.snapshot.currentIndex, explicitSkip: false);
    }
    if (!settings.hasSignedInSession) {
      return playback.togglePlayPause();
    }
    if (_resumingLastTrack) {
      return const CommandSuccess<void>();
    }
    _resumingLastTrack = true;
    try {
      var lastTrack = resolveLastListenedTrack();
      if (lastTrack == null &&
          settings.authStatus.isAuthenticated &&
          library.listeningHistory == null) {
        await library.refreshListeningHistory();
        if (_disposed) {
          return const CommandFailure(InvalidState('Application is disposed.'));
        }
        lastTrack = resolveLastListenedTrack();
      }
      if (lastTrack == null) {
        return const CommandFailure(
          InvalidState('No recently listened track is available.'),
        );
      }
      final radioRes = await queue.startRadio(lastTrack, autoPlay: true);
      if (radioRes.ok || _disposed || playback.snapshot.track != null) {
        return radioRes;
      }
      // Fall back to direct playback (e.g. offline downloaded track) if radio failed.
      return await queue.loadTracks(
        [lastTrack],
        origin: QueueOrigin.resume,
        autoPlay: true,
        sourceLabel: lastTrack.title,
      );
    } finally {
      _resumingLastTrack = false;
    }
  }

  /// Opens/migrates SQLite DB, closes lingering crash-interrupted analytics rows,
  /// binds `SqliteSettingsStore` + `AnalyticsTracker`, initializes audio engine,
  /// restores settings, and loads initial analytics summary.
  ///
  /// When [deferBackgroundWarmup] is true (live desktop startup), returns as soon
  /// as auth, settings, and pinned sidebar items are ready so the UI renders
  /// immediately while libmpv, analytics, downloads, and sync warm up concurrently.
  Future<void> init({bool deferBackgroundWarmup = false}) async {
    if (_initialized || _disposed) {
      return;
    }

    final db =
        _database ??
        await (_openDatabase?.call() ?? AppDatabase.openInMemory(now: _now));
    _database = db;

    if (_lateSettingsStore != null) {
      _lateSettingsStore.bind(
        SqliteSettingsStore(
          database: db,
          legacyFallbackStore: _legacySettingsFallbackStore,
          now: _now,
        ),
      );
    }

    final trackDao = TrackDao(db, now: _now);
    final sessionDao = ListeningSessionDao(db);
    final analyticsDao = AnalyticsDao(
      db,
      now: _now,
      knownAccountPlaylists: () => (
        accountId: settings.activeAccount?.id,
        titles: library.playlists.map((p) => p.title).toSet(),
      ),
    );
    final localMusicDao = LocalMusicDao(db);
    _queueSource.attachLocalMusicDao(localMusicDao);
    localMusic.attachDao(localMusicDao);
    String effectiveDownloadsDir;
    if (_downloadsDirectory != null && _downloadsDirectory.trim().isNotEmpty) {
      effectiveDownloadsDir = _downloadsDirectory.trim();
    } else {
      _ephemeralDownloadsDir = Directory.systemTemp.createTempSync(
        'ytm_downloads_',
      );
      effectiveDownloadsDir = _ephemeralDownloadsDir!.path;
    }

    late DownloadDao downloadDao;
    String? currentScope;
    Future<void> bindProfileDownloads() async {
      if (_disposed) return;
      final scope = settings.activeAccount == null
          ? null
          : settings.libraryScope;
      if (_downloadManager != null && currentScope == scope) return;
      currentScope = scope;
      final old = _downloadManager;
      final stopOffline =
          old != null &&
          (playback.lastResolvedStream?.resolvedByClient ==
                  QueueSource.localCacheClientName ||
              queue.snapshot.items.any(
                (item) => item.origin == QueueOrigin.download,
              ));
      downloadDao = DownloadDao(db, now: _now, profileScope: scope);
      _queueSource.attachLocalStores(
        downloadDao: downloadDao,
        trackDao: trackDao,
      );
      final downloadManager = DownloadManager(
        downloadDao: downloadDao,
        trackDao: trackDao,
        playerAdapter: _playerAdapter,
        httpClient: _httpClient,
        downloadsDirectory: scope == null
            ? effectiveDownloadsDir
            : path.join(effectiveDownloadsDir, 'profiles', scope),
        onDiagnosticLog: playback.recordDiagnosticLog,
        now: _now,
      );
      _downloadManager = downloadManager;
      downloads.attachManager(
        downloadDao: downloadDao,
        manager: downloadManager,
      );
      if (old != null) {
        if (stopOffline) {
          await Future.wait([playback.resetForProfileChange(), queue.clear()]);
        }
        await old.dispose();
        if (_disposed || _downloadManager != downloadManager) return;
        if (_initialized) {
          await downloadDao.reconcileOnStartup();
          await downloads.refresh();
          await analytics.refresh();
        }
      }
    }

    _bindDownloads = bindProfileDownloads;
    await bindProfileDownloads();

    analytics.attachDatabase(
      database: db,
      analyticsDao: analyticsDao,
      trackDao: trackDao,
    );
    scrobble.attachDao(ScrobbleDao(db, now: _now));

    final tracker = AnalyticsTracker(
      sessionDao: sessionDao,
      trackDao: trackDao,
      deviceId: db.deviceId,
      appVersion: kAppVersion,
      now: _now,
      activeAccountId: () => settings.activeAccount?.id,
      activePlaylistContext: () {
        final label = queue.snapshot.sourceLabel?.trim();
        if (label == null || label.isEmpty) return null;
        // Local music queues are never YouTube playlists.
        final items = queue.snapshot.items;
        if (items.isNotEmpty &&
            items.every((i) => isLocalTrackVideoId(i.track.videoId))) {
          return null;
        }
        final activePl = library.activePlaylist;
        final plId = activePl != null && activePl.title == label
            ? activePl.playlistId
            : null;
        return (playlistId: plId, playlistTitle: label);
      },
      onAccountListeningRecorded: (accountId, deltaMs) {
        if (!_disposed) {
          unawaited(analytics.recordAccountListeningMs(accountId, deltaMs));
        }
      },
      onSessionCommitted: () {
        if (!_disposed) {
          unawaited(analytics.refresh());
          sync.notifyLocalDataChanged();
        }
      },
    );
    _analyticsTracker = tracker;
    playback.attachAnalyticsTracker(tracker);

    final syncDao = SyncDao(db);
    final syncEngine = SyncEngine(
      syncDao: syncDao,
      transport: _syncTransport,
      credentialStore: _credentialStore,
      deviceId: db.deviceId,
      now: _now,
      onRemotePlayEventsMerged: (_) async {
        if (!_disposed) {
          await analytics.refresh();
        }
      },
      onRemoteSettingsApplied: () async {
        if (!_disposed) {
          await settings.reloadFromStore();
        }
      },
    );
    _syncEngine = syncEngine;
    sync.attachEngine(syncEngine);

    final lyricsCacheDao = LyricsCacheDao(db, now: _now);
    final effectiveLyricsService =
        _injectedLyricsService ??
        LyricsService(
          cacheDao: lyricsCacheDao,
          lrclibClient: LrclibClient(httpClient: _httpClient),
          innerTubeLyricsAdapter: _lyricsAdapter,
          now: _now,
        );
    lyrics.attach(
      service: effectiveLyricsService,
      playback: playback,
      queue: queue,
    );

    final lyricsTranslationDao = LyricsTranslationDao(db, now: _now);
    final effectiveLyricsTranslationService =
        _injectedLyricsTranslationService ??
        LyricsTranslationService(
          cacheDao: lyricsTranslationDao,
          httpClient: _httpClient,
          now: _now,
        );
    lyricsTranslation.attach(
      service: effectiveLyricsTranslationService,
      lyrics: lyrics,
      settings: settings,
    );

    final paletteCacheDao = PaletteCacheDao(db, now: _now);
    final effectivePaletteService =
        _injectedPaletteService ??
        PaletteService(
          cacheDao: paletteCacheDao,
          httpClient: _httpClient,
          now: _now,
        );
    palette.attach(service: effectivePaletteService, playback: playback);
    analytics.attachPaletteService(effectivePaletteService);

    final linkResolver = LinkResolver(
      browseAdapter: _browseAdapter,
      trackDao: trackDao,
      radioAdapter: _radioAdapter,
      playerAdapter: _playerAdapter,
      searchAdapter: _searchAdapter,
      httpClient: _httpClient,
      externalMusicService: _externalMusicService,
    );
    links.attach(
      resolver: linkResolver,
      playback: playback,
      queue: queue,
      downloads: downloads,
      library: library,
    );

    Future<void> runBackgroundWarmup() async {
      if (_disposed) return;

      // Stage 1: Silently refresh live Home feed, sidebar playlists, and
      // account profile now that DawnIntro has finished (cached data was
      // already visible on Frame 0 so zero blank screens or mid-intro stalls),
      // alongside lightweight local restores.
      if (settings.accounts.isNotEmpty) {
        unawaited(home.refresh(silent: true));
      }
      if (settings.authStatus.isAuthenticated) {
        unawaited(library.refreshPlaylists(silent: true));
        unawaited(settings.refreshAccountProfile());
      }
      await Future.wait<void>([
        search.restoreLocalHistory(),
        analytics.restoreArtistCache(),
        analytics.restoreAccountListening(),
        feedback.restore(),
        updates.restore(),
      ]);
      if (_disposed) return;

      // Yield briefly so the freshly revealed Home screen stays 100% responsive.
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (_disposed) return;

      // Stage 2: Startup SQLite maintenance + local analytics/downloads summary.
      await Future.wait<void>([
        db.closeInterruptedPlayEvents(now: _now()),
        downloadDao.reconcileOnStartup(),
        scrobble.reloadActiveProfile(),
        sync.restore(),
      ]);
      if (_disposed) return;
      await Future.wait<void>([analytics.refresh(), downloads.refresh()]);
      if (_disposed) return;

      // Stage 3: Hydrate remaining remote library metadata gently one at a time.
      if (settings.authStatus.isAuthenticated) {
        await Future<void>.delayed(const Duration(milliseconds: 160));
        if (_disposed) return;
        await library.hydrateLikedTracks();
        if (_disposed) return;
        await Future<void>.delayed(const Duration(milliseconds: 140));
        if (_disposed) return;
        await library.refreshListeningHistory();
        if (_disposed) return;
      }

      // Stage 4: Pre-map libmpv-2.dll completely off the UI thread via a
      // background worker isolate (mpv_initialize itself stays lazy until
      // first play or opening Audio Devices in Settings — zero startup freeze).
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (_disposed) return;
      if (_usesMpvEngine) {
        unawaited(MpvAudioEngine.prewarmNativeLibrary());
      }
      if (!_disposed && sync.autoSyncEnabled && sync.isAuthenticated) {
        unawaited(sync.syncNow());
      }
    }

    if (deferBackgroundWarmup) {
      await settings.restoreAll(deferProfileRefresh: true);
      if (_disposed) return;
      final activeAccountId = settings.activeAccount?.id;
      // Restore cached Home feed, cached sidebar playlists, and active
      // account's local recent sessions from SQLite in ~3ms so Frame 0 already
      // renders Quick Access, Listen Again ("Yeniden dinleyin"), and sidebar
      // playlists steadily without multi-wave startup reshuffling.
      await Future.wait<void>([
        home.restoreCachedFeed(accountId: activeAccountId),
        library.restorePinnedSidebarPlaylists(
          accountId: activeAccountId,
          migrateLegacy: true,
        ),
        analytics.restoreHomeSessions(),
      ]);
      if (_disposed) return;
      // On a brand-new install / first sign-in with no local Home cache yet,
      // kickstart Home immediately so the user never waits for splash end.
      if (settings.accounts.isNotEmpty &&
          home.snapshot.feed == null &&
          !home.snapshot.loading) {
        unawaited(home.refresh());
      }
      _initialized = true;
      // Trigger live background sync right after the startup splash reveal
      // completes so zero network JSON isolates or widget-tree storms stutter
      // DawnIntro; fall back after 3.5s if no host signals.
      _pendingDeferredWarmup = runBackgroundWarmup;
      _deferredWarmupFallbackTimer?.cancel();
      _deferredWarmupFallbackTimer = Timer(
        const Duration(milliseconds: 3500),
        triggerDeferredWarmup,
      );
      return;
    }

    await Future.wait<void>([
      db.closeInterruptedPlayEvents(now: _now()),
      playback.initEngine(),
      settings.restoreAll(),
    ]);
    if (_disposed) return;
    await downloadDao.reconcileOnStartup();
    Future<void>? playlistsInit;
    if (settings.authStatus.isAuthenticated) {
      playlistsInit = library.refreshPlaylists();
      unawaited(library.hydrateLikedTracks());
      unawaited(library.refreshListeningHistory());
    }
    await Future.wait<void>([
      home.restoreCachedFeed(accountId: settings.activeAccount?.id),
      library.restorePinnedSidebarPlaylists(
        accountId: settings.activeAccount?.id,
        migrateLegacy: true,
      ),
      search.restoreLocalHistory(),
      analytics.restoreArtistCache(),
      analytics.restoreAccountListening(),
      feedback.restore(),
      scrobble.reloadActiveProfile(),
      sync.restore(),
    ]);
    if (_disposed) return;
    await Future.wait<void>([
      analytics.refresh(),
      downloads.refresh(),
      ?playlistsInit,
    ]);
    if (sync.autoSyncEnabled && sync.isAuthenticated) {
      unawaited(sync.syncNow());
    }
    _initialized = true;
  }

  /// Builds a privacy-safe plain-text diagnostic snapshot covering playback
  /// state, stream resolution/probe logs, mpv errors, and failed downloads.
  /// Never includes cookies, tokens, account identities, or user file paths.
  String buildDiagnosticsReport() {
    final pb = playback.snapshot;
    final failedDownloads = downloads.items
        .where((item) => item.status == DownloadStatus.failed)
        .map(
          (item) =>
              '${item.videoId}: ${summarizeDownloadFailure(item.errorMessage)} '
              '(${sanitizeDiagnosticLine(item.errorMessage ?? '')})',
        )
        .toList(growable: false);

    return buildDiagnosticReport(
      timestampUtc: _now().toUtc(),
      appVersion: kAppVersion,
      osVersion: detectFeedbackOsVersion(),
      isAuthenticated: settings.authStatus.isAuthenticated,
      accountCount: settings.accounts.length,
      audioDeviceId: pb.audioDeviceId ?? 'auto',
      audioDeviceCount: playback.currentAudioDevices.length,
      engineInstanceId: pb.engineInstanceId,
      playbackPhase: pb.phase.name,
      resolvedByClient: pb.resolvedByClient,
      activeVideoId: pb.track?.videoId,
      position: pb.position,
      duration: pb.duration,
      bufferedPosition: pb.bufferedPosition,
      lastError: pb.lastFailure?.userMessage,
      failedDownloads: failedDownloads,
      recentLogs: pb.diagnosticLogs,
    );
  }

  /// Runs the deferred background warm-up (libmpv, analytics, downloads, sync)
  /// once after the startup splash reveal finishes. Safe to call multiple times.
  void triggerDeferredWarmup() {
    _deferredWarmupFallbackTimer?.cancel();
    _deferredWarmupFallbackTimer = null;
    final fn = _pendingDeferredWarmup;
    if (fn == null || _disposed) return;
    _pendingDeferredWarmup = null;
    unawaited(fn());
  }

  /// Flushes any active listening session, pauses active downloads, disposes controllers,
  /// and closes SQLite cleanly.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    home.removeListener(_homeRatingsListener);
    queue.removeListener(_queueRatingsListener);
    settings.removeListener(_settingsAccountsListener);
    playback.transport.removeListener(_playbackTrackHistoryListener);
    _deferredWarmupFallbackTimer?.cancel();
    _deferredWarmupFallbackTimer = null;
    _pendingDeferredWarmup = null;
    updates.dispose();
    _syncEngine?.dispose();
    await _downloadManager?.dispose();
    _bindDownloads = null;
    await playback.flushAnalytics(isShutdown: true);
    await _analyticsTracker?.dispose();
    await Future.wait<void>([
      settings.flushPendingPersistence(),
      home.flushPendingCache(),
      library.flushPendingCaches(),
    ]);
    if (_ownsHttpClient) {
      _httpClient.close();
    }
    sleepTimer.dispose();
    playback.dispose();
    queue.dispose();
    home.dispose();
    library.dispose();
    search.dispose();
    lyricsTranslation.dispose();
    lyrics.dispose();
    palette.dispose();
    analytics.dispose();
    downloads.dispose();
    localMusic.dispose();
    links.dispose();
    playlistImport.dispose();
    settings.dispose();
    sync.dispose();
    feedback.dispose();
    discordRpc.dispose();
    scrobble.dispose();
    hotkeys.dispose();
    if (_ownsDatabase) {
      await _database?.close();
    }
    if (_ephemeralDownloadsDir != null) {
      try {
        if (_ephemeralDownloadsDir!.existsSync()) {
          _ephemeralDownloadsDir!.deleteSync(recursive: true);
        }
      } catch (_) {}
    }
  }
}
