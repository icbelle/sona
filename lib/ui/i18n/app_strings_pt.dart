part of 'app_strings.dart';

final class _PtStrings extends AppStrings {
  const _PtStrings() : super._();

  @override
  String get code => 'pt';

  @override
  String get accountTip => 'Adicione sua conta do YouTube Music aqui.';
  @override
  String get settingsTip =>
      'Ative o modo desempenho aqui para reduzir o uso de recursos.';
  @override
  String get lyricsPreview => 'Prévia da letra';
  @override
  String get aboutArtist => 'Sobre o artista';
  @override
  String get following => 'Seguindo';
  @override
  String get yourLibrary => 'Sua biblioteca';
  @override
  String get customOrder => 'Ordem personalizada';
  @override
  String get recentOrder => 'Ouvidas recentemente';
  @override
  String get alphabetical => 'Alfabética';
  @override
  String get creatorOrder => 'Criador';

  @override
  String streamError(String? detail) {
    final text = detail ?? '';
    if (RegExp(
      r'tls handshake|handshakeexception|tlsexception|decode_error|mbedtls',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'Falha no handshake TLS. Verifique ferramentas DPI (GoodbyeDPI/Zapret), VPN/proxy ou a verificação HTTPS do antivírus.';
    }
    if (RegExp(
      r'audio output did not respond|wasapi|audio device',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'A saída de áudio não respondeu. Selecione o dispositivo de saída em Configurações e tente novamente.';
    }
    if (RegExp(
      r'auth_required|login_required|sign in|unauthorized|authenticat',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'O YouTube Music não conseguiu verificar sua sessão. Reconecte sua conta e tente novamente.';
    }
    return 'Áudio indisponível. Verifique sua conexão e tente novamente.';
  }

  @override
  String get writeFailure =>
      'Alteração não confirmada. Verifique sua conta e permissões de edição.';
  @override
  String get writeSuccess => 'Playlist atualizada';

  // Navigation
  @override
  String get navHome => 'Início';
  @override
  String get navExplore => 'Explorar';
  @override
  String get navLibrary => 'Biblioteca';
  @override
  String get navDownloads => 'Downloads';
  @override
  String get navAnalytics => 'Estatísticas';
  @override
  String get navSettings => 'Configurações';

  @override
  String get toggleSidebarTooltip => 'Alternar barra lateral';
  @override
  String get newPlaylist => 'Nova playlist';
  @override
  String get autoPlaylistSubtitle => 'Playlist automática';
  @override
  String get likedMusicTitle => 'Músicas marcadas com gostei';
  @override
  String get playlistTitleHint => 'Título da playlist';
  @override
  String get playlistDescHint => 'Descrição (opcional)';
  @override
  String get privacyLabel => 'Privacidade';
  @override
  String get privacyPrivate => 'Privada';
  @override
  String get privacyUnlisted => 'Não listada';
  @override
  String get privacyPublic => 'Pública';
  @override
  String get createAction => 'Criar';
  @override
  String get playlistCreated => 'Playlist criada.';
  @override
  String get playlistAuthRequired =>
      'Entre com sua conta Google para ver sua biblioteca do YouTube Music e criar playlists.';
  @override
  String get sidebarPlaylistsSignInHint => 'Entre para carregar suas playlists';
  @override
  String get exploreSubtitle => 'Lançamentos, paradas e descobertas.';
  @override
  String get librarySubtitle =>
      'Suas playlists salvas, músicas curtidas e biblioteca.';
  @override
  String get libraryNoMatchingPlaylists => 'Nenhuma playlist encontrada.';
  @override
  String get libraryNoPlaylistsYet => 'Sua biblioteca ainda não tem playlists.';
  @override
  String get playAll => 'Reproduzir tudo';
  @override
  String get shufflePlay => 'Aleatório';
  @override
  String get playlistEmpty => 'Ainda não há faixas nesta playlist.';

  // Track & Card Actions
  @override
  String get actionLike => 'Gostei';
  @override
  String get actionUnlike => 'Remover gostei';
  @override
  String get actionDislike => 'Não gostei';
  @override
  String get actionUndislike => 'Remover não gostei';
  @override
  String get actionMore => 'Mais ações';
  @override
  String get actionStartMix => 'Iniciar mix';
  @override
  String get actionPlayNext => 'Tocar a seguir';
  @override
  String get actionAddToQueue => 'Adicionar à fila';
  @override
  String get actionDownload => 'Baixar';
  @override
  String get actionSaveToPlaylist => 'Salvar na playlist';
  @override
  String get actionRemoveFromQueue => 'Remover da fila';
  @override
  String get actionGoToArtist => 'Ir para o artista';
  @override
  String get actionPinListenAgain => 'Fixar em "Ouvir novamente"';
  @override
  String get actionUnpinListenAgain => 'Desafixar de "Ouvir novamente"';
  @override
  String get actionDismissQueue => 'Limpar fila';
  @override
  String get actionCopyLink => 'Copiar link';
  @override
  String get actionPlayNow => 'Tocar agora';
  @override
  String get toastAddedNext => 'Tocará a seguir.';
  @override
  String get toastAddedQueue => 'Adicionada à fila.';
  @override
  String get toastRemovedFromQueue => 'Removida da fila.';
  @override
  String get toastPinnedListenAgain => 'Fixada em "Ouvir novamente".';
  @override
  String get toastUnpinnedListenAgain => 'Removida dos fixados.';
  @override
  String get toastQueueDismissed => 'Fila limpa.';
  @override
  String get toastArtistUnavailable =>
      'A página do artista não está disponível para esta faixa.';
  @override
  String get toastLinkCopied => 'Link copiado para a área de transferência.';
  @override
  String toastAddedToPlaylist(String name) => 'Salva em "$name".';
  @override
  String get noEditablePlaylists => 'Nenhuma playlist de usuário disponível.';

  // Repeat & Shuffle
  @override
  String get tooltipRepeatOff => 'Repetição desativada';
  @override
  String get tooltipRepeatAll => 'Repetir tudo';
  @override
  String get tooltipRepeatOne => 'Repetir uma faixa';
  @override
  String get tooltipShuffle => 'Aleatório';

  // Sidebar footer & top bar
  @override
  String get offlineReadyTitle => 'Pronto offline';
  @override
  String offlineSongsSuffix(int count) =>
      count == 1 ? '• 1 música' : '• $count músicas';
  @override
  String syncStatusLine(bool authenticated, String phase, int pending) {
    if (!authenticated) {
      return 'Dispositivo local • Sync não configurado';
    }
    final label = switch (phase) {
      'ok' => 'Sincronizado',
      'syncing' => 'Sincronizando…',
      'error' => 'Erro de sincronização',
      _ => 'Pronto',
    };
    return '$label • $pending pendentes';
  }

  @override
  String get searchBarHint => 'Pesquise músicas, artistas ou cole um link...';
  @override
  String get searchBarHintCompact => 'Pesquisar ou colar link...';
  @override
  String get accountConnected => 'Conta vinculada';
  @override
  String get accountAnonymous => 'Anônimo';
  @override
  String get navBack => 'Voltar';
  @override
  String get navForward => 'Avançar';
  @override
  String get refresh => 'Atualizar';
  @override
  String get loading => 'Carregando...';
  @override
  String get retry => 'Tentar novamente';
  @override
  String get clear => 'Limpar';
  @override
  String get cancel => 'Cancelar';
  @override
  String get close => 'Fechar';

  @override
  String greetingForHour(int hour, {String? displayName}) {
    final String base;
    if (hour < 5) {
      base = 'Sessão da madrugada';
    } else if (hour < 12) {
      base = 'Bom dia';
    } else if (hour < 18) {
      base = 'Boa tarde';
    } else {
      base = 'Boa noite';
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
  String get quickAccess => 'Acesso rápido';
  @override
  String get loadMore => 'Carregar mais';
  @override
  String get loadingMore => 'Carregando mais...';
  @override
  String get signInWithCookies => 'Entrar com cookies';
  @override
  String get signInWithGoogle => 'Entrar com Google';
  @override
  String get googleSignInWindowTitle => 'Sona — Entrar com Google';
  @override
  String get waitingForGoogleSignIn => 'Aguardando login do Google…';
  @override
  String get googleSignInFailed => 'Falha ao entrar com Google.';
  @override
  String get googleSignInUnavailable =>
      'A janela de login do Google não está disponível nesta plataforma.';
  @override
  String get signInWithCookiesFallback => 'Entrar com cookies';
  @override
  String get accountSignedIn => 'Conectado com o Google.';
  @override
  String get homeLoadErrorTitle => 'Não foi possível carregar o Início';
  @override
  String get homeEmptyTitle => 'Seu feed de descobertas está vazio';
  @override
  String homeEmptyMessage(bool signedIn) {
    return signedIn
        ? 'Atualize para receber novas recomendações ou cole qualquer link do YouTube acima.'
        : 'Entre com sua conta Google para recomendações personalizadas ou cole um link acima para começar a tocar.';
  }

  @override
  String filterNoMatches(String query) =>
      'Nenhuma faixa corresponde a "$query".';
  @override
  String get itemAlbum => 'Álbum';
  @override
  String get itemArtist => 'Artista';
  @override
  String get itemPlaylist => 'Playlist';
  @override
  String get itemTrack => 'Música';
  @override
  String get itemVideo => 'Vídeo';
  @override
  String get scrollLeftTooltip => 'Rolar para a esquerda';
  @override
  String get scrollRightTooltip => 'Rolar para a direita';

  // Queue Drawer
  @override
  String get queueDrawerTitle => 'Fila de reprodução';
  @override
  String get nowPlayingSection => 'TOCANDO AGORA';
  @override
  String get upNextSection => 'A SEGUIR';
  @override
  String get queueEmpty => 'A fila está vazia.';
  @override
  String get queueEmptyHint =>
      'Inicie qualquer faixa no Início ou cole um link do YouTube acima.';
  @override
  String get loadMoreRadio => 'Carregar mais rádio';
  @override
  String get removeFromQueue => 'Remover da fila';
  @override
  String get badgeOffline => 'Offline';
  @override
  String get badgeStream => 'Stream';

  // Bottom Player Bar
  @override
  String get nothingPlaying => 'Nada tocando';
  @override
  String get playerIdleHint =>
      'Escolha uma faixa ou pressione Espaço para tocar';
  @override
  String get tooltipPrevious => 'Anterior (Ctrl+Esq)';
  @override
  String get tooltipNext => 'Próxima (Ctrl+Dir)';
  @override
  String get tooltipPlayPause => 'Tocar / Pausar (Espaço)';
  @override
  String get tooltipLyrics => 'Letra ao vivo';
  @override
  String get tooltipQueue => 'Alternar fila';
  @override
  String get tooltipMute => 'Silenciar / Ativar som (M)';
  @override
  String get tooltipExpand => 'Tela cheia (Esc para fechar)';
  @override
  String get tooltipDownload => 'Baixar offline';
  @override
  String get tooltipDownloaded => 'Baixada';

  // Fullscreen Now Playing & Lyrics
  @override
  String get liveLyricsTitle => 'Letra ao vivo';
  @override
  String get syncLabel => 'Sincr.';
  @override
  String get lyricsTab => 'Letras';
  @override
  String get playerTab => 'Player';
  @override
  String get lyricsStartTrackHint =>
      'Toque uma faixa para ver a letra sincronizada.';
  @override
  String get lyricsNotFound => 'Nenhuma letra encontrada para esta faixa.';
  @override
  String get lyricsInstrumental => 'Faixa instrumental';
  @override
  String get lyricsBackToCurrentLine => 'Voltar à linha atual';
  @override
  String get lyricsTranslateModeOriginal => 'Original';
  @override
  String get lyricsTranslateModeBoth => 'Ambos';
  @override
  String get lyricsTranslateModeTranslated => 'Traduzido';
  @override
  String get lyricsTranslateTooltip => 'Traduzir letra';
  @override
  String get lyricsTranslating => 'Traduzindo…';
  @override
  String get lyricsTranslationUnavailable => 'Tradução indisponível';

  // Downloads Screen
  @override
  String get cancelDownload => 'Cancelar';
  @override
  String downloadProgress(int count, int total) => '$count / $total baixadas';
  @override
  String downloadSkipped(int count) => '$count já salvas';
  @override
  String downloadFailedCount(int count) => '$count falharam';
  @override
  String get downloadAll => 'Baixar tudo';
  @override
  String get downloadPageError =>
      'Não foi possível carregar toda a lista. Tente novamente.';
  @override
  String get downloadQueued => 'Adicionada aos downloads.';
  @override
  String get downloadsSubtitle =>
      'Tudo o que você pode ouvir offline fica aqui.';
  @override
  String get playAllOffline => 'Tocar offline';
  @override
  String get clearAllDownloads => 'Limpar tudo';
  @override
  String get clearAllConfirmTitle => 'Limpar todos os downloads offline?';
  @override
  String get clearAllConfirmBody =>
      'Todos os arquivos de áudio baixados e registros locais serão removidos do disco.';
  @override
  String get downloadsTotalSize => 'Tamanho total';
  @override
  String get quickDownloadTitle => 'Download rápido';
  @override
  String get quickDownloadSubtitle =>
      'Baixe diretamente pelo ID do vídeo ou link do YouTube';
  @override
  String get videoIdInputHint =>
      'ID do vídeo ou link do YouTube (ex.: RAut3N1uZul)';
  @override
  String get downloadAction => 'Baixar';
  @override
  String get activeDownloads => 'Downloads ativos';
  @override
  String get pauseAll => 'Pausar tudo';
  @override
  String get resumeAll => 'Retomar tudo';
  @override
  String get downloadingLabel => 'Baixando…';
  @override
  String get pausedLabel => 'Pausado';
  @override
  String get failedLabel => 'Falhou';
  @override
  String failedWithReason(String reason) => 'Falhou — $reason';
  @override
  String get offlineLibrary => 'Biblioteca offline';
  @override
  String get colSong => 'Música';
  @override
  String get colQuality => 'Qualidade';
  @override
  String get colSize => 'Tamanho';
  @override
  String get colAction => 'Ação';
  @override
  String get playOffline => 'Tocar offline';
  @override
  String get pause => 'Pausar';
  @override
  String get resume => 'Retomar';
  @override
  String get delete => 'Excluir';
  @override
  String get downloadsEmptyTitle => 'Nenhuma faixa offline ainda';
  @override
  String get downloadsEmptyBody =>
      'Baixe qualquer faixa no Início ou na barra inferior do player.';
  @override
  String trackCountLabel(int count) => count == 1 ? '1 faixa' : '$count faixas';

  // Analytics Screen
  @override
  String get analyticsTitle => 'Estatísticas de reprodução';
  @override
  String get analyticsSubtitle => 'Seus hábitos, favoritos e ritmo musical.';
  @override
  String get range7d => '7 dias';
  @override
  String get range30d => '30 dias';
  @override
  String get rangeAll => 'Tudo';
  @override
  String get kpiTotalTime => 'Tempo total';
  @override
  String get kpiSessions => 'Sessões';
  @override
  String get kpiStreak => 'Sequência';
  @override
  String get kpiCompletion => 'Conclusão';
  @override
  String streakValue(int days) => days == 1 ? '1 dia' : '$days dias';
  @override
  String kpiUniqueTracks(int n) =>
      n == 1 ? '1 faixa única' : '$n faixas únicas';
  @override
  String kpiUniqueArtists(int n) => n == 1 ? '1 artista' : '$n artistas';
  @override
  String get kpiConsecutiveDays => 'dias seguidos';
  @override
  String kpiSkippedOffline(int skips, int offline) =>
      '$offline offline · $skips puladas';
  @override
  String get dailyListeningChart => 'Escuta diária';
  @override
  String get listeningByAccountTitle => 'Escuta por conta';
  @override
  String listeningByAccountSubtitle(int count) =>
      count == 1 ? '1 conta salva' : '$count contas salvas';
  @override
  String get accountActiveBadge => 'Ativa';
  @override
  String get unknownOrRemovedAccounts => 'Contas desconhecidas ou removidas';
  @override
  String get sortByTime => 'Tempo';
  @override
  String get sortByPlays => 'Reprod.';
  @override
  String peakLabel(String formatted) => 'Pico $formatted';
  @override
  String get minutesAxisLabel => 'minutos';
  @override
  String get dailyListeningEmpty =>
      'Nenhuma escuta diária registrada neste período.';
  @override
  String get topTracks => 'Mais ouvidas';
  @override
  String get topArtists => 'Artistas mais ouvidos';
  @override
  String get recentSessions => 'Sessões recentes';
  @override
  String get recentSessionsPreviousPage => 'Página anterior';
  @override
  String get recentSessionsNextPage => 'Próxima página';
  @override
  String get clearAllDataTitle => 'Limpar todos os dados';
  @override
  String get clearAllDataSubtitle =>
      'Exclui permanentemente todo o histórico de reprodução e estatísticas deste dispositivo.';
  @override
  String get clearAllDataButton => 'Limpar todos os dados';
  @override
  String get clearAllDataDialogTitle => 'Tem certeza?';
  @override
  String get clearAllDataDialogMessage =>
      'Tem certeza de que deseja excluir todo o histórico de reprodução e estatísticas? Esta ação não pode ser desfeita.';
  @override
  String get clearAllDataConfirm => 'Excluir tudo';
  @override
  String get clearAllDataSuccessToast =>
      'Histórico de reprodução e estatísticas excluídos.';
  @override
  String get noTracksPlayed => 'Nenhuma faixa reproduzida ainda.';
  @override
  String get noArtistsRecorded => 'Nenhum artista registrado ainda.';
  @override
  String get noSessionsYet => 'Nenhuma sessão registrada neste período.';
  @override
  String playsCount(int count) =>
      count == 1 ? '1 reprodução' : '$count reproduções';
  @override
  String minutesUnit(int mins) => '$mins min';

  @override
  String outcomeLabel(String outcome) {
    return switch (outcome.trim().toLowerCase()) {
      'open' => 'Em andamento',
      'completed' => 'Concluída',
      'skipped' => 'Pulada',
      'replaced' => 'Substituída',
      'interrupted' => 'Interrompida',
      'error' => 'Erro',
      _ => outcome.toUpperCase(),
    };
  }

  // Settings Screen
  @override
  String get settingsSubtitle =>
      'Áudio, idioma e sincronização entre dispositivos.';
  @override
  String get eqSectionTitle => 'Equalizador de 10 bandas';
  @override
  String get enabledLabel => 'Ativado';
  @override
  String get eqPresetCustom => 'Personalizado';
  @override
  String get eqResetFlat => 'Redefinir';

  @override
  String eqPresetLabel(String englishName) => switch (englishName) {
    'Flat' => 'Plano',
    'Bass Boost' => 'Graves',
    'Vocal' => 'Vocal',
    'Acoustic' => 'Acústico',
    'Electronic' => 'Eletrônica',
    'Late Night' => 'Noturno',
    _ => englishName,
  };

  @override
  String get generalSectionTitle => 'Geral';
  @override
  String get languageTitle => 'Idioma';
  @override
  String get languageLabel => 'Idioma de exibição';
  @override
  String get loudnessTitle => 'Normalização de volume';
  @override
  String loudnessSubtitle(double trimDb) {
    final sign = trimDb >= 0 ? '+' : '';
    return 'Equilibra o volume entre faixas ($sign${trimDb.toStringAsFixed(1)} dB)';
  }

  @override
  String get ytAccountTitle => 'Conta do YouTube Music';
  @override
  String get youtubeListeningHistory => 'Histórico do YouTube Music';
  @override
  String get switchAccount => 'Trocar conta';
  @override
  String get addAccount => 'Adicionar conta';
  @override
  String get activeAccount => 'Ativa';
  @override
  String get removeAccount => 'Sair da conta';
  @override
  String get switchingAccount => 'Trocando de conta…';
  @override
  String get accountChangeFailed => 'Não foi possível atualizar a conta.';
  @override
  String savedAccountName(int number) => 'Conta do YouTube Music $number';

  @override
  String get importCookies => 'Importar cookies';
  @override
  String get signOut => 'Sair';
  @override
  String get cookieDialogTitle => 'Importar cookies do YouTube Music';
  @override
  String get cookieDialogHint =>
      'Cole o cabeçalho Cookie de music.youtube.com (deve incluir SAPISID ou __Secure-3PAPISID). Armazenado apenas no cofre seguro do sistema.';
  @override
  String get saveCookies => 'Salvar cookies';
  @override
  String get cookiesSaved => 'Cookies salvos com segurança.';
  @override
  String get cookiesFailed => 'Falha ao importar cookies.';
  @override
  String recreateEngineLabel(int instanceId) =>
      'Reiniciar motor (mpv #$instanceId)';
  @override
  String get copyDiagnosticsLabel => 'Copiar logs de diagnóstico';
  @override
  String get diagnosticsCopiedToast =>
      'Logs de diagnóstico copiados (sem cookies, tokens ou dados de conta).';

  @override
  String get audioOutputTitle => 'Dispositivo de saída de áudio';
  @override
  String get audioOutputEmpty => 'Aguardando dispositivos de áudio...';
  @override
  String get audioDeviceSystemDefault => 'Padrão do sistema';

  @override
  String get syncSectionTitle => 'Sincronização PocketBase';
  @override
  String get syncSectionSubtitle =>
      'Histórico e configurações sincronizados entre seus dispositivos.';
  @override
  String get syncConnected => 'Conectado';
  @override
  String get syncLocalOnly => 'Local';
  @override
  String get serverUrlLabel => 'URL do servidor';
  @override
  String get saveUrl => 'Salvar';
  @override
  String get saveUrlOk => 'URL do servidor salva.';
  @override
  String get testConnection => 'Testar';
  @override
  String get testConnectionOk => 'Conexão OK.';
  @override
  String get emailLabel => 'E-mail';
  @override
  String get passwordLabel => 'Senha';
  @override
  String get signIn => 'Entrar';
  @override
  String get signInOk => 'Conectado.';
  @override
  String get autoSyncTitle => 'Sincronização automática';
  @override
  String get syncNow => 'Sincronizar agora';
  @override
  String get syncNowOk => 'Sincronização concluída.';
  @override
  String get syncing => 'Sincronizando…';
  @override
  String get thisDeviceLabel => 'Este dispositivo';
  @override
  String pendingEventsLabel(int count) => 'Eventos pendentes: $count';
  @override
  String get watchtimeGateTitle => 'Relatório de tempo (Dev)';
  @override
  String get debugModeHint =>
      'Inicie com --dart-define=UI=debug para a bancada de diagnóstico.';

  @override
  String linkResolving(String kind) => 'Resolvendo link ($kind)...';
  @override
  String linkPlaying(String id) => 'Tocando: $id';
  @override
  String get unknownArtist => 'Artista desconhecido';

  @override
  Map<String, String> get _exactShelfTitles => const {
    'quick picks': 'Escolhas rápidas',
    'speed dial': 'Acesso rápido',
    'listen again': 'Ouvir novamente',
    'song mixes': 'Mixes de músicas',
    'mixed for you': 'Mixes para você',
    'daily mixes': 'Mixes diários',
    'mood mixes': 'Mixes de clima',
    'energy mixes': 'Mixes de energia',
    'chill mixes': 'Mixes para relaxar',
    'relax mixes': 'Mixes relaxantes',
    'workout mixes': 'Mixes de treino',
    'focus mixes': 'Mixes de foco',
    'commute mixes': 'Mixes para o caminho',
    'party mixes': 'Mixes de festa',
    'sleep mixes': 'Mixes para dormir',
    'romance mixes': 'Mixes românticos',
    'start radio from a song': 'Iniciar rádio com uma música',
    'forgotten favorites': 'Favoritas esquecidas',
    'long listens': 'Para ouvir sem pressa',
    'from your library': 'Da sua biblioteca',
    'from the community': 'Da comunidade',
    'trending': 'Em alta',
    'trending songs': 'Músicas em alta',
    'trending songs for you': 'Músicas em alta para você',
    'trending music videos': 'Vídeos musicais em alta',
    'trending shorts': 'Shorts em alta',
    'recommended music videos': 'Vídeos musicais recomendados',
    'recommended albums': 'Álbuns recomendados',
    'recommended radios': 'Rádios recomendadas',
    'recommended artists': 'Artistas recomendados',
    'recommended playlists': 'Playlists recomendadas',
    'recommended for you': 'Recomendado para você',
    'music videos for you': 'Vídeos musicais para você',
    'albums for you': 'Álbuns para você',
    'playlists for you': 'Playlists para você',
    'episodes for you': 'Episódios para você',
    'shows for you': 'Programas para você',
    'podcasts for you': 'Podcasts para você',
    'picked for you': 'Escolhido para você',
    'your favorites': 'Suas favoritas',
    'all-time favorites': 'Favoritas de sempre',
    'new releases': 'Lançamentos',
    'new albums & singles': 'Novos álbuns e singles',
    'new albums and singles': 'Novos álbuns e singles',
    'new music videos': 'Novos vídeos musicais',
    'fresh finds': 'Descobertas recentes',
    'new & notable': 'Novos e em destaque',
    'charts': 'Paradas',
    'top charts': 'Principais paradas',
    'top songs': 'Músicas em alta',
    'top music videos': 'Vídeos musicais mais vistos',
    'top episodes': 'Episódios em alta',
    'top artists': 'Artistas mais ouvidos',
    'global top songs': 'Mais tocadas no mundo',
    'daily top music videos': 'Vídeos mais vistos do dia',
    'weekly top songs': 'Mais tocadas da semana',
    "today's biggest hits": 'Maiores sucessos de hoje',
    'moods & genres': 'Climas e gêneros',
    'moods and genres': 'Climas e gêneros',
    'covers and remixes': 'Covers e remixes',
    'covers & remixes': 'Covers e remixes',
    'live performances': 'Apresentações ao vivo',
    'live concerts': 'Shows ao vivo',
    'official videos': 'Vídeos oficiais',
    'fans might also like': 'Os fãs também curtem',
    'similar artists': 'Artistas similares',
    'related artists': 'Artistas relacionados',
    'you might also like': 'Você também pode gostar',
    'artists to watch': 'Artistas em destaque',
    'more from this artist': 'Mais deste artista',
    'featured on': 'Em destaque em',
    'community playlists': 'Playlists da comunidade',
    'featured playlists': 'Playlists em destaque',
    'songs': 'Músicas',
    'videos': 'Vídeos',
    'albums': 'Álbuns',
    'albums & singles': 'Álbuns e singles',
    'singles': 'Singles',
    'singles & eps': 'Singles e EPs',
    'artists': 'Artistas',
    'playlists': 'Playlists',
    'episodes': 'Episódios',
    'podcasts': 'Podcasts',
    'profiles': 'Perfis',
    'other versions': 'Outras versões',
    'other performances': 'Outras apresentações',
    'throwbacks': 'Nostalgia',
    'classics': 'Clássicos',
    'energize': 'Energia',
    'feel good': 'Astral bom',
    'workout': 'Treino',
    'focus': 'Foco',
    'relax': 'Relaxar',
    'chill': 'Tranquilo',
    'commute': 'No caminho',
    'party': 'Festa',
    'romance': 'Romance',
    'sleep': 'Dormir',
    'sad': 'Triste',
    'keep listening': 'Continuar ouvindo',
    'your mixes': 'Suas mixes',
    'mixes for you': 'Mixes para você',
    'replay': 'Ouvir novamente',
    'on repeat': 'No repeat',
    'your top songs': 'Suas músicas mais ouvidas',
    'your favorite artists': 'Seus artistas favoritos',
    'favorites': 'Favoritas',
    'recently played': 'Tocadas recentemente',
    'recently added': 'Adicionadas recentemente',
    'discover': 'Descobrir',
    'music videos': 'Vídeos musicais',
    'songs for you': 'Músicas para você',
    'artists for you': 'Artistas para você',
    'videos for you': 'Vídeos para você',
    'radios for you': 'Rádios para você',
    'quick picks for you': 'Escolhas rápidas para você',
    'new releases for you': 'Lançamentos para você',
    'popular songs': 'Músicas populares',
    'popular albums': 'Álbuns populares',
    'popular releases': 'Lançamentos populares',
    'popular playlists': 'Playlists populares',
    'popular artists': 'Artistas populares',
    'popular music videos': 'Vídeos musicais populares',
    'latest releases': 'Últimos lançamentos',
    'new singles': 'Novos singles',
    'new albums': 'Novos álbuns',
    'new playlists': 'Novas playlists',
    'top albums': 'Principais álbuns',
    'top playlists': 'Principais playlists',
    'top tracks': 'Principais faixas',
    'top videos': 'Principais vídeos',
    'viral songs': 'Músicas virais',
    'viral hits': 'Sucessos virais',
    'rising artists': 'Artistas em ascensão',
    'discography': 'Discografia',
    'compilations': 'Coletâneas',
    'appears on': 'Aparece em',
    'based on your listening': 'Com base no que você ouve',
    'music to get you started': 'Músicas para começar',
    'listen to this': 'Ouça isto',
    'hits': 'Sucessos',
    'chill out': 'Para relaxar',
    'feel-good music': 'Músicas para animar',
    'late night vibes': 'Clima da madrugada',
    'soothing tunes': 'Melodias relaxantes',
  };

  @override
  Map<String, String> get _exactMixItemTitles => const {
    'my supermix': 'Minha Supermix',
    'discover mix': 'Mix de descobertas',
    'new release mix': 'Mix de lançamentos',
    'replay mix': 'Mix de repetição',
    'archive mix': 'Mix de arquivo',
    'liked music': 'Músicas marcadas com gostei',
    'episodes for later': 'Episódios para depois',
  };

  @override
  String get itemSingle => 'Single';
  @override
  String get itemPodcast => 'Podcast';
  @override
  String get itemEpisode => 'Episódio';

  @override
  String _formatSimilarTo(String target) => 'Parecidos com $target';
  @override
  String _formatBecauseListened(String target) => 'Porque você ouviu $target';
  @override
  String _formatMoreFrom(String target) => 'Mais de $target';
  @override
  String _formatMoreLike(String target) => 'Mais como $target';
  @override
  String _formatStartRadioFrom(String target) => 'Iniciar rádio com $target';
  @override
  String _formatTrendingIn(String place) => 'Em alta em $place';
  @override
  String _formatTopSongsIn(String place) => 'Mais tocadas em $place';
  @override
  String _formatGenreMixes(String genre) => 'Mixes de $genre';
  @override
  String _formatInspiredBy(String target) => 'Inspirado em $target';
  @override
  String _formatPlaylistsFeaturing(String target) => 'Playlists com $target';
  @override
  String _formatMyMix(String number) => 'Minha Mix $number';
  @override
  String _formatSubtitleSongs(String count, int? numericCount) =>
      numericCount == 1 ? '$count música' : '$count músicas';
  @override
  String _formatSubtitleVideos(String count, int? numericCount) =>
      numericCount == 1 ? '$count vídeo' : '$count vídeos';
  @override
  String _formatSubtitleEpisodes(String count, int? numericCount) =>
      numericCount == 1 ? '$count episódio' : '$count episódios';
  @override
  String _formatSubtitlePlays(String count) => '$count reproduções';
  @override
  String _formatSubtitleViews(String count) => '$count visualizações';
  @override
  String _formatSubtitleSubscribers(String count) => '$count inscritos';
  @override
  String _formatSubtitleMonthlyAudience(String count) =>
      '$count ouvintes mensais';

  @override
  String localizeMoodChip(String rawLabel) {
    final trimmed = rawLabel.trim();
    return switch (trimmed.toLowerCase()) {
      'all' => 'Tudo',
      'deep cuts' => 'Lado B',
      'popular' => 'Popular',
      'familiar' => 'Conhecidas',
      'familiar songs' => 'Músicas conhecidas',
      'discover' => 'Descobrir',
      'romance' => 'Romance',
      'energize' => 'Energia',
      'workout' => 'Treino',
      'relax' => 'Relaxar',
      'focus' => 'Foco',
      'party' => 'Festa',
      'commute' => 'No caminho',
      'sad' => 'Triste',
      'feel good' => 'Astral bom',
      'sleep' => 'Dormir',
      _ => trimmed,
    };
  }

  // Player Page & Autoplay
  @override
  String get playerTabUpNext => 'A SEGUIR';
  @override
  String get playerTabLyrics => 'LETRAS';
  @override
  String get playerTabRelated => 'RELACIONADOS';
  @override
  String get playingFromLabel => 'Tocando de:';
  @override
  String get queueTrackAdded => 'Adicionada';
  @override
  String get saveQueueButton => 'Salvar';
  @override
  String get autoplayTitle => 'Reprodução automática';
  @override
  String get autoplaySubtitle => 'Adiciona músicas parecidas ao final da fila.';
  @override
  String get autoplayOnBanner => 'Reprodução automática ativada';
  @override
  String get autoplayOffHint =>
      'Reprodução automática desativada — apenas as faixas da fila tocarão.';
  @override
  String get toastAddedQueueAutoplayOff =>
      'Adicionada à fila • Reprodução automática desativada';
  @override
  String get relatedLoading => 'Carregando relacionados...';
  @override
  String get relatedEmpty =>
      'Nenhum conteúdo relacionado encontrado para esta faixa.';
  @override
  String get chipAllFallback => 'Tudo';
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
      'Use seu nome e foto do $service ou defina um perfil personalizado.';
  @override
  String get profileSourceCustom => 'Perfil personalizado';
  @override
  String profileSource(String service) => 'Conta $service';
  @override
  String get profileDisplayNameLabel => 'Nome de exibição';
  @override
  String profileDisplayNameHint(String service) =>
      'Deixe em branco para usar seu nome do $service';
  @override
  String get profileAvatarUrlLabel => 'Caminho da foto ou URL';
  @override
  String get profileAvatarUrlHint =>
      'Escolha uma imagem local ou cole uma URL https://...';
  @override
  String get profileChoosePhoto => 'Escolher foto';
  @override
  String get profileSave => 'Salvar perfil';
  @override
  String profileReset(String service) => 'Restaurar perfil do $service';
  @override
  String get profileSavedToast => 'Configurações de perfil salvas.';
  @override
  String profileResetToast(String service) =>
      'Seu perfil do $service voltou a ser usado.';
  @override
  String get profilePhotoUpdatedToast => 'Foto de perfil atualizada.';
  @override
  String get profilePickerUnavailable =>
      'O seletor de arquivos não está disponível nesta plataforma; cole uma URL de imagem.';

  // Watch-History Reporting
  @override
  String get reportYtHistoryTitle => 'Informar histórico do YouTube';
  @override
  String get reportYtHistorySubtitle =>
      'Registra faixas reproduzidas no seu histórico do YouTube Music para adaptar as recomendações.';

  // Media mode & layout
  @override
  String get toastDislikedUpdated => 'Não gostei · Recomendações atualizadas';
  @override
  String get mediaModeSong => 'Música';
  @override
  String get mediaModeVideo => 'Vídeo';
  @override
  String get mediaVideoUnavailable =>
      'Nenhum fluxo de vídeo disponível para esta faixa';
  @override
  String get videoLoadFailed => 'Vídeo indisponível';
  @override
  String get heatwaveTitle => 'Efeitos de fundo GPU ao vivo';
  @override
  String get playerBarLayoutTitle => 'Layout da barra do player';
  @override
  String get playerBarLayoutSubtitle =>
      'Escolha como os controles e informações da faixa são organizados.';
  @override
  String get sidebarPlaylistLayoutTitle => 'Layout das listas laterais';
  @override
  String get sidebarPlaylistLayoutSubtitle =>
      'Escolha se as playlists laterais mostram capas quadradas ou texto compacto.';
  @override
  String get layoutYouTubeMusic => 'Layout YouTube Music';
  @override
  String get layoutCenteredPlayer => 'Layout centralizado';
  @override
  String get layoutArtworkSidebar => 'Layout com capas';
  @override
  String get heatwaveSubtitle =>
      'Ativa ondas animadas no Início e na tela Tocando agora.';

  // Search
  @override
  String get searchFilterAll => 'Tudo';
  @override
  String get searchFilterSongs => 'Músicas';
  @override
  String get searchFilterVideos => 'Vídeos';
  @override
  String get searchFilterAlbums => 'Álbuns';
  @override
  String get searchFilterArtists => 'Artistas';
  @override
  String get searchFilterPlaylists => 'Playlists';
  @override
  String get searchTopResult => 'Melhor resultado';
  @override
  String get searchShowingResultsFor => 'Mostrando resultados para:';
  @override
  String get searchInsteadFor => 'Pesquisar em vez disso:';
  @override
  String get searchDidYouMean => 'Você quis dizer:';
  @override
  String get searchRecentTitle => 'Pesquisas recentes';
  @override
  String searchResultsTitle(String query) => 'Resultados para “$query”';
  @override
  String searchEmptyMessage(String query) =>
      'Nenhum resultado no YouTube Music para “$query”.';
  @override
  String get searchStartHint =>
      'Digite uma música, artista, álbum ou vídeo acima e pressione Enter.';
  @override
  String get actionUndo => 'Desfazer';
  @override
  String get playAction => 'Tocar';
  @override
  String get actionSwipeRemove => 'Remover';
  @override
  String toastQueueRemoved(String title) => '“$title” removida da fila';
  @override
  String get toastSyncCompleted => 'Sincronização concluída';

  // Appearance & Performance
  @override
  String get appearancePerformanceTitle => 'Aparência e desempenho';
  @override
  String get performanceModeTitle => 'Modo desempenho';
  @override
  String get performanceModeSubtitle =>
      'Desativa shaders e animações de fundo para uso mínimo de GPU ao jogar.';
  @override
  String get pauseUnfocusedAnimationsTitle => 'Pausar animações fora de foco';
  @override
  String get pauseUnfocusedAnimationsSubtitle =>
      'Reduz o uso de GPU quando a janela perde o foco. Desative para manter ativas em um segundo monitor.';
  @override
  String get startupAnimationTitle => 'Animação de inicialização';
  @override
  String get startupAnimationSubtitle =>
      'Reproduz a animação de abertura ao iniciar o Sona.';

  // Artist Page
  @override
  String get showAllAction => 'Mostrar tudo';
  @override
  String get loadMoreResults => 'Carregar mais resultados';
  @override
  String get artistTopSongs => 'Principais músicas';
  @override
  String get artistShuffle => 'Aleatório';
  @override
  String get artistRadio => 'Rádio';
  @override
  String get artistAbout => 'Sobre';

  // Updates
  @override
  String get updatesTitle => 'Sobre e atualizações';
  @override
  String updateCurrentVersion(String version) => 'Versão atual: v$version';
  @override
  String get openSourceLicenses => 'Licenças de código aberto';
  @override
  String get licenseLegalese =>
      'Copyright (C) 2026 Contribuidores do Sona · Apenas GNU GPL v3.0 · Sem garantia.';
  @override
  String get updateCheck => 'Verificar atualizações';
  @override
  String get updateChecking => 'Verificando atualizações…';
  @override
  String get updateUpToDate => 'O Sona está atualizado';
  @override
  String updateAvailable(String version) => 'Nova versão disponível: v$version';
  @override
  String updateAvailablePatch(String version, String sizeLabel) =>
      'Nova versão disponível: v$version · patch rápido ~$sizeLabel';
  @override
  String get updateAction => 'Atualizar';
  @override
  String get updateNow => 'Atualizar agora';
  @override
  String get updateWhatsNew => 'Novidades';
  @override
  String get updateSkipVersion => 'Pular esta versão';
  @override
  String get updateDismiss => 'Dispensar aviso';
  @override
  String updateDownloading(int percent) => 'Baixando… $percent%';
  @override
  String updateDownloadingPatch(int percent, String sizeLabel) =>
      'Baixando patch rápido… $percent% (~$sizeLabel)';
  @override
  String get updateInstalling => 'Iniciando instalação…';
  @override
  String get updateApplyingPatch => 'Aplicando atualização rápida…';
  @override
  String get updatePatchFailedNotice =>
      'Não foi possível aplicar a atualização rápida e o Sona reverteu com segurança. Tente com o instalador completo.';
  @override
  String get updateRetryFullInstaller => 'Usar instalador completo';
  @override
  String updateCompletedToast(String version) =>
      'Sona atualizado para v$version';
  @override
  String get updateRepositoryMissing =>
      'O repositório de atualizações não foi configurado.';
  @override
  String get updateCheckFailed =>
      'Não foi possível verificar atualizações. Tente mais tarde.';
  @override
  String get updateDownloadFailed =>
      'Não foi possível baixar a atualização. Tente novamente.';
  @override
  String get updateInstallFailed =>
      'Não foi possível iniciar o instalador. Tente novamente.';
  @override
  String get updateWindowsOnly =>
      'Atualizações no aplicativo estão disponíveis no Windows.';
  @override
  String get artistLoadErrorTitle =>
      'Não foi possível carregar a página do artista';
  @override
  String get removeFromHistoryTooltip => 'Remover do histórico de pesquisa';
  @override
  String get clearSearchHistory => 'Limpar histórico de pesquisa';
  @override
  String get deletePlaylist => 'Excluir playlist';
  @override
  String confirmPlaylistDeletion(String title, String provider) =>
      'Excluir “$title” da sua conta $provider?';
  @override
  String get playlistNeedsEdit =>
      'Playlist criada. Abra-a para tentar salvar os detalhes novamente.';
  @override
  String get playlistDeleted => 'Playlist excluída.';
  @override
  String get editPlaylist => 'Editar playlist';
  @override
  String get chooseCover => 'Escolher capa';
  @override
  String get playlistCoverLocalHint =>
      'Visível apenas neste perfil do Sona neste dispositivo. Arraste uma imagem ou GIF.';
  @override
  String get dropCoverHint => 'Solte uma imagem ou GIF aqui';
  @override
  String get playlistLinkLabel => 'Link da playlist';
  @override
  String get copyLinkAction => 'Copiar';
  @override
  String get copiedAction => 'Copiado';
  @override
  String get playlistLinkCopied => 'Link da playlist copiado.';
  @override
  String get unsupportedCoverFormat =>
      'Arquivo não suportado. Solte uma imagem PNG, JPG, WebP ou GIF.';
  @override
  String get coverSaveFailed => 'Não foi possível salvar a capa.';
  @override
  String get hourlyListening => 'Escuta por hora';
  @override
  String get allListeningAccounts => 'Todas as contas';
  @override
  String get listeningAccountFilter => 'Filtrar estatísticas por conta';
  @override
  String get searchHistoryNoMatch => 'Nenhuma pesquisa correspondente';
  @override
  String get playlistDropNetwork =>
      'Verifique a conexão e tente adicionar a faixa novamente.';
  @override
  String get playlistDropAuth =>
      'Verifique sua conta e as permissões da playlist.';
  @override
  String get playlistDropFailure =>
      'Não foi possível adicionar a faixa. Escolha uma playlist editável ou verifique sua conta.';
  @override
  String get playlistReadOnly => 'Playlist somente leitura';
  @override
  String hotkeyAlternative(String keys) => 'Tente $keys';
  @override
  String get searchHistoryEmpty => 'Nenhum histórico de pesquisa ainda';
  @override
  String get actionPinToSidebar => 'Fixar na barra lateral';
  @override
  String get actionUnpinFromSidebar => 'Desafixar da barra lateral';
  @override
  String toastPinnedToSidebar(String title) =>
      '"$title" fixada na barra lateral';
  @override
  String toastUnpinnedFromSidebar(String title) =>
      '"$title" removida da barra lateral';
  @override
  String get undoAction => 'Desfazer';
  @override
  String get tooltipPlayPlaylist => 'Reproduzir playlist';

  @override
  String get removePlaylistItem => 'Remover da playlist';
  @override
  String get follow => 'Seguir';
  @override
  String get unfollow => 'Deixar de seguir';
  @override
  String get albumUnavailable => 'Informações do álbum indisponíveis.';
  @override
  String get openAlbum => 'Abrir álbum';

  // Theme Color
  @override
  String get themeColorTitle => 'Cor do tema';
  @override
  String get themeColorSubtitle =>
      'Adapte os destaques à capa do álbum ou mantenha uma cor fixa.';
  @override
  String get themeModeDynamic => 'Dinâmico (Capa)';
  @override
  String get themeModeStatic => 'Cor fixa';

  // Feedback
  @override
  String get feedbackTitle => 'Feedback';
  @override
  String get feedbackSubtitle =>
      'Compartilhe bugs, ideias ou sugestões para melhorar o Sona.';
  @override
  String get feedbackButton => 'Feedback';
  @override
  String get feedbackDialogTitle => 'Enviar feedback';
  @override
  String get feedbackCategoryLabel => 'Categoria';
  @override
  String get feedbackTypeBug => 'Relatar bug';
  @override
  String get feedbackTypeFeature => 'Pedido de recurso';
  @override
  String get feedbackTypeSuggestion => 'Sugestão';
  @override
  String get feedbackTypeOther => 'Outro';
  @override
  String get feedbackMessageLabel => 'Mensagem';
  @override
  String get feedbackMessageHint =>
      'Conte o que aconteceu ou o que gostaria de ver...';
  @override
  String feedbackMessageMinHint(int min) => 'Mínimo de $min caracteres';
  @override
  String get feedbackContactLabel =>
      'Contato (opcional — Discord, GitHub ou e-mail)';
  @override
  String get feedbackContactHint => '@usuario ou nome@exemplo.com';
  @override
  String get feedbackPrivacyNotice =>
      'Apenas sua mensagem, versão do app e versão do sistema são enviadas. Nenhum dado de conta, token ou histórico é incluído.';
  @override
  String get feedbackPreferGitHub => 'Prefere GitHub Issues?';
  @override
  String get feedbackSubmit => 'Enviar';
  @override
  String get feedbackSending => 'Enviando...';
  @override
  String get feedbackSentToast => 'Feedback enviado. Obrigado!';
  @override
  String get feedbackGitHubLinkCopiedToast =>
      'Link do GitHub Issues copiado para a área de transferência.';
  @override
  String feedbackCooldownRemaining(int minutes) => minutes == 1
      ? 'Você poderá enviar outro feedback em 1 minuto.'
      : 'Você poderá enviar outro feedback em $minutes minutos.';

  // Sign-In Screen
  @override
  String get signInTitle => 'Entrar';
  @override
  String get continueWithGoogle => 'Continuar com Google';

  // Smooth Pause/Resume Fade
  @override
  String get smoothPauseFadeTitle => 'Transição suave ao pausar/retomar';
  @override
  String get smoothPauseFadeSubtitle =>
      'Suaviza o volume em 150 ms ao pausar ou retomar a reprodução.';

  // Discord Rich Presence
  @override
  String get discordRpcTitle => 'Discord Rich Presence';
  @override
  String get discordRpcSubtitle =>
      'Exiba o que você está ouvindo no seu perfil do Discord via IPC local.';
  @override
  String get discordRpcEnableTitle => 'Ativar Discord Rich Presence';
  @override
  String get discordRpcEnableSubtitle =>
      'Mostra título, artista, capa e tempo decorrido enquanto o Discord estiver aberto.';
  @override
  String get discordRpcShowPausedTitle => 'Mostrar quando pausado';
  @override
  String get discordRpcShowPausedSubtitle =>
      'Mantém a faixa atual visível com selo de pausa em vez de limpar o status.';
  @override
  String get discordRpcListenButtonTitle =>
      'Mostrar botão "Ouvir no YouTube Music"';
  @override
  String get discordRpcListenButtonSubtitle =>
      'Adiciona um botão com link direto para a faixa atual no YouTube Music.';
  @override
  String get discordRpcAppIdLabel => 'Discord Application ID (opcional)';
  @override
  String get discordRpcAppIdHint => 'ex.: 1234567890123456789';
  @override
  String get discordRpcAppIdSave => 'Salvar App ID';
  @override
  String get discordRpcAppIdSaved => 'Discord Application ID salvo.';
  @override
  String get discordRpcStatusConnected => 'Conectado ao Discord';
  @override
  String get discordRpcStatusWaiting => 'Aguardando Discord';
  @override
  String get discordRpcVisibilityHint =>
      'No Discord, verifique se seu status não está Invisível e se a Privacidade de Atividade está ativada.';
  @override
  String get discordRpcUnconfiguredNote =>
      'Nenhum Discord Application ID foi incluído nesta compilação. Informe seu próprio ID do Discord Developer Portal.';

  // ListenBrainz Scrobbling
  @override
  String get scrobblingTitle => 'Integrações e Scrobbling';
  @override
  String get scrobblingSubtitle =>
      'Envie reproduções ao ListenBrainz por perfil com fila de reenvio offline.';
  @override
  String get listenBrainzEnableTitle => 'Ativar scrobbling no ListenBrainz';
  @override
  String get listenBrainzEnableSubtitle =>
      'Envia faixas em reprodução e concluídas ao ListenBrainz ou servidor compatível.';
  @override
  String get listenBrainzTokenLabel => 'Token de usuário do ListenBrainz';
  @override
  String get listenBrainzTokenHint => 'Cole seu token do ListenBrainz';
  @override
  String get listenBrainzBaseUrlLabel => 'URL da API (opcional)';
  @override
  String get listenBrainzConnect => 'Verificar e conectar';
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
  String get scrobbleNotConnected => 'Não conectado';
  @override
  String scrobblePendingQueue(int count) => count == 1
      ? '1 scrobble offline na fila'
      : '$count scrobbles offline na fila';
  @override
  String get scrobbleFlushNow => 'Tentar agora';
  @override
  String scrobbleFlushedToast(int count) => count == 1
      ? '1 scrobble da fila enviado.'
      : '$count scrobbles da fila enviados.';

  // Global Hotkeys
  @override
  String get globalHotkeysTitle => 'Atalhos globais';
  @override
  String get globalHotkeysSubtitle =>
      'Controle o Sona em segundo plano ou em apps de tela cheia usando atalhos nativos do Windows.';
  @override
  String get globalHotkeysEnableTitle => 'Ativar atalhos globais';
  @override
  String get globalHotkeysEnableSubtitle =>
      'Registra os atalhos abaixo em todo o Windows.';
  @override
  String get globalHotkeysReset => 'Restaurar padrão';
  @override
  String get globalHotkeysResetToast =>
      'Atalhos globais restaurados para o padrão.';
  @override
  String get globalHotkeysNotSet => 'Não definido';
  @override
  String get globalHotkeysPressPrompt => 'Pressione atalho (Esc cancela)';
  @override
  String get globalHotkeysClearTooltip => 'Remover atalho';
  @override
  String get globalHotkeysNeedsModifier =>
      'Inclua Ctrl, Alt, Shift ou Win (ou use uma tecla de função ou mídia).';
  @override
  String get globalHotkeysUnsupportedKey =>
      'Esta tecla não pode ser usada como atalho global do Windows.';
  @override
  String globalHotkeysDuplicateConflict(String others) =>
      'Atalho duplicado: já atribuído a $others.';
  @override
  String get globalHotkeysOsConflict =>
      'Não foi possível registrar: já está em uso pelo Windows ou outro app.';
  @override
  String globalHotkeysActionLabel(String storageKey) => switch (storageKey) {
    'playPause' => 'Reproduzir / Pausar',
    'nextTrack' => 'Próxima faixa',
    'previousTrack' => 'Faixa anterior',
    'volumeUp' => 'Aumentar volume',
    'volumeDown' => 'Diminuir volume',
    'muteToggle' => 'Silenciar / Ativar som',
    'likeToggle' => 'Curtir / Descurtir faixa',
    'toggleWindow' => 'Mostrar / Ocultar janela do Sona',
    _ => storageKey,
  };

  @override
  String linkResolvingProvider(String provider) =>
      'Buscando no YouTube Music ($provider)...';
  @override
  String linkOpened(String label) => 'Aberto: $label';
  @override
  String get importPlaylistCardTitle => 'Importar playlist';
  @override
  String get importPlaylistCardSubtitle => 'Spotify · Apple Music';
  @override
  String get importPlaylistDialogTitle => 'Importar playlist';
  @override
  String get importPlaylistDialogSubtitle =>
      'Cole um link público de playlist do Spotify ou Apple Music. A playlist é criada na sua conta do YouTube Music, enquanto a capa fica apenas no Sona.';
  @override
  String get importPlaylistUrlLabel => 'Link do Spotify ou Apple Music';
  @override
  String get importPlaylistUrlHint =>
      'https://open.spotify.com/playlist/... ou https://music.apple.com/...';
  @override
  String get importPlaylistPasteAction => 'Colar';
  @override
  String get importPlaylistFetchAction => 'Continuar';
  @override
  String get importPlaylistFetching => 'Carregando playlist...';
  @override
  String get importPlaylistOriginalCoverHint =>
      'Capa original mantida apenas no Sona (arraste ou escolha uma imagem para trocar)';
  @override
  String get importPlaylistCustomCoverHint =>
      'Capa personalizada selecionada (visível apenas no Sona)';
  @override
  String get importPlaylistDefaultCoverHint =>
      'A capa padrão do YouTube Music será usada';
  @override
  String get importPlaylistUseOriginalCover => 'Usar original';
  @override
  String get importPlaylistTracksPreviewTitle => 'Faixas';
  @override
  String importPlaylistTruncatedNotice(int loaded, int total) =>
      'A prévia pública do Spotify inclui as primeiras $loaded de $total faixas.';
  @override
  String get importPlaylistStartAction => 'Importar';
  @override
  String get importPlaylistBackAction => 'Alterar link';
  @override
  String importPlaylistMatchingStatus(int processed, int total, int matched) =>
      'Combinando faixas ($processed / $total) · $matched encontradas';
  @override
  String get importPlaylistCreatingStatus =>
      'Criando playlist e adicionando faixas...';
  @override
  String importPlaylistDoneTitle(int matched, int total) =>
      '$matched de $total faixas importadas';
  @override
  String get importPlaylistDoneCoverFallback =>
      'Não foi possível baixar a capa original; a capa padrão foi usada.';
  @override
  String importPlaylistUnmatchedTitle(int count) => count == 1
      ? '1 faixa não foi encontrada'
      : '$count faixas não foram encontradas';
  @override
  String get importPlaylistOpenAction => 'Abrir playlist';
  @override
  String get importPlaylistCloseAction => 'Fechar';
  @override
  String get importPlaylistCancelled => 'Importação cancelada.';
  @override
  String get importPlaylistSignInRequired =>
      'Entre no YouTube Music primeiro para importar playlists.';
  @override
  String get linkPreviewNotFound => 'Este link não foi encontrado';
  @override
  String get linkPreviewLoading => 'Carregando prévia do link...';

  // Home layout editor & sidebar hover drawer
  @override
  String get editHome => 'Editar Início';
  @override
  String get editHomeSubtitle =>
      'Mostre, oculte ou arraste seções para ordenar sua tela inicial.';
  @override
  String get homeShelfQuickAccess => 'Acesso rápido';
  @override
  String get done => 'Concluído';
  @override
  String get resetDefaultOrder => 'Redefinir';
  @override
  String get homeEditorEmpty => 'Carregando seções do Início…';
  @override
  String get homeMoodFiltersTitle => 'Filtros de humor';
  @override
  String get homeMoodFiltersSubtitle =>
      'Uma linha de filtros acima do feed para reduzi-lo a um único humor ou gênero.';
  @override
  String get homeEditorShelvesSectionTitle => 'Seções do Início';
  @override
  String get homeShelfQuickAccessSubtitle =>
      'Seus acessos rápidos e favoritos fixados';
  @override
  String get homeShelfHighlightsTitle => 'Destaques';
  @override
  String get homeShelfHighlightsSubtitle =>
      'Escolhas de cada uma das seções abaixo';
  @override
  String get homeShelfRecentCollectionsTitle => 'Ouvir novamente';
  @override
  String get homeShelfRecentCollectionsSubtitle =>
      'Álbuns e playlists ouvidos recentemente';
  @override
  String get homeShelfWeeklyArtistsTitle => 'Seus artistas esta semana';
  @override
  String get homeShelfWeeklyArtistsSubtitle => 'Os artistas que você mais ouve';
  @override
  String get homeShelfHeavyRotationTitle => 'No repeat';
  @override
  String get homeShelfHeavyRotationSubtitle =>
      'Álbuns aos quais você sempre volta';
  @override
  String get homeShelfNewFromArtistsTitle => 'Novidades dos seus artistas';
  @override
  String get homeShelfNewFromArtistsSubtitle =>
      'Músicas novas dos artistas que você ouve ou segue';
  @override
  String get homeShelfTimeOfDayTitle => 'Por volta desta hora';
  @override
  String get homeShelfTimeOfDaySubtitle =>
      'O que você costuma ouvir neste horário';
  @override
  String get homeShelfShortcutsTitle => 'Atalhos';
  @override
  String get homeShelfShortcutsSubtitle => 'Seus itens fixados, a um clique';
  @override
  String get homeShelfFillsAsYouListen => 'Preenche conforme você ouve';
  @override
  String get homeShelfFromYouTubeMusic => 'Do YouTube Music';
  @override
  String get homeShelfNotInTodayFeed =>
      'Do YouTube Music · Fora do feed de hoje';

  // Multi-select & track menu selection
  @override
  String get actionSelect => 'Selecionar';
  @override
  String multiSelectCount(int count) =>
      count == 1 ? '1 selecionado' : '$count selecionados';
  @override
  String get actionRemoveFromList => 'Remover da lista';
  @override
  String multiSelectRemoveConfirmTitle(int count) => count == 1
      ? 'Remover 1 faixa da lista?'
      : 'Remover $count faixas da lista?';
  @override
  String multiSelectRemoveConfirmBody(int count) => count == 1
      ? 'A faixa selecionada será removida desta playlist.'
      : 'As $count faixas selecionadas serão removidas desta playlist.';
  @override
  String toastAddedTracksToQueue(int count) => count == 1
      ? '1 faixa adicionada à fila'
      : '$count faixas adicionadas à fila';
  @override
  String toastAddedTracksToPlaylist(int count, String playlistName) =>
      count == 1
      ? 'Adicionada a “$playlistName”'
      : '$count faixas adicionadas a “$playlistName”';
  @override
  String toastRemovedTracksFromList(int count) => count == 1
      ? '1 faixa removida da lista'
      : '$count faixas removidas da lista';
  @override
  String toastRemovedTracksFromQueue(int count) => count == 1
      ? '1 faixa removida da fila'
      : '$count faixas removidas da fila';

  // Sleep Timer
  @override
  String get sleepTimerTitle => 'Temporizador';
  @override
  String get sleepTimerBadgeHourSuffix => 'h';
  @override
  String sleepTimerTooltipRemaining(String clock) =>
      'Temporizador · faltam $clock';
  @override
  String get sleepTimerTooltipEndOfTrack => 'Para ao fim desta música';
  @override
  String sleepTimerPresetMinutes(int minutes) => '$minutes min';
  @override
  String get sleepTimerOneHour => '1 hora';
  @override
  String get sleepTimerEndOfTrack => 'Fim da música';
  @override
  String get sleepTimerCustomDuration => 'Duração personalizada';
  @override
  String get sleepTimerStart => 'Iniciar';
  @override
  String get sleepTimerExtendFiveMin => '+5 min';
  @override
  String get sleepTimerExtendTenMin => '+10 min';
  @override
  String sleepTimerStopsAt(String time) => 'A música para às $time';
  @override
  String get sleepTimerCancel => 'Cancelar temporizador';
  @override
  String get sleepTimerRemainingLabel => 'Restante';
}
