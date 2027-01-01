part of 'app_strings.dart';

final class _DeStrings extends AppStrings {
  const _DeStrings() : super._();

  @override
  String get code => 'de';

  @override
  String get accountTip => 'Füge hier dein YouTube-Music-Konto hinzu.';
  @override
  String get settingsTip =>
      'Aktiviere hier den Leistungsmodus, um weniger Ressourcen zu verbrauchen.';
  @override
  String get lyricsPreview => 'Liedtext-Vorschau';
  @override
  String get aboutArtist => 'Über den Künstler';
  @override
  String get following => 'Abonniert';
  @override
  String get yourLibrary => 'Deine Mediathek';
  @override
  String get customOrder => 'Eigene Reihenfolge';
  @override
  String get recentOrder => 'Zuletzt gehört';
  @override
  String get alphabetical => 'Alphabetisch';
  @override
  String get creatorOrder => 'Ersteller';

  @override
  String streamError(String? detail) {
    final text = detail ?? '';
    if (RegExp(
      r'tls handshake|handshakeexception|tlsexception|decode_error|mbedtls',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'TLS-Handshake fehlgeschlagen. Prüfe DPI-Tools (GoodbyeDPI/Zapret), VPN/Proxy oder die HTTPS-Prüfung des Antivirus.';
    }
    if (RegExp(
      r'audio output did not respond|wasapi|audio device',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'Audioausgabe reagiert nicht. Wähle dein Ausgabegerät in den Einstellungen und versuche es erneut.';
    }
    if (RegExp(
      r'auth_required|login_required|sign in|unauthorized|authenticat',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'YouTube Music konnte deine Sitzung nicht bestätigen. Verbinde dein Konto erneut.';
    }
    return 'Audio nicht verfügbar. Prüfe deine Verbindung und versuche es erneut.';
  }

  @override
  String get writeFailure =>
      'Änderung nicht bestätigt. Prüfe Konto und Bearbeitungsrechte.';
  @override
  String get writeSuccess => 'Playlist aktualisiert';

  // Navigation
  @override
  String get navHome => 'Startseite';
  @override
  String get navExplore => 'Entdecken';
  @override
  String get navLibrary => 'Mediathek';
  @override
  String get navDownloads => 'Downloads';
  @override
  String get navAnalytics => 'Statistiken';
  @override
  String get navSettings => 'Einstellungen';

  @override
  String get toggleSidebarTooltip => 'Seitenleiste ein-/ausblenden';
  @override
  String get newPlaylist => 'Neue Playlist';
  @override
  String get autoPlaylistSubtitle => 'Auto-Playlist';
  @override
  String get likedMusicTitle => 'Musik, die ich mag';
  @override
  String get playlistTitleHint => 'Playlist-Titel';
  @override
  String get playlistDescHint => 'Beschreibung (optional)';
  @override
  String get privacyLabel => 'Sichtbarkeit';
  @override
  String get privacyPrivate => 'Privat';
  @override
  String get privacyUnlisted => 'Nicht gelistet';
  @override
  String get privacyPublic => 'Öffentlich';
  @override
  String get createAction => 'Erstellen';
  @override
  String get playlistCreated => 'Playlist erstellt.';
  @override
  String get playlistAuthRequired =>
      'Melde dich mit deinem Google-Konto an, um deine YouTube-Music-Mediathek zu sehen und Playlists zu erstellen.';
  @override
  String get sidebarPlaylistsSignInHint => 'Anmelden, um Playlists zu laden';
  @override
  String get exploreSubtitle => 'Neuerscheinungen, Charts und Empfehlungen.';
  @override
  String get librarySubtitle =>
      'Gespeicherte Playlists, gemochte Titel und deine Mediathek.';
  @override
  String get libraryNoMatchingPlaylists => 'Keine passenden Playlists.';
  @override
  String get libraryNoPlaylistsYet =>
      'Deine Mediathek hat noch keine Playlists.';
  @override
  String get playAll => 'Alle abspielen';
  @override
  String get shufflePlay => 'Zufall';
  @override
  String get playlistEmpty => 'Diese Playlist enthält noch keine Titel.';

  // Track & Card Actions
  @override
  String get actionLike => 'Mag ich';
  @override
  String get actionUnlike => '„Mag ich“ entfernen';
  @override
  String get actionDislike => 'Mag ich nicht';
  @override
  String get actionUndislike => '„Mag ich nicht“ entfernen';
  @override
  String get actionMore => 'Weitere Aktionen';
  @override
  String get actionStartMix => 'Mix starten';
  @override
  String get actionPlayNext => 'Als Nächstes abspielen';
  @override
  String get actionAddToQueue => 'In die Warteschlange';
  @override
  String get actionDownload => 'Herunterladen';
  @override
  String get actionSaveToPlaylist => 'In Playlist speichern';
  @override
  String get actionRemoveFromQueue => 'Aus Warteschlange entfernen';
  @override
  String get actionGoToArtist => 'Zum Künstler';
  @override
  String get actionPinListenAgain => 'An „Nochmal anhören“ anheften';
  @override
  String get actionUnpinListenAgain => 'Von „Nochmal anhören“ lösen';
  @override
  String get actionDismissQueue => 'Warteschlange leeren';
  @override
  String get actionCopyLink => 'Link kopieren';
  @override
  String get actionPlayNow => 'Jetzt abspielen';
  @override
  String get toastAddedNext => 'Wird als Nächstes gespielt.';
  @override
  String get toastAddedQueue => 'Zur Warteschlange hinzugefügt.';
  @override
  String get toastRemovedFromQueue => 'Aus Warteschlange entfernt.';
  @override
  String get toastPinnedListenAgain => 'An „Nochmal anhören“ angeheftet.';
  @override
  String get toastUnpinnedListenAgain => 'Anheftung entfernt.';
  @override
  String get toastQueueDismissed => 'Warteschlange geleert.';
  @override
  String get toastArtistUnavailable =>
      'Für diesen Titel ist keine Künstlerseite verfügbar.';
  @override
  String get toastLinkCopied => 'Link in die Zwischenablage kopiert.';
  @override
  String toastAddedToPlaylist(String name) => 'In „$name“ gespeichert.';
  @override
  String get noEditablePlaylists => 'Keine eigenen Playlists verfügbar.';

  // Repeat & Shuffle
  @override
  String get tooltipRepeatOff => 'Wiederholen aus';
  @override
  String get tooltipRepeatAll => 'Alle wiederholen';
  @override
  String get tooltipRepeatOne => 'Einen Titel wiederholen';
  @override
  String get tooltipShuffle => 'Zufallswiedergabe';

  // Sidebar footer & top bar
  @override
  String get offlineReadyTitle => 'Offline bereit';
  @override
  String offlineSongsSuffix(int count) => '• $count Titel';
  @override
  String syncStatusLine(bool authenticated, String phase, int pending) {
    if (!authenticated) {
      return 'Lokales Gerät • Sync nicht eingerichtet';
    }
    final label = switch (phase) {
      'ok' => 'Synchronisiert',
      'syncing' => 'Synchronisiere…',
      'error' => 'Sync-Fehler',
      _ => 'Bereit',
    };
    return '$label • $pending ausstehend';
  }

  @override
  String get searchBarHint => 'Titel, Künstler suchen oder Link einfügen...';
  @override
  String get searchBarHintCompact => 'Suchen oder Link einfügen...';
  @override
  String get accountConnected => 'Konto verknüpft';
  @override
  String get accountAnonymous => 'Anonym';
  @override
  String get navBack => 'Zurück';
  @override
  String get navForward => 'Vorwärts';
  @override
  String get refresh => 'Aktualisieren';
  @override
  String get loading => 'Lädt...';
  @override
  String get retry => 'Wiederholen';
  @override
  String get clear => 'Leeren';
  @override
  String get cancel => 'Abbrechen';
  @override
  String get close => 'Schließen';

  @override
  String greetingForHour(int hour, {String? displayName}) {
    final String base;
    if (hour < 5) {
      base = 'Späte Hörsession';
    } else if (hour < 12) {
      base = 'Guten Morgen';
    } else if (hour < 18) {
      base = 'Guten Tag';
    } else {
      base = 'Guten Abend';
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
  @override
  String get quickAccess => 'Schnellzugriff';
  @override
  String get loadMore => 'Mehr laden';
  @override
  String get loadingMore => 'Lade mehr...';
  @override
  String get signInWithCookies => 'Mit Cookies anmelden';
  @override
  String get signInWithGoogle => 'Mit Google anmelden';
  @override
  String get googleSignInWindowTitle => 'Sona — Mit Google anmelden';
  @override
  String get waitingForGoogleSignIn => 'Warte auf Google-Anmeldung…';
  @override
  String get googleSignInFailed => 'Google-Anmeldung fehlgeschlagen.';
  @override
  String get googleSignInUnavailable =>
      'Das Google-Anmeldefenster ist auf dieser Plattform nicht verfügbar.';
  @override
  String get signInWithCookiesFallback => 'Mit Cookies anmelden';
  @override
  String get accountSignedIn => 'Mit Google angemeldet.';
  @override
  String get homeLoadErrorTitle => 'Startseite konnte nicht geladen werden';
  @override
  String get homeEmptyTitle => 'Dein Feed ist leer';
  @override
  String homeEmptyMessage(bool signedIn) {
    return signedIn
        ? 'Aktualisiere für neue Empfehlungen oder füge oben einen YouTube-Link ein.'
        : 'Melde dich mit Google für persönliche Empfehlungen an oder füge oben einen Link zum Abspielen ein.';
  }

  @override
  String filterNoMatches(String query) => 'Keine Titel passend zu „$query“.';
  @override
  String get itemAlbum => 'Album';
  @override
  String get itemArtist => 'Künstler';
  @override
  String get itemPlaylist => 'Playlist';
  @override
  String get itemTrack => 'Titel';
  @override
  String get itemVideo => 'Video';
  @override
  String get scrollLeftTooltip => 'Nach links scrollen';
  @override
  String get scrollRightTooltip => 'Nach rechts scrollen';

  // Queue Drawer
  @override
  String get queueDrawerTitle => 'Warteschlange';
  @override
  String get nowPlayingSection => 'AKTUELL';
  @override
  String get upNextSection => 'NÄCHSTE';
  @override
  String get queueEmpty => 'Warteschlange ist leer.';
  @override
  String get queueEmptyHint =>
      'Starte einen Titel auf der Startseite oder füge oben einen YouTube-Link ein.';
  @override
  String get loadMoreRadio => 'Mehr Radio laden';
  @override
  String get removeFromQueue => 'Aus Warteschlange entfernen';
  @override
  String get badgeOffline => 'Offline';
  @override
  String get badgeStream => 'Stream';

  // Bottom Player Bar
  @override
  String get nothingPlaying => 'Keine Wiedergabe';
  @override
  String get playerIdleHint =>
      'Wähle einen Titel oder drücke Leertaste zum Abspielen';
  @override
  String get tooltipPrevious => 'Zurück (Strg+Links)';
  @override
  String get tooltipNext => 'Weiter (Strg+Rechts)';
  @override
  String get tooltipPlayPause => 'Wiedergabe / Pause (Leertaste)';
  @override
  String get tooltipLyrics => 'Live-Liedtext';
  @override
  String get tooltipQueue => 'Warteschlange ein-/ausblenden';
  @override
  String get tooltipMute => 'Stummschalten (M)';
  @override
  String get tooltipExpand => 'Vollbild (Esc zum Schließen)';
  @override
  String get tooltipDownload => 'Offline herunterladen';
  @override
  String get tooltipDownloaded => 'Heruntergeladen';

  // Fullscreen Now Playing & Lyrics
  @override
  String get liveLyricsTitle => 'Live-Liedtext';
  @override
  String get syncLabel => 'Sync';
  @override
  String get lyricsTab => 'Liedtext';
  @override
  String get playerTab => 'Player';
  @override
  String get lyricsStartTrackHint =>
      'Spiele einen Titel ab, um synchronisierte Liedtexte zu sehen.';
  @override
  String get lyricsNotFound => 'Kein Liedtext für diesen Titel gefunden.';
  @override
  String get lyricsInstrumental => 'Instrumentaltitel';
  @override
  String get lyricsBackToCurrentLine => 'Zur aktuellen Zeile';
  @override
  String get lyricsTranslateModeOriginal => 'Original';
  @override
  String get lyricsTranslateModeBoth => 'Beide';
  @override
  String get lyricsTranslateModeTranslated => 'Übersetzt';
  @override
  String get lyricsTranslateTooltip => 'Liedtext übersetzen';
  @override
  String get lyricsTranslating => 'Übersetzen…';
  @override
  String get lyricsTranslationUnavailable => 'Übersetzung nicht verfügbar';

  // Downloads Screen
  @override
  String get cancelDownload => 'Abbrechen';
  @override
  String downloadProgress(int count, int total) =>
      '$count / $total heruntergeladen';
  @override
  String downloadSkipped(int count) => '$count bereits gespeichert';
  @override
  String downloadFailedCount(int count) => '$count fehlgeschlagen';
  @override
  String get downloadAll => 'Alle laden';
  @override
  String get downloadPageError =>
      'Die Liste konnte nicht vollständig geladen werden. Erneut versuchen.';
  @override
  String get downloadQueued => 'Zu Downloads hinzugefügt.';
  @override
  String get downloadsSubtitle =>
      'Alles, was du offline hören kannst, findest du hier.';
  @override
  String get playAllOffline => 'Offline abspielen';
  @override
  String get clearAllDownloads => 'Alle löschen';
  @override
  String get clearAllConfirmTitle => 'Alle Offline-Downloads löschen?';
  @override
  String get clearAllConfirmBody =>
      'Alle heruntergeladenen Audiodateien und lokalen Einträge werden gelöscht.';
  @override
  String get downloadsTotalSize => 'Gesamtgröße';
  @override
  String get quickDownloadTitle => 'Schnell-Download';
  @override
  String get quickDownloadSubtitle =>
      'Direkt per Video-ID oder YouTube-Link herunterladen';
  @override
  String get videoIdInputHint =>
      'Video-ID oder YouTube-Link (z. B. RAut3N1uZul)';
  @override
  String get downloadAction => 'Laden';
  @override
  String get activeDownloads => 'Aktive Downloads';
  @override
  String get pauseAll => 'Alle pausieren';
  @override
  String get resumeAll => 'Alle fortsetzen';
  @override
  String get downloadingLabel => 'Lädt herunter…';
  @override
  String get pausedLabel => 'Pausiert';
  @override
  String get failedLabel => 'Fehlgeschlagen';
  @override
  String failedWithReason(String reason) => 'Fehlgeschlagen — $reason';
  @override
  String get offlineLibrary => 'Offline-Mediathek';
  @override
  String get colSong => 'Titel';
  @override
  String get colQuality => 'Qualität';
  @override
  String get colSize => 'Größe';
  @override
  String get colAction => 'Aktion';
  @override
  String get playOffline => 'Offline spielen';
  @override
  String get pause => 'Pause';
  @override
  String get resume => 'Weiter';
  @override
  String get delete => 'Löschen';
  @override
  String get downloadsEmptyTitle => 'Noch keine Offline-Titel';
  @override
  String get downloadsEmptyBody =>
      'Lade beliebige Titel von der Startseite oder der Player-Leiste herunter.';
  @override
  String trackCountLabel(int count) => '$count Titel';

  // Analytics Screen
  @override
  String get analyticsTitle => 'Hörstatistiken';
  @override
  String get analyticsSubtitle => 'Deine Gewohnheiten, Favoriten und Hörzeit.';
  @override
  String get range7d => '7 Tage';
  @override
  String get range30d => '30 Tage';
  @override
  String get rangeAll => 'Gesamt';
  @override
  String get kpiTotalTime => 'Gesamtzeit';
  @override
  String get kpiSessions => 'Sitzungen';
  @override
  String get kpiStreak => 'Serie';
  @override
  String get kpiCompletion => 'Abschlussrate';
  @override
  String streakValue(int days) => days == 1 ? '1 Tag' : '$days Tage';
  @override
  String kpiUniqueTracks(int n) => '$n versch. Titel';
  @override
  String kpiUniqueArtists(int n) => '$n Künstler';
  @override
  String get kpiConsecutiveDays => 'Tage in Folge';
  @override
  String kpiSkippedOffline(int skips, int offline) =>
      '$offline offline · $skips übersprungen';
  @override
  String get dailyListeningChart => 'Tägliches Hören';
  @override
  String get listeningByAccountTitle => 'Hörzeit nach Konto';
  @override
  String listeningByAccountSubtitle(int count) =>
      count == 1 ? '1 gespeichertes Konto' : '$count gespeicherte Konten';
  @override
  String get accountActiveBadge => 'Aktiv';
  @override
  String get unknownOrRemovedAccounts => 'Unbekannte oder entfernte Konten';
  @override
  String get sortByTime => 'Zeit';
  @override
  String get sortByPlays => 'Wiederg.';
  @override
  String peakLabel(String formatted) => 'Spitze $formatted';
  @override
  String get minutesAxisLabel => 'Minuten';
  @override
  String get dailyListeningEmpty =>
      'In diesem Zeitraum wurden keine Hördaten erfasst.';
  @override
  String get topTracks => 'Top-Titel';
  @override
  String get topArtists => 'Top-Künstler';
  @override
  String get recentSessions => 'Letzte Sitzungen';
  @override
  String get recentSessionsPreviousPage => 'Vorherige Seite';
  @override
  String get recentSessionsNextPage => 'Nächste Seite';
  @override
  String get clearAllDataTitle => 'Alle Daten löschen';
  @override
  String get clearAllDataSubtitle =>
      'Löscht dauerhaft den gesamten Hörverlauf und alle Statistiken auf diesem Gerät.';
  @override
  String get clearAllDataButton => 'Alle Daten löschen';
  @override
  String get clearAllDataDialogTitle => 'Bist du sicher?';
  @override
  String get clearAllDataDialogMessage =>
      'Möchtest du wirklich den gesamten Hörverlauf und alle Statistiken löschen? Dies kann nicht rückgängig gemacht werden.';
  @override
  String get clearAllDataConfirm => 'Alles löschen';
  @override
  String get clearAllDataSuccessToast =>
      'Hörverlauf und Statistiken wurden gelöscht.';
  @override
  String get noTracksPlayed => 'Noch keine Titel abgespielt.';
  @override
  String get noArtistsRecorded => 'Noch keine Künstler erfasst.';
  @override
  String get noSessionsYet => 'Keine Sitzungen in diesem Zeitraum.';
  @override
  String playsCount(int count) =>
      count == 1 ? '1 Wiedergabe' : '$count Wiedergaben';
  @override
  String minutesUnit(int mins) => '$mins Min.';

  @override
  String outcomeLabel(String outcome) {
    return switch (outcome.trim().toLowerCase()) {
      'open' => 'Läuft',
      'completed' => 'Abgeschlossen',
      'skipped' => 'Übersprungen',
      'replaced' => 'Ersetzt',
      'interrupted' => 'Unterbrochen',
      'error' => 'Fehler',
      _ => outcome.toUpperCase(),
    };
  }

  // Settings Screen
  @override
  String get settingsSubtitle =>
      'Audio, Sprache und geräteübergreifende Synchronisierung.';
  @override
  String get eqSectionTitle => '10-Band-Equalizer';
  @override
  String get enabledLabel => 'Aktiv';
  @override
  String get eqPresetCustom => 'Benutzerdef.';
  @override
  String get eqResetFlat => 'Zurücksetzen';

  @override
  String eqPresetLabel(String englishName) => switch (englishName) {
    'Flat' => 'Linear',
    'Bass Boost' => 'Bass-Boost',
    'Vocal' => 'Gesang',
    'Acoustic' => 'Akustik',
    'Electronic' => 'Elektronisch',
    'Late Night' => 'Nachtmodus',
    _ => englishName,
  };

  @override
  String get generalSectionTitle => 'Allgemein';
  @override
  String get languageTitle => 'Sprache';
  @override
  String get languageLabel => 'Anzeigesprache';
  @override
  String get loudnessTitle => 'Lautstärke-Normalisierung';
  @override
  String loudnessSubtitle(double trimDb) {
    final sign = trimDb >= 0 ? '+' : '';
    return 'Gleicht die Lautstärke zwischen Titeln an ($sign${trimDb.toStringAsFixed(1)} dB)';
  }

  @override
  String get ytAccountTitle => 'YouTube-Music-Konto';
  @override
  String get youtubeListeningHistory => 'YouTube-Music-Hörverlauf';
  @override
  String get switchAccount => 'Konto wechseln';
  @override
  String get addAccount => 'Konto hinzufügen';
  @override
  String get activeAccount => 'Aktiv';
  @override
  String get removeAccount => 'Konto abmelden';
  @override
  String get switchingAccount => 'Konto wird gewechselt…';
  @override
  String get accountChangeFailed => 'Konto konnte nicht aktualisiert werden.';
  @override
  String savedAccountName(int number) => 'YouTube-Music-Konto $number';

  @override
  String get importCookies => 'Cookies importieren';
  @override
  String get signOut => 'Abmelden';
  @override
  String get cookieDialogTitle => 'YouTube-Music-Cookies importieren';
  @override
  String get cookieDialogHint =>
      'Füge den Cookie-Header von music.youtube.com ein (muss SAPISID oder __Secure-3PAPISID enthalten). Wird nur im sicheren System-Speicher abgelegt.';
  @override
  String get saveCookies => 'Cookies speichern';
  @override
  String get cookiesSaved => 'Cookies sicher gespeichert.';
  @override
  String get cookiesFailed => 'Cookie-Import fehlgeschlagen.';
  @override
  String recreateEngineLabel(int instanceId) =>
      'Engine neu starten (mpv #$instanceId)';
  @override
  String get copyDiagnosticsLabel => 'Diagnoseprotokolle kopieren';
  @override
  String get diagnosticsCopiedToast =>
      'Diagnoseprotokolle kopiert (keine Cookies, Tokens oder Kontodaten enthalten).';

  @override
  String get audioOutputTitle => 'Audio-Ausgabegerät';
  @override
  String get audioOutputEmpty => 'Warte auf Audiogeräte...';
  @override
  String get audioDeviceSystemDefault => 'Systemstandard';

  @override
  String get syncSectionTitle => 'PocketBase-Synchronisierung';
  @override
  String get syncSectionSubtitle =>
      'Hörverlauf und Einstellungen bleiben geräteübergreifend synchron.';
  @override
  String get syncConnected => 'Verbunden';
  @override
  String get syncLocalOnly => 'Lokal';
  @override
  String get serverUrlLabel => 'Server-URL';
  @override
  String get saveUrl => 'Speichern';
  @override
  String get saveUrlOk => 'Server-URL gespeichert.';
  @override
  String get testConnection => 'Testen';
  @override
  String get testConnectionOk => 'Verbindung OK.';
  @override
  String get emailLabel => 'E-Mail';
  @override
  String get passwordLabel => 'Passwort';
  @override
  String get signIn => 'Anmelden';
  @override
  String get signInOk => 'Angemeldet.';
  @override
  String get autoSyncTitle => 'Auto-Sync';
  @override
  String get syncNow => 'Jetzt synchronisieren';
  @override
  String get syncNowOk => 'Synchronisierung abgeschlossen.';
  @override
  String get syncing => 'Synchronisiere…';
  @override
  String get thisDeviceLabel => 'Dieses Gerät';
  @override
  String pendingEventsLabel(int count) => 'Ausstehende Ereignisse: $count';
  @override
  String get watchtimeGateTitle => 'Wiedergabezeit-Berichte (Dev)';
  @override
  String get debugModeHint =>
      'Mit --dart-define=UI=debug starten für die Diagnoseansicht.';

  @override
  String linkResolving(String kind) => 'Link wird aufgelöst ($kind)...';
  @override
  String linkPlaying(String id) => 'Wiedergabe: $id';
  @override
  String get unknownArtist => 'Unbekannter Künstler';

  @override
  Map<String, String> get _exactShelfTitles => const {
    'quick picks': 'Schnellauswahl',
    'speed dial': 'Schnellwahl',
    'listen again': 'Nochmal anhören',
    'song mixes': 'Titel-Mixes',
    'mixed for you': 'Für dich gemixt',
    'daily mixes': 'Tägliche Mixes',
    'mood mixes': 'Stimmungs-Mixes',
    'energy mixes': 'Energie-Mixes',
    'chill mixes': 'Chill-Mixes',
    'relax mixes': 'Entspannungs-Mixes',
    'workout mixes': 'Workout-Mixes',
    'focus mixes': 'Fokus-Mixes',
    'commute mixes': 'Unterwegs-Mixes',
    'party mixes': 'Party-Mixes',
    'sleep mixes': 'Schlaf-Mixes',
    'romance mixes': 'Romantik-Mixes',
    'start radio from a song': 'Radio mit einem Titel starten',
    'forgotten favorites': 'Vergessene Favoriten',
    'long listens': 'Langes Hören',
    'from your library': 'Aus deiner Mediathek',
    'from the community': 'Aus der Community',
    'trending': 'Im Trend',
    'trending songs': 'Beliebte Titel',
    'trending songs for you': 'Trends für dich',
    'trending music videos': 'Beliebte Musikvideos',
    'trending shorts': 'Beliebte Shorts',
    'recommended music videos': 'Empfohlene Musikvideos',
    'recommended albums': 'Empfohlene Alben',
    'recommended radios': 'Empfohlene Radiosender',
    'recommended artists': 'Empfohlene Künstler',
    'recommended playlists': 'Empfohlene Playlists',
    'recommended for you': 'Für dich empfohlen',
    'music videos for you': 'Musikvideos für dich',
    'albums for you': 'Alben für dich',
    'playlists for you': 'Playlists für dich',
    'episodes for you': 'Folgen für dich',
    'shows for you': 'Sendungen für dich',
    'podcasts for you': 'Podcasts für dich',
    'picked for you': 'Für dich ausgewählt',
    'your favorites': 'Deine Favoriten',
    'all-time favorites': 'Allzeit-Favoriten',
    'new releases': 'Neuerscheinungen',
    'new albums & singles': 'Neue Alben & Singles',
    'new albums and singles': 'Neue Alben & Singles',
    'new music videos': 'Neue Musikvideos',
    'fresh finds': 'Neue Entdeckungen',
    'new & notable': 'Neu & bemerkenswert',
    'charts': 'Charts',
    'top charts': 'Top-Charts',
    'top songs': 'Top-Titel',
    'top music videos': 'Top-Musikvideos',
    'top episodes': 'Top-Folgen',
    'top artists': 'Top-Künstler',
    'global top songs': 'Weltweite Top-Titel',
    'daily top music videos': 'Tägliche Top-Musikvideos',
    'weekly top songs': 'Wöchentliche Top-Titel',
    "today's biggest hits": 'Die größten Hits heute',
    'moods & genres': 'Stimmungen & Genres',
    'moods and genres': 'Stimmungen & Genres',
    'covers and remixes': 'Cover & Remixe',
    'covers & remixes': 'Cover & Remixe',
    'live performances': 'Live-Auftritte',
    'live concerts': 'Live-Konzerte',
    'official videos': 'Offizielle Videos',
    'fans might also like': 'Fans gefällt auch',
    'similar artists': 'Ähnliche Künstler',
    'related artists': 'Verwandte Künstler',
    'you might also like': 'Das könnte dir auch gefallen',
    'artists to watch': 'Vielversprechende Künstler',
    'more from this artist': 'Mehr von diesem Künstler',
    'featured on': 'Zu hören auf',
    'community playlists': 'Community-Playlists',
    'featured playlists': 'Empfohlene Playlists',
    'songs': 'Titel',
    'videos': 'Videos',
    'albums': 'Alben',
    'albums & singles': 'Alben & Singles',
    'singles': 'Singles',
    'singles & eps': 'Singles & EPs',
    'artists': 'Künstler',
    'playlists': 'Playlists',
    'episodes': 'Folgen',
    'podcasts': 'Podcasts',
    'profiles': 'Profile',
    'other versions': 'Andere Versionen',
    'other performances': 'Andere Auftritte',
    'throwbacks': 'Rückblick',
    'classics': 'Klassiker',
    'energize': 'Energie',
    'feel good': 'Gute Laune',
    'workout': 'Workout',
    'focus': 'Fokus',
    'relax': 'Entspannen',
    'chill': 'Chill',
    'commute': 'Unterwegs',
    'party': 'Party',
    'romance': 'Romantik',
    'sleep': 'Schlaf',
    'sad': 'Traurig',
    'keep listening': 'Weiterhören',
    'your mixes': 'Deine Mixes',
    'mixes for you': 'Mixes für dich',
    'replay': 'Nochmal hören',
    'on repeat': 'In Dauerschleife',
    'your top songs': 'Deine Top-Titel',
    'your favorite artists': 'Deine Lieblingskünstler',
    'favorites': 'Favoriten',
    'recently played': 'Zuletzt gehört',
    'recently added': 'Zuletzt hinzugefügt',
    'discover': 'Entdecken',
    'music videos': 'Musikvideos',
    'songs for you': 'Titel für dich',
    'artists for you': 'Künstler für dich',
    'videos for you': 'Videos für dich',
    'radios for you': 'Radios für dich',
    'quick picks for you': 'Schnellauswahl für dich',
    'new releases for you': 'Neuerscheinungen für dich',
    'popular songs': 'Beliebte Titel',
    'popular albums': 'Beliebte Alben',
    'popular releases': 'Beliebte Veröffentlichungen',
    'popular playlists': 'Beliebte Playlists',
    'popular artists': 'Beliebte Künstler',
    'popular music videos': 'Beliebte Musikvideos',
    'latest releases': 'Aktuelle Veröffentlichungen',
    'new singles': 'Neue Singles',
    'new albums': 'Neue Alben',
    'new playlists': 'Neue Playlists',
    'top albums': 'Top-Alben',
    'top playlists': 'Top-Playlists',
    'top tracks': 'Top-Titel',
    'top videos': 'Top-Videos',
    'viral songs': 'Virale Titel',
    'viral hits': 'Virale Hits',
    'rising artists': 'Aufstrebende Künstler',
    'discography': 'Diskografie',
    'compilations': 'Kompilationen',
    'appears on': 'Zu hören auf',
    'based on your listening': 'Basierend auf deinem Hörverlauf',
    'music to get you started': 'Musik für den Einstieg',
    'listen to this': 'Hör dir das an',
    'hits': 'Hits',
    'chill out': 'Entspannen',
    'feel-good music': 'Gute-Laune-Musik',
    'late night vibes': 'Spätabends-Vibes',
    'soothing tunes': 'Beruhigende Klänge',
  };

  @override
  Map<String, String> get _exactMixItemTitles => const {
    'my supermix': 'Mein Supermix',
    'discover mix': 'Entdecker-Mix',
    'new release mix': 'Neuerscheinungen-Mix',
    'replay mix': 'Wiederholungs-Mix',
    'archive mix': 'Archiv-Mix',
    'liked music': 'Musik, die ich mag',
    'episodes for later': 'Folgen für später',
  };

  @override
  String get itemSingle => 'Single';
  @override
  String get itemPodcast => 'Podcast';
  @override
  String get itemEpisode => 'Folge';

  @override
  String _formatSimilarTo(String target) => 'Ähnlich wie $target';
  @override
  String _formatBecauseListened(String target) => 'Weil du $target gehört hast';
  @override
  String _formatMoreFrom(String target) => 'Mehr von $target';
  @override
  String _formatMoreLike(String target) => 'Mehr wie $target';
  @override
  String _formatStartRadioFrom(String target) => 'Radio starten mit $target';
  @override
  String _formatTrendingIn(String place) => 'Im Trend in $place';
  @override
  String _formatTopSongsIn(String place) => 'Top-Titel in $place';
  @override
  String _formatGenreMixes(String genre) => '$genre-Mixes';
  @override
  String _formatInspiredBy(String target) => 'Inspiriert von $target';
  @override
  String _formatPlaylistsFeaturing(String target) => 'Playlists mit $target';
  @override
  String _formatMyMix(String number) => 'Mein Mix $number';
  @override
  String _formatSubtitleSongs(String count, int? numericCount) =>
      '$count Titel';
  @override
  String _formatSubtitleVideos(String count, int? numericCount) =>
      numericCount == 1 ? '$count Video' : '$count Videos';
  @override
  String _formatSubtitleEpisodes(String count, int? numericCount) =>
      numericCount == 1 ? '$count Folge' : '$count Folgen';
  @override
  String _formatSubtitlePlays(String count) => '$count Wiedergaben';
  @override
  String _formatSubtitleViews(String count) => '$count Aufrufe';
  @override
  String _formatSubtitleSubscribers(String count) => '$count Abonnenten';
  @override
  String _formatSubtitleMonthlyAudience(String count) =>
      '$count monatliche Hörer';

  @override
  String localizeMoodChip(String rawLabel) {
    final trimmed = rawLabel.trim();
    return switch (trimmed.toLowerCase()) {
      'all' => 'Alle',
      'deep cuts' => 'Geheimtipps',
      'popular' => 'Beliebt',
      'familiar' => 'Bekannt',
      'familiar songs' => 'Bekannte Titel',
      'discover' => 'Entdecken',
      'romance' => 'Romantik',
      'energize' => 'Energie',
      'workout' => 'Workout',
      'relax' => 'Entspannen',
      'focus' => 'Fokus',
      'party' => 'Party',
      'commute' => 'Unterwegs',
      'sad' => 'Traurig',
      'feel good' => 'Gute Laune',
      'sleep' => 'Schlaf',
      _ => trimmed,
    };
  }

  // Player Page & Autoplay
  @override
  String get playerTabUpNext => 'NÄCHSTE';
  @override
  String get playerTabLyrics => 'LIEDTEXT';
  @override
  String get playerTabRelated => 'ÄHNLICHE';
  @override
  String get playingFromLabel => 'Wiedergabe aus:';
  @override
  String get queueTrackAdded => 'Hinzugefügt';
  @override
  String get saveQueueButton => 'Speichern';
  @override
  String get autoplayTitle => 'Autoplay';
  @override
  String get autoplaySubtitle =>
      'Ähnliche Titel am Ende der Warteschlange hinzufügen.';
  @override
  String get autoplayOnBanner => 'Autoplay ist aktiv';
  @override
  String get autoplayOffHint =>
      'Autoplay ist aus — es werden nur Titel in der Warteschlange gespielt.';
  @override
  String get toastAddedQueueAutoplayOff =>
      'Zur Warteschlange hinzugefügt • Autoplay deaktiviert';
  @override
  String get relatedLoading => 'Ähnliche Inhalte werden geladen...';
  @override
  String get relatedEmpty =>
      'Keine ähnlichen Inhalte für diesen Titel gefunden.';
  @override
  String get chipAllFallback => 'Alle';
  @override
  String get playlistLabel => 'Playlist';
  @override
  String get albumLabel => 'Album';
  @override
  String get artistLabel => 'Künstler';

  // Profile Settings
  @override
  String get profileSectionTitle => 'Profil';
  @override
  String profileSectionSubtitle(String service) =>
      'Nutze deinen $service-Namen und dein Foto oder richte ein eigenes Profil ein.';
  @override
  String get profileSourceCustom => 'Eigenes Profil';
  @override
  String profileSource(String service) => '$service-Konto';
  @override
  String get profileDisplayNameLabel => 'Anzeigename';
  @override
  String profileDisplayNameHint(String service) =>
      'Leer lassen für deinen $service-Namen';
  @override
  String get profileAvatarUrlLabel => 'Bildpfad oder URL';
  @override
  String get profileAvatarUrlHint =>
      'Lokales Bild auswählen oder https://...-URL einfügen';
  @override
  String get profileChoosePhoto => 'Foto wählen';
  @override
  String get profileSave => 'Profil speichern';
  @override
  String profileReset(String service) => 'Auf $service-Profil zurücksetzen';
  @override
  String get profileSavedToast => 'Profileinstellungen gespeichert.';
  @override
  String profileResetToast(String service) =>
      'Dein $service-Profil wird wieder verwendet.';
  @override
  String get profilePhotoUpdatedToast => 'Profilfoto aktualisiert.';
  @override
  String get profilePickerUnavailable =>
      'Dateiauswahl auf dieser Plattform nicht verfügbar; füge stattdessen eine Bild-URL ein.';

  // Watch-History Reporting
  @override
  String get reportYtHistoryTitle => 'An YouTube-Verlauf melden';
  @override
  String get reportYtHistorySubtitle =>
      'Übermittelt gespielte Titel an deinen YouTube-Music-Verlauf, damit sich Empfehlungen anpassen.';

  // Media mode & layout
  @override
  String get toastDislikedUpdated =>
      'Mag ich nicht · Empfehlungen aktualisiert';
  @override
  String get mediaModeSong => 'Titel';
  @override
  String get mediaModeVideo => 'Video';
  @override
  String get mediaVideoUnavailable =>
      'Für diesen Titel ist kein Videostream verfügbar';
  @override
  String get videoLoadFailed => 'Video nicht verfügbar';
  @override
  String get heatwaveTitle => 'Live-GPU-Hintergrundeffekte';
  @override
  String get playerBarLayoutTitle => 'Player-Leisten-Layout';
  @override
  String get playerBarLayoutSubtitle =>
      'Wähle die Anordnung von Steuerung und Titelinfos.';
  @override
  String get sidebarPlaylistLayoutTitle => 'Seitenleisten-Layout';
  @override
  String get sidebarPlaylistLayoutSubtitle =>
      'Wähle zwischen quadratischen Covern oder kompaktem Text in der Seitenleiste.';
  @override
  String get layoutYouTubeMusic => 'YouTube-Music-Layout';
  @override
  String get layoutCenteredPlayer => 'Zentriertes Layout';
  @override
  String get layoutArtworkSidebar => 'Cover-Layout';
  @override
  String get heatwaveSubtitle =>
      'Aktiviert animierte Wellen auf der Startseite und im Vollbild-Player.';

  // Search
  @override
  String get searchFilterAll => 'Alle';
  @override
  String get searchFilterSongs => 'Titel';
  @override
  String get searchFilterVideos => 'Videos';
  @override
  String get searchFilterAlbums => 'Alben';
  @override
  String get searchFilterArtists => 'Künstler';
  @override
  String get searchFilterPlaylists => 'Playlists';
  @override
  String get searchTopResult => 'Top-Ergebnis';
  @override
  String get searchShowingResultsFor => 'Ergebnisse für:';
  @override
  String get searchInsteadFor => 'Stattdessen suchen nach:';
  @override
  String get searchDidYouMean => 'Meintest du:';
  @override
  String get searchRecentTitle => 'Letzte Suchanfragen';
  @override
  String searchResultsTitle(String query) => 'Ergebnisse für „$query“';
  @override
  String searchEmptyMessage(String query) =>
      'Keine YouTube-Music-Ergebnisse für „$query“ gefunden.';
  @override
  String get searchStartHint =>
      'Gib oben einen Titel, Künstler, ein Album oder Video ein und drücke Enter.';
  @override
  String get actionUndo => 'Rückgängig';
  @override
  String get playAction => 'Abspielen';
  @override
  String get actionSwipeRemove => 'Entfernen';
  @override
  String toastQueueRemoved(String title) =>
      '„$title“ aus Warteschlange entfernt';
  @override
  String get toastSyncCompleted => 'Synchronisierung abgeschlossen';

  // Appearance & Performance
  @override
  String get appearancePerformanceTitle => 'Darstellung und Leistung';
  @override
  String get performanceModeTitle => 'Leistungsmodus';
  @override
  String get performanceModeSubtitle =>
      'Deaktiviert Live-Shader und Animationen für minimale GPU-Last beim Spielen.';
  @override
  String get pauseUnfocusedAnimationsTitle =>
      'Animationen im Hintergrund pausieren';
  @override
  String get pauseUnfocusedAnimationsSubtitle =>
      'Reduziert GPU-Last ohne Fensterfokus. Für einen zweiten Monitor deaktivieren.';
  @override
  String get startupAnimationTitle => 'Startanimation';
  @override
  String get startupAnimationSubtitle =>
      'Zeigt beim Start von Sona die Eingangsanimation an.';

  // Artist Page
  @override
  String get showAllAction => 'Alle anzeigen';
  @override
  String get loadMoreResults => 'Mehr Ergebnisse laden';
  @override
  String get artistTopSongs => 'Top-Titel';
  @override
  String get artistShuffle => 'Zufall';
  @override
  String get artistRadio => 'Radio';
  @override
  String get artistAbout => 'Info';

  // Updates
  @override
  String get updatesTitle => 'Über Sona & Updates';
  @override
  String updateCurrentVersion(String version) => 'Aktuelle Version: v$version';
  @override
  String get openSourceLicenses => 'Open-Source-Lizenzen';
  @override
  String get licenseLegalese =>
      'Copyright (C) 2026 Sona-Mitwirkende · Nur GNU GPL v3.0 · Ohne Gewährleistung.';
  @override
  String get updateCheck => 'Nach Updates suchen';
  @override
  String get updateChecking => 'Suche nach Updates…';
  @override
  String get updateUpToDate => 'Sona ist aktuell';
  @override
  String updateAvailable(String version) => 'Neue Version verfügbar: v$version';
  @override
  String updateAvailablePatch(String version, String sizeLabel) =>
      'Neue Version verfügbar: v$version · ~$sizeLabel Schnell-Patch';
  @override
  String get updateAction => 'Aktualisieren';
  @override
  String get updateNow => 'Jetzt aktualisieren';
  @override
  String get updateWhatsNew => 'Neuigkeiten';
  @override
  String get updateSkipVersion => 'Version überspringen';
  @override
  String get updateDismiss => 'Hinweis schließen';
  @override
  String updateDownloading(int percent) => 'Herunterladen… $percent%';
  @override
  String updateDownloadingPatch(int percent, String sizeLabel) =>
      'Schnell-Patch wird geladen… $percent% (~$sizeLabel)';
  @override
  String get updateInstalling => 'Installation wird gestartet…';
  @override
  String get updateApplyingPatch => 'Schnell-Update wird angewendet…';
  @override
  String get updatePatchFailedNotice =>
      'Schnell-Update fehlgeschlagen; Sona wurde sicher wiederhergestellt. Bitte den vollständigen Installer verwenden.';
  @override
  String get updateRetryFullInstaller => 'Vollständigen Installer nutzen';
  @override
  String updateCompletedToast(String version) =>
      'Sona auf v$version aktualisiert';
  @override
  String get updateRepositoryMissing =>
      'Update-Repository ist nicht konfiguriert.';
  @override
  String get updateCheckFailed =>
      'Suche nach Updates fehlgeschlagen. Später erneut versuchen.';
  @override
  String get updateDownloadFailed =>
      'Update konnte nicht heruntergeladen werden. Erneut versuchen.';
  @override
  String get updateInstallFailed =>
      'Installer konnte nicht gestartet werden. Erneut versuchen.';
  @override
  String get updateWindowsOnly =>
      'In-App-Updates sind unter Windows verfügbar.';
  @override
  String get artistLoadErrorTitle =>
      'Künstlerseite konnte nicht geladen werden';
  @override
  String get removeFromHistoryTooltip => 'Aus Suchverlauf entfernen';
  @override
  String get clearSearchHistory => 'Suchverlauf löschen';
  @override
  String get deletePlaylist => 'Playlist löschen';
  @override
  String confirmPlaylistDeletion(String title, String provider) =>
      '„$title“ aus deinem $provider-Konto löschen?';
  @override
  String get playlistNeedsEdit =>
      'Playlist erstellt. Öffne sie, um die Details erneut zu speichern.';
  @override
  String get playlistDeleted => 'Playlist gelöscht.';
  @override
  String get editPlaylist => 'Playlist bearbeiten';
  @override
  String get chooseCover => 'Cover wählen';
  @override
  String get playlistCoverLocalHint =>
      'Nur in diesem Sona-Profil auf diesem Gerät sichtbar. Bild oder GIF hierher ziehen.';
  @override
  String get dropCoverHint => 'Bild oder GIF hier ablegen';
  @override
  String get playlistLinkLabel => 'Playlist-Link';
  @override
  String get copyLinkAction => 'Kopieren';
  @override
  String get copiedAction => 'Kopiert';
  @override
  String get playlistLinkCopied => 'Playlist-Link kopiert.';
  @override
  String get unsupportedCoverFormat =>
      'Nicht unterstützte Datei. Bitte PNG, JPG, WebP oder GIF ablegen.';
  @override
  String get coverSaveFailed => 'Cover konnte nicht gespeichert werden.';
  @override
  String get hourlyListening => 'Hörzeit nach Uhrzeit';
  @override
  String get allListeningAccounts => 'Alle Konten';
  @override
  String get listeningAccountFilter => 'Statistiken nach Konto filtern';
  @override
  String get searchHistoryNoMatch => 'Keine passenden früheren Suchen';
  @override
  String get playlistDropNetwork =>
      'Prüfe die Verbindung und füge den Titel erneut hinzu.';
  @override
  String get playlistDropAuth =>
      'Prüfe dein Konto und die Rechte für diese Playlist.';
  @override
  String get playlistDropFailure =>
      'Titel konnte nicht hinzugefügt werden. Wähle eine bearbeitbare Playlist oder prüfe dein Konto.';
  @override
  String get playlistReadOnly => 'Schreibgeschützte Playlist';
  @override
  String hotkeyAlternative(String keys) => 'Versuche $keys';
  @override
  String get searchHistoryEmpty => 'Noch kein Suchverlauf';
  @override
  String get actionPinToSidebar => 'An Seitenleiste anheften';
  @override
  String get actionUnpinFromSidebar => 'Von Seitenleiste lösen';
  @override
  String toastPinnedToSidebar(String title) =>
      '„$title“ an die Seitenleiste angeheftet';
  @override
  String toastUnpinnedFromSidebar(String title) =>
      '„$title“ von der Seitenleiste gelöst';
  @override
  String get undoAction => 'Rückgängig';
  @override
  String get tooltipPlayPlaylist => 'Playlist abspielen';

  @override
  String get removePlaylistItem => 'Aus Playlist entfernen';
  @override
  String get follow => 'Folgen';
  @override
  String get unfollow => 'Nicht mehr folgen';
  @override
  String get albumUnavailable => 'Albuminformationen sind nicht verfügbar.';
  @override
  String get openAlbum => 'Album öffnen';

  // Theme Color
  @override
  String get themeColorTitle => 'Designfarbe';
  @override
  String get themeColorSubtitle =>
      'Akzentfarbe ans aktuelle Albumcover anpassen oder feste Farbe wählen.';
  @override
  String get themeModeDynamic => 'Dynamisch (Cover)';
  @override
  String get themeModeStatic => 'Feste Farbe';

  // Feedback
  @override
  String get feedbackTitle => 'Feedback';
  @override
  String get feedbackSubtitle =>
      'Teile Fehlerberichte, Ideen oder Vorschläge zur Verbesserung von Sona.';
  @override
  String get feedbackButton => 'Feedback';
  @override
  String get feedbackDialogTitle => 'Feedback senden';
  @override
  String get feedbackCategoryLabel => 'Kategorie';
  @override
  String get feedbackTypeBug => 'Fehlerbericht';
  @override
  String get feedbackTypeFeature => 'Funktionswunsch';
  @override
  String get feedbackTypeSuggestion => 'Vorschlag';
  @override
  String get feedbackTypeOther => 'Sonstiges';
  @override
  String get feedbackMessageLabel => 'Nachricht';
  @override
  String get feedbackMessageHint =>
      'Beschreibe, was passiert ist oder was du dir wünschst...';
  @override
  String feedbackMessageMinHint(int min) => 'Mindestens $min Zeichen';
  @override
  String get feedbackContactLabel =>
      'Kontakt (optional — Discord, GitHub oder E-Mail)';
  @override
  String get feedbackContactHint => '@benutzer oder name@beispiel.de';
  @override
  String get feedbackPrivacyNotice =>
      'Nur deine Nachricht, App-Version und Betriebssystemversion werden gesendet. Keine Kontodaten, Tokens oder Hörverläufe.';
  @override
  String get feedbackPreferGitHub => 'Lieber GitHub Issues nutzen?';
  @override
  String get feedbackSubmit => 'Senden';
  @override
  String get feedbackSending => 'Wird gesendet...';
  @override
  String get feedbackSentToast => 'Feedback gesendet. Vielen Dank!';
  @override
  String get feedbackGitHubLinkCopiedToast =>
      'GitHub-Issues-Link in die Zwischenablage kopiert.';
  @override
  String feedbackCooldownRemaining(int minutes) => minutes == 1
      ? 'Du kannst in 1 Minute erneut Feedback senden.'
      : 'Du kannst in $minutes Minuten erneut Feedback senden.';

  // Sign-In Screen
  @override
  String get signInTitle => 'Anmelden';
  @override
  String get continueWithGoogle => 'Mit Google fortfahren';

  // Smooth Pause/Resume Fade
  @override
  String get smoothPauseFadeTitle => 'Sanftes Ein-/Ausblenden';
  @override
  String get smoothPauseFadeSubtitle =>
      'Blendet die Lautstärke beim Pausieren oder Fortsetzen sanft über 150 ms ein und aus.';

  // Discord Rich Presence
  @override
  String get discordRpcTitle => 'Discord Rich Presence';
  @override
  String get discordRpcSubtitle =>
      'Zeige über lokales IPC auf deinem Discord-Profil, was du gerade hörst.';
  @override
  String get discordRpcEnableTitle => 'Discord Rich Presence aktivieren';
  @override
  String get discordRpcEnableSubtitle =>
      'Zeigt Titel, Künstler, Albumcover und Spielzeit an, solange Discord geöffnet ist.';
  @override
  String get discordRpcShowPausedTitle => 'Bei Pause anzeigen';
  @override
  String get discordRpcShowPausedSubtitle =>
      'Lässt den aktuellen Titel mit Pause-Hinweis sichtbar, statt den Status zu leeren.';
  @override
  String get discordRpcListenButtonTitle =>
      'Schaltfläche „Auf YouTube Music hören“ anzeigen';
  @override
  String get discordRpcListenButtonSubtitle =>
      'Fügt einen Direktlink zum aktuell spielenden YouTube-Music-Titel hinzu.';
  @override
  String get discordRpcAppIdLabel => 'Discord Application ID (optional)';
  @override
  String get discordRpcAppIdHint => 'z. B. 1234567890123456789';
  @override
  String get discordRpcAppIdSave => 'App-ID speichern';
  @override
  String get discordRpcAppIdSaved => 'Discord Application ID gespeichert.';
  @override
  String get discordRpcStatusConnected => 'Mit Discord verbunden';
  @override
  String get discordRpcStatusWaiting => 'Warte auf Discord';
  @override
  String get discordRpcVisibilityHint =>
      'Stelle in Discord sicher, dass dein Status nicht Unsichtbar ist und Aktivitätsfreigabe aktiviert ist.';
  @override
  String get discordRpcUnconfiguredNote =>
      'In diesem Build ist keine Discord Application ID enthalten. Gib deine eigene ID aus dem Discord Developer Portal ein.';

  // ListenBrainz Scrobbling
  @override
  String get scrobblingTitle => 'Integrationen & Scrobbling';
  @override
  String get scrobblingSubtitle =>
      'Scrobble gehörte Titel pro Profil an ListenBrainz mit Offline-Warteschlange.';
  @override
  String get listenBrainzEnableTitle => 'ListenBrainz-Scrobbling aktivieren';
  @override
  String get listenBrainzEnableSubtitle =>
      'Sendet aktuelle und abgeschlossene Wiedergaben an ListenBrainz oder einen kompatiblen Server.';
  @override
  String get listenBrainzTokenLabel => 'ListenBrainz-Benutzertoken';
  @override
  String get listenBrainzTokenHint => 'ListenBrainz-Token einfügen';
  @override
  String get listenBrainzBaseUrlLabel => 'API-Server-URL (optional)';
  @override
  String get listenBrainzConnect => 'Prüfen & verbinden';
  @override
  String get listenBrainzDisconnect => 'Trennen';
  @override
  String listenBrainzConnectedToast(String user) =>
      'ListenBrainz als $user verbunden.';
  @override
  String get listenBrainzDisconnectedToast => 'ListenBrainz getrennt.';
  @override
  String scrobbleConnectedAs(String user) => 'Verbunden als $user';
  @override
  String get scrobbleNotConnected => 'Nicht verbunden';
  @override
  String scrobblePendingQueue(int count) => count == 1
      ? '1 Offline-Scrobble in der Warteschlange'
      : '$count Offline-Scrobbles in der Warteschlange';
  @override
  String get scrobbleFlushNow => 'Jetzt erneut senden';
  @override
  String scrobbleFlushedToast(int count) => count == 1
      ? '1 wartender Scrobble gesendet.'
      : '$count wartende Scrobbles gesendet.';

  // Global Hotkeys
  @override
  String get globalHotkeysTitle => 'Globale Tastenkürzel';
  @override
  String get globalHotkeysSubtitle =>
      'Steuere Sona im Hintergrund oder in Vollbild-Apps über native Windows-Tastenkürzel.';
  @override
  String get globalHotkeysEnableTitle => 'Globale Tastenkürzel aktivieren';
  @override
  String get globalHotkeysEnableSubtitle =>
      'Registriert die folgenden Tastenkürzel systemweit unter Windows.';
  @override
  String get globalHotkeysReset => 'Zurücksetzen';
  @override
  String get globalHotkeysResetToast =>
      'Globale Tastenkürzel auf Standard zurückgesetzt.';
  @override
  String get globalHotkeysNotSet => 'Nicht belegt';
  @override
  String get globalHotkeysPressPrompt => 'Kürzel drücken (Esc: Abbruch)';
  @override
  String get globalHotkeysClearTooltip => 'Belegung entfernen';
  @override
  String get globalHotkeysNeedsModifier =>
      'Verwende Strg, Alt, Umschalt oder Win (oder eine Funktions-/Medientaste).';
  @override
  String get globalHotkeysUnsupportedKey =>
      'Diese Taste kann nicht als globales Windows-Kürzel genutzt werden.';
  @override
  String globalHotkeysDuplicateConflict(String others) =>
      'Doppeltes Kürzel: bereits belegt durch $others.';
  @override
  String get globalHotkeysOsConflict =>
      'Registrierung fehlgeschlagen: bereits von Windows oder einer anderen App belegt.';
  @override
  String globalHotkeysActionLabel(String storageKey) => switch (storageKey) {
    'playPause' => 'Wiedergabe / Pause',
    'nextTrack' => 'Nächster Titel',
    'previousTrack' => 'Vorheriger Titel',
    'volumeUp' => 'Lauter',
    'volumeDown' => 'Leiser',
    'muteToggle' => 'Stummschalten',
    'likeToggle' => 'Mag ich umschalten',
    'toggleWindow' => 'Sona-Fenster zeigen / ausblenden',
    _ => storageKey,
  };

  @override
  String linkResolvingProvider(String provider) =>
      'Suche auf YouTube Music ($provider)...';
  @override
  String linkOpened(String label) => 'Geöffnet: $label';
  @override
  String get importPlaylistCardTitle => 'Playlist importieren';
  @override
  String get importPlaylistCardSubtitle => 'Spotify · Apple Music';
  @override
  String get importPlaylistDialogTitle => 'Playlist importieren';
  @override
  String get importPlaylistDialogSubtitle =>
      'Füge einen öffentlichen Spotify- oder Apple-Music-Link ein. Die Playlist wird in deinem YouTube-Music-Konto erstellt; das Cover bleibt nur in Sona.';
  @override
  String get importPlaylistUrlLabel => 'Spotify- oder Apple-Music-Link';
  @override
  String get importPlaylistUrlHint =>
      'https://open.spotify.com/playlist/... oder https://music.apple.com/...';
  @override
  String get importPlaylistPasteAction => 'Einfügen';
  @override
  String get importPlaylistFetchAction => 'Weiter';
  @override
  String get importPlaylistFetching => 'Playlist wird geladen...';
  @override
  String get importPlaylistOriginalCoverHint =>
      'Originalcover nur in Sona behalten (Bild ziehen oder auswählen zum Ändern)';
  @override
  String get importPlaylistCustomCoverHint =>
      'Eigenes Cover ausgewählt (nur in Sona sichtbar)';
  @override
  String get importPlaylistDefaultCoverHint =>
      'Standardcover von YouTube Music wird verwendet';
  @override
  String get importPlaylistUseOriginalCover => 'Originalcover';
  @override
  String get importPlaylistTracksPreviewTitle => 'Titel';
  @override
  String importPlaylistTruncatedNotice(int loaded, int total) =>
      'Die öffentliche Spotify-Vorschau enthält die ersten $loaded von $total Titeln.';
  @override
  String get importPlaylistStartAction => 'Importieren';
  @override
  String get importPlaylistBackAction => 'Link ändern';
  @override
  String importPlaylistMatchingStatus(int processed, int total, int matched) =>
      'Titel werden abgeglichen ($processed / $total) · $matched gefunden';
  @override
  String get importPlaylistCreatingStatus =>
      'Playlist wird erstellt und Titel werden hinzugefügt...';
  @override
  String importPlaylistDoneTitle(int matched, int total) =>
      '$matched von $total Titeln importiert';
  @override
  String get importPlaylistDoneCoverFallback =>
      'Originalcover konnte nicht geladen werden; Standardcover verwendet.';
  @override
  String importPlaylistUnmatchedTitle(int count) => count == 1
      ? '1 Titel konnte nicht gefunden werden'
      : '$count Titel konnten nicht gefunden werden';
  @override
  String get importPlaylistOpenAction => 'Playlist öffnen';
  @override
  String get importPlaylistCloseAction => 'Schließen';
  @override
  String get importPlaylistCancelled => 'Import abgebrochen.';
  @override
  String get importPlaylistSignInRequired =>
      'Melde dich zuerst bei YouTube Music an, um Playlists zu importieren.';
  @override
  String get linkPreviewNotFound => 'Dieser Link wurde nicht gefunden';
  @override
  String get linkPreviewLoading => 'Link-Vorschau wird geladen...';

  // Home layout editor & sidebar hover drawer
  @override
  String get editHome => 'Startseite bearbeiten';
  @override
  String get editHomeSubtitle =>
      'Bereiche auf der Startseite ein-/ausblenden oder per Ziehen neu anordnen.';
  @override
  String get homeShelfQuickAccess => 'Schnellzugriff';
  @override
  String get done => 'Fertig';
  @override
  String get resetDefaultOrder => 'Zurücksetzen';
  @override
  String get homeEditorEmpty => 'Startseiten-Bereiche werden geladen…';
  @override
  String get homeMoodFiltersTitle => 'Stimmungsfilter';
  @override
  String get homeMoodFiltersSubtitle =>
      'Eine Reihe von Filter-Chips über dem Feed für eine bestimmte Stimmung oder ein Genre.';
  @override
  String get homeEditorShelvesSectionTitle => 'Startseiten-Bereiche';
  @override
  String get homeShelfQuickAccessSubtitle =>
      'Deine Schnellzugriffe und angehefteten Favoriten';
  @override
  String get homeShelfHighlightsTitle => 'Highlights';
  @override
  String get homeShelfHighlightsSubtitle =>
      'Auswahl aus jedem der Bereiche unten';
  @override
  String get homeShelfRecentCollectionsTitle => 'Nochmal anhören';
  @override
  String get homeShelfRecentCollectionsSubtitle =>
      'Alben und Playlists, die du kürzlich gehört hast';
  @override
  String get homeShelfWeeklyArtistsTitle => 'Deine Künstler diese Woche';
  @override
  String get homeShelfWeeklyArtistsSubtitle => 'Deine meistgehörten Künstler';
  @override
  String get homeShelfHeavyRotationTitle => 'Dauerbrenner';
  @override
  String get homeShelfHeavyRotationSubtitle =>
      'Alben, zu denen du immer wieder zurückkehrst';
  @override
  String get homeShelfNewFromArtistsTitle => 'Neu von deinen Künstlern';
  @override
  String get homeShelfNewFromArtistsSubtitle =>
      'Neue Musik von Künstlern, die du hörst oder denen du folgst';
  @override
  String get homeShelfTimeOfDayTitle => 'Um diese Uhrzeit';
  @override
  String get homeShelfTimeOfDaySubtitle => 'Was du zu dieser Tageszeit hörst';
  @override
  String get homeShelfShortcutsTitle => 'Schnellzugriffe';
  @override
  String get homeShelfShortcutsSubtitle =>
      'Deine angehefteten Inhalte, nur einen Klick entfernt';
  @override
  String get homeShelfFillsAsYouListen => 'Füllt sich beim Hören';
  @override
  String get homeShelfFromYouTubeMusic => 'Von YouTube Music';
  @override
  String get homeShelfNotInTodayFeed =>
      'Von YouTube Music · Heute nicht im Feed';

  // Multi-select & track menu selection
  @override
  String get actionSelect => 'Auswählen';
  @override
  String multiSelectCount(int count) => '$count ausgewählt';
  @override
  String get actionRemoveFromList => 'Aus Liste entfernen';
  @override
  String multiSelectRemoveConfirmTitle(int count) => count == 1
      ? '1 Titel aus Liste entfernen?'
      : '$count Titel aus Liste entfernen?';
  @override
  String multiSelectRemoveConfirmBody(int count) => count == 1
      ? 'Der ausgewählte Titel wird aus dieser Playlist entfernt.'
      : 'Die $count ausgewählten Titel werden aus dieser Playlist entfernt.';
  @override
  String toastAddedTracksToQueue(int count) => count == 1
      ? '1 Titel zur Warteschlange hinzugefügt'
      : '$count Titel zur Warteschlange hinzugefügt';
  @override
  String toastAddedTracksToPlaylist(int count, String playlistName) =>
      count == 1
      ? 'Zu „$playlistName“ hinzugefügt'
      : '$count Titel zu „$playlistName“ hinzugefügt';
  @override
  String toastRemovedTracksFromList(int count) => count == 1
      ? '1 Titel aus Liste entfernt'
      : '$count Titel aus Liste entfernt';
  @override
  String toastRemovedTracksFromQueue(int count) => count == 1
      ? '1 Titel aus Warteschlange entfernt'
      : '$count Titel aus Warteschlange entfernt';

  // Sleep Timer
  @override
  String get sleepTimerTitle => 'Sleep-Timer';
  @override
  String get sleepTimerBadgeHourSuffix => 'h';
  @override
  String sleepTimerTooltipRemaining(String clock) =>
      'Sleep-Timer · noch $clock';
  @override
  String get sleepTimerTooltipEndOfTrack => 'Stoppt nach diesem Titel';
  @override
  String sleepTimerPresetMinutes(int minutes) => '$minutes Min.';
  @override
  String get sleepTimerOneHour => '1 Stunde';
  @override
  String get sleepTimerEndOfTrack => 'Ende des Titels';
  @override
  String get sleepTimerCustomDuration => 'Eigene Dauer';
  @override
  String get sleepTimerStart => 'Starten';
  @override
  String get sleepTimerExtendFiveMin => '+5 Min.';
  @override
  String get sleepTimerExtendTenMin => '+10 Min.';
  @override
  String sleepTimerStopsAt(String time) => 'Musik stoppt um $time';
  @override
  String get sleepTimerCancel => 'Timer abbrechen';
  @override
  String get sleepTimerRemainingLabel => 'Verbleibend';

  // ── Erweiterte Statistiken (§1–§11) ───────────────────────────────────────
  @override
  String get statsUnitHour => 'Std.';
  @override
  String get statsUnitMinute => 'Min.';
  @override
  String get statsUnitSecond => 'Sek.';
  @override
  String get rangeToday => 'Heute';
  @override
  String get range3m => '3 Monate';
  @override
  String get range12m => '12 Monate';
  @override
  String get rangeCustom => 'Benutzerdefiniert';
  @override
  String get customDateRangeTitle => 'Benutzerdefinierter Zeitraum';
  @override
  String get customDateStart => 'Startdatum';
  @override
  String get customDateEnd => 'Enddatum';
  @override
  String get customDateApply => 'Anwenden';
  @override
  String get customDateClear => 'Löschen';
  @override
  String get customDateInvalid =>
      'Enddatum darf nicht vor dem Startdatum liegen.';

  @override
  String statsHeroRangeCaption(String rangeLabel) =>
      'Gesamte Hörzeit in $rangeLabel.';
  @override
  String get statsHeroRangeAllTime => 'Gesamte Hörzeit insgesamt.';
  @override
  String get statsHeroRangeToday => 'Gesamte Hörzeit heute.';
  @override
  String get statsHeroRange7d => 'Gesamte Hörzeit der letzten 7 Tage.';
  @override
  String get statsHeroRange30d => 'Gesamte Hörzeit der letzten 30 Tage.';
  @override
  String get statsHeroRange3m => 'Gesamte Hörzeit der letzten 3 Monate.';
  @override
  String get statsHeroRange12m => 'Gesamte Hörzeit der letzten 12 Monate.';
  @override
  String statsSingleDayCaption(DateTime day) =>
      'Gesamte Hörzeit am ${formatDayMonth(day)}.';
  @override
  String get statsYesterdaySoFar => 'gestern um diese Zeit';
  @override
  String statsPreviousDays(int days) => 'den vorherigen $days Tagen';
  @override
  String statsHeroDeltaMore(String amount, String reference) =>
      'Du hast im Vergleich zu $reference $amount mehr Musik gehört.';
  @override
  String statsHeroDeltaLess(String amount, String reference) =>
      'Du hast im Vergleich zu $reference $amount weniger Musik gehört.';
  @override
  String statsHeroDeltaSame(String reference) =>
      'Deine Hörzeit ist im Vergleich zu $reference etwa gleich geblieben.';
  @override
  String statsPercent(int pct) => '$pct %';
  @override
  String statsDateReference(String dates) => dates;
  @override
  String statsDeltaMoreCompact(int pct) => '↑ $pct% mehr';
  @override
  String statsDeltaLessCompact(int pct) => '↓ $pct% weniger';
  @override
  String statsDeltaNewArtists(int count) => '↑ $count neue Künstler';
  @override
  String statsDeltaFewerArtists(int count) => '↓ $count weniger Künstler';

  @override
  String get kpiTotalPlays => 'Wiedergaben';
  @override
  String get kpiDailyAverage => 'Tagesdurchschnitt';
  @override
  String get kpiListeningStreak => 'Hörserie';
  @override
  String get kpiCompletionRate => 'Abschlussrate';
  @override
  String statsDailyAvgPlays(String playsPerDay) => '$playsPerDay / Tag';
  @override
  String statsActiveDaysSummary(int active, int total) =>
      '$active von $total aktiven Tagen';
  @override
  String statsPeakDayLabel(String dateLabel) => 'Spitzentag: $dateLabel';
  @override
  String statsLongestStreakLabel(int days) => 'Rekord: $days Tage';
  @override
  String statsPeriodBestStreak(int days) => 'Zeitraum-Rekord: $days T.';
  @override
  String statsStreakStarted(String dateLabel) => 'Seit $dateLabel';
  @override
  String get statsNewRecordBadge => 'Neuer Rekord!';
  @override
  String statsSessionBreakdownTooltip(
    int completed,
    int skipped,
    int interrupted,
  ) =>
      'Abgeschlossen: $completed · Übersprungen: $skipped · Unterbrochen: $interrupted';
  @override
  String statsCompletionDetail(int skipped, int offline, int interrupted) =>
      '$skipped überspr. · $offline offline · $interrupted unterbr.';

  @override
  String get statsInsightsTitle => 'Hör-Einblicke';
  @override
  String get statsInsightsSubtitle =>
      'Persönliche Muster, lokal aus deinem Verlauf berechnet';
  @override
  String insightTrackFixation(String artist, int pct, String track) =>
      'Du hast $pct% deiner Zeit mit $artist bei „$track“ verbracht.';
  @override
  String insightFavoriteHour(String startHour, String endHour) =>
      'Du hörst am liebsten zwischen $startHour und $endHour Musik.';
  @override
  String insightNewDiscoveries(int artists, int tracks) =>
      'Du hast $artists neue Künstler und $tracks neue Titel entdeckt.';
  @override
  String insightConsecutiveRepeats(String track, int count) =>
      'Du hast „$track“ $count-mal hintereinander gehört.';
  @override
  String insightLongestDay(String dateLabel, String duration) =>
      'Am $dateLabel hast du $duration gehört — dein intensivster Tag.';
  @override
  String insightTopArtistShare(int pct, String artist) =>
      '$pct% deiner Hörzeit ging an $artist.';
  @override
  String insightRediscovered(int days, String track) =>
      'Nach $days Tagen hast du „$track“ wiederentdeckt.';
  @override
  String insightHabitMoreListening(int pct) =>
      'Du hast $pct% mehr gehört als im vorherigen Zeitraum.';
  @override
  String insightHabitLessListening(int pct) =>
      'Du hast $pct% weniger gehört als im vorherigen Zeitraum.';
  @override
  String insightHabitNightShift(int pctDelta) =>
      'Dein nächtliches Hören stieg um +$pctDelta%.';
  @override
  String insightHabitMoreVariety(int extraArtists) =>
      'Du hast $extraArtists Künstler mehr gehört als zuvor.';
  @override
  String get insightHabitOfflineSurge =>
      'Deine Offline-Hörzeit hat sich fast verdoppelt.';

  @override
  String get statsActivityTitle => 'Höraktivität';
  @override
  String get statsMetricTime => 'Zeit';
  @override
  String get statsMetricPlays => 'Wiedergaben';
  @override
  String get statsBusiestDay => 'Aktivster Tag';
  @override
  String get statsTotalActiveDays => 'Aktive Tage';
  @override
  String get statsDrillDownTitle => 'Zeitraum-Details';
  @override
  String get statsTopArtistLabel => 'Top-Künstler';
  @override
  String get statsTopAlbumLabel => 'Top-Album';
  @override
  String get statsSaveAsPlaylist => 'Als Playlist speichern';
  @override
  String get statsGroupRepeated => 'Wiederholungen bündeln';
  @override
  String get statsChronologicalView => 'Chronologisch';
  @override
  String statsPlaylistCreatedToast(String title) =>
      'Playlist „$title“ erstellt';

  @override
  String get statsCreateTopPlaylist => 'Playlist erstellen';
  @override
  String statsTopN(int count) => 'Top $count';
  @override
  String get statsAllTracks => 'Alle';
  @override
  String statsShareOfListening(int pct) => '$pct% deiner gesamten Hörzeit';
  @override
  String statsFirstListened(String date) => 'Erstmals: $date';
  @override
  String statsLastListened(String date) => 'Zuletzt: $date';
  @override
  String get statsTopSongOfArtist => 'Dein Lieblingstitel';
  @override
  String get statsArtistStatsAction => 'Künstler-Statistiken';
  @override
  String get statsTrackStatsAction => 'Titel-Statistiken';
  @override
  String get statsCollabShareTooltip =>
      'Kollaborationen zählen für jeden beteiligten Künstler, ohne die Gesamthörzeit doppelt zu zählen.';
  @override
  String get statsTopAlbumsTitle => 'Meistgehörte Alben';
  @override
  String get statsTopAlbumsSubtitle => 'Deine Top-Alben im gewählten Zeitraum';
  @override
  String statsAlbumDiscoveryProgress(int played, int total) =>
      '$played von $total Titeln gehört';
  @override
  String statsAlbumTracksPlayed(int played) => '$played Titel gehört';
  @override
  String get statsArtistDetailTitle => 'Künstler-Statistiken';
  @override
  String get statsTimelineOverTime => 'Verlauf über Zeit';
  @override
  String get statsMostActiveHours => 'Aktivste Uhrzeiten';
  @override
  String get statsRankNew => 'NEU';

  @override
  String get statsHabitsTitle => 'Hörgewohnheiten';
  @override
  String get statsViewHourly => 'Stündlich';
  @override
  String get statsViewHeatmap => 'Heatmap';
  @override
  String get statsPeakHour => 'Spitzenstunde';
  @override
  String get statsAvgPerHour => 'Ø / Stunde';
  @override
  String get statsBusiestWeekday => 'Aktivster Wochentag';
  @override
  String get statsScaleLow => 'Wenig';
  @override
  String get statsScaleHigh => 'Viel';
  @override
  String get statsTodMorning => 'Morgens';
  @override
  String get statsTodAfternoon => 'Mittags';
  @override
  String get statsTodEvening => 'Abends';
  @override
  String get statsTodNight => 'Nachts';
  @override
  String get statsListenerMorning => 'Morgenhörer';
  @override
  String get statsListenerMorningDesc =>
      'Du hörst am meisten zwischen 06:00 und 12:00 Uhr.';
  @override
  String get statsListenerAfternoon => 'Nachmittagshörer';
  @override
  String get statsListenerAfternoonDesc =>
      'Du hörst am meisten zwischen 12:00 und 17:00 Uhr.';
  @override
  String get statsListenerEvening => 'Abendhörer';
  @override
  String get statsListenerEveningDesc =>
      'Du hörst am meisten zwischen 17:00 und 22:00 Uhr.';
  @override
  String get statsListenerNight => 'Nachthörer';
  @override
  String get statsListenerNightDesc =>
      'Du hörst am meisten zwischen 22:00 und 06:00 Uhr.';
  @override
  String get statsListenerAllDay => 'Ganztageshörer';
  @override
  String get statsListenerAllDayDesc =>
      'Musik begleitet dich gleichmäßig durch den ganzen Tag.';
  @override
  String get statsListenerWeekend => 'Wochenendhörer';
  @override
  String get statsListenerWeekendDesc =>
      'Du hörst die meiste Musik am Samstag und Sonntag.';
  @override
  String get statsListenerBalanced => 'Ausgewogener Hörer';
  @override
  String get statsListenerBalancedDesc =>
      'Deine Hörzeit verteilt sich ausgewogen über den Tag.';

  @override
  String get statsMemoriesTitle => 'Hör-Erinnerungen';
  @override
  String get statsMemoriesSubtitle =>
      'Entdecke vergangene Tage und vergessene Favoriten neu';
  @override
  String get memoryOneWeekAgo => 'Heute vor einer Woche';
  @override
  String get memoryOneMonthAgo => 'Heute vor einem Monat';
  @override
  String get memoryThreeMonthsAgo => 'Heute vor drei Monaten';
  @override
  String get memorySixMonthsAgo => 'Heute vor sechs Monaten';
  @override
  String get memoryOneYearAgo => 'Heute vor einem Jahr';
  @override
  String memoryDaySummary(String duration, String artist) =>
      'Du hast an diesem Tag $duration gehört, meist $artist.';
  @override
  String get memoryReplayDay => 'Diesen Tag erneut hören';
  @override
  String get memoryForgottenTitle => 'Vergessene Titel';
  @override
  String memoryForgottenSubtitle(int plays, int days) =>
      '$plays-mal gehört · vor $days Tagen zuletzt';
  @override
  String get memoryTimeMachineTitle => 'Musikalische Zeitmaschine';
  @override
  String get memoryTimeMachineHint =>
      'Wähle ein markiertes Datum, um diesen Tag erneut zu erleben.';
  @override
  String get memoryNoDataForDay => 'Keine Hördaten für dieses Datum.';

  @override
  String get statsYourColorsTitle => 'Farben deiner Musik';
  @override
  String get statsYourColorsSubtitle =>
      'Aus den Covern deiner meistgehörten Musik erzeugt';
  @override
  String statsMonthColorsTitle(String monthName) => 'Farben im $monthName';
  @override
  String get statsCopyHex => 'HEX kopieren';
  @override
  String statsHexCopiedToast(String hex) => '$hex kopiert';
  @override
  String get statsSetAsThemeColor => 'Als Themenfarbe setzen';
  @override
  String statsThemeColorAppliedToast(String hex) =>
      '$hex als Themenfarbe übernommen';
  @override
  String get statsCompareMonths => 'Monate vergleichen';
  @override
  String get statsSelectedPeriodLabel => 'Gewählter Zeitraum';

  @override
  String get sessionSearchHint => 'Titel, Künstler oder Album suchen…';
  @override
  String get sessionFilterAll => 'Alle';
  @override
  String get sessionFilterCompleted => 'Abgeschlossen';
  @override
  String get sessionFilterSkipped => 'Übersprungen';
  @override
  String get sessionFilterAbandoned => 'Abgebrochen';
  @override
  String get sessionFilterReplaced => 'Ersetzt';
  @override
  String get sessionFilterInterrupted => 'Unterbrochen';
  @override
  String get sessionFilterError => 'Fehler';
  @override
  String get sessionOriginAll => 'Alle Quellen';
  @override
  String get sessionOriginOnline => 'Online';
  @override
  String get sessionOriginOffline => 'Offline';
  @override
  String get sessionOriginLocal => 'Lokale Dateien';
  @override
  String get sessionDetailTitle => 'Sitzungsdetails';
  @override
  String get sessionDetailStart => 'Start';
  @override
  String get sessionDetailEnd => 'Ende';
  @override
  String get sessionDetailActive => 'Hörzeit';
  @override
  String get sessionDetailTrackDuration => 'Titellänge';
  @override
  String get sessionDetailCompletion => 'Abschluss';
  @override
  String get sessionDetailReason => 'Status';
  @override
  String get sessionDetailMode => 'Modus';
  @override
  String get sessionDetailPlaylist => 'Gestartet aus';

  @override
  List<String> get monthNames => const [
    'Januar',
    'Februar',
    'März',
    'April',
    'Mai',
    'Juni',
    'Juli',
    'August',
    'September',
    'Oktober',
    'November',
    'Dezember',
  ];
  @override
  List<String> get weekdayNames => const [
    'Montag',
    'Dienstag',
    'Mittwoch',
    'Donnerstag',
    'Freitag',
    'Samstag',
    'Sonntag',
  ];
  @override
  List<String> get weekdayShortNames => const [
    'Mo',
    'Di',
    'Mi',
    'Do',
    'Fr',
    'Sa',
    'So',
  ];
  @override
  String formatDayMonth(DateTime d) => '${d.day}. ${monthNames[d.month - 1]}';
  @override
  String formatFullDate(DateTime d) =>
      '${d.day}. ${monthNames[d.month - 1]} ${d.year}';

  // ── Erweiterte Mediathek (§12–§18) ────────────────────────────────────────
  @override
  String get libCatAll => 'Alle';
  @override
  String get libCatPlaylists => 'Playlists';
  @override
  String get libCatAlbums => 'Alben';
  @override
  String get libCatArtists => 'Künstler';
  @override
  String get libCatSongs => 'Titel';
  @override
  String get libCatLiked => 'Gefällt mir';
  @override
  String get libCatDownloads => 'Downloads';
  @override
  String get libCatLocal => 'Lokal';

  @override
  String get libSearchHint => 'In deiner Mediathek suchen…';
  @override
  String get libCustomizeTitle => 'Kategorien anpassen';
  @override
  String get libCustomizeDefaultCategory => 'Startkategorie';
  @override
  String get libCustomizeRememberLast => 'Letzte Kategorie merken';
  @override
  String get libCustomizeReset => 'Zurücksetzen';
  @override
  String get libCustomizeHiddenHint =>
      'Kategorien neu anordnen oder ausblenden.';

  @override
  String get libSectionQuickAccess => 'Schnellzugriff';
  @override
  String get libSectionRecentlyPlayed => 'Zuletzt gehört';
  @override
  String get libSectionPinned => 'Angeheftet';
  @override
  String get libSectionPlaylists => 'Playlists';
  @override
  String get libSectionAlbums => 'Gespeicherte Alben';
  @override
  String get libSectionArtists => 'Gefolgte Künstler';
  @override
  String get libSectionLiked => 'Titel, die dir gefallen';
  @override
  String get libSectionDownloads => 'Neueste Downloads';
  @override
  String get libSectionLocal => 'Lokale Musik';

  @override
  String get libFilterAll => 'Alle';
  @override
  String get libFilterCreated => 'Eigene';
  @override
  String get libFilterSaved => 'Gespeichert';
  @override
  String get libFilterPinned => 'Angeheftet';
  @override
  String get libFilterDownloaded => 'Heruntergeladen';
  @override
  String get libFilterAlbums => 'Alben';
  @override
  String get libFilterSingles => 'Singles';
  @override
  String get libFilterEps => 'EPs';
  @override
  String get libFilterFollowed => 'Gefolgt';
  @override
  String get libFilterLibraryArtists => 'In Mediathek';
  @override
  String get libFilterMostPlayed => 'Meistgehört';

  @override
  String get libViewLargeCards => 'Große Karten';
  @override
  String get libViewMediumCards => 'Mittlere Karten';
  @override
  String get libViewSmallCards => 'Kleine Karten';
  @override
  String get libViewList => 'Liste';
  @override
  String get libViewCompactList => 'Kompakte Liste';
  @override
  String get libCardSizeLabel => 'Kartengröße';

  @override
  String get libSortCustom => 'Eigene Reihenfolge';
  @override
  String get libSortRecentAdded => 'Zuletzt hinzugefügt';
  @override
  String get libSortOldestAdded => 'Zuerst hinzugefügt';
  @override
  String get libSortRecentPlayed => 'Zuletzt gehört';
  @override
  String get libSortMostPlayed => 'Am häufigsten gespielt';
  @override
  String get libSortLongestListening => 'Längste Hörzeit';
  @override
  String get libSortAlphaAsc => 'Alphabetisch A–Z';
  @override
  String get libSortAlphaDesc => 'Alphabetisch Z–A';
  @override
  String get libSortReleaseYear => 'Erscheinungsjahr';
  @override
  String get libSortTrackCount => 'Titelanzahl';
  @override
  String get libSortTotalDuration => 'Gesamtdauer';

  @override
  String get libColTitle => 'Titel';
  @override
  String get libColArtist => 'Künstler';
  @override
  String get libColAlbum => 'Album';
  @override
  String get libColDateAdded => 'Hinzugefügt';
  @override
  String get libColDuration => 'Dauer';
  @override
  String get libActionRemoveFromLibrary => 'Aus Mediathek entfernen';
  @override
  String get libActionOpenInExplorer => 'Im Explorer anzeigen';
  @override
  String get libActionFollow => 'Folgen';
  @override
  String get libActionUnfollow => 'Gefolgt';
  @override
  String get libToastRemovedFromLibrary => 'Aus Mediathek entfernt';
  @override
  String get libEmptyCategory => 'Hier gibt es noch keine Inhalte.';

  @override
  String get libLocalAddFolder => 'Ordner hinzufügen';
  @override
  String get libLocalRescan => 'Neu scannen';
  @override
  String get libLocalScanning => 'Ordner werden gescannt…';
  @override
  String get libLocalFoldersTitle => 'Musikordner';
  @override
  String get libLocalNoFoldersTitle => 'Noch keine lokalen Musikordner';
  @override
  String get libLocalNoFoldersBody =>
      'Füge Ordner hinzu oder ziehe MP3-, FLAC-, WAV-, M4A-, AAC-, OGG-, OPUS-, WMA- und WEBM-Dateien oder Ordner hierher.';
  @override
  String get libLocalDropHint =>
      'Audiodateien oder Ordner einfach hierher ziehen';
  @override
  String get libLocalDropOverlayTitle =>
      'Audiodateien oder Ordner zum Hinzufügen ablegen';
  @override
  String get libLocalDropOverlaySubtitle =>
      'Unterstützt MP3, FLAC, WAV, M4A, AAC, OGG, OPUS, WMA, WEBM und Ordner';
  @override
  String get libLocalDropUnsupportedToast =>
      'Hier können nur unterstützte Audiodateien oder Ordner abgelegt werden.';
  @override
  String libLocalDropAddedToast(int folders, int files) {
    if (folders > 0 && files > 0) {
      return '${formatInt(folders)} Ordner und ${formatInt(files)} Audiodateien hinzugefügt.';
    }
    if (folders > 0) {
      return '${formatInt(folders)} Musikordner hinzugefügt.';
    }
    return '${formatInt(files)} Audiodatei(en) hinzugefügt.';
  }

  @override
  String get libLocalEnterFolderPath => 'Ordnerpfad eingeben';
  @override
  String get libLocalGroupSongs => 'Titel';
  @override
  String get libLocalGroupArtists => 'Nach Künstler';
  @override
  String get libLocalGroupAlbums => 'Nach Album';
  @override
  String get libLocalRemoveSafeNote =>
      'Entfernte Titel werden nur in Sona ausgeblendet; Dateien bleiben erhalten.';

  @override
  String get decimalSeparator => ',';
  @override
  String get thousandsSeparator => '.';
  @override
  String showMoreAction(int remaining) =>
      'Mehr anzeigen (${formatInt(remaining)})';
  @override
  String get statsTrackStatsTitle => 'Titelstatistiken';
  @override
  String statsLongestConsecutiveRun(int count) =>
      'Längste Wiederholung: ${formatInt(count)}-mal hintereinander';
  @override
  String get statsInsightDetailsTitle => 'Hör-Einblick';
  @override
  String get statsPreviousPeriodLabel => 'Vorheriger Zeitraum';
  @override
  String get statsRankReturning => 'ZURÜCK';
  @override
  String formatQuarterShort(int quarter, int year) => 'Q$quarter $year';
  @override
  String formatHalfYearShort(int half, int year) => 'H$half $year';
  @override
  String get statsSelectCalendarDayHint =>
      'Wähle einen Tag im Kalender aus, um eine Vorschau zu sehen.';
  @override
  String get statsInspectFullDay => 'Ganzen Tag ansehen';
  @override
  String get statsLoadErrorTitle => 'Statistiken konnten nicht geladen werden';
  @override
  String get statsLoadErrorAccountBody =>
      'Die Hördaten für dieses Konto konnten nicht geladen werden. Bitte versuche es erneut.';
  @override
  String get statsLoadErrorPeriodBody =>
      'Die Hördaten für diesen Zeitraum konnten nicht geladen werden. Bitte versuche es erneut.';
  @override
  String get sessionsEmptySearch => 'Keine Sitzungen passen zu deiner Suche.';
  @override
  String get sessionsEmptyFilters =>
      'Keine Sitzungen passen zu den ausgewählten Filtern.';
  @override
  String get sessionsEmptySearchAndFilters =>
      'Keine Sitzungen passen zu deiner Suche und den ausgewählten Filtern.';
  @override
  String get sessionsClearSearch => 'Suche leeren';
  @override
  String get sessionsClearFilters => 'Filter zurücksetzen';
  @override
  String get sessionsClearAllFilters => 'Alle Filter zurücksetzen';
  @override
  String get sessionsLoadError =>
      'Sitzungen konnten nicht geladen werden. Bitte versuche es erneut.';
  @override
  String get statsSearchTracksHint => 'Titel, Künstler oder Alben suchen...';
  @override
  String get statsSearchArtistsHint => 'Künstler suchen...';
  @override
  String get statsSearchAlbumsHint => 'Alben oder Künstler suchen...';
  @override
  String get statsNoSearchMatches => 'Keine passenden Ergebnisse.';
}
