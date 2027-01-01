part of 'app_strings.dart';

final class _FrStrings extends AppStrings {
  const _FrStrings() : super._();

  @override
  String get code => 'fr';

  @override
  String get accountTip => 'Ajoutez votre compte YouTube Music ici.';
  @override
  String get settingsTip =>
      'Activez le mode performances ici pour réduire l’utilisation des ressources.';
  @override
  String get lyricsPreview => 'Aperçu des paroles';
  @override
  String get aboutArtist => 'À propos de l’artiste';
  @override
  String get following => 'Abonné';
  @override
  String get yourLibrary => 'Votre bibliothèque';
  @override
  String get customOrder => 'Ordre personnalisé';
  @override
  String get recentOrder => 'Écoutés récemment';
  @override
  String get alphabetical => 'Alphabétique';
  @override
  String get creatorOrder => 'Créateur';

  @override
  String streamError(String? detail) {
    final text = detail ?? '';
    if (RegExp(
      r'tls handshake|handshakeexception|tlsexception|decode_error|mbedtls',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'Échec de la connexion TLS. Vérifiez vos outils DPI (GoodbyeDPI/Zapret), votre VPN/proxy ou l’analyse HTTPS de votre antivirus.';
    }
    if (RegExp(
      r'audio output did not respond|wasapi|audio device',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'La sortie audio n’a pas répondu. Sélectionnez votre périphérique de sortie dans les Paramètres puis réessayez.';
    }
    if (RegExp(
      r'auth_required|login_required|sign in|unauthorized|authenticat',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'YouTube Music n’a pas pu vérifier votre session. Reconnectez votre compte puis réessayez.';
    }
    return 'Audio indisponible. Vérifiez votre connexion et réessayez.';
  }

  @override
  String get writeFailure =>
      'Modification non confirmée. Vérifiez votre compte et vos droits d’édition.';
  @override
  String get writeSuccess => 'Playlist mise à jour';

  // Navigation
  @override
  String get navHome => 'Accueil';
  @override
  String get navExplore => 'Explorer';
  @override
  String get navLibrary => 'Bibliothèque';
  @override
  String get navDownloads => 'Téléchargements';
  @override
  String get navAnalytics => 'Statistiques';
  @override
  String get navSettings => 'Paramètres';

  @override
  String get toggleSidebarTooltip => 'Afficher/masquer le panneau latéral';
  @override
  String get newPlaylist => 'Nouvelle playlist';
  @override
  String get autoPlaylistSubtitle => 'Playlist auto';
  @override
  String get likedMusicTitle => 'Titres aimés';
  @override
  String get playlistTitleHint => 'Nom de la playlist';
  @override
  String get playlistDescHint => 'Description (facultatif)';
  @override
  String get privacyLabel => 'Confidentialité';
  @override
  String get privacyPrivate => 'Privée';
  @override
  String get privacyUnlisted => 'Non répertoriée';
  @override
  String get privacyPublic => 'Publique';
  @override
  String get createAction => 'Créer';
  @override
  String get playlistCreated => 'Playlist créée.';
  @override
  String get playlistAuthRequired =>
      'Connectez-vous avec votre compte Google pour voir votre bibliothèque YouTube Music et créer des playlists.';
  @override
  String get sidebarPlaylistsSignInHint =>
      'Connectez-vous pour charger vos playlists';
  @override
  String get exploreSubtitle => 'Nouveautés, classements et découvertes.';
  @override
  String get librarySubtitle =>
      'Vos playlists enregistrées, titres aimés et bibliothèque.';
  @override
  String get libraryNoMatchingPlaylists => 'Aucune playlist correspondante.';
  @override
  String get libraryNoPlaylistsYet =>
      'Votre bibliothèque ne contient aucune playlist.';
  @override
  String get playAll => 'Tout lire';
  @override
  String get shufflePlay => 'Aléatoire';
  @override
  String get playlistEmpty => 'Aucun titre dans cette playlist pour l’instant.';

  // Track & Card Actions
  @override
  String get actionLike => 'J’aime';
  @override
  String get actionUnlike => 'Retirer J’aime';
  @override
  String get actionDislike => 'Je n’aime pas';
  @override
  String get actionUndislike => 'Annuler Je n’aime pas';
  @override
  String get actionMore => 'Plus d’actions';
  @override
  String get actionStartMix => 'Lancer un mix';
  @override
  String get actionPlayNext => 'Lire ensuite';
  @override
  String get actionAddToQueue => 'Ajouter à la file';
  @override
  String get actionDownload => 'Télécharger';
  @override
  String get actionSaveToPlaylist => 'Enregistrer dans une playlist';
  @override
  String get actionRemoveFromQueue => 'Retirer de la file';
  @override
  String get actionGoToArtist => 'Voir l’artiste';
  @override
  String get actionPinListenAgain => 'Épingler dans « Réécouter »';
  @override
  String get actionUnpinListenAgain => 'Désépingler de « Réécouter »';
  @override
  String get actionDismissQueue => 'Vider la file';
  @override
  String get actionCopyLink => 'Copier le lien';
  @override
  String get actionPlayNow => 'Lire maintenant';
  @override
  String get toastAddedNext => 'Sera lu ensuite.';
  @override
  String get toastAddedQueue => 'Ajouté à la file.';
  @override
  String get toastRemovedFromQueue => 'Retiré de la file.';
  @override
  String get toastPinnedListenAgain => 'Épinglé dans « Réécouter ».';
  @override
  String get toastUnpinnedListenAgain => 'Retiré des favoris épinglés.';
  @override
  String get toastQueueDismissed => 'File vidée.';
  @override
  String get toastArtistUnavailable =>
      'La page de l’artiste est indisponible pour ce titre.';
  @override
  String get toastLinkCopied => 'Lien copié dans le presse-papiers.';
  @override
  String toastAddedToPlaylist(String name) => 'Enregistré dans « $name ».';
  @override
  String get noEditablePlaylists => 'Aucune playlist modifiable disponible.';

  // Repeat & Shuffle
  @override
  String get tooltipRepeatOff => 'Répétition désactivée';
  @override
  String get tooltipRepeatAll => 'Tout répéter';
  @override
  String get tooltipRepeatOne => 'Répéter ce titre';
  @override
  String get tooltipShuffle => 'Lecture aléatoire';

  // Sidebar footer & top bar
  @override
  String get offlineReadyTitle => 'Hors ligne';
  @override
  String offlineSongsSuffix(int count) =>
      count == 1 ? '• 1 titre' : '• $count titres';
  @override
  String syncStatusLine(bool authenticated, String phase, int pending) {
    if (!authenticated) {
      return 'Appareil local • Sync non configurée';
    }
    final label = switch (phase) {
      'ok' => 'Synchronisé',
      'syncing' => 'Synchronisation…',
      'error' => 'Erreur de sync',
      _ => 'Prêt',
    };
    return '$label • $pending en attente';
  }

  @override
  String get searchBarHint =>
      'Rechercher titres, artistes ou coller un lien...';
  @override
  String get searchBarHintCompact => 'Rechercher ou coller un lien...';
  @override
  String get accountConnected => 'Compte lié';
  @override
  String get accountAnonymous => 'Anonyme';
  @override
  String get navBack => 'Retour';
  @override
  String get navForward => 'Avancer';
  @override
  String get refresh => 'Actualiser';
  @override
  String get loading => 'Chargement...';
  @override
  String get retry => 'Réessayer';
  @override
  String get clear => 'Effacer';
  @override
  String get cancel => 'Annuler';
  @override
  String get close => 'Fermer';

  @override
  String greetingForHour(int hour, {String? displayName}) {
    final String base;
    if (hour < 5) {
      base = 'Écoute nocturne';
    } else if (hour < 18) {
      base = 'Bonjour';
    } else {
      base = 'Bonsoir';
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
  String get quickAccess => 'Accès rapide';
  @override
  String get loadMore => 'Charger plus';
  @override
  String get loadingMore => 'Chargement...';
  @override
  String get signInWithCookies => 'Connexion par cookies';
  @override
  String get signInWithGoogle => 'Se connecter avec Google';
  @override
  String get googleSignInWindowTitle => 'Sona — Connexion avec Google';
  @override
  String get waitingForGoogleSignIn => 'En attente de connexion Google…';
  @override
  String get googleSignInFailed => 'Échec de la connexion Google.';
  @override
  String get googleSignInUnavailable =>
      'La fenêtre de connexion Google est indisponible sur cette plateforme.';
  @override
  String get signInWithCookiesFallback => 'Connexion avec cookies';
  @override
  String get accountSignedIn => 'Connecté avec Google.';
  @override
  String get homeLoadErrorTitle => 'Impossible de charger l’accueil';
  @override
  String get homeEmptyTitle => 'Votre fil de découverte est vide';
  @override
  String homeEmptyMessage(bool signedIn) {
    return signedIn
        ? 'Actualisez pour obtenir de nouvelles recommandations ou collez un lien YouTube ci-dessus.'
        : 'Connectez-vous avec votre compte Google pour des recommandations personnalisées, ou collez un lien ci-dessus.';
  }

  @override
  String filterNoMatches(String query) =>
      'Aucun titre correspondant à « $query ».';
  @override
  String get itemAlbum => 'Album';
  @override
  String get itemArtist => 'Artiste';
  @override
  String get itemPlaylist => 'Playlist';
  @override
  String get itemTrack => 'Titre';
  @override
  String get itemVideo => 'Vidéo';
  @override
  String get scrollLeftTooltip => 'Défiler à gauche';
  @override
  String get scrollRightTooltip => 'Défiler à droite';

  // Queue Drawer
  @override
  String get queueDrawerTitle => 'File de lecture';
  @override
  String get nowPlayingSection => 'EN LECTURE';
  @override
  String get upNextSection => 'À SUIVRE';
  @override
  String get queueEmpty => 'La file est vide.';
  @override
  String get queueEmptyHint =>
      'Lancez un titre depuis l’Accueil ou collez un lien YouTube ci-dessus.';
  @override
  String get loadMoreRadio => 'Charger plus de radio';
  @override
  String get removeFromQueue => 'Retirer de la file';
  @override
  String get badgeOffline => 'Hors ligne';
  @override
  String get badgeStream => 'Stream';

  // Bottom Player Bar
  @override
  String get nothingPlaying => 'Aucune lecture';
  @override
  String get playerIdleHint =>
      'Choisissez un titre ou appuyez sur Espace pour lire';
  @override
  String get tooltipPrevious => 'Précédent (Ctrl+Gauche)';
  @override
  String get tooltipNext => 'Suivant (Ctrl+Droite)';
  @override
  String get tooltipPlayPause => 'Lecture / Pause (Espace)';
  @override
  String get tooltipLyrics => 'Paroles en direct';
  @override
  String get tooltipQueue => 'Afficher/masquer la file';
  @override
  String get tooltipMute => 'Couper / rétablir le son (M)';
  @override
  String get tooltipExpand => 'Plein écran (Échap pour fermer)';
  @override
  String get tooltipDownload => 'Télécharger hors ligne';
  @override
  String get tooltipDownloaded => 'Téléchargé';

  // Fullscreen Now Playing & Lyrics
  @override
  String get liveLyricsTitle => 'Paroles en direct';
  @override
  String get syncLabel => 'Synchro';
  @override
  String get lyricsTab => 'Paroles';
  @override
  String get playerTab => 'Lecteur';
  @override
  String get lyricsStartTrackHint =>
      'Lancez un titre pour afficher les paroles synchronisées.';
  @override
  String get lyricsNotFound => 'Aucune parole trouvée pour ce titre.';
  @override
  String get lyricsInstrumental => 'Titre instrumental';
  @override
  String get lyricsBackToCurrentLine => 'Retour à la ligne active';
  @override
  String get lyricsTranslateModeOriginal => 'Original';
  @override
  String get lyricsTranslateModeBoth => 'Les deux';
  @override
  String get lyricsTranslateModeTranslated => 'Traduit';
  @override
  String get lyricsTranslateTooltip => 'Traduire les paroles';
  @override
  String get lyricsTranslating => 'Traduction…';
  @override
  String get lyricsTranslationUnavailable => 'Traduction indisponible';

  // Downloads Screen
  @override
  String get cancelDownload => 'Annuler';
  @override
  String downloadProgress(int count, int total) =>
      '$count / $total téléchargés';
  @override
  String downloadSkipped(int count) => '$count déjà enregistrés';
  @override
  String downloadFailedCount(int count) => '$count en échec';
  @override
  String get downloadAll => 'Tout télécharger';
  @override
  String get downloadPageError =>
      'Impossible de charger toute la liste. Réessayez.';
  @override
  String get downloadQueued => 'Ajouté aux téléchargements.';
  @override
  String get downloadsSubtitle =>
      'Tout ce que vous pouvez écouter hors ligne se trouve ici.';
  @override
  String get playAllOffline => 'Lire hors ligne';
  @override
  String get clearAllDownloads => 'Tout effacer';
  @override
  String get clearAllConfirmTitle =>
      'Effacer tous les téléchargements hors ligne ?';
  @override
  String get clearAllConfirmBody =>
      'Tous les fichiers audio téléchargés et les entrées locales seront supprimés du disque.';
  @override
  String get downloadsTotalSize => 'Taille totale';
  @override
  String get quickDownloadTitle => 'Téléchargement rapide';
  @override
  String get quickDownloadSubtitle =>
      'Téléchargez directement via un ID vidéo ou un lien YouTube';
  @override
  String get videoIdInputHint => 'ID vidéo ou lien YouTube (ex. RAut3N1uZul)';
  @override
  String get downloadAction => 'Télécharger';
  @override
  String get activeDownloads => 'Téléchargements actifs';
  @override
  String get pauseAll => 'Tout suspendre';
  @override
  String get resumeAll => 'Tout reprendre';
  @override
  String get downloadingLabel => 'Téléchargement…';
  @override
  String get pausedLabel => 'En pause';
  @override
  String get failedLabel => 'Échec';
  @override
  String failedWithReason(String reason) => 'Échec — $reason';
  @override
  String get offlineLibrary => 'Bibliothèque hors ligne';
  @override
  String get colSong => 'Titre';
  @override
  String get colQuality => 'Qualité';
  @override
  String get colSize => 'Taille';
  @override
  String get colAction => 'Action';
  @override
  String get playOffline => 'Lire hors ligne';
  @override
  String get pause => 'Pause';
  @override
  String get resume => 'Reprendre';
  @override
  String get delete => 'Supprimer';
  @override
  String get downloadsEmptyTitle => 'Aucun titre hors ligne';
  @override
  String get downloadsEmptyBody =>
      'Téléchargez n’importe quel titre depuis l’Accueil ou la barre de lecture.';
  @override
  String trackCountLabel(int count) => count == 1 ? '1 titre' : '$count titres';

  // Analytics Screen
  @override
  String get analyticsTitle => 'Statistiques d’écoute';
  @override
  String get analyticsSubtitle =>
      'Vos habitudes, vos favoris et votre rythme d’écoute.';
  @override
  String get range7d => '7 jours';
  @override
  String get range30d => '30 jours';
  @override
  String get rangeAll => 'Tout';
  @override
  String get kpiTotalTime => 'Durée totale';
  @override
  String get kpiSessions => 'Sessions';
  @override
  String get kpiStreak => 'Série';
  @override
  String get kpiCompletion => 'Complétion';
  @override
  String streakValue(int days) => days == 1 ? '1 jour' : '$days jours';
  @override
  String kpiUniqueTracks(int n) =>
      n == 1 ? '1 titre unique' : '$n titres uniques';
  @override
  String kpiUniqueArtists(int n) => n == 1 ? '1 artiste' : '$n artistes';
  @override
  String get kpiConsecutiveDays => 'jours consécutifs';
  @override
  String kpiSkippedOffline(int skips, int offline) =>
      '$offline hors ligne · $skips passés';
  @override
  String get dailyListeningChart => 'Écoute quotidienne';
  @override
  String get listeningByAccountTitle => 'Écoute par compte';
  @override
  String listeningByAccountSubtitle(int count) =>
      count == 1 ? '1 compte enregistré' : '$count comptes enregistrés';
  @override
  String get accountActiveBadge => 'Actif';
  @override
  String get unknownOrRemovedAccounts => 'Comptes inconnus ou supprimés';
  @override
  String get sortByTime => 'Durée';
  @override
  String get sortByPlays => 'Écoutes';
  @override
  String peakLabel(String formatted) => 'Pic $formatted';
  @override
  String get minutesAxisLabel => 'minutes';
  @override
  String get dailyListeningEmpty =>
      'Aucune écoute quotidienne enregistrée sur cette période.';
  @override
  String get topTracks => 'Titres les plus écoutés';
  @override
  String get topArtists => 'Artistes les plus écoutés';
  @override
  String get recentSessions => 'Sessions récentes';
  @override
  String get recentSessionsPreviousPage => 'Page précédente';
  @override
  String get recentSessionsNextPage => 'Page suivante';
  @override
  String get clearAllDataTitle => 'Effacer toutes les données';
  @override
  String get clearAllDataSubtitle =>
      'Supprime définitivement tout l’historique d’écoute et les statistiques de cet appareil.';
  @override
  String get clearAllDataButton => 'Effacer toutes les données';
  @override
  String get clearAllDataDialogTitle => 'Confirmer la suppression ?';
  @override
  String get clearAllDataDialogMessage =>
      'Voulez-vous vraiment supprimer tout l’historique d’écoute et les statistiques ? Cette action est irréversible.';
  @override
  String get clearAllDataConfirm => 'Tout supprimer';
  @override
  String get clearAllDataSuccessToast =>
      'Historique d’écoute et statistiques supprimés.';
  @override
  String get noTracksPlayed => 'Aucun titre écouté pour l’instant.';
  @override
  String get noArtistsRecorded => 'Aucun artiste enregistré pour l’instant.';
  @override
  String get noSessionsYet => 'Aucune session sur cette période.';
  @override
  String playsCount(int count) => count == 1 ? '1 écoute' : '$count écoutes';
  @override
  String minutesUnit(int mins) => '$mins min';

  @override
  String outcomeLabel(String outcome) {
    return switch (outcome.trim().toLowerCase()) {
      'open' => 'En cours',
      'completed' => 'Terminée',
      'skipped' => 'Passée',
      'replaced' => 'Remplacée',
      'interrupted' => 'Interrompue',
      'error' => 'Erreur',
      _ => outcome.toUpperCase(),
    };
  }

  // Settings Screen
  @override
  String get settingsSubtitle =>
      'Audio, langue et synchronisation multi-appareils.';
  @override
  String get eqSectionTitle => 'Égaliseur 10 bandes';
  @override
  String get enabledLabel => 'Activé';
  @override
  String get eqPresetCustom => 'Personnalisé';
  @override
  String get eqResetFlat => 'Réinitialiser';

  @override
  String eqPresetLabel(String englishName) => switch (englishName) {
    'Flat' => 'Neutre',
    'Bass Boost' => 'Basses +',
    'Vocal' => 'Voix',
    'Acoustic' => 'Acoustique',
    'Electronic' => 'Électro',
    'Late Night' => 'Nuit',
    _ => englishName,
  };

  @override
  String get generalSectionTitle => 'Général';
  @override
  String get languageTitle => 'Langue';
  @override
  String get languageLabel => 'Langue d’affichage';
  @override
  String get loudnessTitle => 'Normalisation du volume';
  @override
  String loudnessSubtitle(double trimDb) {
    final sign = trimDb >= 0 ? '+' : '';
    return 'Équilibre le volume entre les titres ($sign${trimDb.toStringAsFixed(1)} dB)';
  }

  @override
  String get ytAccountTitle => 'Compte YouTube Music';
  @override
  String get youtubeListeningHistory => 'Historique d’écoute YouTube Music';
  @override
  String get switchAccount => 'Changer de compte';
  @override
  String get addAccount => 'Ajouter un compte';
  @override
  String get activeAccount => 'Actif';
  @override
  String get removeAccount => 'Se déconnecter du compte';
  @override
  String get switchingAccount => 'Changement de compte…';
  @override
  String get accountChangeFailed => 'Impossible de mettre à jour le compte.';
  @override
  String savedAccountName(int number) => 'Compte YouTube Music $number';

  @override
  String get importCookies => 'Importer des cookies';
  @override
  String get signOut => 'Déconnexion';
  @override
  String get cookieDialogTitle => 'Importer des cookies YouTube Music';
  @override
  String get cookieDialogHint =>
      'Collez l’en-tête Cookie de music.youtube.com (doit inclure SAPISID ou __Secure-3PAPISID). Stocké uniquement dans le coffre sécurisé du système.';
  @override
  String get saveCookies => 'Enregistrer';
  @override
  String get cookiesSaved => 'Cookies enregistrés en toute sécurité.';
  @override
  String get cookiesFailed => 'Échec de l’import des cookies.';
  @override
  String recreateEngineLabel(int instanceId) =>
      'Redémarrer le moteur (mpv #$instanceId)';
  @override
  String get copyDiagnosticsLabel => 'Copier les journaux de diagnostic';
  @override
  String get diagnosticsCopiedToast =>
      'Journaux copiés (sans cookies, jetons ni données de compte).';

  @override
  String get audioOutputTitle => 'Périphérique de sortie audio';
  @override
  String get audioOutputEmpty => 'En attente des périphériques audio...';
  @override
  String get audioDeviceSystemDefault => 'Par défaut du système';

  @override
  String get syncSectionTitle => 'Synchronisation PocketBase';
  @override
  String get syncSectionSubtitle =>
      'Votre historique et vos réglages restent synchronisés entre appareils.';
  @override
  String get syncConnected => 'Connecté';
  @override
  String get syncLocalOnly => 'Local';
  @override
  String get serverUrlLabel => 'URL du serveur';
  @override
  String get saveUrl => 'Enregistrer';
  @override
  String get saveUrlOk => 'URL du serveur enregistrée.';
  @override
  String get testConnection => 'Tester';
  @override
  String get testConnectionOk => 'Connexion réussie.';
  @override
  String get emailLabel => 'E-mail';
  @override
  String get passwordLabel => 'Mot de passe';
  @override
  String get signIn => 'Connexion';
  @override
  String get signInOk => 'Connecté.';
  @override
  String get autoSyncTitle => 'Synchronisation auto';
  @override
  String get syncNow => 'Synchroniser';
  @override
  String get syncNowOk => 'Synchronisation terminée.';
  @override
  String get syncing => 'Synchronisation…';
  @override
  String get thisDeviceLabel => 'Cet appareil';
  @override
  String pendingEventsLabel(int count) => 'Événements en attente : $count';
  @override
  String get watchtimeGateTitle => 'Rapport de durée (Dev)';
  @override
  String get debugModeHint =>
      'Lancez avec --dart-define=UI=debug pour l’atelier de diagnostic.';

  @override
  String linkResolving(String kind) => 'Résolution du lien ($kind)...';
  @override
  String linkPlaying(String id) => 'Lecture : $id';
  @override
  String get unknownArtist => 'Artiste inconnu';

  @override
  Map<String, String> get _exactShelfTitles => const {
    'quick picks': 'Sélections rapides',
    'speed dial': 'Accès rapide',
    'listen again': 'Réécouter',
    'song mixes': 'Mixes de titres',
    'mixed for you': 'Mixes pour vous',
    'daily mixes': 'Mixes du jour',
    'mood mixes': 'Mixes d’ambiance',
    'energy mixes': 'Mixes énergie',
    'chill mixes': 'Mixes détente',
    'relax mixes': 'Mixes relaxation',
    'workout mixes': 'Mixes sport',
    'focus mixes': 'Mixes concentration',
    'commute mixes': 'Mixes trajet',
    'party mixes': 'Mixes fête',
    'sleep mixes': 'Mixes sommeil',
    'romance mixes': 'Mixes romance',
    'start radio from a song': 'Lancer une radio à partir d’un titre',
    'forgotten favorites': 'Favoris oubliés',
    'long listens': 'Écoutes longues',
    'from your library': 'Depuis votre bibliothèque',
    'from the community': 'De la communauté',
    'trending': 'Tendances',
    'trending songs': 'Titres tendance',
    'trending songs for you': 'Titres tendance pour vous',
    'trending music videos': 'Clips tendance',
    'trending shorts': 'Shorts tendance',
    'recommended music videos': 'Clips recommandés',
    'recommended albums': 'Albums recommandés',
    'recommended radios': 'Radios recommandées',
    'recommended artists': 'Artistes recommandés',
    'recommended playlists': 'Playlists recommandées',
    'recommended for you': 'Recommandé pour vous',
    'music videos for you': 'Clips pour vous',
    'albums for you': 'Albums pour vous',
    'playlists for you': 'Playlists pour vous',
    'episodes for you': 'Épisodes pour vous',
    'shows for you': 'Émissions pour vous',
    'podcasts for you': 'Podcasts pour vous',
    'picked for you': 'Choisi pour vous',
    'your favorites': 'Vos favoris',
    'all-time favorites': 'Favoris de toujours',
    'new releases': 'Nouveautés',
    'new albums & singles': 'Nouveaux albums et singles',
    'new albums and singles': 'Nouveaux albums et singles',
    'new music videos': 'Nouveaux clips',
    'fresh finds': 'Nouvelles trouvailles',
    'new & notable': 'Nouveautés remarquées',
    'charts': 'Classements',
    'top charts': 'Meilleurs classements',
    'top songs': 'Titres populaires',
    'top music videos': 'Clips populaires',
    'top episodes': 'Épisodes populaires',
    'top artists': 'Artistes populaires',
    'global top songs': 'Top titres mondial',
    'daily top music videos': 'Top clips du jour',
    'weekly top songs': 'Top titres de la semaine',
    "today's biggest hits": 'Les plus gros hits du jour',
    'moods & genres': 'Ambiances et genres',
    'moods and genres': 'Ambiances et genres',
    'covers and remixes': 'Reprises et remixes',
    'covers & remixes': 'Reprises et remixes',
    'live performances': 'Performances live',
    'live concerts': 'Concerts en direct',
    'official videos': 'Clips officiels',
    'fans might also like': 'Les fans aiment aussi',
    'similar artists': 'Artistes similaires',
    'related artists': 'Artistes associés',
    'you might also like': 'Vous aimerez peut-être',
    'artists to watch': 'Artistes à suivre',
    'more from this artist': 'Plus de cet artiste',
    'featured on': 'Présent sur',
    'community playlists': 'Playlists de la communauté',
    'featured playlists': 'Playlists à la une',
    'songs': 'Titres',
    'videos': 'Vidéos',
    'albums': 'Albums',
    'albums & singles': 'Albums et singles',
    'singles': 'Singles',
    'singles & eps': 'Singles et EP',
    'artists': 'Artistes',
    'playlists': 'Playlists',
    'episodes': 'Épisodes',
    'podcasts': 'Podcasts',
    'profiles': 'Profils',
    'other versions': 'Autres versions',
    'other performances': 'Autres interprétations',
    'throwbacks': 'Rétro',
    'classics': 'Classiques',
    'energize': 'Énergie',
    'feel good': 'Bonne humeur',
    'workout': 'Sport',
    'focus': 'Concentration',
    'relax': 'Détente',
    'chill': 'Calme',
    'commute': 'Trajet',
    'party': 'Fête',
    'romance': 'Romance',
    'sleep': 'Sommeil',
    'sad': 'Triste',
    'keep listening': 'Continuer l’écoute',
    'your mixes': 'Vos mixes',
    'mixes for you': 'Mixes pour vous',
    'replay': 'Réécouter',
    'on repeat': 'En boucle',
    'your top songs': 'Vos titres préférés',
    'your favorite artists': 'Vos artistes préférés',
    'favorites': 'Favoris',
    'recently played': 'Écoutés récemment',
    'recently added': 'Ajoutés récemment',
    'discover': 'Découvrir',
    'music videos': 'Clips vidéo',
    'songs for you': 'Titres pour vous',
    'artists for you': 'Artistes pour vous',
    'videos for you': 'Vidéos pour vous',
    'radios for you': 'Radios pour vous',
    'quick picks for you': 'Sélection rapide pour vous',
    'new releases for you': 'Nouveautés pour vous',
    'popular songs': 'Titres populaires',
    'popular albums': 'Albums populaires',
    'popular releases': 'Sorties populaires',
    'popular playlists': 'Playlists populaires',
    'popular artists': 'Artistes populaires',
    'popular music videos': 'Clips populaires',
    'latest releases': 'Dernières sorties',
    'new singles': 'Nouveaux singles',
    'new albums': 'Nouveaux albums',
    'new playlists': 'Nouvelles playlists',
    'top albums': 'Meilleurs albums',
    'top playlists': 'Meilleures playlists',
    'top tracks': 'Meilleurs titres',
    'top videos': 'Meilleures vidéos',
    'viral songs': 'Titres viraux',
    'viral hits': 'Hits viraux',
    'rising artists': 'Artistes émergents',
    'discography': 'Discographie',
    'compilations': 'Compilations',
    'appears on': 'Apparaît sur',
    'based on your listening': 'Basé sur vos écoutes',
    'music to get you started': 'Pour bien commencer',
    'listen to this': 'À écouter',
    'hits': 'Hits',
    'chill out': 'Détente',
    'feel-good music': 'Musique feel-good',
    'late night vibes': 'Ambiance nocturne',
    'soothing tunes': 'Mélodies apaisantes',
  };

  @override
  Map<String, String> get _exactMixItemTitles => const {
    'my supermix': 'Mon Supermix',
    'discover mix': 'Mix découverte',
    'new release mix': 'Mix nouveautés',
    'replay mix': 'Mix à réécouter',
    'archive mix': 'Mix d’archives',
    'liked music': 'Titres aimés',
    'episodes for later': 'Épisodes à écouter plus tard',
  };

  @override
  String get itemSingle => 'Single';
  @override
  String get itemPodcast => 'Podcast';
  @override
  String get itemEpisode => 'Épisode';

  @override
  String _formatSimilarTo(String target) => 'Similaires à $target';
  @override
  String _formatBecauseListened(String target) =>
      'Parce que vous avez écouté $target';
  @override
  String _formatMoreFrom(String target) => 'Plus de $target';
  @override
  String _formatMoreLike(String target) => 'Plus comme $target';
  @override
  String _formatStartRadioFrom(String target) =>
      'Lancer une radio avec $target';
  @override
  String _formatTrendingIn(String place) => 'Tendances : $place';
  @override
  String _formatTopSongsIn(String place) => 'Top titres : $place';
  @override
  String _formatGenreMixes(String genre) => 'Mixes $genre';
  @override
  String _formatInspiredBy(String target) => 'Inspiré par $target';
  @override
  String _formatPlaylistsFeaturing(String target) => 'Playlists avec $target';
  @override
  String _formatMyMix(String number) => 'Mon Mix $number';
  @override
  String _formatSubtitleSongs(String count, int? numericCount) =>
      numericCount == 1 ? '$count titre' : '$count titres';
  @override
  String _formatSubtitleVideos(String count, int? numericCount) =>
      numericCount == 1 ? '$count vidéo' : '$count vidéos';
  @override
  String _formatSubtitleEpisodes(String count, int? numericCount) =>
      numericCount == 1 ? '$count épisode' : '$count épisodes';
  @override
  String _formatSubtitlePlays(String count) => '$count écoutes';
  @override
  String _formatSubtitleViews(String count) => '$count vues';
  @override
  String _formatSubtitleSubscribers(String count) => '$count abonnés';
  @override
  String _formatSubtitleMonthlyAudience(String count) =>
      '$count auditeurs mensuels';

  @override
  String localizeMoodChip(String rawLabel) {
    final trimmed = rawLabel.trim();
    return switch (trimmed.toLowerCase()) {
      'all' => 'Tout',
      'deep cuts' => 'Pépites',
      'popular' => 'Populaire',
      'familiar' => 'Connus',
      'familiar songs' => 'Titres connus',
      'discover' => 'Découvrir',
      'romance' => 'Romance',
      'energize' => 'Énergie',
      'workout' => 'Sport',
      'relax' => 'Détente',
      'focus' => 'Concentration',
      'party' => 'Fête',
      'commute' => 'Trajet',
      'sad' => 'Triste',
      'feel good' => 'Bonne humeur',
      'sleep' => 'Sommeil',
      _ => trimmed,
    };
  }

  // Player Page & Autoplay
  @override
  String get playerTabUpNext => 'À SUIVRE';
  @override
  String get playerTabLyrics => 'PAROLES';
  @override
  String get playerTabRelated => 'SIMILAIRES';
  @override
  String get playingFromLabel => 'Lecture depuis :';
  @override
  String get queueTrackAdded => 'Ajouté';
  @override
  String get saveQueueButton => 'Enregistrer';
  @override
  String get autoplayTitle => 'Lecture automatique';
  @override
  String get autoplaySubtitle =>
      'Ajoute des titres similaires à la fin de la file.';
  @override
  String get autoplayOnBanner => 'Lecture automatique activée';
  @override
  String get autoplayOffHint =>
      'Lecture automatique désactivée — seuls les titres de la file seront lus.';
  @override
  String get toastAddedQueueAutoplayOff =>
      'Ajouté à la file • Lecture auto désactivée';
  @override
  String get relatedLoading => 'Chargement des contenus similaires...';
  @override
  String get relatedEmpty => 'Aucun contenu similaire trouvé pour ce titre.';
  @override
  String get chipAllFallback => 'Tout';
  @override
  String get playlistLabel => 'Playlist';
  @override
  String get albumLabel => 'Album';
  @override
  String get artistLabel => 'Artiste';

  // Profile Settings
  @override
  String get profileSectionTitle => 'Profil';
  @override
  String profileSectionSubtitle(String service) =>
      'Utilisez votre nom et photo $service ou créez un profil personnalisé.';
  @override
  String get profileSourceCustom => 'Profil personnalisé';
  @override
  String profileSource(String service) => 'Compte $service';
  @override
  String get profileDisplayNameLabel => 'Nom affiché';
  @override
  String profileDisplayNameHint(String service) =>
      'Laissez vide pour utiliser votre nom $service';
  @override
  String get profileAvatarUrlLabel => 'Chemin d’image ou URL';
  @override
  String get profileAvatarUrlHint =>
      'Choisissez une image locale ou collez une URL https://...';
  @override
  String get profileChoosePhoto => 'Choisir une photo';
  @override
  String get profileSave => 'Enregistrer';
  @override
  String profileReset(String service) => 'Rétablir le profil $service';
  @override
  String get profileSavedToast => 'Paramètres du profil enregistrés.';
  @override
  String profileResetToast(String service) =>
      'Votre profil $service est de nouveau utilisé.';
  @override
  String get profilePhotoUpdatedToast => 'Photo de profil mise à jour.';
  @override
  String get profilePickerUnavailable =>
      'Le sélecteur de fichiers est indisponible sur cette plateforme ; collez une URL d’image.';

  // Watch-History Reporting
  @override
  String get reportYtHistoryTitle => 'Signaler à l’historique YouTube';
  @override
  String get reportYtHistorySubtitle =>
      'Ajoute les titres écoutés à votre historique YouTube Music afin d’adapter vos recommandations.';

  // Media mode & layout
  @override
  String get toastDislikedUpdated =>
      'Je n’aime pas · Recommandations mises à jour';
  @override
  String get mediaModeSong => 'Titre';
  @override
  String get mediaModeVideo => 'Vidéo';
  @override
  String get mediaVideoUnavailable =>
      'Aucun flux vidéo disponible pour ce titre';
  @override
  String get videoLoadFailed => 'Vidéo indisponible';
  @override
  String get heatwaveTitle => 'Effets d’arrière-plan GPU';
  @override
  String get playerBarLayoutTitle => 'Barre de lecture';
  @override
  String get playerBarLayoutSubtitle =>
      'Choisissez l’agencement des contrôles et des infos du titre.';
  @override
  String get sidebarPlaylistLayoutTitle => 'Playlists latérales';
  @override
  String get sidebarPlaylistLayoutSubtitle =>
      'Affichez des pochettes carrées ou un texte compact dans le panneau latéral.';
  @override
  String get layoutYouTubeMusic => 'Style YouTube Music';
  @override
  String get layoutCenteredPlayer => 'Disposition centrée';
  @override
  String get layoutArtworkSidebar => 'Style pochettes';
  @override
  String get heatwaveSubtitle =>
      'Active les vagues animées sur l’Accueil et dans l’écran En lecture.';

  // Search
  @override
  String get searchFilterAll => 'Tout';
  @override
  String get searchFilterSongs => 'Titres';
  @override
  String get searchFilterVideos => 'Vidéos';
  @override
  String get searchFilterAlbums => 'Albums';
  @override
  String get searchFilterArtists => 'Artistes';
  @override
  String get searchFilterPlaylists => 'Playlists';
  @override
  String get searchTopResult => 'Meilleur résultat';
  @override
  String get searchShowingResultsFor => 'Résultats affichés pour :';
  @override
  String get searchInsteadFor => 'Rechercher plutôt :';
  @override
  String get searchDidYouMean => 'Essayez avec cette orthographe :';
  @override
  String get searchRecentTitle => 'Recherches récentes';
  @override
  String searchResultsTitle(String query) => 'Résultats pour « $query »';
  @override
  String searchEmptyMessage(String query) =>
      'Aucun résultat YouTube Music pour « $query ».';
  @override
  String get searchStartHint =>
      'Saisissez un titre, artiste, album ou une vidéo ci-dessus puis appuyez sur Entrée.';
  @override
  String get actionUndo => 'Annuler';
  @override
  String get playAction => 'Lire';
  @override
  String get actionSwipeRemove => 'Retirer';
  @override
  String toastQueueRemoved(String title) => '« $title » retiré de la file';
  @override
  String get toastSyncCompleted => 'Synchronisation terminée';

  // Appearance & Performance
  @override
  String get appearancePerformanceTitle => 'Apparence et performances';
  @override
  String get performanceModeTitle => 'Mode performances';
  @override
  String get performanceModeSubtitle =>
      'Désactive les shaders et animations en direct pour minimiser l’utilisation GPU en jeu.';
  @override
  String get pauseUnfocusedAnimationsTitle => 'Mettre en pause hors focus';
  @override
  String get pauseUnfocusedAnimationsSubtitle =>
      'Réduit la charge GPU lorsque la fenêtre n’est pas active. Désactivez pour un second écran.';
  @override
  String get startupAnimationTitle => 'Animation de démarrage';
  @override
  String get startupAnimationSubtitle =>
      'Affiche l’animation d’ouverture au lancement de Sona.';

  // Artist Page
  @override
  String get showAllAction => 'Tout afficher';
  @override
  String get loadMoreResults => 'Charger plus de résultats';
  @override
  String get artistTopSongs => 'Titres populaires';
  @override
  String get artistShuffle => 'Aléatoire';
  @override
  String get artistRadio => 'Radio';
  @override
  String get artistAbout => 'À propos';

  // Updates
  @override
  String get updatesTitle => 'À propos et mises à jour';
  @override
  String updateCurrentVersion(String version) => 'Version actuelle : v$version';
  @override
  String get openSourceLicenses => 'Licences open source';
  @override
  String get licenseLegalese =>
      'Copyright (C) 2026 Contributeurs de Sona · GNU GPL v3.0 uniquement · Sans garantie.';
  @override
  String get updateCheck => 'Vérifier les mises à jour';
  @override
  String get updateChecking => 'Recherche de mises à jour…';
  @override
  String get updateUpToDate => 'Sona est à jour';
  @override
  String updateAvailable(String version) =>
      'Nouvelle version disponible : v$version';
  @override
  String updateAvailablePatch(String version, String sizeLabel) =>
      'Nouvelle version disponible : v$version · correctif rapide ~$sizeLabel';
  @override
  String get updateAction => 'Mettre à jour';
  @override
  String get updateNow => 'Mettre à jour';
  @override
  String get updateWhatsNew => 'Nouveautés';
  @override
  String get updateSkipVersion => 'Ignorer cette version';
  @override
  String get updateDismiss => 'Fermer la bannière';
  @override
  String updateDownloading(int percent) => 'Téléchargement… $percent%';
  @override
  String updateDownloadingPatch(int percent, String sizeLabel) =>
      'Téléchargement du correctif… $percent% (~$sizeLabel)';
  @override
  String get updateInstalling => 'Lancement de l’installation…';
  @override
  String get updateApplyingPatch => 'Application de la mise à jour rapide…';
  @override
  String get updatePatchFailedNotice =>
      'La mise à jour rapide a échoué et Sona a restauré l’état précédent en toute sécurité. Réessayez avec l’installeur complet.';
  @override
  String get updateRetryFullInstaller => 'Utiliser l’installeur complet';
  @override
  String updateCompletedToast(String version) => 'Sona mis à jour en v$version';
  @override
  String get updateRepositoryMissing =>
      'Le dépôt de mises à jour n’est pas configuré.';
  @override
  String get updateCheckFailed =>
      'Impossible de vérifier les mises à jour. Réessayez plus tard.';
  @override
  String get updateDownloadFailed =>
      'Impossible de télécharger la mise à jour. Réessayez.';
  @override
  String get updateInstallFailed =>
      'Impossible de lancer l’installeur. Réessayez.';
  @override
  String get updateWindowsOnly =>
      'Les mises à jour intégrées sont disponibles sous Windows.';
  @override
  String get artistLoadErrorTitle =>
      'Impossible de charger la page de l’artiste';
  @override
  String get removeFromHistoryTooltip => 'Retirer de l’historique';
  @override
  String get clearSearchHistory => 'Effacer l’historique';
  @override
  String get deletePlaylist => 'Supprimer la playlist';
  @override
  String confirmPlaylistDeletion(String title, String provider) =>
      'Supprimer « $title » de votre compte $provider ?';
  @override
  String get playlistNeedsEdit =>
      'Playlist créée. Ouvrez-la pour réessayer d’enregistrer les détails.';
  @override
  String get playlistDeleted => 'Playlist supprimée.';
  @override
  String get editPlaylist => 'Modifier la playlist';
  @override
  String get chooseCover => 'Choisir une pochette';
  @override
  String get playlistCoverLocalHint =>
      'Visible uniquement dans ce profil Sona sur cet appareil. Glissez-déposez une image ou un GIF.';
  @override
  String get dropCoverHint => 'Déposez une image ou un GIF ici';
  @override
  String get playlistLinkLabel => 'Lien de la playlist';
  @override
  String get copyLinkAction => 'Copier';
  @override
  String get copiedAction => 'Copié';
  @override
  String get playlistLinkCopied => 'Lien de la playlist copié.';
  @override
  String get unsupportedCoverFormat =>
      'Fichier non pris en charge. Déposez une image PNG, JPG, WebP ou GIF.';
  @override
  String get coverSaveFailed => 'Impossible d’enregistrer la pochette.';
  @override
  String get hourlyListening => 'Écoute par heure';
  @override
  String get allListeningAccounts => 'Tous les comptes';
  @override
  String get listeningAccountFilter => 'Filtrer les statistiques par compte';
  @override
  String get searchHistoryNoMatch => 'Aucune recherche correspondante';
  @override
  String get playlistDropNetwork =>
      'Vérifiez la connexion et réessayez d’ajouter le titre.';
  @override
  String get playlistDropAuth =>
      'Vérifiez le compte connecté et les droits sur cette playlist.';
  @override
  String get playlistDropFailure =>
      'Ajout impossible. Choisis une playlist modifiable ou vérifie ton compte.';
  @override
  String get playlistReadOnly => 'Playlist en lecture seule';
  @override
  String hotkeyAlternative(String keys) => 'Essaie $keys';
  @override
  String get searchHistoryEmpty => 'Aucun historique de recherche';
  @override
  String get actionPinToSidebar => 'Épingler dans la barre latérale';
  @override
  String get actionUnpinFromSidebar => 'Désépingler de la barre latérale';
  @override
  String toastPinnedToSidebar(String title) =>
      '« $title » épinglée dans la barre latérale';
  @override
  String toastUnpinnedFromSidebar(String title) =>
      '« $title » retirée de la barre latérale';
  @override
  String get undoAction => 'Annuler';
  @override
  String get tooltipPlayPlaylist => 'Lire la playlist';

  @override
  String get removePlaylistItem => 'Retirer de la playlist';
  @override
  String get follow => 'Suivre';
  @override
  String get unfollow => 'Ne plus suivre';
  @override
  String get albumUnavailable =>
      'Les informations de l’album sont indisponibles.';
  @override
  String get openAlbum => 'Ouvrir l’album';

  // Theme Color
  @override
  String get themeColorTitle => 'Couleur du thème';
  @override
  String get themeColorSubtitle =>
      'Adaptez l’accentuation à la pochette en cours ou gardez une couleur fixe.';
  @override
  String get themeModeDynamic => 'Dynamique (Pochette)';
  @override
  String get themeModeStatic => 'Couleur fixe';

  // Feedback
  @override
  String get feedbackTitle => 'Commentaires';
  @override
  String get feedbackSubtitle =>
      'Partagez des bugs, idées ou suggestions pour améliorer Sona.';
  @override
  String get feedbackButton => 'Commentaires';
  @override
  String get feedbackDialogTitle => 'Envoyer un avis';
  @override
  String get feedbackCategoryLabel => 'Catégorie';
  @override
  String get feedbackTypeBug => 'Signaler un bug';
  @override
  String get feedbackTypeFeature => 'Nouvelle fonction';
  @override
  String get feedbackTypeSuggestion => 'Suggestion';
  @override
  String get feedbackTypeOther => 'Autre';
  @override
  String get feedbackMessageLabel => 'Message';
  @override
  String get feedbackMessageHint =>
      'Expliquez ce qui s’est passé ou ce que vous aimeriez voir...';
  @override
  String feedbackMessageMinHint(int min) => 'Minimum $min caractères';
  @override
  String get feedbackContactLabel =>
      'Contact (facultatif — Discord, GitHub ou e-mail)';
  @override
  String get feedbackContactHint => '@pseudo ou nom@exemple.fr';
  @override
  String get feedbackPrivacyNotice =>
      'Seuls votre message, la version de l’app et celle du système sont envoyés. Aucune donnée de compte, jeton ou historique n’est inclus.';
  @override
  String get feedbackPreferGitHub => 'Vous préférez GitHub Issues ?';
  @override
  String get feedbackSubmit => 'Envoyer';
  @override
  String get feedbackSending => 'Envoi...';
  @override
  String get feedbackSentToast => 'Avis envoyé. Merci !';
  @override
  String get feedbackGitHubLinkCopiedToast =>
      'Lien GitHub Issues copié dans le presse-papiers.';
  @override
  String feedbackCooldownRemaining(int minutes) => minutes == 1
      ? 'Vous pourrez renvoyer un avis dans 1 minute.'
      : 'Vous pourrez renvoyer un avis dans $minutes minutes.';

  // Sign-In Screen
  @override
  String get signInTitle => 'Connexion';
  @override
  String get continueWithGoogle => 'Continuer avec Google';

  // Smooth Pause/Resume Fade
  @override
  String get smoothPauseFadeTitle => 'Fondu fluide pause/reprise';
  @override
  String get smoothPauseFadeSubtitle =>
      'Atténue ou rétablit doucement le volume sur 150 ms lors d’une pause ou reprise.';

  // Discord Rich Presence
  @override
  String get discordRpcTitle => 'Discord Rich Presence';
  @override
  String get discordRpcSubtitle =>
      'Affichez votre écoute en cours sur votre profil Discord via IPC local.';
  @override
  String get discordRpcEnableTitle => 'Activer Discord Rich Presence';
  @override
  String get discordRpcEnableSubtitle =>
      'Affiche titre, artiste, pochette et durée écoulée lorsque Discord est ouvert.';
  @override
  String get discordRpcShowPausedTitle => 'Afficher en pause';
  @override
  String get discordRpcShowPausedSubtitle =>
      'Conserve le titre visible avec une mention Pause au lieu d’effacer le statut.';
  @override
  String get discordRpcListenButtonTitle =>
      'Afficher le bouton « Écouter sur YouTube Music »';
  @override
  String get discordRpcListenButtonSubtitle =>
      'Ajoute un bouton de lien direct vers le titre YouTube Music en cours.';
  @override
  String get discordRpcAppIdLabel => 'ID d’application Discord (facultatif)';
  @override
  String get discordRpcAppIdHint => 'ex. 1234567890123456789';
  @override
  String get discordRpcAppIdSave => 'Enregistrer l’ID';
  @override
  String get discordRpcAppIdSaved => 'ID d’application Discord enregistré.';
  @override
  String get discordRpcStatusConnected => 'Connecté à Discord';
  @override
  String get discordRpcStatusWaiting => 'En attente de Discord';
  @override
  String get discordRpcVisibilityHint =>
      'Dans Discord, vérifiez que vous n’êtes pas Invisible et que le partage d’activité est activé.';
  @override
  String get discordRpcUnconfiguredNote =>
      'Aucun ID d’application Discord n’est intégré à cette version. Saisissez le vôtre depuis le Discord Developer Portal.';

  // ListenBrainz Scrobbling
  @override
  String get scrobblingTitle => 'Intégrations et Scrobbling';
  @override
  String get scrobblingSubtitle =>
      'Envoyez vos écoutes vers ListenBrainz par profil avec file hors ligne.';
  @override
  String get listenBrainzEnableTitle => 'Activer le scrobbling ListenBrainz';
  @override
  String get listenBrainzEnableSubtitle =>
      'Soumet les écoutes en cours et terminées à ListenBrainz ou un serveur compatible.';
  @override
  String get listenBrainzTokenLabel => 'Jeton utilisateur ListenBrainz';
  @override
  String get listenBrainzTokenHint => 'Collez votre jeton ListenBrainz';
  @override
  String get listenBrainzBaseUrlLabel => 'URL du serveur API (facultatif)';
  @override
  String get listenBrainzConnect => 'Vérifier et connecter';
  @override
  String get listenBrainzDisconnect => 'Déconnecter';
  @override
  String listenBrainzConnectedToast(String user) =>
      'ListenBrainz connecté en tant que $user.';
  @override
  String get listenBrainzDisconnectedToast => 'ListenBrainz déconnecté.';
  @override
  String scrobbleConnectedAs(String user) => 'Connecté : $user';
  @override
  String get scrobbleNotConnected => 'Non connecté';
  @override
  String scrobblePendingQueue(int count) => count == 1
      ? '1 scrobble hors ligne en attente'
      : '$count scrobbles hors ligne en attente';
  @override
  String get scrobbleFlushNow => 'Réessayer';
  @override
  String scrobbleFlushedToast(int count) => count == 1
      ? '1 scrobble en attente envoyé.'
      : '$count scrobbles en attente envoyés.';

  // Global Hotkeys
  @override
  String get globalHotkeysTitle => 'Raccourcis globaux';
  @override
  String get globalHotkeysSubtitle =>
      'Contrôlez Sona en arrière-plan ou dans des applications plein écran via les raccourcis Windows.';
  @override
  String get globalHotkeysEnableTitle => 'Activer les raccourcis globaux';
  @override
  String get globalHotkeysEnableSubtitle =>
      'Enregistre les raccourcis ci-dessous à l’échelle du système Windows.';
  @override
  String get globalHotkeysReset => 'Réinitialiser';
  @override
  String get globalHotkeysResetToast =>
      'Raccourcis globaux rétablis par défaut.';
  @override
  String get globalHotkeysNotSet => 'Non défini';
  @override
  String get globalHotkeysPressPrompt => 'Tapez un raccourci (Échap : annuler)';
  @override
  String get globalHotkeysClearTooltip => 'Effacer le raccourci';
  @override
  String get globalHotkeysNeedsModifier =>
      'Incluez Ctrl, Alt, Maj ou Win (ou une touche Fonction / Multimédia).';
  @override
  String get globalHotkeysUnsupportedKey =>
      'Cette touche ne peut pas servir de raccourci global Windows.';
  @override
  String globalHotkeysDuplicateConflict(String others) =>
      'Raccourci en double : déjà attribué à $others.';
  @override
  String get globalHotkeysOsConflict =>
      'Enregistrement impossible : déjà réservé par Windows ou une autre application.';
  @override
  String globalHotkeysActionLabel(String storageKey) => switch (storageKey) {
    'playPause' => 'Lecture / Pause',
    'nextTrack' => 'Titre suivant',
    'previousTrack' => 'Titre précédent',
    'volumeUp' => 'Augmenter le volume',
    'volumeDown' => 'Baisser le volume',
    'muteToggle' => 'Couper / rétablir le son',
    'likeToggle' => 'Aimer / retirer le J’aime',
    'toggleWindow' => 'Afficher / masquer Sona',
    _ => storageKey,
  };

  @override
  String linkResolvingProvider(String provider) =>
      'Recherche sur YouTube Music ($provider)...';
  @override
  String linkOpened(String label) => 'Ouvert : $label';
  @override
  String get importPlaylistCardTitle => 'Importer une playlist';
  @override
  String get importPlaylistCardSubtitle => 'Spotify · Apple Music';
  @override
  String get importPlaylistDialogTitle => 'Importer une playlist';
  @override
  String get importPlaylistDialogSubtitle =>
      'Collez un lien public Spotify ou Apple Music. La playlist est créée dans votre compte YouTube Music et la pochette reste locale à Sona.';
  @override
  String get importPlaylistUrlLabel =>
      'Lien de playlist Spotify ou Apple Music';
  @override
  String get importPlaylistUrlHint =>
      'https://open.spotify.com/playlist/... ou https://music.apple.com/...';
  @override
  String get importPlaylistPasteAction => 'Coller';
  @override
  String get importPlaylistFetchAction => 'Continuer';
  @override
  String get importPlaylistFetching => 'Chargement de la playlist...';
  @override
  String get importPlaylistOriginalCoverHint =>
      'Pochette d’origine conservée uniquement dans Sona (glissez ou choisissez une image)';
  @override
  String get importPlaylistCustomCoverHint =>
      'Pochette personnalisée choisie (visible uniquement dans Sona)';
  @override
  String get importPlaylistDefaultCoverHint =>
      'La pochette par défaut de YouTube Music sera utilisée';
  @override
  String get importPlaylistUseOriginalCover => 'Pochette d’origine';
  @override
  String get importPlaylistTracksPreviewTitle => 'Titres';
  @override
  String importPlaylistTruncatedNotice(int loaded, int total) =>
      'L’aperçu public Spotify inclut les $loaded premiers titres sur $total.';
  @override
  String get importPlaylistStartAction => 'Importer';
  @override
  String get importPlaylistBackAction => 'Changer le lien';
  @override
  String importPlaylistMatchingStatus(int processed, int total, int matched) =>
      'Recherche des titres ($processed / $total) · $matched trouvés';
  @override
  String get importPlaylistCreatingStatus =>
      'Création de la playlist et ajout des titres...';
  @override
  String importPlaylistDoneTitle(int matched, int total) =>
      '$matched titres sur $total importés';
  @override
  String get importPlaylistDoneCoverFallback =>
      'Pochette d’origine indisponible ; pochette par défaut utilisée.';
  @override
  String importPlaylistUnmatchedTitle(int count) =>
      count == 1 ? '1 titre introuvable' : '$count titres introuvables';
  @override
  String get importPlaylistOpenAction => 'Ouvrir la playlist';
  @override
  String get importPlaylistCloseAction => 'Fermer';
  @override
  String get importPlaylistCancelled => 'Importation annulée.';
  @override
  String get importPlaylistSignInRequired =>
      'Connectez-vous d’abord à YouTube Music pour importer des playlists.';
  @override
  String get linkPreviewNotFound => 'Ce lien est introuvable';
  @override
  String get linkPreviewLoading => 'Chargement de l’aperçu...';

  // Home layout editor & sidebar hover drawer
  @override
  String get editHome => 'Modifier l’accueil';
  @override
  String get editHomeSubtitle =>
      'Affichez, masquez ou faites glisser les sections pour réorganiser l’accueil.';
  @override
  String get homeShelfQuickAccess => 'Accès rapide';
  @override
  String get done => 'Terminé';
  @override
  String get resetDefaultOrder => 'Réinitialiser';
  @override
  String get homeEditorEmpty => 'Chargement des sections de l’accueil…';
  @override
  String get homeMoodFiltersTitle => 'Filtres d’humeur';
  @override
  String get homeMoodFiltersSubtitle =>
      'Une rangée de filtres au-dessus du flux pour cibler une humeur ou un genre.';
  @override
  String get homeEditorShelvesSectionTitle => 'Sections de l’accueil';
  @override
  String get homeShelfQuickAccessSubtitle =>
      'Vos accès rapides et favoris épinglés';
  @override
  String get homeShelfHighlightsTitle => 'À la une';
  @override
  String get homeShelfHighlightsSubtitle =>
      'Sélections tirées de chaque section ci-dessous';
  @override
  String get homeShelfRecentCollectionsTitle => 'Écouter à nouveau';
  @override
  String get homeShelfRecentCollectionsSubtitle =>
      'Albums et playlists écoutés récemment';
  @override
  String get homeShelfWeeklyArtistsTitle => 'Vos artistes cette semaine';
  @override
  String get homeShelfWeeklyArtistsSubtitle =>
      'Les artistes que vous écoutez le plus';
  @override
  String get homeShelfHeavyRotationTitle => 'En boucle';
  @override
  String get homeShelfHeavyRotationSubtitle =>
      'Albums vers lesquels vous revenez sans cesse';
  @override
  String get homeShelfNewFromArtistsTitle => 'Nouveautés de vos artistes';
  @override
  String get homeShelfNewFromArtistsSubtitle =>
      'Nouveaux titres des artistes que vous écoutez ou suivez';
  @override
  String get homeShelfTimeOfDayTitle => 'À cette heure-ci';
  @override
  String get homeShelfTimeOfDaySubtitle =>
      'Ce que vous écoutez à ce moment de la journée';
  @override
  String get homeShelfShortcutsTitle => 'Raccourcis';
  @override
  String get homeShelfShortcutsSubtitle =>
      'Vos éléments épinglés, accessibles en un clic';
  @override
  String get homeShelfFillsAsYouListen => 'Se remplit au fil de vos écoutes';
  @override
  String get homeShelfFromYouTubeMusic => 'De YouTube Music';
  @override
  String get homeShelfNotInTodayFeed =>
      'De YouTube Music · Absent du flux du jour';

  // Multi-select & track menu selection
  @override
  String get actionSelect => 'Sélectionner';
  @override
  String multiSelectCount(int count) =>
      count == 1 ? '1 sélectionné' : '$count sélectionnés';
  @override
  String get actionRemoveFromList => 'Retirer de la liste';
  @override
  String multiSelectRemoveConfirmTitle(int count) => count == 1
      ? 'Retirer 1 titre de la liste ?'
      : 'Retirer $count titres de la liste ?';
  @override
  String multiSelectRemoveConfirmBody(int count) => count == 1
      ? 'Le titre sélectionné sera retiré de cette playlist.'
      : 'Les $count titres sélectionnés seront retirés de cette playlist.';
  @override
  String toastAddedTracksToQueue(int count) => count == 1
      ? '1 titre ajouté à la file'
      : '$count titres ajoutés à la file';
  @override
  String toastAddedTracksToPlaylist(int count, String playlistName) =>
      count == 1
      ? 'Ajouté à « $playlistName »'
      : '$count titres ajoutés à « $playlistName »';
  @override
  String toastRemovedTracksFromList(int count) => count == 1
      ? '1 titre retiré de la liste'
      : '$count titres retirés de la liste';
  @override
  String toastRemovedTracksFromQueue(int count) => count == 1
      ? '1 titre retiré de la file'
      : '$count titres retirés de la file';

  // Sleep Timer
  @override
  String get sleepTimerTitle => 'Minuteur de veille';
  @override
  String get sleepTimerBadgeHourSuffix => 'h';
  @override
  String sleepTimerTooltipRemaining(String clock) =>
      'Minuteur de veille · $clock restant';
  @override
  String get sleepTimerTooltipEndOfTrack => 'S’arrête après ce titre';
  @override
  String sleepTimerPresetMinutes(int minutes) => '$minutes min';
  @override
  String get sleepTimerOneHour => '1 heure';
  @override
  String get sleepTimerEndOfTrack => 'Fin du titre';
  @override
  String get sleepTimerCustomDuration => 'Durée personnalisée';
  @override
  String get sleepTimerStart => 'Démarrer';
  @override
  String get sleepTimerExtendFiveMin => '+5 min';
  @override
  String get sleepTimerExtendTenMin => '+10 min';
  @override
  String sleepTimerStopsAt(String time) => 'La musique s’arrête à $time';
  @override
  String get sleepTimerCancel => 'Annuler le minuteur';
  @override
  String get sleepTimerRemainingLabel => 'Restant';

  // ── Statistiques avancées (§1–§11) ────────────────────────────────────────
  @override
  String get statsUnitHour => 'h';
  @override
  String get statsUnitMinute => 'min';
  @override
  String get statsUnitSecond => 's';
  @override
  String get rangeToday => 'Aujourd’hui';
  @override
  String get range3m => '3 Mois';
  @override
  String get range12m => '12 Mois';
  @override
  String get rangeCustom => 'Personnalisé';
  @override
  String get customDateRangeTitle => 'Période personnalisée';
  @override
  String get customDateStart => 'Date de début';
  @override
  String get customDateEnd => 'Date de fin';
  @override
  String get customDateApply => 'Appliquer';
  @override
  String get customDateClear => 'Effacer';
  @override
  String get customDateInvalid => 'La date de fin précède la date de début.';

  @override
  String statsHeroRangeCaption(String rangeLabel) =>
      'Temps d’écoute total sur $rangeLabel.';
  @override
  String get statsHeroRangeAllTime =>
      'Temps d’écoute total de tout l’historique.';
  @override
  String get statsHeroRangeToday => 'Temps d’écoute total aujourd’hui.';
  @override
  String get statsHeroRange7d => 'Temps d’écoute des 7 derniers jours.';
  @override
  String get statsHeroRange30d => 'Temps d’écoute des 30 derniers jours.';
  @override
  String get statsHeroRange3m => 'Temps d’écoute des 3 derniers mois.';
  @override
  String get statsHeroRange12m => 'Temps d’écoute des 12 derniers mois.';
  @override
  String statsSingleDayCaption(DateTime day) =>
      'Temps d’écoute total le ${formatDayMonth(day)}.';
  @override
  String get statsYesterdaySoFar => 'hier à la même heure';
  @override
  String statsPreviousDays(int days) => 'les $days jours précédents';
  @override
  String statsHeroDeltaMore(String amount, String reference) =>
      'Vous avez écouté $amount de musique en plus par rapport à $reference.';
  @override
  String statsHeroDeltaLess(String amount, String reference) =>
      'Vous avez écouté $amount de musique en moins par rapport à $reference.';
  @override
  String statsHeroDeltaSame(String reference) =>
      'Votre temps d’écoute est comparable à celui de $reference.';
  @override
  String statsPercent(int pct) => '$pct %';
  @override
  String statsDateReference(String dates) => dates;
  @override
  String statsDeltaMoreCompact(int pct) => '↑ $pct% de plus';
  @override
  String statsDeltaLessCompact(int pct) => '↓ $pct% de moins';
  @override
  String statsDeltaNewArtists(int count) => '↑ $count nouveaux artistes';
  @override
  String statsDeltaFewerArtists(int count) => '↓ $count artistes en moins';

  @override
  String get kpiTotalPlays => 'Écoutes';
  @override
  String get kpiDailyAverage => 'Moyenne quotidienne';
  @override
  String get kpiListeningStreak => 'Série d’écoute';
  @override
  String get kpiCompletionRate => 'Complétion';
  @override
  String statsDailyAvgPlays(String playsPerDay) => '$playsPerDay / jour';
  @override
  String statsActiveDaysSummary(int active, int total) =>
      '$active sur $total jours actifs';
  @override
  String statsPeakDayLabel(String dateLabel) => 'Jour pic : $dateLabel';
  @override
  String statsLongestStreakLabel(int days) => 'Record : $days j';
  @override
  String statsPeriodBestStreak(int days) => 'Record période : $days j';
  @override
  String statsStreakStarted(String dateLabel) => 'Depuis le $dateLabel';
  @override
  String get statsNewRecordBadge => 'Nouveau record !';
  @override
  String statsSessionBreakdownTooltip(
    int completed,
    int skipped,
    int interrupted,
  ) =>
      'Terminées : $completed · Ignorées : $skipped · Interrompues : $interrupted';
  @override
  String statsCompletionDetail(int skipped, int offline, int interrupted) =>
      '$skipped ignorées · $offline hors ligne · $interrupted interrompues';

  @override
  String get statsInsightsTitle => 'Découvertes d’écoute';
  @override
  String get statsInsightsSubtitle =>
      'Tendances personnelles calculées localement';
  @override
  String insightTrackFixation(String artist, int pct, String track) =>
      'Vous avez passé $pct% de votre temps sur $artist avec « $track ».';
  @override
  String insightFavoriteHour(String startHour, String endHour) =>
      'Vous écoutez surtout entre $startHour et $endHour.';
  @override
  String insightNewDiscoveries(int artists, int tracks) =>
      'Vous avez découvert $artists nouveaux artistes et $tracks nouveaux titres.';
  @override
  String insightConsecutiveRepeats(String track, int count) =>
      'Vous avez écouté « $track » $count fois d’affilée.';
  @override
  String insightLongestDay(String dateLabel, String duration) =>
      'Vous avez écouté $duration le $dateLabel — votre plus grosse journée.';
  @override
  String insightTopArtistShare(int pct, String artist) =>
      '$pct% de votre écoute sur cette période revenait à $artist.';
  @override
  String insightRediscovered(int days, String track) =>
      'Vous avez redécouvert « $track » après $days jours.';
  @override
  String insightHabitMoreListening(int pct) =>
      'Vous avez écouté $pct% de musique en plus qu’avant.';
  @override
  String insightHabitLessListening(int pct) =>
      'Vous avez écouté $pct% de musique en moins qu’avant.';
  @override
  String insightHabitNightShift(int pctDelta) =>
      'Vos écoutes nocturnes ont progressé de +$pctDelta%.';
  @override
  String insightHabitMoreVariety(int extraArtists) =>
      'Vous avez écouté $extraArtists artistes de plus qu’avant.';
  @override
  String get insightHabitOfflineSurge =>
      'Votre écoute hors ligne a presque doublé.';

  @override
  String get statsActivityTitle => 'Activité quotidienne';
  @override
  String get statsMetricTime => 'Durée';
  @override
  String get statsMetricPlays => 'Écoutes';
  @override
  String get statsBusiestDay => 'Jour le plus actif';
  @override
  String get statsTotalActiveDays => 'Jours actifs';
  @override
  String get statsDrillDownTitle => 'Détails de la période';
  @override
  String get statsTopArtistLabel => 'Artiste principal';
  @override
  String get statsTopAlbumLabel => 'Album principal';
  @override
  String get statsSaveAsPlaylist => 'Enregistrer en playlist';
  @override
  String get statsGroupRepeated => 'Regrouper les répétitions';
  @override
  String get statsChronologicalView => 'Chronologique';
  @override
  String statsPlaylistCreatedToast(String title) => 'Playlist « $title » créée';

  @override
  String get statsCreateTopPlaylist => 'Créer une playlist';
  @override
  String statsTopN(int count) => 'Top $count';
  @override
  String get statsAllTracks => 'Tous';
  @override
  String statsShareOfListening(int pct) => '$pct% de votre temps d’écoute';
  @override
  String statsFirstListened(String date) => 'Première écoute : $date';
  @override
  String statsLastListened(String date) => 'Dernière écoute : $date';
  @override
  String get statsTopSongOfArtist => 'Votre titre favori';
  @override
  String get statsArtistStatsAction => 'Statistiques de l’artiste';
  @override
  String get statsTrackStatsAction => 'Statistiques du titre';
  @override
  String get statsCollabShareTooltip =>
      'Les collaborations créditent chaque artiste sans compter deux fois la durée totale.';
  @override
  String get statsTopAlbumsTitle => 'Albums les plus écoutés';
  @override
  String get statsTopAlbumsSubtitle => 'Vos albums phares sur la période';
  @override
  String statsAlbumDiscoveryProgress(int played, int total) =>
      '$played sur $total titres écoutés';
  @override
  String statsAlbumTracksPlayed(int played) => '$played titres écoutés';
  @override
  String get statsArtistDetailTitle => 'Statistiques de l’artiste';
  @override
  String get statsTimelineOverTime => 'Évolution dans le temps';
  @override
  String get statsMostActiveHours => 'Heures les plus actives';
  @override
  String get statsRankNew => 'NOUVEAU';

  @override
  String get statsHabitsTitle => 'Habitudes d’écoute';
  @override
  String get statsViewHourly => 'Par heure';
  @override
  String get statsViewHeatmap => 'Carte de chaleur';
  @override
  String get statsPeakHour => 'Heure pic';
  @override
  String get statsAvgPerHour => 'Moy. / heure';
  @override
  String get statsBusiestWeekday => 'Jour le plus actif';
  @override
  String get statsScaleLow => 'Faible';
  @override
  String get statsScaleHigh => 'Élevé';
  @override
  String get statsTodMorning => 'Matin';
  @override
  String get statsTodAfternoon => 'Après-midi';
  @override
  String get statsTodEvening => 'Soirée';
  @override
  String get statsTodNight => 'Nuit';
  @override
  String get statsListenerMorning => 'Auditeur matinal';
  @override
  String get statsListenerMorningDesc =>
      'Vous écoutez surtout entre 06:00 et 12:00.';
  @override
  String get statsListenerAfternoon => 'Auditeur d’après-midi';
  @override
  String get statsListenerAfternoonDesc =>
      'Vous écoutez surtout entre 12:00 et 17:00.';
  @override
  String get statsListenerEvening => 'Auditeur de soirée';
  @override
  String get statsListenerEveningDesc =>
      'Vous écoutez surtout entre 17:00 et 22:00.';
  @override
  String get statsListenerNight => 'Auditeur nocturne';
  @override
  String get statsListenerNightDesc =>
      'Vous écoutez surtout entre 22:00 et 06:00.';
  @override
  String get statsListenerAllDay => 'Auditeur toute la journée';
  @override
  String get statsListenerAllDayDesc =>
      'La musique vous accompagne du matin au soir.';
  @override
  String get statsListenerWeekend => 'Auditeur de week-end';
  @override
  String get statsListenerWeekendDesc =>
      'La majorité de vos écoutes a lieu le samedi et le dimanche.';
  @override
  String get statsListenerBalanced => 'Auditeur équilibré';
  @override
  String get statsListenerBalancedDesc =>
      'Vos écoutes sont réparties harmonieusement sur la journée.';

  @override
  String get statsMemoriesTitle => 'Souvenirs d’écoute';
  @override
  String get statsMemoriesSubtitle =>
      'Revivez vos journées passées et vos titres oubliés';
  @override
  String get memoryOneWeekAgo => 'Il y a une semaine';
  @override
  String get memoryOneMonthAgo => 'Il y a un mois';
  @override
  String get memoryThreeMonthsAgo => 'Il y a trois mois';
  @override
  String get memorySixMonthsAgo => 'Il y a six mois';
  @override
  String get memoryOneYearAgo => 'Il y a un an';
  @override
  String memoryDaySummary(String duration, String artist) =>
      'Vous avez écouté $duration ce jour-là, surtout $artist.';
  @override
  String get memoryReplayDay => 'Réécouter cette journée';
  @override
  String get memoryForgottenTitle => 'Titres oubliés';
  @override
  String memoryForgottenSubtitle(int plays, int days) =>
      'Écouté $plays fois · il y a $days jours';
  @override
  String get memoryTimeMachineTitle => 'Machine à remonter le temps';
  @override
  String get memoryTimeMachineHint =>
      'Sélectionnez une date dans le calendrier pour revoir ce jour.';
  @override
  String get memoryNoDataForDay => 'Aucune écoute enregistrée ce jour-là.';

  @override
  String get statsYourColorsTitle => 'Les couleurs de votre musique';
  @override
  String get statsYourColorsSubtitle =>
      'Généré à partir des pochettes de vos écoutes';
  @override
  String statsMonthColorsTitle(String monthName) => 'Couleurs de $monthName';
  @override
  String get statsCopyHex => 'Copier HEX';
  @override
  String statsHexCopiedToast(String hex) => '$hex copié';
  @override
  String get statsSetAsThemeColor => 'Définir comme couleur de thème';
  @override
  String statsThemeColorAppliedToast(String hex) =>
      '$hex appliqué comme couleur de thème';
  @override
  String get statsCompareMonths => 'Comparer les mois';
  @override
  String get statsSelectedPeriodLabel => 'Période sélectionnée';

  @override
  String get sessionSearchHint => 'Rechercher un titre, artiste ou album…';
  @override
  String get sessionFilterAll => 'Toutes';
  @override
  String get sessionFilterCompleted => 'Terminées';
  @override
  String get sessionFilterSkipped => 'Ignorées';
  @override
  String get sessionFilterAbandoned => 'Abandonnées';
  @override
  String get sessionFilterReplaced => 'Remplacées';
  @override
  String get sessionFilterInterrupted => 'Interrompues';
  @override
  String get sessionFilterError => 'Erreur';
  @override
  String get sessionOriginAll => 'Toutes les sources';
  @override
  String get sessionOriginOnline => 'En ligne';
  @override
  String get sessionOriginOffline => 'Hors ligne';
  @override
  String get sessionOriginLocal => 'Fichiers locaux';
  @override
  String get sessionDetailTitle => 'Détails de la session';
  @override
  String get sessionDetailStart => 'Début';
  @override
  String get sessionDetailEnd => 'Fin';
  @override
  String get sessionDetailActive => 'Durée écoutée';
  @override
  String get sessionDetailTrackDuration => 'Durée du titre';
  @override
  String get sessionDetailCompletion => 'Complétion';
  @override
  String get sessionDetailReason => 'Fin de session';
  @override
  String get sessionDetailMode => 'Mode';
  @override
  String get sessionDetailPlaylist => 'Lancé depuis';

  @override
  List<String> get monthNames => const [
    'Janvier',
    'Février',
    'Mars',
    'Avril',
    'Mai',
    'Juin',
    'Juillet',
    'Août',
    'Septembre',
    'Octobre',
    'Novembre',
    'Décembre',
  ];
  @override
  List<String> get weekdayNames => const [
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];
  @override
  List<String> get weekdayShortNames => const [
    'Lun',
    'Mar',
    'Mer',
    'Jeu',
    'Ven',
    'Sam',
    'Dim',
  ];
  @override
  String formatDayMonth(DateTime d) => '${d.day} ${monthNames[d.month - 1]}';
  @override
  String formatFullDate(DateTime d) =>
      '${d.day} ${monthNames[d.month - 1]} ${d.year}';

  // ── Bibliothèque avancée (§12–§18) ────────────────────────────────────────
  @override
  String get libCatAll => 'Tout';
  @override
  String get libCatPlaylists => 'Playlists';
  @override
  String get libCatAlbums => 'Albums';
  @override
  String get libCatArtists => 'Artistes';
  @override
  String get libCatSongs => 'Titres';
  @override
  String get libCatLiked => 'Aimés';
  @override
  String get libCatDownloads => 'Téléchargements';
  @override
  String get libCatLocal => 'Local';

  @override
  String get libSearchHint => 'Rechercher dans votre bibliothèque…';
  @override
  String get libCustomizeTitle => 'Personnaliser les catégories';
  @override
  String get libCustomizeDefaultCategory => 'Catégorie par défaut';
  @override
  String get libCustomizeRememberLast => 'Mémoriser la dernière catégorie';
  @override
  String get libCustomizeReset => 'Réinitialiser';
  @override
  String get libCustomizeHiddenHint =>
      'Réorganisez ou masquez les catégories inutilisées.';

  @override
  String get libSectionQuickAccess => 'Accès rapide';
  @override
  String get libSectionRecentlyPlayed => 'Écoutés récemment';
  @override
  String get libSectionPinned => 'Épinglés';
  @override
  String get libSectionPlaylists => 'Playlists';
  @override
  String get libSectionAlbums => 'Albums enregistrés';
  @override
  String get libSectionArtists => 'Artistes suivis';
  @override
  String get libSectionLiked => 'Titres aimés';
  @override
  String get libSectionDownloads => 'Téléchargements récents';
  @override
  String get libSectionLocal => 'Musique locale';

  @override
  String get libFilterAll => 'Tout';
  @override
  String get libFilterCreated => 'Créées par moi';
  @override
  String get libFilterSaved => 'Enregistrées';
  @override
  String get libFilterPinned => 'Épinglées';
  @override
  String get libFilterDownloaded => 'Téléchargées';
  @override
  String get libFilterAlbums => 'Albums';
  @override
  String get libFilterSingles => 'Singles';
  @override
  String get libFilterEps => 'EP';
  @override
  String get libFilterFollowed => 'Suivis';
  @override
  String get libFilterLibraryArtists => 'Dans la bibliothèque';
  @override
  String get libFilterMostPlayed => 'Les plus écoutés';

  @override
  String get libViewLargeCards => 'Grandes cartes';
  @override
  String get libViewMediumCards => 'Cartes moyennes';
  @override
  String get libViewSmallCards => 'Petites cartes';
  @override
  String get libViewList => 'Liste';
  @override
  String get libViewCompactList => 'Liste compacte';
  @override
  String get libCardSizeLabel => 'Taille';

  @override
  String get libSortCustom => 'Ordre personnalisé';
  @override
  String get libSortRecentAdded => 'Ajouts récents';
  @override
  String get libSortOldestAdded => 'Premiers ajouts';
  @override
  String get libSortRecentPlayed => 'Écoutés récemment';
  @override
  String get libSortMostPlayed => 'Plus écoutés';
  @override
  String get libSortLongestListening => 'Plus longue durée';
  @override
  String get libSortAlphaAsc => 'Alphabétique A–Z';
  @override
  String get libSortAlphaDesc => 'Alphabétique Z–A';
  @override
  String get libSortReleaseYear => 'Année de sortie';
  @override
  String get libSortTrackCount => 'Nombre de titres';
  @override
  String get libSortTotalDuration => 'Durée totale';

  @override
  String get libColTitle => 'Titre';
  @override
  String get libColArtist => 'Artiste';
  @override
  String get libColAlbum => 'Album';
  @override
  String get libColDateAdded => 'Ajouté';
  @override
  String get libColDuration => 'Durée';
  @override
  String get libActionRemoveFromLibrary => 'Retirer de la bibliothèque';
  @override
  String get libActionOpenInExplorer => 'Afficher dans l’Explorateur';
  @override
  String get libActionFollow => 'Suivre';
  @override
  String get libActionUnfollow => 'Suivi';
  @override
  String get libToastRemovedFromLibrary => 'Retiré de la bibliothèque';
  @override
  String get libEmptyCategory => 'Aucun élément ici pour l’instant.';

  @override
  String get libLocalAddFolder => 'Ajouter un dossier';
  @override
  String get libLocalRescan => 'Analyser à nouveau';
  @override
  String get libLocalScanning => 'Analyse des dossiers…';
  @override
  String get libLocalFoldersTitle => 'Dossiers musicaux';
  @override
  String get libLocalNoFoldersTitle => 'Aucun dossier local configuré';
  @override
  String get libLocalNoFoldersBody =>
      'Ajoutez un dossier ou glissez-déposez des fichiers MP3, FLAC, WAV, M4A, AAC, OGG, OPUS, WMA et WEBM ou des dossiers pour les écouter dans Sona.';
  @override
  String get libLocalDropHint =>
      'Glissez-déposez des fichiers audio ou des dossiers ici';
  @override
  String get libLocalDropOverlayTitle =>
      'Déposez des fichiers audio ou des dossiers à ajouter';
  @override
  String get libLocalDropOverlaySubtitle =>
      'Compatible MP3, FLAC, WAV, M4A, AAC, OGG, OPUS, WMA, WEBM et dossiers';
  @override
  String get libLocalDropUnsupportedToast =>
      'Seuls les fichiers audio compatibles ou les dossiers peuvent être déposés ici.';
  @override
  String libLocalDropAddedToast(int folders, int files) {
    if (folders > 0 && files > 0) {
      return '${formatInt(folders)} dossier(s) et ${formatInt(files)} fichier(s) audio ajoutés.';
    }
    if (folders > 0) {
      return '${formatInt(folders)} dossier(s) musical(aux) ajouté(s).';
    }
    return '${formatInt(files)} fichier(s) audio ajouté(s).';
  }

  @override
  String get libLocalEnterFolderPath => 'Saisir le chemin du dossier';
  @override
  String get libLocalGroupSongs => 'Titres';
  @override
  String get libLocalGroupArtists => 'Par artiste';
  @override
  String get libLocalGroupAlbums => 'Par album';
  @override
  String get libLocalRemoveSafeNote =>
      'Retirer un titre le masque uniquement de Sona ; le fichier sur disque reste intact.';

  @override
  String get decimalSeparator => ',';
  @override
  String get thousandsSeparator => ' ';
  @override
  String showMoreAction(int remaining) =>
      'Afficher plus (${formatInt(remaining)})';
  @override
  String get statsTrackStatsTitle => 'Statistiques du titre';
  @override
  String statsLongestConsecutiveRun(int count) =>
      'Plus longue série consécutive : ${formatInt(count)} fois';
  @override
  String get statsInsightDetailsTitle => 'Tendance d’écoute';
  @override
  String get statsPreviousPeriodLabel => 'Période précédente';
  @override
  String get statsRankReturning => 'DE RETOUR';
  @override
  String formatQuarterShort(int quarter, int year) => 'T$quarter $year';
  @override
  String formatHalfYearShort(int half, int year) => 'S$half $year';
  @override
  String get statsSelectCalendarDayHint =>
      'Sélectionnez un jour du calendrier pour voir l’aperçu.';
  @override
  String get statsInspectFullDay => 'Voir toute la journée';
  @override
  String get statsLoadErrorTitle => 'Impossible de charger les statistiques';
  @override
  String get statsLoadErrorAccountBody =>
      'Impossible de charger les données d’écoute de ce compte. Veuillez réessayer.';
  @override
  String get statsLoadErrorPeriodBody =>
      'Impossible de charger les données d’écoute pour cette période. Veuillez réessayer.';
  @override
  String get sessionsEmptySearch =>
      'Aucune session ne correspond à votre recherche.';
  @override
  String get sessionsEmptyFilters =>
      'Aucune session ne correspond aux filtres sélectionnés.';
  @override
  String get sessionsEmptySearchAndFilters =>
      'Aucune session ne correspond à votre recherche et aux filtres sélectionnés.';
  @override
  String get sessionsClearSearch => 'Effacer la recherche';
  @override
  String get sessionsClearFilters => 'Effacer les filtres';
  @override
  String get sessionsClearAllFilters => 'Tout effacer';
  @override
  String get sessionsLoadError =>
      'Impossible de charger les sessions. Veuillez réessayer.';
  @override
  String get statsSearchTracksHint =>
      'Rechercher titres, artistes ou albums...';
  @override
  String get statsSearchArtistsHint => 'Rechercher des artistes...';
  @override
  String get statsSearchAlbumsHint => 'Rechercher albums ou artistes...';
  @override
  String get statsNoSearchMatches => 'Aucun résultat correspondant.';
}
