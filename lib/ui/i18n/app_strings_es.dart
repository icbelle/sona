part of 'app_strings.dart';

final class _EsStrings extends AppStrings {
  const _EsStrings() : super._();

  @override
  String get code => 'es';

  @override
  String get accountTip => 'Añade aquí tu cuenta de YouTube Music.';
  @override
  String get settingsTip =>
      'Activa el modo rendimiento aquí para reducir el uso de recursos.';
  @override
  String get lyricsPreview => 'Vista previa de letras';
  @override
  String get aboutArtist => 'Acerca del artista';
  @override
  String get following => 'Siguiendo';
  @override
  String get yourLibrary => 'Tu biblioteca';
  @override
  String get customOrder => 'Orden personalizado';
  @override
  String get recentOrder => 'Escuchado recientemente';
  @override
  String get alphabetical => 'Alfabético';
  @override
  String get creatorOrder => 'Creador';

  @override
  String streamError(String? detail) {
    final text = detail ?? '';
    if (RegExp(
      r'tls handshake|handshakeexception|tlsexception|decode_error|mbedtls',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'Error en el enlace TLS. Revisa herramientas DPI (GoodbyeDPI/Zapret), VPN/proxy o el análisis HTTPS del antivirus.';
    }
    if (RegExp(
      r'audio output did not respond|wasapi|audio device',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'La salida de audio no respondió. Selecciona tu dispositivo de salida en Ajustes e inténtalo de nuevo.';
    }
    if (RegExp(
      r'auth_required|login_required|sign in|unauthorized|authenticat',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'YouTube Music no pudo verificar tu sesión. Vuelve a conectar tu cuenta e inténtalo de nuevo.';
    }
    return 'Audio no disponible. Comprueba tu conexión e inténtalo de nuevo.';
  }

  @override
  String get writeFailure =>
      'Cambio no confirmado. Comprueba tu cuenta y permisos de edición.';
  @override
  String get writeSuccess => 'Playlist actualizada';

  // Navigation
  @override
  String get navHome => 'Inicio';
  @override
  String get navExplore => 'Explorar';
  @override
  String get navLibrary => 'Biblioteca';
  @override
  String get navDownloads => 'Descargas';
  @override
  String get navAnalytics => 'Estadísticas';
  @override
  String get navSettings => 'Ajustes';

  @override
  String get toggleSidebarTooltip => 'Mostrar u ocultar barra lateral';
  @override
  String get newPlaylist => 'Nueva playlist';
  @override
  String get autoPlaylistSubtitle => 'Playlist automática';
  @override
  String get likedMusicTitle => 'Música que te gusta';
  @override
  String get playlistTitleHint => 'Título de la playlist';
  @override
  String get playlistDescHint => 'Descripción (opcional)';
  @override
  String get privacyLabel => 'Privacidad';
  @override
  String get privacyPrivate => 'Privada';
  @override
  String get privacyUnlisted => 'Oculta';
  @override
  String get privacyPublic => 'Pública';
  @override
  String get createAction => 'Crear';
  @override
  String get playlistCreated => 'Playlist creada.';
  @override
  String get playlistAuthRequired =>
      'Inicia sesión con tu cuenta de Google para ver tu biblioteca de YouTube Music y crear playlists.';
  @override
  String get sidebarPlaylistsSignInHint =>
      'Inicia sesión para cargar tus playlists';
  @override
  String get exploreSubtitle =>
      'Novedades, listas de éxitos y descubrimientos.';
  @override
  String get librarySubtitle =>
      'Tus playlists guardadas, canciones favoritas y biblioteca.';
  @override
  String get libraryNoMatchingPlaylists => 'No hay playlists coincidentes.';
  @override
  String get libraryNoPlaylistsYet => 'Tu biblioteca aún no tiene playlists.';
  @override
  String get playAll => 'Reproducir todo';
  @override
  String get shufflePlay => 'Aleatorio';
  @override
  String get playlistEmpty => 'Aún no hay pistas en esta playlist.';

  // Track & Card Actions
  @override
  String get actionLike => 'Me gusta';
  @override
  String get actionUnlike => 'Quitar me gusta';
  @override
  String get actionDislike => 'No me gusta';
  @override
  String get actionUndislike => 'Quitar no me gusta';
  @override
  String get actionMore => 'Más acciones';
  @override
  String get actionStartMix => 'Iniciar mix';
  @override
  String get actionPlayNext => 'Reproducir a continuación';
  @override
  String get actionAddToQueue => 'Añadir a la cola';
  @override
  String get actionDownload => 'Descargar';
  @override
  String get actionSaveToPlaylist => 'Guardar en playlist';
  @override
  String get actionRemoveFromQueue => 'Quitar de la cola';
  @override
  String get actionGoToArtist => 'Ir al artista';
  @override
  String get actionPinListenAgain => 'Fijar en "Volver a escuchar"';
  @override
  String get actionUnpinListenAgain => 'Desfijar de "Volver a escuchar"';
  @override
  String get actionDismissQueue => 'Vaciar cola';
  @override
  String get actionCopyLink => 'Copiar enlace';
  @override
  String get actionPlayNow => 'Reproducir ahora';
  @override
  String get toastAddedNext => 'Se reproducirá a continuación.';
  @override
  String get toastAddedQueue => 'Añadido a la cola.';
  @override
  String get toastRemovedFromQueue => 'Quitado de la cola.';
  @override
  String get toastPinnedListenAgain => 'Fijado en "Volver a escuchar".';
  @override
  String get toastUnpinnedListenAgain => 'Quitado de fijados.';
  @override
  String get toastQueueDismissed => 'Cola vaciada.';
  @override
  String get toastArtistUnavailable =>
      'La página del artista no está disponible para esta pista.';
  @override
  String get toastLinkCopied => 'Enlace copiado al portapapeles.';
  @override
  String toastAddedToPlaylist(String name) => 'Guardado en "$name".';
  @override
  String get noEditablePlaylists => 'No hay playlists de usuario disponibles.';

  // Repeat & Shuffle
  @override
  String get tooltipRepeatOff => 'Repetir desactivado';
  @override
  String get tooltipRepeatAll => 'Repetir todo';
  @override
  String get tooltipRepeatOne => 'Repetir una';
  @override
  String get tooltipShuffle => 'Aleatorio';

  // Sidebar footer & top bar
  @override
  String get offlineReadyTitle => 'Sin conexión';
  @override
  String offlineSongsSuffix(int count) =>
      count == 1 ? '• 1 canción' : '• $count canciones';
  @override
  String syncStatusLine(bool authenticated, String phase, int pending) {
    if (!authenticated) {
      return 'Dispositivo local • Sin sincronización';
    }
    final label = switch (phase) {
      'ok' => 'Sincronizado',
      'syncing' => 'Sincronizando…',
      'error' => 'Error de sincronización',
      _ => 'Listo',
    };
    return '$label • $pending pendientes';
  }

  @override
  String get searchBarHint => 'Busca canciones, artistas o pega un enlace...';
  @override
  String get searchBarHintCompact => 'Buscar o pegar enlace...';
  @override
  String get accountConnected => 'Cuenta vinculada';
  @override
  String get accountAnonymous => 'Anónimo';
  @override
  String get navBack => 'Atrás';
  @override
  String get navForward => 'Adelante';
  @override
  String get refresh => 'Actualizar';
  @override
  String get loading => 'Cargando...';
  @override
  String get retry => 'Reintentar';
  @override
  String get clear => 'Limpiar';
  @override
  String get cancel => 'Cancelar';
  @override
  String get close => 'Cerrar';

  @override
  String greetingForHour(int hour, {String? displayName}) {
    final String base;
    if (hour < 5) {
      base = 'Sesión nocturna';
    } else if (hour < 12) {
      base = 'Buenos días';
    } else if (hour < 18) {
      base = 'Buenas tardes';
    } else {
      base = 'Buenas noches';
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
  String get quickAccess => 'Acceso rápido';
  @override
  String get loadMore => 'Cargar más';
  @override
  String get loadingMore => 'Cargando más...';
  @override
  String get signInWithCookies => 'Iniciar con cookies';
  @override
  String get signInWithGoogle => 'Iniciar sesión con Google';
  @override
  String get googleSignInWindowTitle => 'Sona — Iniciar sesión con Google';
  @override
  String get waitingForGoogleSignIn => 'Esperando inicio de sesión con Google…';
  @override
  String get googleSignInFailed => 'Error al iniciar sesión con Google.';
  @override
  String get googleSignInUnavailable =>
      'La ventana de inicio de sesión de Google no está disponible en esta plataforma.';
  @override
  String get signInWithCookiesFallback => 'Iniciar sesión con cookies';
  @override
  String get accountSignedIn => 'Sesión iniciada con Google.';
  @override
  String get homeLoadErrorTitle => 'No se pudo cargar el inicio';
  @override
  String get homeEmptyTitle => 'Tu feed de descubrimiento está vacío';
  @override
  String homeEmptyMessage(bool signedIn) {
    return signedIn
        ? 'Actualiza para cargar nuevas recomendaciones o pega cualquier enlace de YouTube arriba.'
        : 'Inicia sesión con tu cuenta de Google para recomendaciones personalizadas o pega un enlace arriba para reproducir.';
  }

  @override
  String filterNoMatches(String query) =>
      'No hay pistas que coincidan con "$query".';
  @override
  String get itemAlbum => 'Álbum';
  @override
  String get itemArtist => 'Artista';
  @override
  String get itemPlaylist => 'Playlist';
  @override
  String get itemTrack => 'Canción';
  @override
  String get itemVideo => 'Video';
  @override
  String get scrollLeftTooltip => 'Desplazar a la izquierda';
  @override
  String get scrollRightTooltip => 'Desplazar a la derecha';

  // Queue Drawer
  @override
  String get queueDrawerTitle => 'Cola de reproducción';
  @override
  String get nowPlayingSection => 'REPRODUCIENDO';
  @override
  String get upNextSection => 'A CONTINUACIÓN';
  @override
  String get queueEmpty => 'La cola está vacía.';
  @override
  String get queueEmptyHint =>
      'Reproduce cualquier pista desde Inicio o pega un enlace de YouTube arriba.';
  @override
  String get loadMoreRadio => 'Cargar más radio';
  @override
  String get removeFromQueue => 'Quitar de la cola';
  @override
  String get badgeOffline => 'Sin conexión';
  @override
  String get badgeStream => 'En línea';

  // Bottom Player Bar
  @override
  String get nothingPlaying => 'Nada reproduciéndose';
  @override
  String get playerIdleHint =>
      'Elige una pista o pulsa Espacio para reproducir';
  @override
  String get tooltipPrevious => 'Anterior (Ctrl+Izq)';
  @override
  String get tooltipNext => 'Siguiente (Ctrl+Der)';
  @override
  String get tooltipPlayPause => 'Reproducir / Pausar (Espacio)';
  @override
  String get tooltipLyrics => 'Letras en vivo';
  @override
  String get tooltipQueue => 'Mostrar u ocultar cola';
  @override
  String get tooltipMute => 'Silenciar / Activar sonido (M)';
  @override
  String get tooltipExpand => 'Pantalla completa (Esc para cerrar)';
  @override
  String get tooltipDownload => 'Descargar sin conexión';
  @override
  String get tooltipDownloaded => 'Descargada';

  // Fullscreen Now Playing & Lyrics
  @override
  String get liveLyricsTitle => 'Letras en vivo';
  @override
  String get syncLabel => 'Sincr.';
  @override
  String get lyricsTab => 'Letras';
  @override
  String get playerTab => 'Reproductor';
  @override
  String get lyricsStartTrackHint =>
      'Reproduce una pista para ver las letras sincronizadas.';
  @override
  String get lyricsNotFound => 'No se encontraron letras para esta pista.';
  @override
  String get lyricsInstrumental => 'Pista instrumental';
  @override
  String get lyricsBackToCurrentLine => 'Volver a la línea actual';
  @override
  String get lyricsTranslateModeOriginal => 'Original';
  @override
  String get lyricsTranslateModeBoth => 'Ambos';
  @override
  String get lyricsTranslateModeTranslated => 'Traducido';
  @override
  String get lyricsTranslateTooltip => 'Traducir letra';
  @override
  String get lyricsTranslating => 'Traduciendo…';
  @override
  String get lyricsTranslationUnavailable => 'Traducción no disponible';

  // Downloads Screen
  @override
  String get cancelDownload => 'Cancelar';
  @override
  String downloadProgress(int count, int total) =>
      '$count / $total descargadas';
  @override
  String downloadSkipped(int count) => '$count ya guardadas';
  @override
  String downloadFailedCount(int count) => '$count fallidas';
  @override
  String get downloadAll => 'Descargar todo';
  @override
  String get downloadPageError =>
      'No se pudo cargar la lista completa. Inténtalo de nuevo.';
  @override
  String get downloadQueued => 'Añadido a descargas.';
  @override
  String get downloadsSubtitle =>
      'Todo lo que puedes escuchar sin conexión está aquí.';
  @override
  String get playAllOffline => 'Reproducir sin conexión';
  @override
  String get clearAllDownloads => 'Borrar todo';
  @override
  String get clearAllConfirmTitle => '¿Borrar todas las descargas?';
  @override
  String get clearAllConfirmBody =>
      'Todos los archivos de audio descargados y registros locales se eliminarán del disco.';
  @override
  String get downloadsTotalSize => 'Tamaño total';
  @override
  String get quickDownloadTitle => 'Descarga rápida';
  @override
  String get quickDownloadSubtitle =>
      'Descarga directamente por ID de video o enlace de YouTube';
  @override
  String get videoIdInputHint =>
      'ID de video o enlace de YouTube (ej. RAut3N1uZul)';
  @override
  String get downloadAction => 'Descargar';
  @override
  String get activeDownloads => 'Descargas activas';
  @override
  String get pauseAll => 'Pausar todo';
  @override
  String get resumeAll => 'Reanudar todo';
  @override
  String get downloadingLabel => 'Descargando…';
  @override
  String get pausedLabel => 'En pausa';
  @override
  String get failedLabel => 'Error';
  @override
  String failedWithReason(String reason) => 'Error — $reason';
  @override
  String get offlineLibrary => 'Biblioteca sin conexión';
  @override
  String get colSong => 'Canción';
  @override
  String get colQuality => 'Calidad';
  @override
  String get colSize => 'Tamaño';
  @override
  String get colAction => 'Acción';
  @override
  String get playOffline => 'Reproducir';
  @override
  String get pause => 'Pausar';
  @override
  String get resume => 'Reanudar';
  @override
  String get delete => 'Eliminar';
  @override
  String get downloadsEmptyTitle => 'Aún no hay pistas sin conexión';
  @override
  String get downloadsEmptyBody =>
      'Descarga cualquier pista desde Inicio o la barra inferior.';
  @override
  String trackCountLabel(int count) => count == 1 ? '1 pista' : '$count pistas';

  // Analytics Screen
  @override
  String get analyticsTitle => 'Estadísticas de escucha';
  @override
  String get analyticsSubtitle => 'Tus hábitos, favoritos y ritmo de escucha.';
  @override
  String get range7d => '7 días';
  @override
  String get range30d => '30 días';
  @override
  String get rangeAll => 'Todo';
  @override
  String get kpiTotalTime => 'Tiempo total';
  @override
  String get kpiSessions => 'Sesiones';
  @override
  String get kpiStreak => 'Racha';
  @override
  String get kpiCompletion => 'Completado';
  @override
  String streakValue(int days) => days == 1 ? '1 día' : '$days días';
  @override
  String kpiUniqueTracks(int n) =>
      n == 1 ? '1 pista única' : '$n pistas únicas';
  @override
  String kpiUniqueArtists(int n) => n == 1 ? '1 artista' : '$n artistas';
  @override
  String get kpiConsecutiveDays => 'días seguidos';
  @override
  String kpiSkippedOffline(int skips, int offline) =>
      '$offline sin conexión · $skips saltadas';
  @override
  String get dailyListeningChart => 'Escucha diaria';
  @override
  String get listeningByAccountTitle => 'Escucha por cuenta';
  @override
  String listeningByAccountSubtitle(int count) =>
      count == 1 ? '1 cuenta guardada' : '$count cuentas guardadas';
  @override
  String get accountActiveBadge => 'Activa';
  @override
  String get unknownOrRemovedAccounts => 'Cuentas desconocidas o eliminadas';
  @override
  String get sortByTime => 'Tiempo';
  @override
  String get sortByPlays => 'Reprod.';
  @override
  String peakLabel(String formatted) => 'Pico $formatted';
  @override
  String get minutesAxisLabel => 'minutos';
  @override
  String get dailyListeningEmpty =>
      'No hay actividad diaria registrada en este periodo.';
  @override
  String get topTracks => 'Pistas más escuchadas';
  @override
  String get topArtists => 'Artistas más escuchados';
  @override
  String get recentSessions => 'Sesiones recientes';
  @override
  String get recentSessionsPreviousPage => 'Página anterior';
  @override
  String get recentSessionsNextPage => 'Página siguiente';
  @override
  String get clearAllDataTitle => 'Borrar todos los datos';
  @override
  String get clearAllDataSubtitle =>
      'Elimina permanentemente todo el historial de escucha y estadísticas de este dispositivo.';
  @override
  String get clearAllDataButton => 'Borrar todos los datos';
  @override
  String get clearAllDataDialogTitle => '¿Estás seguro?';
  @override
  String get clearAllDataDialogMessage =>
      '¿Seguro que quieres eliminar todo el historial de escucha y las estadísticas? Esta acción no se puede deshacer.';
  @override
  String get clearAllDataConfirm => 'Eliminar todo';
  @override
  String get clearAllDataSuccessToast =>
      'Historial de escucha y estadísticas eliminados.';
  @override
  String get noTracksPlayed => 'Aún no se han reproducido pistas.';
  @override
  String get noArtistsRecorded => 'Aún no hay artistas registrados.';
  @override
  String get noSessionsYet => 'No hay sesiones registradas en este periodo.';
  @override
  String playsCount(int count) =>
      count == 1 ? '1 reproducción' : '$count reproducciones';
  @override
  String minutesUnit(int mins) => '$mins min';

  @override
  String outcomeLabel(String outcome) {
    return switch (outcome.trim().toLowerCase()) {
      'open' => 'En curso',
      'completed' => 'Completada',
      'skipped' => 'Saltada',
      'replaced' => 'Reemplazada',
      'interrupted' => 'Interrumpida',
      'error' => 'Error',
      _ => outcome.toUpperCase(),
    };
  }

  // Settings Screen
  @override
  String get settingsSubtitle =>
      'Audio, idioma y sincronización entre dispositivos.';
  @override
  String get eqSectionTitle => 'Ecualizador de 10 bandas';
  @override
  String get enabledLabel => 'Activado';
  @override
  String get eqPresetCustom => 'Personalizado';
  @override
  String get eqResetFlat => 'Restablecer';

  @override
  String eqPresetLabel(String englishName) => switch (englishName) {
    'Flat' => 'Plano',
    'Bass Boost' => 'Refuerzo de graves',
    'Vocal' => 'Vocal',
    'Acoustic' => 'Acústico',
    'Electronic' => 'Electrónica',
    'Late Night' => 'Nocturno',
    _ => englishName,
  };

  @override
  String get generalSectionTitle => 'General';
  @override
  String get languageTitle => 'Idioma';
  @override
  String get languageLabel => 'Idioma de la aplicación';
  @override
  String get loudnessTitle => 'Normalización de volumen';
  @override
  String loudnessSubtitle(double trimDb) {
    final sign = trimDb >= 0 ? '+' : '';
    return 'Equilibra el volumen entre pistas ($sign${trimDb.toStringAsFixed(1)} dB)';
  }

  @override
  String get ytAccountTitle => 'Cuenta de YouTube Music';
  @override
  String get youtubeListeningHistory => 'Historial de escucha de YouTube Music';
  @override
  String get switchAccount => 'Cambiar cuenta';
  @override
  String get addAccount => 'Añadir cuenta';
  @override
  String get activeAccount => 'Activa';
  @override
  String get removeAccount => 'Cerrar sesión de la cuenta';
  @override
  String get switchingAccount => 'Cambiando de cuenta…';
  @override
  String get accountChangeFailed => 'No se pudo actualizar la cuenta.';
  @override
  String savedAccountName(int number) => 'Cuenta de YouTube Music $number';

  @override
  String get importCookies => 'Importar cookies';
  @override
  String get signOut => 'Cerrar sesión';
  @override
  String get cookieDialogTitle => 'Importar cookies de YouTube Music';
  @override
  String get cookieDialogHint =>
      'Pega el encabezado Cookie de music.youtube.com (debe incluir SAPISID o __Secure-3PAPISID). Se guarda solo en el almacén seguro del sistema.';
  @override
  String get saveCookies => 'Guardar cookies';
  @override
  String get cookiesSaved => 'Cookies guardadas de forma segura.';
  @override
  String get cookiesFailed => 'Error al importar cookies.';
  @override
  String recreateEngineLabel(int instanceId) =>
      'Reiniciar motor (mpv #$instanceId)';
  @override
  String get copyDiagnosticsLabel => 'Copiar registros de diagnóstico';
  @override
  String get diagnosticsCopiedToast =>
      'Registros de diagnóstico copiados (sin cookies, tokens ni datos de cuenta).';

  @override
  String get audioOutputTitle => 'Dispositivo de salida de audio';
  @override
  String get audioOutputEmpty => 'Esperando dispositivos de audio...';
  @override
  String get audioDeviceSystemDefault => 'Predeterminado del sistema';

  @override
  String get syncSectionTitle => 'Sincronización PocketBase';
  @override
  String get syncSectionSubtitle =>
      'Tu historial y ajustes se mantienen sincronizados entre dispositivos.';
  @override
  String get syncConnected => 'Conectado';
  @override
  String get syncLocalOnly => 'Local';
  @override
  String get serverUrlLabel => 'URL del servidor';
  @override
  String get saveUrl => 'Guardar';
  @override
  String get saveUrlOk => 'URL del servidor guardada.';
  @override
  String get testConnection => 'Probar';
  @override
  String get testConnectionOk => 'Conexión correcta.';
  @override
  String get emailLabel => 'Correo electrónico';
  @override
  String get passwordLabel => 'Contraseña';
  @override
  String get signIn => 'Iniciar sesión';
  @override
  String get signInOk => 'Sesión iniciada.';
  @override
  String get autoSyncTitle => 'Sincronización automática';
  @override
  String get syncNow => 'Sincronizar ahora';
  @override
  String get syncNowOk => 'Sincronización completada.';
  @override
  String get syncing => 'Sincronizando…';
  @override
  String get thisDeviceLabel => 'Este dispositivo';
  @override
  String pendingEventsLabel(int count) => 'Eventos pendientes: $count';
  @override
  String get watchtimeGateTitle => 'Reporte de reproducción (Dev)';
  @override
  String get debugModeHint =>
      'Inicia con --dart-define=UI=debug para abrir la vista de diagnóstico.';

  @override
  String linkResolving(String kind) => 'Resolviendo enlace ($kind)...';
  @override
  String linkPlaying(String id) => 'Reproduciendo: $id';
  @override
  String get unknownArtist => 'Artista desconocido';

  @override
  Map<String, String> get _exactShelfTitles => const {
    'quick picks': 'Selección rápida',
    'speed dial': 'Acceso rápido',
    'listen again': 'Volver a escuchar',
    'song mixes': 'Mixes de canciones',
    'mixed for you': 'Mixes para ti',
    'daily mixes': 'Mixes diarios',
    'mood mixes': 'Mixes de estado de ánimo',
    'energy mixes': 'Mixes con energía',
    'chill mixes': 'Mixes relajados',
    'relax mixes': 'Mixes para relajarse',
    'workout mixes': 'Mixes de entrenamiento',
    'focus mixes': 'Mixes de concentración',
    'commute mixes': 'Mixes para el trayecto',
    'party mixes': 'Mixes de fiesta',
    'sleep mixes': 'Mixes para dormir',
    'romance mixes': 'Mixes románticos',
    'start radio from a song': 'Iniciar radio con una canción',
    'forgotten favorites': 'Favoritos olvidados',
    'long listens': 'Escuchas largas',
    'from your library': 'De tu biblioteca',
    'from the community': 'De la comunidad',
    'trending': 'Tendencias',
    'trending songs': 'Canciones en tendencia',
    'trending songs for you': 'Canciones en tendencia para ti',
    'trending music videos': 'Videos musicales en tendencia',
    'trending shorts': 'Shorts en tendencia',
    'recommended music videos': 'Videos musicales recomendados',
    'recommended albums': 'Álbumes recomendados',
    'recommended radios': 'Radios recomendadas',
    'recommended artists': 'Artistas recomendados',
    'recommended playlists': 'Playlists recomendadas',
    'recommended for you': 'Recomendado para ti',
    'music videos for you': 'Videos musicales para ti',
    'albums for you': 'Álbumes para ti',
    'playlists for you': 'Playlists para ti',
    'episodes for you': 'Episodios para ti',
    'shows for you': 'Programas para ti',
    'podcasts for you': 'Podcasts para ti',
    'picked for you': 'Elegido para ti',
    'your favorites': 'Tus favoritos',
    'all-time favorites': 'Favoritos de siempre',
    'new releases': 'Novedades',
    'new albums & singles': 'Nuevos álbumes y sencillos',
    'new albums and singles': 'Nuevos álbumes y sencillos',
    'new music videos': 'Nuevos videos musicales',
    'fresh finds': 'Descubrimientos recientes',
    'new & notable': 'Nuevos y destacados',
    'charts': 'Listas de éxitos',
    'top charts': 'Principales listas',
    'top songs': 'Canciones populares',
    'top music videos': 'Videos musicales populares',
    'top episodes': 'Episodios populares',
    'top artists': 'Artistas populares',
    'global top songs': 'Éxitos globales',
    'daily top music videos': 'Videos más vistos del día',
    'weekly top songs': 'Canciones más escuchadas de la semana',
    "today's biggest hits": 'Los mayores éxitos de hoy',
    'moods & genres': 'Estados de ánimo y géneros',
    'moods and genres': 'Estados de ánimo y géneros',
    'covers and remixes': 'Versiones y remixes',
    'covers & remixes': 'Versiones y remixes',
    'live performances': 'Actuaciones en vivo',
    'live concerts': 'Conciertos en vivo',
    'official videos': 'Videos oficiales',
    'fans might also like': 'A los fans también les gusta',
    'similar artists': 'Artistas similares',
    'related artists': 'Artistas relacionados',
    'you might also like': 'También te puede gustar',
    'artists to watch': 'Artistas destacados',
    'more from this artist': 'Más de este artista',
    'featured on': 'Aparece en',
    'community playlists': 'Playlists de la comunidad',
    'featured playlists': 'Playlists destacadas',
    'songs': 'Canciones',
    'videos': 'Videos',
    'albums': 'Álbumes',
    'albums & singles': 'Álbumes y sencillos',
    'singles': 'Sencillos',
    'singles & eps': 'Sencillos y EP',
    'artists': 'Artistas',
    'playlists': 'Playlists',
    'episodes': 'Episodios',
    'podcasts': 'Podcasts',
    'profiles': 'Perfiles',
    'other versions': 'Otras versiones',
    'other performances': 'Otras actuaciones',
    'throwbacks': 'Recuerdos',
    'classics': 'Clásicos',
    'energize': 'Energía',
    'feel good': 'Buen ánimo',
    'workout': 'Entrenamiento',
    'focus': 'Concentración',
    'relax': 'Relajación',
    'chill': 'Tranquilo',
    'commute': 'Trayecto',
    'party': 'Fiesta',
    'romance': 'Romance',
    'sleep': 'Dormir',
    'sad': 'Triste',
    'keep listening': 'Seguir escuchando',
    'your mixes': 'Tus mixes',
    'mixes for you': 'Mixes para ti',
    'replay': 'Volver a escuchar',
    'on repeat': 'En repetición',
    'your top songs': 'Tus canciones favoritas',
    'your favorite artists': 'Tus artistas favoritos',
    'favorites': 'Favoritos',
    'recently played': 'Escuchado recientemente',
    'recently added': 'Añadido recientemente',
    'discover': 'Descubrir',
    'music videos': 'Videos musicales',
    'songs for you': 'Canciones para ti',
    'artists for you': 'Artistas para ti',
    'videos for you': 'Videos para ti',
    'radios for you': 'Radios para ti',
    'quick picks for you': 'Selección rápida para ti',
    'new releases for you': 'Novedades para ti',
    'popular songs': 'Canciones populares',
    'popular albums': 'Álbumes populares',
    'popular releases': 'Lanzamientos populares',
    'popular playlists': 'Playlists populares',
    'popular artists': 'Artistas populares',
    'popular music videos': 'Videos musicales populares',
    'latest releases': 'Últimos lanzamientos',
    'new singles': 'Nuevos sencillos',
    'new albums': 'Nuevos álbumes',
    'new playlists': 'Nuevas playlists',
    'top albums': 'Álbumes destacados',
    'top playlists': 'Playlists destacadas',
    'top tracks': 'Canciones destacadas',
    'top videos': 'Videos destacados',
    'viral songs': 'Canciones virales',
    'viral hits': 'Éxitos virales',
    'rising artists': 'Artistas emergentes',
    'discography': 'Discografía',
    'compilations': 'Recopilaciones',
    'appears on': 'Aparece en',
    'based on your listening': 'Basado en lo que escuchas',
    'music to get you started': 'Música para empezar',
    'listen to this': 'Escucha esto',
    'hits': 'Éxitos',
    'chill out': 'Para relajarse',
    'feel-good music': 'Música para sentirte bien',
    'late night vibes': 'Ambiente nocturno',
    'soothing tunes': 'Melodías relajantes',
  };

  @override
  Map<String, String> get _exactMixItemTitles => const {
    'my supermix': 'Mi Supermix',
    'discover mix': 'Mix de descubrimiento',
    'new release mix': 'Mix de novedades',
    'replay mix': 'Mix de repetición',
    'archive mix': 'Mix de archivo',
    'liked music': 'Música que te gusta',
    'episodes for later': 'Episodios para más tarde',
  };

  @override
  String get itemSingle => 'Sencillo';
  @override
  String get itemPodcast => 'Podcast';
  @override
  String get itemEpisode => 'Episodio';

  @override
  String _formatSimilarTo(String target) => 'Similares a $target';
  @override
  String _formatBecauseListened(String target) => 'Porque escuchaste $target';
  @override
  String _formatMoreFrom(String target) => 'Más de $target';
  @override
  String _formatMoreLike(String target) => 'Más como $target';
  @override
  String _formatStartRadioFrom(String target) => 'Iniciar radio con $target';
  @override
  String _formatTrendingIn(String place) => 'Tendencias en $place';
  @override
  String _formatTopSongsIn(String place) => 'Éxitos en $place';
  @override
  String _formatGenreMixes(String genre) => 'Mixes de $genre';
  @override
  String _formatInspiredBy(String target) => 'Inspirado en $target';
  @override
  String _formatPlaylistsFeaturing(String target) => 'Playlists con $target';
  @override
  String _formatMyMix(String number) => 'Mi Mix $number';
  @override
  String _formatSubtitleSongs(String count, int? numericCount) =>
      numericCount == 1 ? '$count canción' : '$count canciones';
  @override
  String _formatSubtitleVideos(String count, int? numericCount) =>
      numericCount == 1 ? '$count video' : '$count videos';
  @override
  String _formatSubtitleEpisodes(String count, int? numericCount) =>
      numericCount == 1 ? '$count episodio' : '$count episodios';
  @override
  String _formatSubtitlePlays(String count) => '$count reproducciones';
  @override
  String _formatSubtitleViews(String count) => '$count vistas';
  @override
  String _formatSubtitleSubscribers(String count) => '$count suscriptores';
  @override
  String _formatSubtitleMonthlyAudience(String count) =>
      '$count oyentes mensuales';

  @override
  String localizeMoodChip(String rawLabel) {
    final trimmed = rawLabel.trim();
    return switch (trimmed.toLowerCase()) {
      'all' => 'Todo',
      'deep cuts' => 'Joyas ocultas',
      'popular' => 'Popular',
      'familiar' => 'Conocidas',
      'familiar songs' => 'Canciones conocidas',
      'discover' => 'Descubrir',
      'romance' => 'Romance',
      'energize' => 'Energía',
      'workout' => 'Entreno',
      'relax' => 'Relajación',
      'focus' => 'Concentración',
      'party' => 'Fiesta',
      'commute' => 'Trayecto',
      'sad' => 'Triste',
      'feel good' => 'Buen ánimo',
      'sleep' => 'Dormir',
      _ => trimmed,
    };
  }

  // Player Page & Autoplay
  @override
  String get playerTabUpNext => 'A CONTINUACIÓN';
  @override
  String get playerTabLyrics => 'LETRAS';
  @override
  String get playerTabRelated => 'SIMILARES';
  @override
  String get playingFromLabel => 'Reproduciendo desde:';
  @override
  String get queueTrackAdded => 'Añadida';
  @override
  String get saveQueueButton => 'Guardar';
  @override
  String get autoplayTitle => 'Reproducción automática';
  @override
  String get autoplaySubtitle =>
      'Añade canciones similares al final de la cola.';
  @override
  String get autoplayOnBanner => 'Reproducción automática activada';
  @override
  String get autoplayOffHint =>
      'Reproducción automática desactivada: solo sonarán las pistas en cola.';
  @override
  String get toastAddedQueueAutoplayOff =>
      'Añadido a la cola • Reproducción automática desactivada';
  @override
  String get relatedLoading => 'Cargando contenido similar...';
  @override
  String get relatedEmpty =>
      'No se encontró contenido relacionado para esta pista.';
  @override
  String get chipAllFallback => 'Todo';
  @override
  String get playlistLabel => 'Playlist';
  @override
  String get albumLabel => 'Álbum';
  @override
  String get artistLabel => 'Artista';

  // Profile Settings
  @override
  String get profileSectionTitle => 'Perfil';
  @override
  String profileSectionSubtitle(String service) =>
      'Usa tu nombre y foto de $service o configura un perfil personalizado.';
  @override
  String get profileSourceCustom => 'Perfil personalizado';
  @override
  String profileSource(String service) => 'Cuenta de $service';
  @override
  String get profileDisplayNameLabel => 'Nombre visible';
  @override
  String profileDisplayNameHint(String service) =>
      'Déjalo vacío para usar tu nombre de $service';
  @override
  String get profileAvatarUrlLabel => 'Ruta de archivo o URL de foto';
  @override
  String get profileAvatarUrlHint =>
      'Elige una imagen local o pega una URL https://...';
  @override
  String get profileChoosePhoto => 'Elegir foto';
  @override
  String get profileSave => 'Guardar perfil';
  @override
  String profileReset(String service) => 'Restablecer al perfil de $service';
  @override
  String get profileSavedToast => 'Ajustes de perfil guardados.';
  @override
  String profileResetToast(String service) =>
      'Ahora se usa tu perfil de $service.';
  @override
  String get profilePhotoUpdatedToast => 'Foto de perfil actualizada.';
  @override
  String get profilePickerUnavailable =>
      'El selector de archivos no está disponible en esta plataforma; pega una URL de imagen.';

  // Watch-History Reporting
  @override
  String get reportYtHistoryTitle => 'Informar al historial de YouTube';
  @override
  String get reportYtHistorySubtitle =>
      'Envía las pistas reproducidas a tu historial de YouTube Music para mejorar tus recomendaciones.';

  // Media mode & layout
  @override
  String get toastDislikedUpdated =>
      'No me gusta · Recomendaciones actualizadas';
  @override
  String get mediaModeSong => 'Canción';
  @override
  String get mediaModeVideo => 'Video';
  @override
  String get mediaVideoUnavailable =>
      'No hay transmisión de video disponible para esta pista';
  @override
  String get videoLoadFailed => 'Video no disponible';
  @override
  String get heatwaveTitle => 'Efectos de fondo GPU en vivo';
  @override
  String get playerBarLayoutTitle => 'Diseño de la barra';
  @override
  String get playerBarLayoutSubtitle =>
      'Elige cómo se organizan los controles y la información de la pista.';
  @override
  String get sidebarPlaylistLayoutTitle => 'Diseño de listas laterales';
  @override
  String get sidebarPlaylistLayoutSubtitle =>
      'Elige si las playlists laterales muestran portadas cuadradas o texto compacto.';
  @override
  String get layoutYouTubeMusic => 'Diseño YouTube Music';
  @override
  String get layoutCenteredPlayer => 'Diseño centrado';
  @override
  String get layoutArtworkSidebar => 'Diseño con portadas';
  @override
  String get heatwaveSubtitle =>
      'Activa las ondas animadas en Inicio y en la pantalla de reproducción.';

  // Search
  @override
  String get searchFilterAll => 'Todo';
  @override
  String get searchFilterSongs => 'Canciones';
  @override
  String get searchFilterVideos => 'Videos';
  @override
  String get searchFilterAlbums => 'Álbumes';
  @override
  String get searchFilterArtists => 'Artistas';
  @override
  String get searchFilterPlaylists => 'Playlists';
  @override
  String get searchTopResult => 'Mejor resultado';
  @override
  String get searchShowingResultsFor => 'Mostrando resultados para:';
  @override
  String get searchInsteadFor => 'Buscar en su lugar:';
  @override
  String get searchDidYouMean => '¿Quisiste decir?:';
  @override
  String get searchRecentTitle => 'Búsquedas recientes';
  @override
  String searchResultsTitle(String query) => 'Resultados de “$query”';
  @override
  String searchEmptyMessage(String query) =>
      'No se encontraron resultados en YouTube Music para “$query”.';
  @override
  String get searchStartHint =>
      'Escribe una canción, artista, álbum o video arriba y pulsa Enter.';
  @override
  String get actionUndo => 'Deshacer';
  @override
  String get playAction => 'Reproducir';
  @override
  String get actionSwipeRemove => 'Quitar';
  @override
  String toastQueueRemoved(String title) => '“$title” quitada de la cola';
  @override
  String get toastSyncCompleted => 'Sincronización completada';

  // Appearance & Performance
  @override
  String get appearancePerformanceTitle => 'Apariencia y rendimiento';
  @override
  String get performanceModeTitle => 'Modo rendimiento';
  @override
  String get performanceModeSubtitle =>
      'Desactiva los shaders de fondo y animaciones para reducir al mínimo el uso de GPU al jugar.';
  @override
  String get pauseUnfocusedAnimationsTitle =>
      'Pausar animaciones en segundo plano';
  @override
  String get pauseUnfocusedAnimationsSubtitle =>
      'Reduce el uso de GPU cuando la ventana pierde el foco. Desactívalo para mantenerlas en un segundo monitor.';
  @override
  String get startupAnimationTitle => 'Animación de inicio';
  @override
  String get startupAnimationSubtitle =>
      'Reproduce la animación de apertura al iniciar Sona.';

  // Artist Page
  @override
  String get showAllAction => 'Mostrar todo';
  @override
  String get loadMoreResults => 'Cargar más resultados';
  @override
  String get artistTopSongs => 'Canciones populares';
  @override
  String get artistShuffle => 'Aleatorio';
  @override
  String get artistRadio => 'Radio';
  @override
  String get artistAbout => 'Información';

  // Updates
  @override
  String get updatesTitle => 'Acerca de y actualizaciones';
  @override
  String updateCurrentVersion(String version) => 'Versión actual: v$version';
  @override
  String get openSourceLicenses => 'Licencias de código abierto';
  @override
  String get licenseLegalese =>
      'Copyright (C) 2026 Colaboradores de Sona · Solo GNU GPL v3.0 · Sin garantía.';
  @override
  String get updateCheck => 'Buscar actualizaciones';
  @override
  String get updateChecking => 'Buscando actualizaciones…';
  @override
  String get updateUpToDate => 'Sona está actualizado';
  @override
  String updateAvailable(String version) =>
      'Nueva versión disponible: v$version';
  @override
  String updateAvailablePatch(String version, String sizeLabel) =>
      'Nueva versión disponible: v$version · parche rápido ~$sizeLabel';
  @override
  String get updateAction => 'Actualizar';
  @override
  String get updateNow => 'Actualizar ahora';
  @override
  String get updateWhatsNew => 'Novedades';
  @override
  String get updateSkipVersion => 'Omitir esta versión';
  @override
  String get updateDismiss => 'Cerrar aviso';
  @override
  String updateDownloading(int percent) => 'Descargando… $percent%';
  @override
  String updateDownloadingPatch(int percent, String sizeLabel) =>
      'Descargando parche rápido… $percent% (~$sizeLabel)';
  @override
  String get updateInstalling => 'Iniciando instalación…';
  @override
  String get updateApplyingPatch => 'Aplicando actualización rápida…';
  @override
  String get updatePatchFailedNotice =>
      'No se pudo aplicar la actualización rápida y Sona revirtió los cambios con seguridad. Reintenta con el instalador completo.';
  @override
  String get updateRetryFullInstaller => 'Usar instalador completo';
  @override
  String updateCompletedToast(String version) => 'Sona actualizado a v$version';
  @override
  String get updateRepositoryMissing =>
      'El repositorio de actualizaciones no está configurado.';
  @override
  String get updateCheckFailed =>
      'No se pudieron comprobar las actualizaciones. Inténtalo más tarde.';
  @override
  String get updateDownloadFailed =>
      'No se pudo descargar la actualización. Inténtalo de nuevo.';
  @override
  String get updateInstallFailed =>
      'No se pudo iniciar el instalador. Inténtalo de nuevo.';
  @override
  String get updateWindowsOnly =>
      'Las actualizaciones integradas están disponibles en Windows.';
  @override
  String get artistLoadErrorTitle => 'No se pudo cargar la página del artista';
  @override
  String get removeFromHistoryTooltip => 'Quitar del historial de búsqueda';
  @override
  String get clearSearchHistory => 'Borrar historial de búsqueda';
  @override
  String get deletePlaylist => 'Eliminar playlist';
  @override
  String confirmPlaylistDeletion(String title, String provider) =>
      '¿Eliminar “$title” de tu cuenta de $provider?';
  @override
  String get playlistNeedsEdit =>
      'Playlist creada. Ábrela para reintentar guardar los detalles.';
  @override
  String get playlistDeleted => 'Playlist eliminada.';
  @override
  String get editPlaylist => 'Editar playlist';
  @override
  String get chooseCover => 'Elegir portada';
  @override
  String get playlistCoverLocalHint =>
      'Visible solo en este perfil de Sona en este dispositivo. Arrastra una imagen o GIF.';
  @override
  String get dropCoverHint => 'Suelta una imagen o GIF aquí';
  @override
  String get playlistLinkLabel => 'Enlace de la playlist';
  @override
  String get copyLinkAction => 'Copiar';
  @override
  String get copiedAction => 'Copiado';
  @override
  String get playlistLinkCopied => 'Enlace de la playlist copiado.';
  @override
  String get unsupportedCoverFormat =>
      'Archivo no compatible. Suelta una imagen PNG, JPG, WebP o GIF.';
  @override
  String get coverSaveFailed => 'No se pudo guardar la portada.';
  @override
  String get hourlyListening => 'Escucha por hora';
  @override
  String get allListeningAccounts => 'Todas las cuentas';
  @override
  String get listeningAccountFilter => 'Filtrar estadísticas por cuenta';
  @override
  String get searchHistoryNoMatch => 'No hay coincidencias en el historial';
  @override
  String get playlistDropNetwork =>
      'Comprueba la conexión y vuelve a añadir la canción.';
  @override
  String get playlistDropAuth =>
      'Comprueba tu cuenta y los permisos de la lista.';
  @override
  String get playlistDropFailure =>
      'No se pudo añadir la canción. Elige una lista editable o revisa tu cuenta.';
  @override
  String get playlistReadOnly => 'Lista de solo lectura';
  @override
  String hotkeyAlternative(String keys) => 'Prueba $keys';
  @override
  String get searchHistoryEmpty => 'Aún no hay historial de búsqueda';
  @override
  String get actionPinToSidebar => 'Fijar en barra lateral';
  @override
  String get actionUnpinFromSidebar => 'Desfijar de barra lateral';
  @override
  String toastPinnedToSidebar(String title) =>
      '"$title" fijada en la barra lateral';
  @override
  String toastUnpinnedFromSidebar(String title) =>
      '"$title" quitada de la barra lateral';
  @override
  String get undoAction => 'Deshacer';
  @override
  String get tooltipPlayPlaylist => 'Reproducir playlist';

  @override
  String get removePlaylistItem => 'Quitar de la playlist';
  @override
  String get follow => 'Seguir';
  @override
  String get unfollow => 'Dejar de seguir';
  @override
  String get albumUnavailable => 'La información del álbum no está disponible.';
  @override
  String get openAlbum => 'Abrir álbum';

  // Theme Color
  @override
  String get themeColorTitle => 'Color del tema';
  @override
  String get themeColorSubtitle =>
      'Adapta el color de acento a la portada actual o mantén un color fijo.';
  @override
  String get themeModeDynamic => 'Dinámico (Portada)';
  @override
  String get themeModeStatic => 'Color fijo';

  // Feedback
  @override
  String get feedbackTitle => 'Comentarios';
  @override
  String get feedbackSubtitle =>
      'Comparte reportes de errores, ideas o sugerencias para mejorar Sona.';
  @override
  String get feedbackButton => 'Comentarios';
  @override
  String get feedbackDialogTitle => 'Enviar comentarios';
  @override
  String get feedbackCategoryLabel => 'Categoría';
  @override
  String get feedbackTypeBug => 'Reporte de error';
  @override
  String get feedbackTypeFeature => 'Solicitud de función';
  @override
  String get feedbackTypeSuggestion => 'Sugerencia';
  @override
  String get feedbackTypeOther => 'Otro';
  @override
  String get feedbackMessageLabel => 'Mensaje';
  @override
  String get feedbackMessageHint =>
      'Cuéntanos qué ocurrió o qué te gustaría ver...';
  @override
  String feedbackMessageMinHint(int min) => 'Mínimo $min caracteres';
  @override
  String get feedbackContactLabel =>
      'Contacto (opcional — Discord, GitHub o correo)';
  @override
  String get feedbackContactHint => '@usuario o nombre@ejemplo.com';
  @override
  String get feedbackPrivacyNotice =>
      'Solo se envía tu mensaje, la versión de la app y la versión del sistema operativo. No se incluyen datos de cuenta, tokens ni historial.';
  @override
  String get feedbackPreferGitHub => '¿Prefieres GitHub Issues?';
  @override
  String get feedbackSubmit => 'Enviar';
  @override
  String get feedbackSending => 'Enviando...';
  @override
  String get feedbackSentToast => 'Comentarios enviados. ¡Gracias!';
  @override
  String get feedbackGitHubLinkCopiedToast =>
      'Enlace de GitHub Issues copiado al portapapeles.';
  @override
  String feedbackCooldownRemaining(int minutes) => minutes == 1
      ? 'Podrás enviar comentarios de nuevo en 1 minuto.'
      : 'Podrás enviar comentarios de nuevo en $minutes minutos.';

  // Sign-In Screen
  @override
  String get signInTitle => 'Iniciar sesión';
  @override
  String get continueWithGoogle => 'Continuar con Google';

  // Smooth Pause/Resume Fade
  @override
  String get smoothPauseFadeTitle => 'Fundido suave al pausar/reanudar';
  @override
  String get smoothPauseFadeSubtitle =>
      'Atenúa suavemente el volumen durante 150 ms al pausar o reanudar.';

  // Discord Rich Presence
  @override
  String get discordRpcTitle => 'Discord Rich Presence';
  @override
  String get discordRpcSubtitle =>
      'Muestra lo que escuchas en tu perfil de Discord mediante IPC local.';
  @override
  String get discordRpcEnableTitle => 'Activar Discord Rich Presence';
  @override
  String get discordRpcEnableSubtitle =>
      'Muestra título, artista, portada y tiempo transcurrido mientras Discord esté abierto.';
  @override
  String get discordRpcShowPausedTitle => 'Mostrar en pausa';
  @override
  String get discordRpcShowPausedSubtitle =>
      'Mantiene visible la pista actual con indicador de pausa en lugar de limpiar el estado.';
  @override
  String get discordRpcListenButtonTitle =>
      'Mostrar botón "Escuchar en YouTube Music"';
  @override
  String get discordRpcListenButtonSubtitle =>
      'Añade un botón de enlace directo a la pista actual en YouTube Music.';
  @override
  String get discordRpcAppIdLabel => 'ID de aplicación de Discord (opcional)';
  @override
  String get discordRpcAppIdHint => 'ej. 1234567890123456789';
  @override
  String get discordRpcAppIdSave => 'Guardar ID';
  @override
  String get discordRpcAppIdSaved => 'ID de aplicación de Discord guardado.';
  @override
  String get discordRpcStatusConnected => 'Conectado a Discord';
  @override
  String get discordRpcStatusWaiting => 'Esperando a Discord';
  @override
  String get discordRpcVisibilityHint =>
      'En Discord, asegúrate de no estar Invisible y de tener activada la privacidad de actividad.';
  @override
  String get discordRpcUnconfiguredNote =>
      'Esta compilación no incluye un ID de aplicación de Discord. Introduce el tuyo desde Discord Developer Portal.';

  // ListenBrainz Scrobbling
  @override
  String get scrobblingTitle => 'Integraciones y Scrobbling';
  @override
  String get scrobblingSubtitle =>
      'Envía tus reproducciones a ListenBrainz por perfil con reintentos sin conexión.';
  @override
  String get listenBrainzEnableTitle => 'Activar scrobbling en ListenBrainz';
  @override
  String get listenBrainzEnableSubtitle =>
      'Envía reproducciones en curso y completadas a ListenBrainz o a un servidor compatible.';
  @override
  String get listenBrainzTokenLabel => 'Token de usuario de ListenBrainz';
  @override
  String get listenBrainzTokenHint => 'Pega tu token de ListenBrainz';
  @override
  String get listenBrainzBaseUrlLabel => 'URL del servidor API (opcional)';
  @override
  String get listenBrainzConnect => 'Verificar y conectar';
  @override
  String get listenBrainzDisconnect => 'Desconectar';
  @override
  String listenBrainzConnectedToast(String user) =>
      'ListenBrainz conectado como $user.';
  @override
  String get listenBrainzDisconnectedToast => 'ListenBrainz desconectado.';
  @override
  String scrobbleConnectedAs(String user) => 'Conectado como $user';
  @override
  String get scrobbleNotConnected => 'No conectado';
  @override
  String scrobblePendingQueue(int count) => count == 1
      ? '1 scrobble sin conexión en cola'
      : '$count scrobbles sin conexión en cola';
  @override
  String get scrobbleFlushNow => 'Reintentar ahora';
  @override
  String scrobbleFlushedToast(int count) => count == 1
      ? 'Se envió 1 scrobble en cola.'
      : 'Se enviaron $count scrobbles en cola.';

  // Global Hotkeys
  @override
  String get globalHotkeysTitle => 'Atajos globales';
  @override
  String get globalHotkeysSubtitle =>
      'Controla Sona en segundo plano o dentro de juegos a pantalla completa con atajos nativos de Windows.';
  @override
  String get globalHotkeysEnableTitle => 'Activar atajos globales';
  @override
  String get globalHotkeysEnableSubtitle =>
      'Registra los siguientes atajos en todo Windows.';
  @override
  String get globalHotkeysReset => 'Restablecer valores';
  @override
  String get globalHotkeysResetToast =>
      'Atajos globales restablecidos a los valores predeterminados.';
  @override
  String get globalHotkeysNotSet => 'Sin asignar';
  @override
  String get globalHotkeysPressPrompt => 'Pulsa un atajo (Esc para cancelar)';
  @override
  String get globalHotkeysClearTooltip => 'Quitar atajo';
  @override
  String get globalHotkeysNeedsModifier =>
      'Incluye Ctrl, Alt, Shift o Win (o usa una tecla de función o multimedia).';
  @override
  String get globalHotkeysUnsupportedKey =>
      'Esta tecla no se puede usar como atajo global de Windows.';
  @override
  String globalHotkeysDuplicateConflict(String others) =>
      'Atajo duplicado: ya asignado a $others.';
  @override
  String get globalHotkeysOsConflict =>
      'No se pudo registrar: ya está reservado por Windows u otra aplicación.';
  @override
  String globalHotkeysActionLabel(String storageKey) => switch (storageKey) {
    'playPause' => 'Reproducir / Pausar',
    'nextTrack' => 'Pista siguiente',
    'previousTrack' => 'Pista anterior',
    'volumeUp' => 'Subir volumen',
    'volumeDown' => 'Bajar volumen',
    'muteToggle' => 'Silenciar / Activar sonido',
    'likeToggle' => 'Me gusta / Quitar',
    'toggleWindow' => 'Mostrar / Ocultar ventana de Sona',
    _ => storageKey,
  };

  @override
  String linkResolvingProvider(String provider) =>
      'Buscando en YouTube Music ($provider)...';
  @override
  String linkOpened(String label) => 'Abierto: $label';
  @override
  String get importPlaylistCardTitle => 'Importar playlist';
  @override
  String get importPlaylistCardSubtitle => 'Spotify · Apple Music';
  @override
  String get importPlaylistDialogTitle => 'Importar playlist';
  @override
  String get importPlaylistDialogSubtitle =>
      'Pega el enlace público de una playlist de Spotify o Apple Music. La playlist se crea en tu cuenta de YouTube Music y la portada queda solo en Sona.';
  @override
  String get importPlaylistUrlLabel => 'Enlace de Spotify o Apple Music';
  @override
  String get importPlaylistUrlHint =>
      'https://open.spotify.com/playlist/... o https://music.apple.com/...';
  @override
  String get importPlaylistPasteAction => 'Pegar';
  @override
  String get importPlaylistFetchAction => 'Continuar';
  @override
  String get importPlaylistFetching => 'Cargando playlist...';
  @override
  String get importPlaylistOriginalCoverHint =>
      'Portada original conservada solo en Sona (arrastra o elige una imagen para cambiarla)';
  @override
  String get importPlaylistCustomCoverHint =>
      'Portada personalizada elegida (solo visible en Sona)';
  @override
  String get importPlaylistDefaultCoverHint =>
      'Se usará la portada predeterminada de YouTube Music';
  @override
  String get importPlaylistUseOriginalCover => 'Usar original';
  @override
  String get importPlaylistTracksPreviewTitle => 'Pistas';
  @override
  String importPlaylistTruncatedNotice(int loaded, int total) =>
      'La vista previa pública de Spotify incluye las primeras $loaded de $total pistas.';
  @override
  String get importPlaylistStartAction => 'Importar';
  @override
  String get importPlaylistBackAction => 'Cambiar enlace';
  @override
  String importPlaylistMatchingStatus(int processed, int total, int matched) =>
      'Buscando coincidencias ($processed / $total) · $matched encontradas';
  @override
  String get importPlaylistCreatingStatus =>
      'Creando playlist y añadiendo pistas...';
  @override
  String importPlaylistDoneTitle(int matched, int total) =>
      'Se importaron $matched de $total pistas';
  @override
  String get importPlaylistDoneCoverFallback =>
      'No se pudo descargar la portada original; se usó la predeterminada.';
  @override
  String importPlaylistUnmatchedTitle(int count) => count == 1
      ? 'No se encontró coincidencia para 1 pista'
      : 'No se encontró coincidencia para $count pistas';
  @override
  String get importPlaylistOpenAction => 'Abrir playlist';
  @override
  String get importPlaylistCloseAction => 'Cerrar';
  @override
  String get importPlaylistCancelled => 'Importación cancelada.';
  @override
  String get importPlaylistSignInRequired =>
      'Inicia sesión en YouTube Music primero para importar playlists.';
  @override
  String get linkPreviewNotFound => 'No se pudo encontrar este enlace';
  @override
  String get linkPreviewLoading => 'Cargando vista previa...';

  // Home layout editor & sidebar hover drawer
  @override
  String get editHome => 'Editar Inicio';
  @override
  String get editHomeSubtitle =>
      'Muestra, oculta o arrastra secciones para ordenar tu pantalla de Inicio.';
  @override
  String get homeShelfQuickAccess => 'Acceso rápido';
  @override
  String get done => 'Listo';
  @override
  String get resetDefaultOrder => 'Restablecer';
  @override
  String get homeEditorEmpty => 'Cargando secciones de Inicio…';
  @override
  String get homeMoodFiltersTitle => 'Filtros de estado de ánimo';
  @override
  String get homeMoodFiltersSubtitle =>
      'Una fila de chips sobre el feed para filtrarlo por un estado de ánimo o género.';
  @override
  String get homeEditorShelvesSectionTitle => 'Secciones de Inicio';
  @override
  String get homeShelfQuickAccessSubtitle =>
      'Tus accesos rápidos y favoritos fijados';
  @override
  String get homeShelfHighlightsTitle => 'Destacados';
  @override
  String get homeShelfHighlightsSubtitle =>
      'Selecciones de cada una de las secciones de abajo';
  @override
  String get homeShelfRecentCollectionsTitle => 'Volver a escuchar';
  @override
  String get homeShelfRecentCollectionsSubtitle =>
      'Álbumes y playlists que escuchaste hace poco';
  @override
  String get homeShelfWeeklyArtistsTitle => 'Tus artistas esta semana';
  @override
  String get homeShelfWeeklyArtistsSubtitle => 'Los artistas que más escuchas';
  @override
  String get homeShelfHeavyRotationTitle => 'En rotación';
  @override
  String get homeShelfHeavyRotationSubtitle =>
      'Álbumes a los que siempre vuelves';
  @override
  String get homeShelfNewFromArtistsTitle => 'Novedades de tus artistas';
  @override
  String get homeShelfNewFromArtistsSubtitle =>
      'Música nueva de los artistas que escuchas o sigues';
  @override
  String get homeShelfTimeOfDayTitle => 'A estas horas';
  @override
  String get homeShelfTimeOfDaySubtitle =>
      'Lo que sueles escuchar a esta hora del día';
  @override
  String get homeShelfShortcutsTitle => 'Atajos';
  @override
  String get homeShelfShortcutsSubtitle => 'Tus elementos fijados, a un clic';
  @override
  String get homeShelfFillsAsYouListen => 'Se llena al escuchar';
  @override
  String get homeShelfFromYouTubeMusic => 'De YouTube Music';
  @override
  String get homeShelfNotInTodayFeed => 'De YouTube Music · No aparece hoy';

  // Multi-select & track menu selection
  @override
  String get actionSelect => 'Seleccionar';
  @override
  String multiSelectCount(int count) =>
      count == 1 ? '1 seleccionado' : '$count seleccionados';
  @override
  String get actionRemoveFromList => 'Quitar de la lista';
  @override
  String multiSelectRemoveConfirmTitle(int count) => count == 1
      ? '¿Quitar 1 pista de la lista?'
      : '¿Quitar $count pistas de la lista?';
  @override
  String multiSelectRemoveConfirmBody(int count) => count == 1
      ? 'La pista seleccionada se quitará de esta lista.'
      : 'Las $count pistas seleccionadas se quitarán de esta lista.';
  @override
  String toastAddedTracksToQueue(int count) => count == 1
      ? '1 pista añadida a la cola'
      : '$count pistas añadidas a la cola';
  @override
  String toastAddedTracksToPlaylist(int count, String playlistName) =>
      count == 1
      ? 'Añadida a “$playlistName”'
      : '$count pistas añadidas a “$playlistName”';
  @override
  String toastRemovedTracksFromList(int count) => count == 1
      ? '1 pista quitada de la lista'
      : '$count pistas quitadas de la lista';
  @override
  String toastRemovedTracksFromQueue(int count) => count == 1
      ? '1 pista quitada de la cola'
      : '$count pistas quitadas de la cola';

  // Sleep Timer
  @override
  String get sleepTimerTitle => 'Temporizador';
  @override
  String get sleepTimerBadgeHourSuffix => 'h';
  @override
  String sleepTimerTooltipRemaining(String clock) =>
      'Temporizador · queda $clock';
  @override
  String get sleepTimerTooltipEndOfTrack =>
      'Se detendrá al terminar esta canción';
  @override
  String sleepTimerPresetMinutes(int minutes) => '$minutes min';
  @override
  String get sleepTimerOneHour => '1 hora';
  @override
  String get sleepTimerEndOfTrack => 'Al terminar la canción';
  @override
  String get sleepTimerCustomDuration => 'Duración personalizada';
  @override
  String get sleepTimerStart => 'Iniciar';
  @override
  String get sleepTimerExtendFiveMin => '+5 min';
  @override
  String get sleepTimerExtendTenMin => '+10 min';
  @override
  String sleepTimerStopsAt(String time) => 'La música se detendrá a las $time';
  @override
  String get sleepTimerCancel => 'Cancelar temporizador';
  @override
  String get sleepTimerRemainingLabel => 'Restante';
}
