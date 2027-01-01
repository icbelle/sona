/// Multi-language UI catalog (`en`, `tr`, `es`, `de`, `pt`, `fr`, `ru`).
///
/// English (`AppStrings.en`) is the base catalog; each additional language
/// lives in its own `part` file and overrides every user-facing string with
/// natural, layout-safe translations and language-specific pluralization.
library;

part 'app_strings_tr.dart';
part 'app_strings_es.dart';
part 'app_strings_de.dart';
part 'app_strings_pt.dart';
part 'app_strings_fr.dart';
part 'app_strings_ru.dart';

final class AppLocaleOption {
  const AppLocaleOption({
    required this.code,
    required this.nativeName,
    required this.englishName,
    required this.badge,
  });

  final String code;
  final String nativeName;
  final String englishName;
  final String badge;
}

base class AppStrings {
  static const List<AppLocaleOption> supportedLocales = [
    AppLocaleOption(
      code: 'en',
      nativeName: 'English',
      englishName: 'English',
      badge: 'EN',
    ),
    AppLocaleOption(
      code: 'tr',
      nativeName: 'Türkçe',
      englishName: 'Turkish',
      badge: 'TR',
    ),
    AppLocaleOption(
      code: 'es',
      nativeName: 'Español',
      englishName: 'Spanish',
      badge: 'ES',
    ),
    AppLocaleOption(
      code: 'de',
      nativeName: 'Deutsch',
      englishName: 'German',
      badge: 'DE',
    ),
    AppLocaleOption(
      code: 'pt',
      nativeName: 'Português',
      englishName: 'Portuguese',
      badge: 'PT',
    ),
    AppLocaleOption(
      code: 'fr',
      nativeName: 'Français',
      englishName: 'French',
      badge: 'FR',
    ),
    AppLocaleOption(
      code: 'ru',
      nativeName: 'Русский',
      englishName: 'Russian',
      badge: 'RU',
    ),
  ];

  static const AppStrings en = AppStrings._();
  static const AppStrings tr = _TrStrings();
  static const AppStrings es = _EsStrings();
  static const AppStrings de = _DeStrings();
  static const AppStrings pt = _PtStrings();
  static const AppStrings fr = _FrStrings();
  static const AppStrings ru = _RuStrings();

  const AppStrings._();

  factory AppStrings.ofCode(String code) {
    final normalized = code.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    return switch (normalized) {
      'tr' => tr,
      'es' => es,
      'de' => de,
      'pt' => pt,
      'fr' => fr,
      'ru' => ru,
      _ => en,
    };
  }

  String get accountTip => 'Add your YouTube Music account here.';
  String get settingsTip =>
      'Turn on Performance Mode here to reduce resource use.';
  String get lyricsPreview => 'Lyrics preview';
  String get aboutArtist => 'About the artist';
  String get following => 'Following';
  String get yourLibrary => 'Your library';
  String get customOrder => 'Custom order';
  String get recentOrder => 'Recently played';
  String get alphabetical => 'Alphabetical';
  String get creatorOrder => 'Creator';
  String streamError(String? detail) {
    final text = detail ?? '';
    if (RegExp(
      r'tls handshake|handshakeexception|tlsexception|decode_error|mbedtls',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'TLS handshake failed. Check DPI tools (GoodbyeDPI/Zapret), VPN/proxy, or antivirus HTTPS scanning.';
    }
    if (RegExp(
      r'audio output did not respond|wasapi|audio device',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'Audio output did not respond. Select your output device in Settings and retry.';
    }
    if (RegExp(
      r'auth_required|login_required|sign in|unauthorized|authenticat',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'YouTube Music could not verify your session. Reconnect your account and retry.';
    }
    return 'Audio unavailable. Check your connection and retry.';
  }

  String get writeFailure =>
      'Change not confirmed. Check your account and edit permissions.';
  String get writeSuccess => 'Playlist updated';
  String get code => 'en';
  String get brandName => 'Sona';

  // Navigation (YT Music sidebar + Downloads/Analytics/Settings)
  String get navHome => 'Home';
  String get navExplore => 'Explore';
  String get navLibrary => 'Library';
  String get navDownloads => 'Downloads';
  String get navAnalytics => 'Statistics';
  String get navSettings => 'Settings';

  String get toggleSidebarTooltip => 'Toggle sidebar';
  String get newPlaylist => 'New playlist';
  String get autoPlaylistSubtitle => 'Auto playlist';
  String get likedMusicTitle => 'Liked Music';
  String get playlistTitleHint => 'Playlist title';
  String get playlistDescHint => 'Description (optional)';
  String get privacyLabel => 'Privacy';
  String get privacyPrivate => 'Private';
  String get privacyUnlisted => 'Unlisted';
  String get privacyPublic => 'Public';
  String get createAction => 'Create';
  String get playlistCreated => 'Playlist created.';
  String get playlistAuthRequired =>
      'Sign in with your Google account to view your YouTube Music library and create playlists.';
  String get sidebarPlaylistsSignInHint => 'Sign in to load your playlists';
  String get exploreSubtitle => 'New releases, charts, and discovery shelves.';
  String get librarySubtitle =>
      'Your saved playlists, liked tracks, and library.';
  String get libraryNoMatchingPlaylists => 'No matching playlists.';
  String get libraryNoPlaylistsYet => 'Your library has no playlists yet.';
  String get playAll => 'Play All';
  String get shufflePlay => 'Shuffle';
  String get playlistEmpty => 'No tracks in this playlist yet.';

  // Track & Card Hover / Overflow Actions
  String get actionLike => 'Like';
  String get actionUnlike => 'Remove like';
  String get actionDislike => 'Dislike';
  String get actionUndislike => 'Remove dislike';
  String get actionMore => 'More actions';
  String get actionStartMix => 'Start mix';
  String get actionPlayNext => 'Play next';
  String get actionAddToQueue => 'Add to queue';
  String get actionDownload => 'Download';
  String get actionSaveToPlaylist => 'Save to playlist';
  String get actionRemoveFromQueue => 'Remove from queue';
  String get actionGoToArtist => 'Go to artist';
  String get actionPinListenAgain => 'Pin to "Listen again"';
  String get actionUnpinListenAgain => 'Unpin from "Listen again"';
  String get actionDismissQueue => 'Dismiss queue';
  String get actionCopyLink => 'Copy link';
  String get actionPlayNow => 'Play now';
  String get toastAddedNext => 'Playing next.';
  String get toastAddedQueue => 'Added to queue.';
  String get toastRemovedFromQueue => 'Removed from queue.';
  String get toastPinnedListenAgain => 'Pinned to "Listen again".';
  String get toastUnpinnedListenAgain => 'Removed from pinned.';
  String get toastQueueDismissed => 'Queue dismissed.';
  String get toastArtistUnavailable =>
      'Artist page is unavailable for this track.';
  String get toastLinkCopied => 'Link copied to clipboard.';
  String toastAddedToPlaylist(String name) => 'Saved to "$name".';
  String get noEditablePlaylists => 'No user playlists available.';

  // Repeat & Shuffle Tooltips
  String get tooltipRepeatOff => 'Repeat off';
  String get tooltipRepeatAll => 'Repeat all';
  String get tooltipRepeatOne => 'Repeat one';
  String get tooltipShuffle => 'Shuffle';

  // Sidebar footer & top bar
  String get offlineReadyTitle => 'Offline Ready';
  String offlineSongsSuffix(int count) => '• $count songs';
  String offlineReadyCount(int count) =>
      '$offlineReadyTitle ${offlineSongsSuffix(count)}';
  String syncStatusLine(bool authenticated, String phase, int pending) {
    if (!authenticated) {
      return 'Local device • Sync not configured';
    }
    final label = switch (phase) {
      'ok' => 'Synced',
      'syncing' => 'Syncing…',
      'error' => 'Sync error',
      _ => 'Ready',
    };
    return '$label • $pending pending';
  }

  String get searchBarHint => 'Search songs, artists or paste a link...';
  String get searchBarHintCompact => 'Search or paste link...';
  String get accountConnected => 'Account linked';
  String get accountAnonymous => 'Anonymous';
  String get navBack => 'Back';
  String get navForward => 'Forward';
  String get refresh => 'Refresh';
  String get loading => 'Loading...';
  String get retry => 'Retry';
  String get clear => 'Clear';
  String get cancel => 'Cancel';
  String get close => 'Close';

  // Time-aware greetings
  String greetingForHour(int hour, {String? displayName}) {
    final String base;
    {
      if (hour < 5) {
        base = 'Late night listening';
      } else if (hour < 12) {
        base = 'Good morning';
      } else if (hour < 18) {
        base = 'Good afternoon';
      } else {
        base = 'Good evening';
      }
    }
    final cleanName = displayName?.trim() ?? '';
    if (cleanName.isEmpty) return base;
    final firstName = cleanName
        .split(RegExp(r'\s+'))
        .firstWhere((part) => part.isNotEmpty, orElse: () => '');
    if (firstName.isEmpty) return base;
    return '$base, $firstName';
  }

  // Home Screen
  String get quickAccess => 'Quick Access';
  String get loadMore => 'Load More';
  String get loadingMore => 'Loading more...';
  String get signInWithCookies => 'Sign in with Cookies';
  String get signInWithGoogle => 'Sign in with Google';
  String get googleSignInWindowTitle => 'Sona — Sign in with Google';
  String get waitingForGoogleSignIn => 'Waiting for Google sign-in…';
  String get googleSignInFailed => 'Google sign-in failed.';
  String get googleSignInUnavailable =>
      'Google sign-in window is unavailable on this platform.';
  String get signInWithCookiesFallback => 'Sign in with cookies';
  String get accountSignedIn => 'Signed in with Google.';
  String get homeLoadErrorTitle => 'Could not load Home feed';
  String get homeEmptyTitle => 'Your discovery feed is empty';
  String homeEmptyMessage(bool signedIn) {
    return signedIn
        ? 'Refresh to pull fresh recommendations or paste any YouTube link above.'
        : 'Sign in with your Google account for personalized shelves, or paste any link above to start playing.';
  }

  String filterNoMatches(String query) => 'No tracks matching "$query".';

  String get itemAlbum => 'Album';
  String get itemArtist => 'Artist';
  String get itemPlaylist => 'Playlist';
  String get itemTrack => 'Song';
  String get itemVideo => 'Video';
  String get scrollLeftTooltip => 'Scroll left';
  String get scrollRightTooltip => 'Scroll right';

  // Queue Drawer
  String get queueDrawerTitle => 'Play Queue';
  String get nowPlayingSection => 'NOW PLAYING';
  String get upNextSection => 'UP NEXT';
  String get queueEmpty => 'Queue is empty.';
  String get queueEmptyHint =>
      'Start any track from Home or paste a YouTube link above.';
  String get loadMoreRadio => 'Load More Radio';
  String get removeFromQueue => 'Remove from queue';
  String get badgeOffline => 'Offline';
  String get badgeStream => 'Stream';

  // Bottom Player Bar & Mini Player
  String get nothingPlaying => 'Nothing playing';
  String get playerIdleHint => 'Pick a track or press Space to play';
  String get tooltipPrevious => 'Previous (Ctrl+Left)';
  String get tooltipNext => 'Next (Ctrl+Right)';
  String get tooltipPlayPause => 'Play / Pause (Space)';
  String get tooltipLyrics => 'Live Lyrics';
  String get tooltipQueue => 'Toggle Queue';
  String get tooltipMute => 'Mute / Unmute (M)';
  String get tooltipExpand => 'Fullscreen (Esc to close)';
  String get tooltipDownload => 'Download offline';
  String get tooltipDownloaded => 'Downloaded';

  // Fullscreen Now Playing & Lyrics
  String get liveLyricsTitle => 'Live Lyrics';
  String get syncLabel => 'Sync';
  String get lyricsTab => 'Lyrics';
  String get playerTab => 'Player';
  String get lyricsStartTrackHint => 'Play a track to view live synced lyrics.';
  String get lyricsNotFound => 'No lyrics found for this track.';
  String get lyricsInstrumental => 'Instrumental track';
  String get lyricsBackToCurrentLine => 'Back to current line';
  String get lyricsTranslateModeOriginal => 'Original';
  String get lyricsTranslateModeBoth => 'Both';
  String get lyricsTranslateModeTranslated => 'Translated';
  String get lyricsTranslateTooltip => 'Translate lyrics';
  String get lyricsTranslating => 'Translating…';
  String get lyricsTranslationUnavailable => 'Translation unavailable';

  // Downloads Screen
  String get cancelDownload => 'Cancel';
  String downloadProgress(int count, int total) => '$count / $total downloaded';
  String downloadSkipped(int count) => '$count already saved';
  String downloadFailedCount(int count) => '$count failed';
  String get downloadAll => 'Download All';
  String get downloadPageError => 'Could not load the entire list. Try again.';
  String get downloadQueued => 'Added to downloads.';
  String get downloadsSubtitle =>
      'Everything you can listen to offline lives here.';
  String get playAllOffline => 'Play All Offline';
  String get clearAllDownloads => 'Clear All';
  String get clearAllConfirmTitle => 'Clear all offline downloads?';
  String get clearAllConfirmBody =>
      'All downloaded audio files and local records will be removed from disk.';
  String get downloadsTotalSize => 'Total size';
  String get quickDownloadTitle => 'Quick Download';
  String get quickDownloadSubtitle =>
      'Download directly by Video ID or YouTube link';
  String get videoIdInputHint => 'Video ID or YouTube link (e.g. RAut3N1uZul)';
  String get downloadAction => 'Download';
  String get activeDownloads => 'Active Downloads';
  String get pauseAll => 'Pause All';
  String get resumeAll => 'Resume All';
  String get downloadingLabel => 'Downloading…';
  String get pausedLabel => 'Paused';
  String get failedLabel => 'Failed';
  String failedWithReason(String reason) => 'Failed — $reason';
  String get offlineLibrary => 'Offline Library';
  String get colSong => 'Song';
  String get colQuality => 'Quality';
  String get colSize => 'Size';
  String get colAction => 'Action';
  String get playOffline => 'Play Offline';
  String get pause => 'Pause';
  String get resume => 'Resume';
  String get delete => 'Delete';
  String get downloadsEmptyTitle => 'No offline tracks yet';
  String get downloadsEmptyBody =>
      'Download any track from Home shelves or the bottom player bar.';
  String trackCountLabel(int count) => count == 1 ? '1 track' : '$count tracks';

  // Analytics Screen
  String get analyticsTitle => 'Listening Statistics';
  String get analyticsSubtitle =>
      'Your habits, favorites, and listening rhythm.';
  String get range7d => '7 Days';
  String get range30d => '30 Days';
  String get rangeAll => 'All Time';
  String get kpiTotalTime => 'Total Time';
  String get kpiSessions => 'Sessions';
  String get kpiStreak => 'Streak';
  String get kpiCompletion => 'Completion Rate';
  String streakValue(int days) => days == 1 ? '1 day' : '$days days';
  String completionPercent(int pct) => '$pct%';
  String kpiUniqueTracks(int n) =>
      n == 1 ? '1 unique track' : '$n unique tracks';
  String kpiUniqueArtists(int n) => n == 1 ? '1 artist' : '$n artists';
  String get kpiConsecutiveDays => 'consecutive days';
  String kpiSkippedOffline(int skips, int offline) =>
      '$offline offline · $skips skipped';
  String get dailyListeningChart => 'Daily Listening';
  String get listeningByAccountTitle => 'Listening by account';
  String listeningByAccountSubtitle(int count) =>
      count == 1 ? '1 saved account' : '$count saved accounts';
  String get accountActiveBadge => 'Active';
  String get unknownOrRemovedAccounts => 'Unknown or removed accounts';
  String get sortByTime => 'Time';
  String get sortByPlays => 'Plays';
  String peakLabel(String formatted) => 'Peak $formatted';

  String formatAccountListeningDuration(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;

    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m';
    if (totalSeconds > 0) return '${totalSeconds}s';
    return '0m';
  }

  String get minutesAxisLabel => 'minutes';
  String get dailyListeningEmpty =>
      'No daily listening recorded in this range.';
  String get topTracks => 'Top Tracks';
  String get topArtists => 'Top Artists';
  String get recentSessions => 'Recent Sessions';
  String get recentSessionsPreviousPage => 'Previous page';
  String get recentSessionsNextPage => 'Next page';
  String get clearAllDataTitle => 'Clear all data';
  String get clearAllDataSubtitle =>
      'Permanently delete all listening history and statistics from this device.';
  String get clearAllDataButton => 'Clear all data';
  String get clearAllDataDialogTitle => 'Are you sure?';
  String get clearAllDataDialogMessage =>
      'Are you sure you want to delete all listening history and statistics? This action cannot be undone.';
  String get clearAllDataConfirm => 'Delete all';
  String get clearAllDataSuccessToast =>
      'All listening history and statistics deleted.';
  String get noTracksPlayed => 'No tracks played yet.';
  String get noArtistsRecorded => 'No artists recorded yet.';
  String get noSessionsYet => 'No sessions recorded in this timeframe.';
  String playsCount(int count) =>
      count == 1 ? '1 play' : '${formatInt(count)} plays';
  String minutesUnit(int mins) => '$mins min';

  String formatDurationLocalized(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m';
    return '${seconds}s';
  }

  String formatDurationDetailed(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) return '${formatInt(hours)}h ${minutes}m';
    if (minutes > 0 && seconds > 0) return '${minutes}m ${seconds}s';
    if (minutes > 0) return '${minutes}m';
    return '${seconds}s';
  }

  String trackListeningStats(
    Duration duration,
    int plays, {
    bool playsFirst = false,
  }) {
    final timeLabel = formatDurationLocalized(duration);
    final playLabel = playsCount(plays);
    return playsFirst ? '$playLabel · $timeLabel' : '$timeLabel · $playLabel';
  }

  String outcomeLabel(String outcome) {
    return switch (outcome.trim().toLowerCase()) {
      'open' => 'In progress',
      'completed' => 'Completed',
      'skipped' => 'Skipped',
      'replaced' => 'Replaced',
      'interrupted' => 'Interrupted',
      'error' => 'Error',
      _ => outcome.toUpperCase(),
    };
  }

  // Settings Screen
  String get settingsSubtitle => 'Audio, language, and cross-device sync.';
  String get eqSectionTitle => '10-Band Equalizer';
  String get eqSectionSubtitle => '31 Hz – 16 kHz · ±12 dB';
  String get enabledLabel => 'Enabled';
  String get eqPresetCustom => 'Custom';
  String get eqResetFlat => 'Reset';

  String eqPresetLabel(String englishName) => englishName;

  String get generalSectionTitle => 'General';
  String get languageTitle => 'Language';
  String get languageLabel => 'Display language';
  String get loudnessTitle => 'Loudness Normalization';
  String loudnessSubtitle(double trimDb) {
    final sign = trimDb >= 0 ? '+' : '';
    return 'Balances volume across tracks ($sign${trimDb.toStringAsFixed(1)} dB)';
  }

  String get ytAccountTitle => 'YouTube Music Account';
  String get youtubeListeningHistory => 'YouTube Music listening history';

  String get switchAccount => 'Switch account';
  String get addAccount => 'Add account';
  String get activeAccount => 'Active';
  String get removeAccount => 'Sign out of account';
  String get switchingAccount => 'Switching account…';
  String get accountChangeFailed => 'Could not update the account.';
  String savedAccountName(int number) => 'YouTube Music account $number';

  String get importCookies => 'Import Cookies';
  String get signOut => 'Sign Out';
  String get cookieDialogTitle => 'Import YouTube Music Cookies';
  String get cookieDialogHint =>
      'Paste the Cookie header from music.youtube.com (must include SAPISID or __Secure-3PAPISID). Stored exclusively in OS secure storage.';
  String get saveCookies => 'Save Cookies';
  String get cookiesSaved => 'Cookies saved securely.';
  String get cookiesFailed => 'Cookie import failed.';
  String recreateEngineLabel(int instanceId) =>
      'Restart Engine (mpv #$instanceId)';
  String get copyDiagnosticsLabel => 'Copy diagnostic logs';
  String get diagnosticsCopiedToast =>
      'Diagnostic logs copied (no cookies, tokens, or account data included).';

  String get audioOutputTitle => 'Audio Output Device';
  String get audioOutputEmpty => 'Waiting for audio devices...';
  String get audioDeviceSystemDefault => 'System Default';

  String get syncSectionTitle => 'PocketBase Cross-Device Sync';
  String get syncSectionSubtitle =>
      'Listening history and settings stay synced across devices.';
  String get syncConnected => 'Connected';
  String get syncLocalOnly => 'Local';
  String get serverUrlLabel => 'Server URL';
  String get saveUrl => 'Save';
  String get saveUrlOk => 'Server URL saved.';
  String get testConnection => 'Test';
  String get testConnectionOk => 'Connection OK.';
  String get emailLabel => 'Email';
  String get passwordLabel => 'Password';
  String get signIn => 'Sign In';
  String get signInOk => 'Signed in.';
  String get autoSyncTitle => 'Auto-Sync';
  String get syncNow => 'Sync Now';
  String get syncNowOk => 'Sync complete.';
  String get syncing => 'Syncing…';
  String get thisDeviceLabel => 'This device';
  String pendingEventsLabel(int count) => 'Pending events: $count';
  String get watchtimeGateTitle => 'Watchtime Reporting (Dev Gate)';
  String get debugModeHint =>
      'Launch with --dart-define=UI=debug for the diagnostic workbench.';

  // Link resolution feedback
  String linkResolving(String kind) {
    final localizedKind = kind;
    return 'Resolving link ($localizedKind)...';
  }

  String linkPlaying(String id) => 'Playing: $id';

  String get unknownArtist => 'Unknown artist';

  String localizeArtist(String? raw, {String fallback = ''}) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return fallback;

    return trimmed;
  }

  static final RegExp _reSimilarTo = RegExp(
    r'^similar to (.+)$',
    caseSensitive: false,
  );
  static final RegExp _reBecauseListened = RegExp(
    r'^because you listened to (.+)$',
    caseSensitive: false,
  );
  static final RegExp _reMoreFrom = RegExp(
    r'^more from (.+)$',
    caseSensitive: false,
  );
  static final RegExp _reMoreLike = RegExp(
    r'^more like (.+)$',
    caseSensitive: false,
  );
  static final RegExp _reStartRadioFrom = RegExp(
    r'^start radio from (.+)$',
    caseSensitive: false,
  );
  static final RegExp _reTrendingIn = RegExp(
    r'^trending in (.+)$',
    caseSensitive: false,
  );
  static final RegExp _reTopSongsIn = RegExp(
    r'^top songs in (.+)$',
    caseSensitive: false,
  );
  static final RegExp _reGenreMixes = RegExp(
    r'^(.+?)\s+mixes$',
    caseSensitive: false,
  );
  static final RegExp _reInspiredBy = RegExp(
    r'^inspired by (.+)$',
    caseSensitive: false,
  );
  static final RegExp _rePlaylistsFeaturing = RegExp(
    r'^playlists featuring (.+)$',
    caseSensitive: false,
  );
  static final RegExp _reMyMixNumber = RegExp(
    r'^my mix (\d+)$',
    caseSensitive: false,
  );
  static final RegExp _reSubSongs = RegExp(
    r'^([\d,\.]+)\s+(song|songs|track|tracks)$',
    caseSensitive: false,
  );
  static final RegExp _reSubVideos = RegExp(
    r'^([\d,\.]+)\s+(video|videos)$',
    caseSensitive: false,
  );
  static final RegExp _reSubEpisodes = RegExp(
    r'^([\d,\.]+)\s+(episode|episodes)$',
    caseSensitive: false,
  );
  static final RegExp _reSubPlays = RegExp(
    r'^([\d,\.]+[KMB]?)\s+plays?$',
    caseSensitive: false,
  );
  static final RegExp _reSubViews = RegExp(
    r'^([\d,\.]+[KMB]?)\s+views?$',
    caseSensitive: false,
  );
  static final RegExp _reSubSubscribers = RegExp(
    r'^([\d,\.]+[KMB]?)\s+subscribers?$',
    caseSensitive: false,
  );
  static final RegExp _reSubMonthlyAudience = RegExp(
    r'^([\d,\.]+[KMB]?)\s+monthly (?:audience|listeners?)$',
    caseSensitive: false,
  );

  Map<String, String> get _exactShelfTitles => const {};
  Map<String, String> get _exactMixItemTitles => const {};

  String get itemSingle => 'Single';
  String get itemPodcast => 'Podcast';
  String get itemEpisode => 'Episode';

  String _formatSimilarTo(String target) => 'Similar to $target';
  String _formatBecauseListened(String target) =>
      'Because you listened to $target';
  String _formatMoreFrom(String target) => 'More from $target';
  String _formatMoreLike(String target) => 'More like $target';
  String _formatStartRadioFrom(String target) => 'Start radio from $target';
  String _formatTrendingIn(String place) => 'Trending in $place';
  String _formatTopSongsIn(String place) => 'Top songs in $place';
  String _formatGenreMixes(String genre) => '$genre mixes';
  String _formatInspiredBy(String target) => 'Inspired by $target';
  String _formatPlaylistsFeaturing(String target) =>
      'Playlists featuring $target';
  String _formatMyMix(String number) => 'My Mix $number';
  String _formatSubtitleSongs(String count, int? numericCount) =>
      numericCount == 1 ? '$count song' : '$count songs';
  String _formatSubtitleVideos(String count, int? numericCount) =>
      numericCount == 1 ? '$count video' : '$count videos';
  String _formatSubtitleEpisodes(String count, int? numericCount) =>
      numericCount == 1 ? '$count episode' : '$count episodes';
  String _formatSubtitlePlays(String count) => '$count plays';
  String _formatSubtitleViews(String count) => '$count views';
  String _formatSubtitleSubscribers(String count) => '$count subscribers';
  String _formatSubtitleMonthlyAudience(String count) =>
      '$count monthly audience';

  String localizeShelfTitle(String rawTitle) {
    final trimmed = rawTitle.trim();
    if (trimmed.isEmpty || code == 'en') return trimmed;
    final lower = trimmed.toLowerCase();
    final exact = _exactShelfTitles[lower];
    if (exact != null) return exact;

    final sim = _reSimilarTo.firstMatch(trimmed);
    if (sim != null) return _formatSimilarTo(sim.group(1)!.trim());

    final because = _reBecauseListened.firstMatch(trimmed);
    if (because != null) {
      return _formatBecauseListened(because.group(1)!.trim());
    }

    final moreFrom = _reMoreFrom.firstMatch(trimmed);
    if (moreFrom != null) return _formatMoreFrom(moreFrom.group(1)!.trim());

    final moreLike = _reMoreLike.firstMatch(trimmed);
    if (moreLike != null) return _formatMoreLike(moreLike.group(1)!.trim());

    final radio = _reStartRadioFrom.firstMatch(trimmed);
    if (radio != null) return _formatStartRadioFrom(radio.group(1)!.trim());

    final trendIn = _reTrendingIn.firstMatch(trimmed);
    if (trendIn != null) return _formatTrendingIn(trendIn.group(1)!.trim());

    final topIn = _reTopSongsIn.firstMatch(trimmed);
    if (topIn != null) return _formatTopSongsIn(topIn.group(1)!.trim());

    final inspired = _reInspiredBy.firstMatch(trimmed);
    if (inspired != null) return _formatInspiredBy(inspired.group(1)!.trim());

    final featuring = _rePlaylistsFeaturing.firstMatch(trimmed);
    if (featuring != null) {
      return _formatPlaylistsFeaturing(featuring.group(1)!.trim());
    }

    final mixes = _reGenreMixes.firstMatch(trimmed);
    if (mixes != null) return _formatGenreMixes(mixes.group(1)!.trim());

    return trimmed;
  }

  String localizeItemTitle(String rawTitle) {
    final trimmed = rawTitle.trim();
    if (trimmed.isEmpty || code == 'en') return trimmed;
    final exact = _exactMixItemTitles[trimmed.toLowerCase()];
    if (exact != null) return exact;
    final myMix = _reMyMixNumber.firstMatch(trimmed);
    if (myMix != null) return _formatMyMix(myMix.group(1)!);
    return trimmed;
  }

  /// Translates standard YouTube Music metadata tokens inside dot-separated
  /// subtitles (e.g. `"Auto playlist"`, `"Playlist · 12 songs"`,
  /// `"Album · 2024"`, `"2.5M subscribers"`) while preserving artist names,
  /// release years, and custom user playlist descriptions.
  String localizeSubtitle(String rawSubtitle) {
    final trimmed = rawSubtitle.trim();
    if (trimmed.isEmpty || code == 'en') return trimmed;
    final parts = trimmed.split(RegExp(r'\s*[·•]\s*'));
    final localized = parts.map(_localizeSubtitlePart).toList(growable: false);
    return localized.join(' · ');
  }

  String _localizeSubtitlePart(String part) {
    final trimmed = part.trim();
    if (trimmed.isEmpty) return trimmed;
    switch (trimmed.toLowerCase()) {
      case 'auto playlist':
        return autoPlaylistSubtitle;
      case 'playlist':
        return itemPlaylist;
      case 'album':
        return itemAlbum;
      case 'song':
        return itemTrack;
      case 'video':
        return itemVideo;
      case 'artist':
        return itemArtist;
      case 'single':
        return itemSingle;
      case 'podcast':
        return itemPodcast;
      case 'episode':
        return itemEpisode;
    }

    final songs = _reSubSongs.firstMatch(trimmed);
    if (songs != null) {
      final count = songs.group(1)!;
      final unit = songs.group(2)!.toLowerCase();
      final parsed = _parseSubtitleInteger(count);
      final numeric =
          parsed ?? ((unit == 'song' || unit == 'track') ? 1 : null);
      return _formatSubtitleSongs(count, numeric);
    }

    final videos = _reSubVideos.firstMatch(trimmed);
    if (videos != null) {
      final count = videos.group(1)!;
      final unit = videos.group(2)!.toLowerCase();
      final parsed = _parseSubtitleInteger(count);
      final numeric = parsed ?? (unit == 'video' ? 1 : null);
      return _formatSubtitleVideos(count, numeric);
    }

    final episodes = _reSubEpisodes.firstMatch(trimmed);
    if (episodes != null) {
      final count = episodes.group(1)!;
      final unit = episodes.group(2)!.toLowerCase();
      final parsed = _parseSubtitleInteger(count);
      final numeric = parsed ?? (unit == 'episode' ? 1 : null);
      return _formatSubtitleEpisodes(count, numeric);
    }

    final plays = _reSubPlays.firstMatch(trimmed);
    if (plays != null) return _formatSubtitlePlays(plays.group(1)!);

    final views = _reSubViews.firstMatch(trimmed);
    if (views != null) return _formatSubtitleViews(views.group(1)!);

    final subs = _reSubSubscribers.firstMatch(trimmed);
    if (subs != null) return _formatSubtitleSubscribers(subs.group(1)!);

    final monthly = _reSubMonthlyAudience.firstMatch(trimmed);
    if (monthly != null) {
      return _formatSubtitleMonthlyAudience(monthly.group(1)!);
    }

    return trimmed;
  }

  static int? _parseSubtitleInteger(String rawCount) {
    final trimmed = rawCount.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.contains('.') &&
        !RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(trimmed)) {
      return null;
    }
    final digits = trimmed.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return null;
    return int.tryParse(digits);
  }

  // Player Page (UP NEXT / LYRICS / RELATED) & Autoplay
  String get playerTabUpNext => 'UP NEXT';
  String get playerTabLyrics => 'LYRICS';
  String get playerTabRelated => 'RELATED';
  String get playingFromLabel => 'Playing from:';
  String get queueTrackAdded => 'Added';
  String get saveQueueButton => 'Save';
  String get autoplayTitle => 'Autoplay';
  String get autoplaySubtitle => 'Add similar songs to the end of the queue.';
  String get autoplayOnBanner => 'Autoplay is on';
  String get autoplayOffHint =>
      'Autoplay is off — only queued tracks will play.';
  String get toastAddedQueueAutoplayOff =>
      'Added to queue • Autoplay turned off';
  String get relatedLoading => 'Loading related...';
  String get relatedEmpty => 'No related content found for this track.';
  String get chipAllFallback => 'All';
  String get playlistLabel => 'Playlist';
  String get albumLabel => 'Album';
  String get artistLabel => 'Artist';

  // Profile Settings (active account + custom override)
  String get profileSectionTitle => 'Profile';
  String profileSectionSubtitle(String service) =>
      'Use your $service name and photo or set a custom profile.';
  String get profileSourceCustom => 'Custom Profile';
  String profileSource(String service) => '$service Account';
  String get profileDisplayNameLabel => 'Display name';
  String profileDisplayNameHint(String service) =>
      'Leave blank to use your $service name';
  String get profileAvatarUrlLabel => 'Photo file path or URL';
  String get profileAvatarUrlHint =>
      'Pick a local image or paste an https://... URL';
  String get profileChoosePhoto => 'Choose Photo';
  String get profileSave => 'Save Profile';
  String profileReset(String service) => 'Reset to $service Profile';
  String get profileSavedToast => 'Profile settings saved.';
  String profileResetToast(String service) =>
      'Your $service profile is now in use.';
  String get profilePhotoUpdatedToast => 'Profile photo updated.';
  String get profilePickerUnavailable =>
      'Native file picker is unavailable on this platform; paste an image URL instead.';

  // YouTube Watch-History Reporting
  String get reportYtHistoryTitle => 'Report to YouTube watch history';
  String get reportYtHistorySubtitle =>
      'Reports played tracks to your YouTube Music history so Home and mix recommendations adapt as you listen.';

  // Phase 7.4: Dislike feedback, Song | Video toggle, and Resonance GPU backdrop
  String get toastDislikedUpdated => 'Disliked · Recommendations updated';
  String get mediaModeSong => 'Song';
  String get mediaModeVideo => 'Video';
  String get mediaVideoUnavailable =>
      'No video stream available for this track';
  String get videoLoadFailed => 'Video unavailable';
  String get heatwaveTitle => 'Live GPU backdrop effects';
  String get playerBarLayoutTitle => 'Player bar layout';
  String get playerBarLayoutSubtitle =>
      'Choose how playback controls and track info are arranged.';
  String get sidebarPlaylistLayoutTitle => 'Sidebar playlist layout';
  String get sidebarPlaylistLayoutSubtitle =>
      'Choose whether sidebar playlists display square covers or compact text.';
  String get layoutYouTubeMusic => 'YouTube Music layout';
  String get layoutCenteredPlayer => 'Centered layout';
  String get layoutArtworkSidebar => 'Cover art layout';
  String get heatwaveSubtitle =>
      'Enables Shore on Home and smooth Resonance waves in Now Playing.';

  // Phase 7.6 Search & Motion strings
  String get searchFilterAll => 'All';
  String get searchFilterSongs => 'Songs';
  String get searchFilterVideos => 'Videos';
  String get searchFilterAlbums => 'Albums';
  String get searchFilterArtists => 'Artists';
  String get searchFilterPlaylists => 'Playlists';
  String get searchTopResult => 'Top result';
  String get searchShowingResultsFor => 'Showing results for:';
  String get searchInsteadFor => 'Search instead for:';
  String get searchDidYouMean => 'Did you mean:';
  String get searchRecentTitle => 'Recent searches';
  String searchResultsTitle(String query) => 'Results for “$query”';
  String searchEmptyMessage(String query) =>
      'No YouTube Music results found for “$query”.';
  String get searchStartHint =>
      'Type a song, artist, album, or video above and press Enter.';
  String get actionUndo => 'Undo';
  String get playAction => 'Play';
  String get actionSwipeRemove => 'Remove';
  String toastQueueRemoved(String title) => 'Removed “$title” from queue';
  String get toastSyncCompleted => 'Sync completed';

  // Phase 8.1 Performance / Reduced Motion
  String get appearancePerformanceTitle => 'Appearance and performance';
  String get performanceModeTitle => 'Performance mode';
  String get performanceModeSubtitle =>
      'Disables live background shaders and animations for minimal GPU usage while gaming.';
  String get pauseUnfocusedAnimationsTitle => 'Pause animations when unfocused';
  String get pauseUnfocusedAnimationsSubtitle =>
      'Reduces GPU usage when the window loses focus. Turn off to keep animations live on a second monitor.';
  String get startupAnimationTitle => 'Startup animation';
  String get startupAnimationSubtitle =>
      'Play the opening animation when Sona launches.';

  // Phase 8.2 Artist Page, Search Suggestions & Show All
  String get showAllAction => 'Show all';
  String get loadMoreResults => 'Load more results';
  String get artistTopSongs => 'Top Songs';
  String get artistShuffle => 'Shuffle';
  String get artistRadio => 'Radio';
  String get artistAbout => 'About';

  String get updatesTitle => 'About and updates';
  String updateCurrentVersion(String version) => 'Current version: v$version';
  String get openSourceLicenses => 'Open-source licenses';
  String get licenseLegalese =>
      'Copyright (C) 2026 Sona Contributors · GNU GPL v3.0 only · Provided without warranty.';
  String get updateCheck => 'Check for updates';
  String get updateChecking => 'Checking for updates…';
  String get updateUpToDate => 'Sona is up to date';
  String updateAvailable(String version) => 'New version available: v$version';
  String updateAvailablePatch(String version, String sizeLabel) =>
      'New version available: v$version · ~$sizeLabel fast patch';
  String get updateAction => 'Update';
  String get updateNow => 'Update now';
  String get updateWhatsNew => 'What’s new';
  String get updateSkipVersion => 'Skip this version';
  String get updateDismiss => 'Dismiss update banner';
  String updateDownloading(int percent) => 'Downloading… $percent%';
  String updateDownloadingPatch(int percent, String sizeLabel) =>
      'Downloading fast patch… $percent% (~$sizeLabel)';
  String get updateInstalling => 'Starting installation…';
  String get updateApplyingPatch => 'Applying fast update…';
  String get updatePatchFailedNotice =>
      'Fast update could not be applied and Sona rolled back safely. Retry with the full installer.';
  String get updateRetryFullInstaller => 'Use full installer';
  String updateCompletedToast(String version) => 'Updated Sona to v$version';
  String formatApproxDownloadSize(int bytes) {
    final mb = bytes / (1024 * 1024);
    if (mb < 1.0) return '<1 MB';
    if (mb < 10.0) return '${mb.toStringAsFixed(1)} MB';
    return '${mb.round()} MB';
  }

  String get updateRepositoryMissing =>
      'The update repository has not been configured.';
  String get updateCheckFailed =>
      'Could not check for updates. Try again later.';
  String get updateDownloadFailed =>
      'Could not download the update. Try again.';
  String get updateInstallFailed => 'Could not start the installer. Try again.';
  String get updateWindowsOnly => 'In-app updates are available on Windows.';
  String get artistLoadErrorTitle => 'Could not load artist page';
  String get removeFromHistoryTooltip => 'Remove from search history';
  String get clearSearchHistory => 'Clear search history';
  String get deletePlaylist => 'Delete playlist';
  String confirmPlaylistDeletion(String title, String provider) =>
      'Delete “$title” from your $provider account?';
  String get playlistNeedsEdit =>
      'Playlist created. Open it to retry saving the details.';
  String get playlistDeleted => 'Playlist deleted.';
  String get editPlaylist => 'Edit playlist';
  String get chooseCover => 'Choose cover';
  String get playlistCoverLocalHint =>
      'Visible only in this Sona profile on this device. Drag & drop an image or GIF.';
  String get dropCoverHint => 'Drop image or GIF here';
  String get playlistLinkLabel => 'Playlist link';
  String get copyLinkAction => 'Copy';
  String get copiedAction => 'Copied';
  String get playlistLinkCopied => 'Playlist link copied.';
  String get unsupportedCoverFormat =>
      'Unsupported file. Drop a PNG, JPG, WebP, or GIF image.';
  String get coverSaveFailed => 'Could not save the cover.';
  String get hourlyListening => 'Listening by hour';
  String get allListeningAccounts => 'All accounts';
  String get listeningAccountFilter => 'Filter statistics by account';
  String get searchHistoryNoMatch => 'No matching search history';
  String get playlistDropNetwork =>
      'Check your connection, then try adding the track again.';
  String get playlistDropAuth =>
      'Check your signed-in account and playlist permissions.';
  String get playlistDropFailure =>
      'Could not add track. Choose an editable playlist or check your account.';
  String get playlistReadOnly => 'Read-only playlist';
  String hotkeyAlternative(String keys) => 'Try $keys';
  String get searchHistoryEmpty => 'No search history yet';
  String get actionPinToSidebar => 'Pin to sidebar';
  String get actionUnpinFromSidebar => 'Unpin from sidebar';
  String toastPinnedToSidebar(String title) => 'Pinned "$title" to sidebar';
  String toastUnpinnedFromSidebar(String title) =>
      'Unpinned "$title" from sidebar';
  String get undoAction => 'Undo';
  String get tooltipPlayPlaylist => 'Play playlist';

  String get providerYouTubeMusic => 'YouTube Music';
  String get removePlaylistItem => 'Remove from playlist';
  String get follow => 'Follow';
  String get unfollow => 'Unfollow';
  String get albumUnavailable => 'Album information is unavailable.';
  String get openAlbum => 'Open album';
  String localizeMoodChip(String rawLabel) => rawLabel.trim();

  // Theme color settings
  String get themeColorTitle => 'Theme color';
  String get themeColorSubtitle =>
      'Adapt accents to the playing album art or keep one fixed color.';
  String get themeModeDynamic => 'Dynamic (Album Art)';
  String get themeModeStatic => 'Static Color';

  // Feedback settings and modal
  String get feedbackTitle => 'Feedback';
  String get feedbackSubtitle =>
      'Share bug reports, ideas, or suggestions to help improve Sona.';
  String get feedbackButton => 'Feedback';
  String get feedbackDialogTitle => 'Send Feedback';
  String get feedbackCategoryLabel => 'Category';
  String get feedbackTypeBug => 'Bug Report';
  String get feedbackTypeFeature => 'Feature Request';
  String get feedbackTypeSuggestion => 'Suggestion';
  String get feedbackTypeOther => 'Other';
  String get feedbackMessageLabel => 'Message';
  String get feedbackMessageHint =>
      'Tell us what happened or what you would like to see...';
  String feedbackMessageMinHint(int min) => 'Minimum $min characters';
  String get feedbackContactLabel =>
      'Contact (optional — Discord, GitHub, or email)';
  String get feedbackContactHint => '@handle or name@example.com';
  String get feedbackPrivacyNotice =>
      'Only your message, app version, and OS version are sent. No account data, tokens, or listening history are included.';
  String get feedbackPreferGitHub => 'Prefer GitHub Issues?';
  String get feedbackSubmit => 'Send feedback';
  String get feedbackSending => 'Sending...';
  String get feedbackSentToast => 'Feedback sent. Thank you!';
  String get feedbackGitHubLinkCopiedToast =>
      'GitHub Issues link copied to clipboard.';
  String feedbackCooldownRemaining(int minutes) => minutes == 1
      ? 'You can send feedback again in 1 minute.'
      : 'You can send feedback again in $minutes minutes.';

  // First-launch and signed-out screen
  String get signInTitle => 'Sign In';
  String get continueWithGoogle => 'Continue with Google';

  // Phase 1: Smooth pause/resume fade
  String get smoothPauseFadeTitle => 'Smooth pause/resume fade';
  String get smoothPauseFadeSubtitle =>
      'Gently fades audio volume over 150 ms when pausing or resuming playback.';

  // Phase 2: Discord Rich Presence
  String get discordRpcTitle => 'Discord Rich Presence';
  String get discordRpcSubtitle =>
      'Display what you are listening to on your Discord profile via local IPC.';
  String get discordRpcEnableTitle => 'Enable Discord Rich Presence';
  String get discordRpcEnableSubtitle =>
      'Shows live track title, artist, album art, and elapsed time while Discord is open.';
  String get discordRpcShowPausedTitle => 'Show while paused';
  String get discordRpcShowPausedSubtitle =>
      'Keep your current track visible with a Paused badge instead of clearing presence.';
  String get discordRpcListenButtonTitle =>
      'Show "Listen on YouTube Music" button';
  String get discordRpcListenButtonSubtitle =>
      'Attach a direct link button to the currently playing YouTube Music track.';
  String get discordRpcAppIdLabel =>
      'Discord Application ID (optional override)';
  String get discordRpcAppIdHint => 'e.g. 1234567890123456789';
  String get discordRpcAppIdSave => 'Save App ID';
  String get discordRpcAppIdSaved => 'Discord Application ID saved.';
  String get discordRpcStatusConnected => 'Connected to Discord';
  String get discordRpcStatusWaiting => 'Waiting for Discord';
  String get discordRpcVisibilityHint =>
      'In Discord, make sure your status is not Invisible and Activity Privacy sharing is enabled.';
  String get discordRpcUnconfiguredNote =>
      'No Discord Application ID is bundled in this build. Enter your own Application ID from the Discord Developer Portal to enable Rich Presence.';

  // Phase 3: ListenBrainz Scrobbling
  String get scrobblingTitle => 'Integrations & Scrobbling';
  String get scrobblingSubtitle =>
      'Scrobble played tracks to ListenBrainz per profile with offline retry queuing.';
  String get listenBrainzTitle => 'ListenBrainz';
  String get listenBrainzEnableTitle => 'Enable ListenBrainz scrobbling';
  String get listenBrainzEnableSubtitle =>
      'Submit playing_now and completed listens to ListenBrainz or a compatible server.';
  String get listenBrainzTokenLabel => 'ListenBrainz User Token';
  String get listenBrainzTokenHint => 'Paste your ListenBrainz user token';
  String get listenBrainzBaseUrlLabel => 'API Server URL (optional)';
  String get listenBrainzConnect => 'Verify & Connect';
  String get listenBrainzDisconnect => 'Disconnect';
  String listenBrainzConnectedToast(String user) =>
      'Connected ListenBrainz as $user.';
  String get listenBrainzDisconnectedToast => 'Disconnected ListenBrainz.';
  String scrobbleConnectedAs(String user) => 'Connected as $user';
  String get scrobbleNotConnected => 'Not connected';
  String scrobblePendingQueue(int count) => count == 1
      ? '1 offline scrobble queued'
      : '$count offline scrobbles queued';
  String get scrobbleFlushNow => 'Retry now';
  String scrobbleFlushedToast(int count) => count == 1
      ? 'Submitted 1 queued scrobble.'
      : 'Submitted $count queued scrobbles.';

  // Phase 4: Global Hotkeys
  String get globalHotkeysTitle => 'Global Hotkeys';
  String get globalHotkeysSubtitle =>
      'Control Sona while unfocused or inside fullscreen apps using native Windows hotkeys.';
  String get globalHotkeysEnableTitle => 'Enable global hotkeys';
  String get globalHotkeysEnableSubtitle =>
      'Registers the shortcuts below system-wide with Windows.';
  String get globalHotkeysReset => 'Reset to defaults';
  String get globalHotkeysResetToast => 'Global hotkeys reset to defaults.';
  String get globalHotkeysNotSet => 'Not set';
  String get globalHotkeysPressPrompt => 'Press shortcut (Esc to cancel)';
  String get globalHotkeysClearTooltip => 'Unbind shortcut';
  String get globalHotkeysNeedsModifier =>
      'Include Ctrl, Alt, Shift, or Win (or use a Function or Media key).';
  String get globalHotkeysUnsupportedKey =>
      'This key cannot be used as a Windows global hotkey.';
  String globalHotkeysDuplicateConflict(String others) =>
      'Duplicate shortcut: also assigned to $others.';
  String get globalHotkeysOsConflict =>
      'Could not register: already claimed by Windows or another app.';
  String globalHotkeysActionLabel(String storageKey) => switch (storageKey) {
    'playPause' => 'Play / Pause',
    'nextTrack' => 'Next track',
    'previousTrack' => 'Previous track',
    'volumeUp' => 'Volume up',
    'volumeDown' => 'Volume down',
    'muteToggle' => 'Mute / Unmute',
    'likeToggle' => 'Like / Unlike track',
    'toggleWindow' => 'Show / Hide Sona window',
    _ => storageKey,
  };

  // External Links & Playlist Import (Spotify / Apple Music)
  String linkResolvingProvider(String provider) =>
      'Finding on YouTube Music ($provider)...';
  String linkOpened(String label) => 'Opened: $label';
  String get importPlaylistCardTitle => 'Import playlist';
  String get importPlaylistCardSubtitle => 'Spotify · Apple Music';
  String get importPlaylistDialogTitle => 'Import playlist';
  String get importPlaylistDialogSubtitle =>
      'Paste a public Spotify or Apple Music playlist link. The playlist is created in your YouTube Music account, while the cover stays Sona-only.';
  String get importPlaylistUrlLabel => 'Spotify or Apple Music playlist link';
  String get importPlaylistUrlHint =>
      'https://open.spotify.com/playlist/... or https://music.apple.com/...';
  String get importPlaylistPasteAction => 'Paste';
  String get importPlaylistFetchAction => 'Continue';
  String get importPlaylistFetching => 'Loading playlist...';
  String get importPlaylistOriginalCoverHint =>
      'Original cover kept in Sona only (drop or choose an image to replace)';
  String get importPlaylistCustomCoverHint =>
      'Custom cover selected (shown in Sona only)';
  String get importPlaylistDefaultCoverHint =>
      'YouTube Music default cover will be used';
  String get importPlaylistUseOriginalCover => 'Use original';
  String get importPlaylistTracksPreviewTitle => 'Tracks';
  String importPlaylistTruncatedNotice(int loaded, int total) =>
      'Public Spotify preview includes the first $loaded of $total tracks.';
  String get importPlaylistStartAction => 'Import';
  String get importPlaylistBackAction => 'Change link';
  String importPlaylistMatchingStatus(int processed, int total, int matched) =>
      'Matching tracks ($processed / $total) · $matched found';
  String get importPlaylistCreatingStatus =>
      'Creating playlist and adding tracks...';
  String importPlaylistDoneTitle(int matched, int total) =>
      'Imported $matched of $total tracks';
  String get importPlaylistDoneCoverFallback =>
      'Original cover could not be fetched; default cover was used.';
  String importPlaylistUnmatchedTitle(int count) => count == 1
      ? '1 track could not be matched'
      : '$count tracks could not be matched';
  String get importPlaylistOpenAction => 'Open playlist';
  String get importPlaylistCloseAction => 'Close';
  String get importPlaylistCancelled => 'Import cancelled.';
  String get importPlaylistSignInRequired =>
      'Sign in with YouTube Music first to import playlists.';
  String get linkPreviewNotFound => 'This link could not be found';
  String get linkPreviewLoading => 'Loading link preview...';

  // Home layout editor & sidebar hover drawer
  String get editHome => 'Edit Home';
  String get editHomeSubtitle =>
      'Show, hide, or drag shelves to reorder your Home screen.';
  String get homeShelfQuickAccess => 'Quick Access';
  String get done => 'Done';
  String get resetDefaultOrder => 'Reset';
  String get homeEditorEmpty => 'Loading Home shelves…';
  String get homeMoodFiltersTitle => 'Mood filters';
  String get homeMoodFiltersSubtitle =>
      'A row of filter chips above the feed that narrows it to a single mood or genre.';
  String get homeEditorShelvesSectionTitle => 'Home shelves';
  String get homeShelfQuickAccessSubtitle =>
      'Your quick picks and pinned favorites';
  String get homeShelfHighlightsTitle => 'Highlights';
  String get homeShelfHighlightsSubtitle =>
      'Picks from each of the shelves below';
  String get homeShelfRecentCollectionsTitle => 'Listen again';
  String get homeShelfRecentCollectionsSubtitle =>
      'Albums and playlists you recently played';
  String get homeShelfWeeklyArtistsTitle => 'Your artists this week';
  String get homeShelfWeeklyArtistsSubtitle => 'Your most listened artists';
  String get homeShelfHeavyRotationTitle => 'Heavy rotation';
  String get homeShelfHeavyRotationSubtitle => 'Albums you keep coming back to';
  String get homeShelfNewFromArtistsTitle => 'New from your artists';
  String get homeShelfNewFromArtistsSubtitle =>
      'New music from artists you listen to or follow';
  String get homeShelfTimeOfDayTitle => 'Around this time';
  String get homeShelfTimeOfDaySubtitle =>
      'What you listen to at this hour of the day';
  String get homeShelfShortcutsTitle => 'Shortcuts';
  String get homeShelfShortcutsSubtitle => 'Your pins, one click away';
  String get homeShelfFillsAsYouListen => 'Fills as you listen';
  String get homeShelfFromYouTubeMusic => 'From YouTube Music';
  String get homeShelfNotInTodayFeed =>
      'From YouTube Music · Not in today’s feed';

  // Multi-select & track menu selection
  String get actionSelect => 'Select';
  String multiSelectCount(int count) => '$count selected';
  String get actionRemoveFromList => 'Remove from list';
  String multiSelectRemoveConfirmTitle(int count) => count == 1
      ? 'Remove 1 track from list?'
      : 'Remove $count tracks from list?';
  String multiSelectRemoveConfirmBody(int count) => count == 1
      ? 'The selected track will be removed from this playlist.'
      : 'The $count selected tracks will be removed from this playlist.';
  String toastAddedTracksToQueue(int count) =>
      count == 1 ? 'Added 1 track to queue' : 'Added $count tracks to queue';
  String toastAddedTracksToPlaylist(int count, String playlistName) =>
      count == 1
      ? 'Added to “$playlistName”'
      : 'Added $count tracks to “$playlistName”';
  String toastRemovedTracksFromList(int count) => count == 1
      ? 'Removed 1 track from list'
      : 'Removed $count tracks from list';
  String toastRemovedTracksFromQueue(int count) => count == 1
      ? 'Removed 1 track from queue'
      : 'Removed $count tracks from queue';

  // Sleep Timer
  String get sleepTimerTitle => 'Sleep timer';
  String get sleepTimerBadgeHourSuffix => 'h';
  String sleepTimerTooltipRemaining(String clock) =>
      'Sleep timer · $clock left';
  String get sleepTimerTooltipEndOfTrack => 'Stops after this track';
  String sleepTimerPresetMinutes(int minutes) => '$minutes min';
  String get sleepTimerOneHour => '1 hour';
  String get sleepTimerEndOfTrack => 'End of track';
  String get sleepTimerCustomDuration => 'Custom duration';
  String get sleepTimerStart => 'Start';
  String get sleepTimerExtendFiveMin => '+5 min';
  String get sleepTimerExtendTenMin => '+10 min';
  String sleepTimerStopsAt(String time) => 'Music stops at $time';
  String get sleepTimerCancel => 'Cancel timer';
  String get sleepTimerRemainingLabel => 'Remaining';
  String sleepTimerFormatCustomMinutes(int minutes) {
    if (minutes < 60) return sleepTimerPresetMinutes(minutes);
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (m == 0) return '$h$sleepTimerBadgeHourSuffix';
    return '$h$sleepTimerBadgeHourSuffix ${sleepTimerPresetMinutes(m)}';
  }

  // ── Enhanced Statistics (§1–§11) ──────────────────────────────────────────
  String get statsUnitHour => 'h';
  String get statsUnitMinute => 'm';
  String get statsUnitSecond => 's';
  String get rangeToday => 'Today';
  String get range3m => '3 Months';
  String get range12m => '12 Months';
  String get rangeCustom => 'Custom';
  String get customDateRangeTitle => 'Custom date range';
  String get customDateStart => 'Start date';
  String get customDateEnd => 'End date';
  String get customDateApply => 'Apply';
  String get customDateClear => 'Clear';
  String get customDateInvalid => 'End date cannot be before start date.';

  String statsHeroRangeCaption(String rangeLabel) =>
      'Total listening time in $rangeLabel.';
  String get statsHeroRangeAllTime => 'Total listening time across all time.';
  String get statsHeroRangeToday => 'Total listening time today.';
  String get statsHeroRange7d => 'Total listening time over the last 7 days.';
  String get statsHeroRange30d => 'Total listening time over the last 30 days.';
  String get statsHeroRange3m => 'Total listening time over the last 3 months.';
  String get statsHeroRange12m =>
      'Total listening time over the last 12 months.';
  String statsSingleDayCaption(DateTime day) =>
      'Total listening time on ${formatDayMonth(day)}.';
  String get statsYesterdaySoFar => 'yesterday by this time';
  String statsPreviousDays(int days) => 'the previous $days days';
  String statsHeroDeltaMore(String amount, String reference) =>
      'You listened to $amount more music than $reference.';
  String statsHeroDeltaLess(String amount, String reference) =>
      'You listened to $amount less music than $reference.';
  String statsHeroDeltaSame(String reference) =>
      'You listened for about as long as $reference.';
  String statsPercent(int pct) => '$pct%';
  String statsDateReference(String dates) => dates;
  String statsDeltaMoreCompact(int pct) => '↑ $pct% more';
  String statsDeltaLessCompact(int pct) => '↓ $pct% less';
  String statsDeltaNewArtists(int count) => '↑ $count new artists';
  String statsDeltaFewerArtists(int count) => '↓ $count fewer artists';

  // KPI cards (§2)
  String get kpiTotalPlays => 'Total plays';
  String get kpiDailyAverage => 'Daily average';
  String get kpiListeningStreak => 'Listening streak';
  String get kpiCompletionRate => 'Completion rate';
  String statsDailyAvgPlays(String playsPerDay) => '$playsPerDay plays / day';
  String statsActiveDaysSummary(int active, int total) =>
      '$active of $total active days';
  String statsPeakDayLabel(String dateLabel) => 'Peak day: $dateLabel';
  String statsLongestStreakLabel(int days) =>
      days == 1 ? 'Best: 1 day' : 'Best: $days days';
  String statsPeriodBestStreak(int days) =>
      days == 1 ? 'Period best: 1 day' : 'Period best: $days days';
  String statsStreakStarted(String dateLabel) => 'Since $dateLabel';
  String get statsNewRecordBadge => 'New record!';
  String statsSessionBreakdownTooltip(
    int completed,
    int skipped,
    int interrupted,
  ) => 'Completed: $completed · Skipped: $skipped · Interrupted: $interrupted';
  String statsCompletionDetail(int skipped, int offline, int interrupted) =>
      '$skipped skipped · $offline offline · $interrupted interrupted';

  // Listening Insights (§3)
  String get statsInsightsTitle => 'Listening insights';
  String get statsInsightsSubtitle =>
      'Personal patterns computed locally from your history';
  String insightTrackFixation(String artist, int pct, String track) =>
      'You spent $pct% of your $artist listening time with “$track”.';
  String insightFavoriteHour(String startHour, String endHour) =>
      'You listen to music most between $startHour and $endHour.';
  String insightNewDiscoveries(int artists, int tracks) =>
      'You discovered $artists new artists and $tracks new songs in this period.';
  String insightConsecutiveRepeats(String track, int count) =>
      'You played “$track” $count times in a row.';
  String insightLongestDay(String dateLabel, String duration) =>
      'You listened for $duration on $dateLabel — your biggest music day.';
  String insightTopArtistShare(int pct, String artist) =>
      '$pct% of your listening time in this period belonged to $artist.';
  String insightRediscovered(int days, String track) =>
      'You came back to “$track” after $days days.';
  String insightHabitMoreListening(int pct) =>
      'You listened to $pct% more music than the previous period.';
  String insightHabitLessListening(int pct) =>
      'You listened to $pct% less music than the previous period.';
  String insightHabitNightShift(int pctDelta) =>
      'Your late-night listening jumped by +$pctDelta% compared to before.';
  String insightHabitMoreVariety(int extraArtists) =>
      'You explored $extraArtists more artists than the previous period.';
  String get insightHabitOfflineSurge =>
      'Your offline listening nearly doubled compared to the previous period.';

  // Activity chart & drill-down (§4)
  String get statsActivityTitle => 'Listening activity';
  String get statsMetricTime => 'Time';
  String get statsMetricPlays => 'Plays';
  String get statsBusiestDay => 'Busiest day';
  String get statsTotalActiveDays => 'Active days';
  String get statsDrillDownTitle => 'Period details';
  String get statsTopArtistLabel => 'Top artist';
  String get statsTopAlbumLabel => 'Top album';
  String get statsSaveAsPlaylist => 'Save as playlist';
  String get statsGroupRepeated => 'Combine repeats';
  String get statsChronologicalView => 'Chronological';
  String statsPlaylistCreatedToast(String title) => 'Created playlist “$title”';

  // Top Tracks / Artists / Albums (§5, §6, §7)
  String get statsCreateTopPlaylist => 'Create playlist';
  String statsTopN(int count) => 'Top $count';
  String get statsAllTracks => 'All tracks';
  String statsShareOfListening(int pct) => '$pct% of total listening time';
  String statsFirstListened(String date) => 'First: $date';
  String statsLastListened(String date) => 'Last: $date';
  String get statsTopSongOfArtist => 'Your top song';
  String get statsArtistStatsAction => 'View artist statistics';
  String get statsTrackStatsAction => 'View track statistics';
  String get statsCollabShareTooltip =>
      'Collaborative tracks credit each artist individually without double-counting your total listening time.';
  String get statsTopAlbumsTitle => 'Top albums';
  String get statsTopAlbumsSubtitle =>
      'Most listened albums in the selected period';
  String statsAlbumDiscoveryProgress(int played, int total) =>
      'Listened to $played of $total tracks';
  String statsAlbumTracksPlayed(int played) =>
      played == 1 ? '1 track played' : '$played tracks played';
  String get statsArtistDetailTitle => 'Artist statistics';
  String get statsTimelineOverTime => 'Listening over time';
  String get statsMostActiveHours => 'Most active hours';
  String get statsRankNew => 'NEW';

  // Habits & Heatmap (§8)
  String get statsHabitsTitle => 'Listening habits';
  String get statsViewHourly => 'Hourly';
  String get statsViewHeatmap => 'Heatmap';
  String get statsPeakHour => 'Peak hour';
  String get statsAvgPerHour => 'Avg / hour';
  String get statsBusiestWeekday => 'Busiest day of week';
  String get statsScaleLow => 'Low';
  String get statsScaleHigh => 'High';
  String get statsTodMorning => 'Morning';
  String get statsTodAfternoon => 'Afternoon';
  String get statsTodEvening => 'Evening';
  String get statsTodNight => 'Night';
  String get statsListenerMorning => 'Morning listener';
  String get statsListenerMorningDesc =>
      'You listen to music most between 06:00 and 12:00.';
  String get statsListenerAfternoon => 'Afternoon listener';
  String get statsListenerAfternoonDesc =>
      'You listen to music most between 12:00 and 17:00.';
  String get statsListenerEvening => 'Evening listener';
  String get statsListenerEveningDesc =>
      'You listen to music most between 17:00 and 22:00.';
  String get statsListenerNight => 'Night listener';
  String get statsListenerNightDesc =>
      'You listen to music most between 22:00 and 06:00.';
  String get statsListenerAllDay => 'All-day listener';
  String get statsListenerAllDayDesc =>
      'Music flows steadily throughout your entire day.';
  String get statsListenerWeekend => 'Weekend listener';
  String get statsListenerWeekendDesc =>
      'Most of your listening happens on Saturdays and Sundays.';
  String get statsListenerBalanced => 'Balanced listener';
  String get statsListenerBalancedDesc =>
      'Your listening is evenly spread across the day.';

  // Memories & Time Machine (§9)
  String get statsMemoriesTitle => 'Listening memories';
  String get statsMemoriesSubtitle =>
      'Revisit past days and songs you haven’t heard in a while';
  String get memoryOneWeekAgo => 'One week ago today';
  String get memoryOneMonthAgo => 'One month ago today';
  String get memoryThreeMonthsAgo => 'Three months ago today';
  String get memorySixMonthsAgo => 'Six months ago today';
  String get memoryOneYearAgo => 'One year ago today';
  String memoryDaySummary(String duration, String artist) =>
      'You listened for $duration that day. You mostly played $artist.';
  String get memoryReplayDay => 'Replay that day';
  String get memoryForgottenTitle => 'Forgotten tracks';
  String memoryForgottenSubtitle(int plays, int days) =>
      'Played $plays times · $days days since last listen';
  String get memoryTimeMachineTitle => 'Musical time machine';
  String get memoryTimeMachineHint =>
      'Pick any highlighted date to revisit what you listened to.';
  String get memoryNoDataForDay =>
      'No listening activity recorded on this day.';

  // Your Colors (§10)
  String get statsYourColorsTitle => 'Your colors';
  String get statsYourColorsSubtitle =>
      'Generated from the album art of the music you listened to';
  String statsMonthColorsTitle(String monthName) => 'Colors of $monthName';
  String get statsCopyHex => 'Copy HEX';
  String statsHexCopiedToast(String hex) => 'Copied $hex';
  String get statsSetAsThemeColor => 'Set as theme color';
  String statsThemeColorAppliedToast(String hex) =>
      'Applied $hex as your theme color';
  String get statsCompareMonths => 'Compare months';
  String get statsSelectedPeriodLabel => 'Selected period';

  // Recent Sessions filters & details (§11)
  String get sessionSearchHint => 'Search song, artist, or album…';
  String get sessionFilterAll => 'All';
  String get sessionFilterCompleted => 'Completed';
  String get sessionFilterSkipped => 'Skipped';
  String get sessionFilterAbandoned => 'Abandoned';
  String get sessionFilterReplaced => 'Replaced';
  String get sessionFilterInterrupted => 'Interrupted';
  String get sessionFilterError => 'Error';
  String get sessionOriginAll => 'All sources';
  String get sessionOriginOnline => 'Online';
  String get sessionOriginOffline => 'Offline';
  String get sessionOriginLocal => 'Local files';
  String get sessionDetailTitle => 'Session details';
  String get sessionDetailStart => 'Started';
  String get sessionDetailEnd => 'Ended';
  String get sessionDetailActive => 'Listened time';
  String get sessionDetailTrackDuration => 'Track length';
  String get sessionDetailCompletion => 'Completion';
  String get sessionDetailReason => 'Outcome';
  String get sessionDetailMode => 'Playback mode';
  String get sessionDetailPlaylist => 'Started from';

  // Calendar / Localized Months & Weekdays
  List<String> get monthNames => const [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  List<String> get weekdayNames => const [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  List<String> get weekdayShortNames => const [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  String formatDayMonth(DateTime d) => '${monthNames[d.month - 1]} ${d.day}';
  String formatFullDate(DateTime d) =>
      '${monthNames[d.month - 1]} ${d.day}, ${d.year}';
  String formatDateTimeShort(DateTime d) =>
      '${formatDayMonth(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  // ── Enhanced Library (§12–§18) ────────────────────────────────────────────
  String get libCatAll => 'All';
  String get libCatPlaylists => 'Playlists';
  String get libCatAlbums => 'Albums';
  String get libCatArtists => 'Artists';
  String get libCatSongs => 'Songs';
  String get libCatLiked => 'Liked';
  String get libCatDownloads => 'Downloads';
  String get libCatLocal => 'Local';

  String get libSearchHint => 'Search in your library…';
  String get libCustomizeTitle => 'Customize library categories';
  String get libCustomizeDefaultCategory => 'Default opening category';
  String get libCustomizeRememberLast => 'Remember last opened category';
  String get libCustomizeReset => 'Reset to defaults';
  String get libCustomizeHiddenHint =>
      'Reorder or hide categories you don’t use.';

  // Library All sections
  String get libSectionQuickAccess => 'Quick access';
  String get libSectionRecentlyPlayed => 'Recently played';
  String get libSectionPinned => 'Pinned';
  String get libSectionPlaylists => 'Playlists';
  String get libSectionAlbums => 'Saved albums';
  String get libSectionArtists => 'Followed artists';
  String get libSectionLiked => 'Liked songs';
  String get libSectionDownloads => 'Recent downloads';
  String get libSectionLocal => 'Local music';

  // Library Sub-filters
  String get libFilterAll => 'All';
  String get libFilterCreated => 'Created by me';
  String get libFilterSaved => 'Saved';
  String get libFilterPinned => 'Pinned';
  String get libFilterDownloaded => 'Downloaded';
  String get libFilterAlbums => 'Albums';
  String get libFilterSingles => 'Singles';
  String get libFilterEps => 'EPs';
  String get libFilterFollowed => 'Followed';
  String get libFilterLibraryArtists => 'Library artists';
  String get libFilterMostPlayed => 'Most listened';

  // Library View & Sort options (§14–§15)
  String get libViewLargeCards => 'Large cards';
  String get libViewMediumCards => 'Medium cards';
  String get libViewSmallCards => 'Small cards';
  String get libViewList => 'List';
  String get libViewCompactList => 'Compact list';
  String get libCardSizeLabel => 'Card size';

  String get libSortCustom => 'Custom order';
  String get libSortRecentAdded => 'Recently added';
  String get libSortOldestAdded => 'First added';
  String get libSortRecentPlayed => 'Recently played';
  String get libSortMostPlayed => 'Most played';
  String get libSortLongestListening => 'Longest listening time';
  String get libSortAlphaAsc => 'Alphabetical A–Z';
  String get libSortAlphaDesc => 'Alphabetical Z–A';
  String get libSortReleaseYear => 'Release year';
  String get libSortTrackCount => 'Track count';
  String get libSortTotalDuration => 'Total duration';

  // Library Songs table columns & actions (§13.5–§13.8)
  String get libColTitle => 'Title';
  String get libColArtist => 'Artist';
  String get libColAlbum => 'Album';
  String get libColDateAdded => 'Date added';
  String get libColDuration => 'Duration';
  String get libActionRemoveFromLibrary => 'Remove from library';
  String get libActionOpenInExplorer => 'Show in File Explorer';
  String get libActionFollow => 'Follow';
  String get libActionUnfollow => 'Following';
  String get libToastRemovedFromLibrary => 'Removed from library';
  String get libEmptyCategory => 'Nothing here yet.';

  // Local Music (§13.8)
  String get libLocalAddFolder => 'Add folder';
  String get libLocalRescan => 'Rescan';
  String get libLocalScanning => 'Scanning folders…';
  String get libLocalFoldersTitle => 'Music folders';
  String get libLocalNoFoldersTitle => 'No local music folders yet';
  String get libLocalNoFoldersBody =>
      'Add a folder or drag and drop MP3, FLAC, WAV, M4A, AAC, OGG, OPUS, WMA, and WEBM files or folders to listen inside Sona.';
  String get libLocalDropHint =>
      'Drag and drop audio files or folders anywhere here';
  String get libLocalDropOverlayTitle => 'Drop audio files or folders to add';
  String get libLocalDropOverlaySubtitle =>
      'Supports MP3, FLAC, WAV, M4A, AAC, OGG, OPUS, WMA, WEBM and folders';
  String get libLocalDropUnsupportedToast =>
      'Only supported audio files or folders can be dropped here.';
  String libLocalDropAddedToast(int folders, int files) {
    if (folders > 0 && files > 0) {
      return 'Added ${formatInt(folders)} folder(s) and ${formatInt(files)} audio file(s).';
    }
    if (folders > 0) {
      return folders == 1
          ? 'Added 1 music folder.'
          : 'Added ${formatInt(folders)} music folders.';
    }
    return files == 1
        ? 'Added 1 audio file.'
        : 'Added ${formatInt(files)} audio files.';
  }

  String get libLocalEnterFolderPath => 'Enter folder path';
  String get libLocalGroupSongs => 'Songs';
  String get libLocalGroupArtists => 'By artist';
  String get libLocalGroupAlbums => 'By album';
  String get libLocalRemoveSafeNote =>
      'Removing a song only hides it from Sona; the file stays safe on your computer.';

  // Locale-aware numeric formatting & Analytics detail labels (§3, §7, §10, §12)
  String get decimalSeparator => '.';
  String get thousandsSeparator => ',';

  String formatInt(int value) {
    final neg = value < 0;
    final digits = value.abs().toString();
    if (digits.length <= 3) return neg ? '-$digits' : digits;
    final buf = StringBuffer();
    if (neg) buf.write('-');
    final rem = digits.length % 3;
    if (rem > 0) {
      buf.write(digits.substring(0, rem));
      if (digits.length > rem) buf.write(thousandsSeparator);
    }
    for (var i = rem; i < digits.length; i += 3) {
      if (i > rem) buf.write(thousandsSeparator);
      buf.write(digits.substring(i, i + 3));
    }
    return buf.toString();
  }

  String formatDecimal(double value, {int fractionDigits = 1}) {
    if (!value.isFinite) return '0';
    final fixed = value.toStringAsFixed(fractionDigits);
    final parts = fixed.split('.');
    final intPart = int.tryParse(parts[0]) ?? 0;
    final sign = (intPart == 0 && fixed.startsWith('-')) ? '-' : '';
    final formattedInt = '$sign${formatInt(intPart)}';
    if (parts.length < 2 || fractionDigits <= 0) return formattedInt;
    return '$formattedInt$decimalSeparator${parts[1]}';
  }

  String showMoreAction(int remaining) => 'Show more (${formatInt(remaining)})';
  String get statsTrackStatsTitle => 'Track statistics';
  String statsLongestConsecutiveRun(int count) =>
      'Longest consecutive repeat: $count in a row';
  String get statsInsightDetailsTitle => 'Listening insight';
  String get statsPreviousPeriodLabel => 'Previous period';
  String get statsRankReturning => 'RETURNING';
  String formatDateRange(DateTime start, DateTime endInclusive) {
    if (start.year == endInclusive.year &&
        start.month == endInclusive.month &&
        start.day == endInclusive.day) {
      return formatFullDate(start);
    }
    if (start.year == endInclusive.year) {
      return '${formatDayMonth(start)} – ${formatFullDate(endInclusive)}';
    }
    return '${formatFullDate(start)} – ${formatFullDate(endInclusive)}';
  }

  String formatQuarterShort(int quarter, int year) => 'Q$quarter $year';
  String formatHalfYearShort(int half, int year) => 'H$half $year';
  String get statsSelectCalendarDayHint =>
      'Select a day on the calendar to preview what you listened to.';
  String get statsInspectFullDay => 'View full day';
  String get statsLoadErrorTitle => "Couldn't load statistics";
  String get statsLoadErrorAccountBody =>
      "We couldn't load the listening data for this account. Please try again.";
  String get statsLoadErrorPeriodBody =>
      "We couldn't load the listening data for this timeframe. Please try again.";
  String get sessionsEmptySearch => 'No sessions match your search.';
  String get sessionsEmptyFilters => 'No sessions match the selected filters.';
  String get sessionsEmptySearchAndFilters =>
      'No sessions match your search and selected filters.';
  String get sessionsClearSearch => 'Clear search';
  String get sessionsClearFilters => 'Clear filters';
  String get sessionsClearAllFilters => 'Clear all filters';
  String get sessionsLoadError =>
      "Couldn't load listening sessions. Please try again.";
  String get statsSearchTracksHint => 'Search tracks, artists, or albums...';
  String get statsSearchArtistsHint => 'Search artists...';
  String get statsSearchAlbumsHint => 'Search albums or artists...';
  String get statsNoSearchMatches => 'No matching results.';
}
