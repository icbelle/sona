part of 'app_strings.dart';

final class _TrStrings extends AppStrings {
  const _TrStrings() : super._();

  @override
  String get code => 'tr';

  @override
  String get accountTip => 'YouTube Music hesabını buradan ekle.';
  @override
  String get settingsTip =>
      'Kaynak kullanımını azaltmak için Performans Modunu buradan aç.';
  @override
  String get lyricsPreview => 'Şarkı sözü önizlemesi';
  @override
  String get aboutArtist => 'Sanatçı hakkında';
  @override
  String get following => 'Takip ediliyor';
  @override
  String get yourLibrary => 'Kitaplığın';
  @override
  String get customOrder => 'Özel sıra';
  @override
  String get recentOrder => 'Son çalınanlar';
  @override
  String get alphabetical => 'Alfabetik';
  @override
  String get creatorOrder => 'Oluşturan';

  @override
  String streamError(String? detail) {
    final text = detail ?? '';
    if (RegExp(
      r'tls handshake|handshakeexception|tlsexception|decode_error|mbedtls',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'TLS bağlantısı başarısız oldu. DPI araçlarını (GoodbyeDPI/Zapret), VPN/proxy veya antivirüs HTTPS taramasını kontrol et.';
    }
    if (RegExp(
      r'audio output did not respond|wasapi|audio device',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'Ses çıkışı yanıt vermedi. Ayarlardan ses çıkış cihazını seçip tekrar dene.';
    }
    if (RegExp(
      r'auth_required|login_required|sign in|unauthorized|authenticat',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'YouTube Music oturumun doğrulanamadı. Hesabını yeniden bağlayıp tekrar dene.';
    }
    return 'Ses oynatılamadı. İnternet bağlantını kontrol edip tekrar dene.';
  }

  @override
  String get writeFailure =>
      'Değişiklik onaylanamadı. Hesabını ve düzenleme izinlerini kontrol et.';
  @override
  String get writeSuccess => 'Çalma listesi güncellendi';

  // Navigation
  @override
  String get navHome => 'Ana Sayfa';
  @override
  String get navExplore => 'Keşfet';
  @override
  String get navLibrary => 'Kitaplık';
  @override
  String get navDownloads => 'İndirilenler';
  @override
  String get navAnalytics => 'İstatistikler';
  @override
  String get navSettings => 'Ayarlar';

  @override
  String get toggleSidebarTooltip => 'Kenar çubuğunu aç/kapat';
  @override
  String get newPlaylist => 'Yeni çalma listesi';
  @override
  String get autoPlaylistSubtitle => 'Otomatik liste';
  @override
  String get likedMusicTitle => 'Beğenilen Müzikler';
  @override
  String get playlistTitleHint => 'Çalma listesi adı';
  @override
  String get playlistDescHint => 'Açıklama (isteğe bağlı)';
  @override
  String get privacyLabel => 'Gizlilik';
  @override
  String get privacyPrivate => 'Gizli';
  @override
  String get privacyUnlisted => 'Liste dışı';
  @override
  String get privacyPublic => 'Herkese açık';
  @override
  String get createAction => 'Oluştur';
  @override
  String get playlistCreated => 'Çalma listesi oluşturuldu.';
  @override
  String get playlistAuthRequired =>
      'YouTube Music kitaplığını görmek ve çalma listesi oluşturmak için Google hesabınla giriş yap.';
  @override
  String get sidebarPlaylistsSignInHint =>
      'Çalma listelerini yüklemek için giriş yap';
  @override
  String get exploreSubtitle => 'Yeni çıkanlar, listeler ve keşif rafları.';
  @override
  String get librarySubtitle =>
      'Kayıtlı çalma listelerin, beğendiklerin ve kitaplığın.';
  @override
  String get libraryNoMatchingPlaylists => 'Eşleşen çalma listesi yok.';
  @override
  String get libraryNoPlaylistsYet => 'Kitaplığında henüz çalma listesi yok.';
  @override
  String get playAll => 'Tümünü Çal';
  @override
  String get shufflePlay => 'Karıştır';
  @override
  String get playlistEmpty => 'Bu çalma listesinde henüz parça yok.';

  // Track & Card Actions
  @override
  String get actionLike => 'Beğen';
  @override
  String get actionUnlike => 'Beğeniyi kaldır';
  @override
  String get actionDislike => 'Beğenme';
  @override
  String get actionUndislike => 'Beğenmemeyi kaldır';
  @override
  String get actionMore => 'Diğer seçenekler';
  @override
  String get actionStartMix => 'Mikse başla';
  @override
  String get actionPlayNext => 'Sıradaki olarak çal';
  @override
  String get actionAddToQueue => 'Sıraya ekle';
  @override
  String get actionDownload => 'İndir';
  @override
  String get actionSaveToPlaylist => 'Çalma listesine kaydet';
  @override
  String get actionRemoveFromQueue => 'Sıradan çıkar';
  @override
  String get actionGoToArtist => 'Sanatçıya git';
  @override
  String get actionPinListenAgain => '"Tekrar dinle"ye sabitle';
  @override
  String get actionUnpinListenAgain => 'Sabitlemeyi kaldır';
  @override
  String get actionDismissQueue => 'Sırayı temizle';
  @override
  String get actionCopyLink => 'Bağlantıyı kopyala';
  @override
  String get actionPlayNow => 'Şimdi çal';
  @override
  String get toastAddedNext => 'Sıradaki parça olarak eklendi.';
  @override
  String get toastAddedQueue => 'Sıraya eklendi.';
  @override
  String get toastRemovedFromQueue => 'Sıradan çıkarıldı.';
  @override
  String get toastPinnedListenAgain => '"Tekrar dinle"ye sabitlendi.';
  @override
  String get toastUnpinnedListenAgain => 'Sabitlenenlerden kaldırıldı.';
  @override
  String get toastQueueDismissed => 'Sıra temizlendi.';
  @override
  String get toastArtistUnavailable =>
      'Bu parça için sanatçı sayfası mevcut değil.';
  @override
  String get toastLinkCopied => 'Bağlantı panoya kopyalandı.';
  @override
  String toastAddedToPlaylist(String name) => '"$name" listesine kaydedildi.';
  @override
  String get noEditablePlaylists => 'Düzenlenebilir çalma listesi yok.';

  // Repeat & Shuffle
  @override
  String get tooltipRepeatOff => 'Tekrar kapalı';
  @override
  String get tooltipRepeatAll => 'Tümünü tekrarla';
  @override
  String get tooltipRepeatOne => 'Tek parçayı tekrarla';
  @override
  String get tooltipShuffle => 'Karıştır';

  // Sidebar footer & top bar
  @override
  String get offlineReadyTitle => 'Çevrimdışı Hazır';
  @override
  String offlineSongsSuffix(int count) => '• $count şarkı';
  @override
  String syncStatusLine(bool authenticated, String phase, int pending) {
    if (!authenticated) {
      return 'Yerel cihaz • Eşitleme ayarlanmadı';
    }
    final label = switch (phase) {
      'ok' => 'Eşitlendi',
      'syncing' => 'Eşitleniyor…',
      'error' => 'Eşitleme hatası',
      _ => 'Hazır',
    };
    return '$label • $pending bekliyor';
  }

  @override
  String get searchBarHint => 'Şarkı, sanatçı ara veya bağlantı yapıştır...';
  @override
  String get searchBarHintCompact => 'Ara veya bağlantı yapıştır...';
  @override
  String get accountConnected => 'Hesap bağlı';
  @override
  String get accountAnonymous => 'Anonim';
  @override
  String get navBack => 'Geri';
  @override
  String get navForward => 'İleri';
  @override
  String get refresh => 'Yenile';
  @override
  String get loading => 'Yükleniyor...';
  @override
  String get retry => 'Tekrar dene';
  @override
  String get clear => 'Temizle';
  @override
  String get cancel => 'İptal';
  @override
  String get close => 'Kapat';

  @override
  String greetingForHour(int hour, {String? displayName}) {
    final String base;
    if (hour < 5) {
      base = 'Gece dinlemesi';
    } else if (hour < 12) {
      base = 'Günaydın';
    } else if (hour < 18) {
      base = 'İyi günler';
    } else {
      base = 'İyi akşamlar';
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
  String get quickAccess => 'Hızlı Erişim';
  @override
  String get loadMore => 'Daha Fazla';
  @override
  String get loadingMore => 'Daha fazla yükleniyor...';
  @override
  String get signInWithCookies => 'Çerezlerle Giriş Yap';
  @override
  String get signInWithGoogle => 'Google ile Giriş Yap';
  @override
  String get googleSignInWindowTitle => 'Sona — Google ile Giriş Yap';
  @override
  String get waitingForGoogleSignIn => 'Google girişi bekleniyor…';
  @override
  String get googleSignInFailed => 'Google ile giriş başarısız oldu.';
  @override
  String get googleSignInUnavailable =>
      'Google giriş penceresi bu platformda kullanılamıyor.';
  @override
  String get signInWithCookiesFallback => 'Çerezlerle giriş yap';
  @override
  String get accountSignedIn => 'Google ile giriş yapıldı.';
  @override
  String get homeLoadErrorTitle => 'Ana sayfa akışı yüklenemedi';
  @override
  String get homeEmptyTitle => 'Keşif akışın boş';
  @override
  String homeEmptyMessage(bool signedIn) {
    return signedIn
        ? 'Yeni öneriler almak için yenile veya yukarıya bir YouTube bağlantısı yapıştır.'
        : 'Kişiselleştirilmiş raflar için Google hesabınla giriş yap veya çalmaya başlamak için yukarıya bir bağlantı yapıştır.';
  }

  @override
  String filterNoMatches(String query) => '"$query" ile eşleşen parça yok.';
  @override
  String get itemAlbum => 'Albüm';
  @override
  String get itemArtist => 'Sanatçı';
  @override
  String get itemPlaylist => 'Çalma listesi';
  @override
  String get itemTrack => 'Şarkı';
  @override
  String get itemVideo => 'Video';
  @override
  String get scrollLeftTooltip => 'Sola kaydır';
  @override
  String get scrollRightTooltip => 'Sağa kaydır';

  // Queue Drawer
  @override
  String get queueDrawerTitle => 'Çalma Sırası';
  @override
  String get nowPlayingSection => 'ŞİMDİ ÇALINIYOR';
  @override
  String get upNextSection => 'SIRADAKİ';
  @override
  String get queueEmpty => 'Sıra boş.';
  @override
  String get queueEmptyHint =>
      'Ana Sayfadan bir parça seç veya yukarıya bir YouTube bağlantısı yapıştır.';
  @override
  String get loadMoreRadio => 'Daha Fazla Radyo Yükle';
  @override
  String get removeFromQueue => 'Sıradan çıkar';
  @override
  String get badgeOffline => 'Çevrimdışı';
  @override
  String get badgeStream => 'Akış';

  // Bottom Player Bar
  @override
  String get nothingPlaying => 'Şu an çalan yok';
  @override
  String get playerIdleHint =>
      'Bir parça seç veya çalmak için Boşluk tuşuna bas';
  @override
  String get tooltipPrevious => 'Önceki (Ctrl+Sol)';
  @override
  String get tooltipNext => 'Sonraki (Ctrl+Sağ)';
  @override
  String get tooltipPlayPause => 'Oynat / Duraklat (Boşluk)';
  @override
  String get tooltipLyrics => 'Canlı Sözler';
  @override
  String get tooltipQueue => 'Sırayı Aç/Kapat';
  @override
  String get tooltipMute => 'Sesi Kapat / Aç (M)';
  @override
  String get tooltipExpand => 'Tam Ekran (Kapatmak için Esc)';
  @override
  String get tooltipDownload => 'Çevrimdışı indir';
  @override
  String get tooltipDownloaded => 'İndirildi';

  // Fullscreen Now Playing & Lyrics
  @override
  String get liveLyricsTitle => 'Canlı Sözler';
  @override
  String get syncLabel => 'Senkron';
  @override
  String get lyricsTab => 'Sözler';
  @override
  String get playerTab => 'Oynatıcı';
  @override
  String get lyricsStartTrackHint =>
      'Senkronize şarkı sözlerini görmek için bir parça çal.';
  @override
  String get lyricsNotFound => 'Bu parça için şarkı sözü bulunamadı.';
  @override
  String get lyricsInstrumental => 'Enstrümantal parça';
  @override
  String get lyricsBackToCurrentLine => 'Mevcut satıra dön';
  @override
  String get lyricsTranslateModeOriginal => 'Orijinal';
  @override
  String get lyricsTranslateModeBoth => 'İkisi';
  @override
  String get lyricsTranslateModeTranslated => 'Çeviri';
  @override
  String get lyricsTranslateTooltip => 'Sözleri çevir';
  @override
  String get lyricsTranslating => 'Çevriliyor…';
  @override
  String get lyricsTranslationUnavailable => 'Çeviri kullanılamıyor';

  // Downloads Screen
  @override
  String get cancelDownload => 'İptal';
  @override
  String downloadProgress(int count, int total) => '$count / $total indirildi';
  @override
  String downloadSkipped(int count) => '$count zaten kayıtlı';
  @override
  String downloadFailedCount(int count) => '$count başarısız';
  @override
  String get downloadAll => 'Tümünü İndir';
  @override
  String get downloadPageError => 'Listenin tamamı yüklenemedi. Tekrar dene.';
  @override
  String get downloadQueued => 'İndirilenlere eklendi.';
  @override
  String get downloadsSubtitle =>
      'Çevrimdışı dinleyebileceğin tüm parçalar burada.';
  @override
  String get playAllOffline => 'Çevrimdışı Çal';
  @override
  String get clearAllDownloads => 'Tümünü Temizle';
  @override
  String get clearAllConfirmTitle => 'Tüm çevrimdışı indirilenler silinsin mi?';
  @override
  String get clearAllConfirmBody =>
      'İndirilen tüm ses dosyaları ve yerel kayıtlar diskten kaldırılacak.';
  @override
  String get downloadsTotalSize => 'Toplam boyut';
  @override
  String get quickDownloadTitle => 'Hızlı İndirme';
  @override
  String get quickDownloadSubtitle =>
      'Video Kimliği veya YouTube bağlantısıyla doğrudan indir';
  @override
  String get videoIdInputHint =>
      'Video kimliği veya YouTube bağlantısı (ör. RAut3N1uZul)';
  @override
  String get downloadAction => 'İndir';
  @override
  String get activeDownloads => 'Aktif İndirmeler';
  @override
  String get pauseAll => 'Tümünü Duraklat';
  @override
  String get resumeAll => 'Tümünü Sürdür';
  @override
  String get downloadingLabel => 'İndiriliyor…';
  @override
  String get pausedLabel => 'Duraklatıldı';
  @override
  String get failedLabel => 'Başarısız';
  @override
  String failedWithReason(String reason) => 'Başarısız — $reason';
  @override
  String get offlineLibrary => 'Çevrimdışı Kitaplık';
  @override
  String get colSong => 'Şarkı';
  @override
  String get colQuality => 'Kalite';
  @override
  String get colSize => 'Boyut';
  @override
  String get colAction => 'İşlem';
  @override
  String get playOffline => 'Çevrimdışı Çal';
  @override
  String get pause => 'Duraklat';
  @override
  String get resume => 'Sürdür';
  @override
  String get delete => 'Sil';
  @override
  String get downloadsEmptyTitle => 'Henüz çevrimdışı parça yok';
  @override
  String get downloadsEmptyBody =>
      'Ana Sayfa raflarından veya alt oynatıcı çubuğundan istediğin parçayı indir.';
  @override
  String trackCountLabel(int count) => '$count şarkı';

  // Analytics Screen
  @override
  String get analyticsTitle => 'Dinleme İstatistikleri';
  @override
  String get analyticsSubtitle =>
      'Alışkanlıkların, favorilerin ve dinleme ritmin.';
  @override
  String get range7d => '7 Gün';
  @override
  String get range30d => '30 Gün';
  @override
  String get rangeAll => 'Tümü';
  @override
  String get kpiTotalTime => 'Toplam Süre';
  @override
  String get kpiSessions => 'Oturum';
  @override
  String get kpiStreak => 'Seri';
  @override
  String get kpiCompletion => 'Tamamlama';
  @override
  String streakValue(int days) => '$days gün';
  @override
  String kpiUniqueTracks(int n) => '$n farklı parça';
  @override
  String kpiUniqueArtists(int n) => '$n sanatçı';
  @override
  String get kpiConsecutiveDays => 'ardışık gün';
  @override
  String kpiSkippedOffline(int skips, int offline) =>
      '$offline çevrimdışı · $skips atlandı';
  @override
  String get dailyListeningChart => 'Günlük Dinleme';
  @override
  String get listeningByAccountTitle => 'Hesaba göre dinleme';
  @override
  String listeningByAccountSubtitle(int count) => '$count kayıtlı hesap';
  @override
  String get accountActiveBadge => 'Aktif';
  @override
  String get unknownOrRemovedAccounts => 'Bilinmeyen veya kaldırılan hesaplar';
  @override
  String get sortByTime => 'Süre';
  @override
  String get sortByPlays => 'Çalma';
  @override
  String peakLabel(String formatted) => 'Zirve $formatted';

  @override
  String formatAccountListeningDuration(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    if (hours > 0) return '$hours sa $minutes dk';
    if (minutes > 0) return '$minutes dk';
    if (totalSeconds > 0) return '$totalSeconds sn';
    return '0 dk';
  }

  @override
  String get minutesAxisLabel => 'dakika';
  @override
  String get dailyListeningEmpty => 'Bu aralıkta günlük dinleme kaydı yok.';
  @override
  String get topTracks => 'En Çok Dinlenenler';
  @override
  String get topArtists => 'En Çok Dinlenen Sanatçılar';
  @override
  String get recentSessions => 'Son Oturumlar';
  @override
  String get recentSessionsPreviousPage => 'Önceki sayfa';
  @override
  String get recentSessionsNextPage => 'Sonraki sayfa';
  @override
  String get clearAllDataTitle => 'Tüm verileri temizle';
  @override
  String get clearAllDataSubtitle =>
      'Bu cihazdaki tüm dinleme geçmişini ve istatistikleri kalıcı olarak sil.';
  @override
  String get clearAllDataButton => 'Tüm verileri temizle';
  @override
  String get clearAllDataDialogTitle => 'Emin misin?';
  @override
  String get clearAllDataDialogMessage =>
      'Tüm dinleme geçmişini ve istatistikleri silmek istediğine emin misin? Bu işlem geri alınamaz.';
  @override
  String get clearAllDataConfirm => 'Tümünü sil';
  @override
  String get clearAllDataSuccessToast =>
      'Tüm dinleme geçmişi ve istatistikler silindi.';
  @override
  String get noTracksPlayed => 'Henüz çalınan parça yok.';
  @override
  String get noArtistsRecorded => 'Henüz kayıtlı sanatçı yok.';
  @override
  String get noSessionsYet => 'Bu zaman aralığında oturum kaydı yok.';
  @override
  String playsCount(int count) => '$count çalma';
  @override
  String minutesUnit(int mins) => '$mins dk';

  @override
  String formatDurationLocalized(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) return '$hours sa $minutes dk';
    if (minutes > 0) return '$minutes dk';
    return '$seconds sn';
  }

  @override
  String formatDurationDetailed(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) return '$hours sa $minutes dk';
    if (minutes > 0 && seconds > 0) return '$minutes dk $seconds sn';
    if (minutes > 0) return '$minutes dk';
    return '$seconds sn';
  }

  @override
  String outcomeLabel(String outcome) {
    return switch (outcome.trim().toLowerCase()) {
      'open' => 'Devam ediyor',
      'completed' => 'Tamamlandı',
      'skipped' => 'Atlandı',
      'replaced' => 'Değiştirildi',
      'interrupted' => 'Kesildi',
      'error' => 'Hata',
      _ => outcome.toUpperCase(),
    };
  }

  // Settings Screen
  @override
  String get settingsSubtitle => 'Ses, dil ve cihazlar arası eşitleme.';
  @override
  String get eqSectionTitle => '10-Bant Ekolayzır';
  @override
  String get enabledLabel => 'Etkin';
  @override
  String get eqPresetCustom => 'Özel';
  @override
  String get eqResetFlat => 'Sıfırla';

  @override
  String eqPresetLabel(String englishName) => switch (englishName) {
    'Flat' => 'Düz',
    'Bass Boost' => 'Bas Güçlendirme',
    'Vocal' => 'Vokal',
    'Acoustic' => 'Akustik',
    'Electronic' => 'Elektronik',
    'Late Night' => 'Gece',
    _ => englishName,
  };

  @override
  String get generalSectionTitle => 'Genel';
  @override
  String get languageTitle => 'Dil';
  @override
  String get languageLabel => 'Uygulama dili';
  @override
  String get loudnessTitle => 'Ses Seviyesi Dengeleme';
  @override
  String loudnessSubtitle(double trimDb) {
    final sign = trimDb >= 0 ? '+' : '';
    return 'Parçalar arasındaki ses düzeyini dengeler ($sign${trimDb.toStringAsFixed(1)} dB)';
  }

  @override
  String get ytAccountTitle => 'YouTube Music Hesabı';
  @override
  String get youtubeListeningHistory => 'YouTube Music dinleme geçmişi';
  @override
  String get switchAccount => 'Hesap değiştir';
  @override
  String get addAccount => 'Hesap ekle';
  @override
  String get activeAccount => 'Aktif';
  @override
  String get removeAccount => 'Hesaptan çıkış yap';
  @override
  String get switchingAccount => 'Hesap değiştiriliyor…';
  @override
  String get accountChangeFailed => 'Hesap güncellenemedi.';
  @override
  String savedAccountName(int number) => 'YouTube Music hesabı $number';

  @override
  String get importCookies => 'Çerezleri İçe Aktar';
  @override
  String get signOut => 'Çıkış Yap';
  @override
  String get cookieDialogTitle => 'YouTube Music Çerezlerini İçe Aktar';
  @override
  String get cookieDialogHint =>
      'music.youtube.com Cookie başlığını yapıştır (SAPISID veya __Secure-3PAPISID içermelidir). Yalnızca işletim sisteminin güvenli kasasında saklanır.';
  @override
  String get saveCookies => 'Çerezleri Kaydet';
  @override
  String get cookiesSaved => 'Çerezler güvenle kaydedildi.';
  @override
  String get cookiesFailed => 'Çerez içe aktarma başarısız oldu.';
  @override
  String recreateEngineLabel(int instanceId) =>
      'Motoru Yeniden Başlat (mpv #$instanceId)';
  @override
  String get copyDiagnosticsLabel => 'Tanılama günlüklerini kopyala';
  @override
  String get diagnosticsCopiedToast =>
      'Tanılama günlükleri kopyalandı (çerez, belirteç veya hesap verisi içermez).';

  @override
  String get audioOutputTitle => 'Ses Çıkış Cihazı';
  @override
  String get audioOutputEmpty => 'Ses cihazları bekleniyor...';
  @override
  String get audioDeviceSystemDefault => 'Sistem Varsayılanı';

  @override
  String get syncSectionTitle => 'PocketBase Cihazlar Arası Eşitleme';
  @override
  String get syncSectionSubtitle =>
      'Dinleme geçmişin ve ayarların cihazlar arasında eşitlenir.';
  @override
  String get syncConnected => 'Bağlı';
  @override
  String get syncLocalOnly => 'Yerel';
  @override
  String get serverUrlLabel => 'Sunucu URL';
  @override
  String get saveUrl => 'Kaydet';
  @override
  String get saveUrlOk => 'Sunucu URL kaydedildi.';
  @override
  String get testConnection => 'Test Et';
  @override
  String get testConnectionOk => 'Bağlantı başarılı.';
  @override
  String get emailLabel => 'E-posta';
  @override
  String get passwordLabel => 'Parola';
  @override
  String get signIn => 'Giriş Yap';
  @override
  String get signInOk => 'Giriş yapıldı.';
  @override
  String get autoSyncTitle => 'Otomatik Eşitleme';
  @override
  String get syncNow => 'Şimdi Eşitle';
  @override
  String get syncNowOk => 'Eşitleme tamamlandı.';
  @override
  String get syncing => 'Eşitleniyor…';
  @override
  String get thisDeviceLabel => 'Bu cihaz';
  @override
  String pendingEventsLabel(int count) => 'Bekleyen olaylar: $count';
  @override
  String get watchtimeGateTitle => 'İzleme Süresi Raporlama (Geliştirici)';
  @override
  String get debugModeHint =>
      'Tanılama çalışma ekranı için --dart-define=UI=debug ile başlat.';

  @override
  String linkResolving(String kind) => 'Bağlantı çözümleniyor ($kind)...';
  @override
  String linkPlaying(String id) => 'Çalınıyor: $id';
  @override
  String get unknownArtist => 'Bilinmeyen sanatçı';

  @override
  Map<String, String> get _exactShelfTitles => const {
    'quick picks': 'Hızlı seçimler',
    'speed dial': 'Hızlı erişim',
    'listen again': 'Tekrar dinle',
    'song mixes': 'Şarkı miksleri',
    'mixed for you': 'Senin için miksler',
    'daily mixes': 'Günlük miksler',
    'mood mixes': 'Ruh hali miksleri',
    'energy mixes': 'Enerji miksleri',
    'chill mixes': 'Rahatlatıcı miksler',
    'relax mixes': 'Dinlendirici miksler',
    'workout mixes': 'Antrenman miksleri',
    'focus mixes': 'Odaklanma miksleri',
    'commute mixes': 'Yolculuk miksleri',
    'party mixes': 'Parti miksleri',
    'sleep mixes': 'Uyku miksleri',
    'romance mixes': 'Romantik miksler',
    'start radio from a song': 'Bir şarkıdan radyo başlat',
    'forgotten favorites': 'Unutulan favoriler',
    'long listens': 'Uzun parçalar',
    'long listening': 'Uzun parçalar',
    'recaps': 'Özetler',
    'soothing tunes': 'Dingin melodiler',
    'daily discovery': 'Günlük keşif',
    'featured playlists for you': 'Sizin için öne çıkan oynatma listeleri',
    'recommended shows': 'Sizin için önerilen programlar',
    'relaxing songs': 'Dinlendirici şarkılar',
    'curated for you': 'Sizin için derlenenler',
    'from your library': 'Kitaplığından',
    'from the community': 'Topluluktan',
    'trending': 'Trendler',
    'trending songs': 'Trend şarkılar',
    'trending songs for you': 'Senin için trend şarkılar',
    'trending music videos': 'Trend müzik videoları',
    'trending shorts': 'Trend kısa videolar',
    'recommended music videos': 'Önerilen müzik videoları',
    'recommended albums': 'Önerilen albümler',
    'recommended radios': 'Önerilen radyolar',
    'recommended artists': 'Önerilen sanatçılar',
    'recommended playlists': 'Önerilen çalma listeleri',
    'recommended for you': 'Senin için önerilenler',
    'music videos for you': 'Senin için müzik videoları',
    'albums for you': 'Senin için albümler',
    'playlists for you': 'Senin için çalma listeleri',
    'episodes for you': 'Senin için bölümler',
    'shows for you': 'Senin için programlar',
    'podcasts for you': 'Senin için podcast\'ler',
    'picked for you': 'Senin için seçilenler',
    'your favorites': 'Favorilerin',
    'all-time favorites': 'Tüm zamanların favorileri',
    'new releases': 'Yeni çıkanlar',
    'new albums & singles': 'Yeni albümler ve single\'lar',
    'new albums and singles': 'Yeni albümler ve single\'lar',
    'new music videos': 'Yeni müzik videoları',
    'fresh finds': 'Yeni keşifler',
    'new & notable': 'Yeni ve öne çıkanlar',
    'charts': 'Listeler',
    'top charts': 'Popüler listeler',
    'top songs': 'Popüler şarkılar',
    'top music videos': 'Popüler müzik videoları',
    'top episodes': 'Popüler bölümler',
    'top artists': 'Popüler sanatçılar',
    'global top songs': 'Küresel en popüler şarkılar',
    'daily top music videos': 'Günün en popüler klipleri',
    'weekly top songs': 'Haftanın en popüler şarkıları',
    "today's biggest hits": 'Günün en büyük hitleri',
    'moods & genres': 'Ruh halleri ve türler',
    'moods and genres': 'Ruh halleri ve türler',
    'covers and remixes': 'Cover ve remiksler',
    'covers & remixes': 'Cover ve remiksler',
    'live performances': 'Canlı performanslar',
    'live concerts': 'Canlı konserler',
    'official videos': 'Resmi videolar',
    'fans might also like': 'Hayranların sevebileceği sanatçılar',
    'similar artists': 'Benzer sanatçılar',
    'related artists': 'İlgili sanatçılar',
    'you might also like': 'Bunları da beğenebilirsin',
    'artists to watch': 'Keşfedilecek sanatçılar',
    'more from this artist': 'Bu sanatçıdan daha fazlası',
    'featured on': 'Yer aldığı listeler',
    'community playlists': 'Topluluk çalma listeleri',
    'featured playlists': 'Öne çıkan çalma listeleri',
    'songs': 'Şarkılar',
    'videos': 'Videolar',
    'albums': 'Albümler',
    'albums & singles': 'Albümler ve single\'lar',
    'singles': 'Single\'lar',
    'singles & eps': 'Single ve EP\'ler',
    'artists': 'Sanatçılar',
    'playlists': 'Çalma listeleri',
    'episodes': 'Bölümler',
    'podcasts': 'Podcast\'ler',
    'profiles': 'Profiller',
    'other versions': 'Diğer sürümler',
    'other performances': 'Diğer performanslar',
    'throwbacks': 'Nostalji',
    'classics': 'Klasikler',
    'energize': 'Enerjik',
    'feel good': 'İyi hisset',
    'workout': 'Antrenman',
    'focus': 'Odaklan',
    'relax': 'Rahatla',
    'chill': 'Sakin',
    'commute': 'Yolculuk',
    'party': 'Parti',
    'romance': 'Romantik',
    'sleep': 'Uyku',
    'sad': 'Hüzünlü',
    'keep listening': 'Dinlemeye devam et',
    'your mixes': 'Mikslerin',
    'mixes for you': 'Senin için miksler',
    'replay': 'Tekrar dinle',
    'on repeat': 'Sürekli çalanlar',
    'your top songs': 'En çok dinlediğin şarkılar',
    'your favorite artists': 'Favori sanatçıların',
    'favorites': 'Favoriler',
    'recently played': 'Son çalınanlar',
    'recently added': 'Son eklenenler',
    'discover': 'Keşfet',
    'music videos': 'Müzik videoları',
    'songs for you': 'Senin için şarkılar',
    'artists for you': 'Senin için sanatçılar',
    'videos for you': 'Senin için videolar',
    'radios for you': 'Senin için radyolar',
    'quick picks for you': 'Senin için hızlı seçimler',
    'new releases for you': 'Senin için yeni çıkanlar',
    'popular songs': 'Popüler şarkılar',
    'popular albums': 'Popüler albümler',
    'popular releases': 'Popüler yayınlar',
    'popular playlists': 'Popüler çalma listeleri',
    'popular artists': 'Popüler sanatçılar',
    'popular music videos': 'Popüler müzik videoları',
    'latest releases': 'En yeni çıkanlar',
    'new singles': 'Yeni single\'lar',
    'new albums': 'Yeni albümler',
    'new playlists': 'Yeni çalma listeleri',
    'top albums': 'Popüler albümler',
    'top playlists': 'Popüler çalma listeleri',
    'top tracks': 'Popüler parçalar',
    'top videos': 'Popüler videolar',
    'viral songs': 'Viral şarkılar',
    'viral hits': 'Viral hitler',
    'rising artists': 'Yükselen sanatçılar',
    'discography': 'Diskografi',
    'compilations': 'Derlemeler',
    'appears on': 'Yer aldığı albümler',
    'based on your listening': 'Dinleme geçmişine göre',
    'music to get you started': 'Başlaman için müzikler',
    'listen to this': 'Bunu dinle',
    'hits': 'Hitler',
    'chill out': 'Rahatla',
    'feel-good music': 'Keyif veren müzikler',
    'late night vibes': 'Gece modu',
  };

  @override
  Map<String, String> get _exactMixItemTitles => const {
    'my supermix': 'Süper Miksim',
    'discover mix': 'Keşif Miksi',
    'new release mix': 'Yeni Çıkanlar Miksi',
    'replay mix': 'Tekrar Miksi',
    'archive mix': 'Arşiv Miksi',
    'liked music': 'Beğenilen Müzikler',
    'episodes for later': 'Sonra Dinlenecek Bölümler',
  };

  @override
  String get itemSingle => 'Single';
  @override
  String get itemPodcast => 'Podcast';
  @override
  String get itemEpisode => 'Bölüm';

  @override
  String _formatSimilarTo(String target) => '$target benzeri';
  @override
  String _formatBecauseListened(String target) => '$target dinlediğin için';
  @override
  String _formatMoreFrom(String target) => '$target sanatçısından daha fazlası';
  @override
  String _formatMoreLike(String target) => '$target benzeri içerikler';
  @override
  String _formatStartRadioFrom(String target) => '$target ile radyo başlat';
  @override
  String _formatTrendingIn(String place) => '$place trendleri';
  @override
  String _formatTopSongsIn(String place) => '$place popüler şarkılar';
  @override
  String _formatGenreMixes(String genre) => '$genre miksleri';
  @override
  String _formatInspiredBy(String target) => '$target esintili';
  @override
  String _formatPlaylistsFeaturing(String target) =>
      '$target içeren çalma listeleri';
  @override
  String _formatMyMix(String number) => 'Miksim $number';
  @override
  String _formatSubtitleSongs(String count, int? numericCount) =>
      '$count şarkı';
  @override
  String _formatSubtitleVideos(String count, int? numericCount) =>
      '$count video';
  @override
  String _formatSubtitleEpisodes(String count, int? numericCount) =>
      '$count bölüm';
  @override
  String _formatSubtitlePlays(String count) => '$count oynatma';
  @override
  String _formatSubtitleViews(String count) => '$count görüntüleme';
  @override
  String _formatSubtitleSubscribers(String count) => '$count abone';
  @override
  String _formatSubtitleMonthlyAudience(String count) =>
      'Aylık $count dinleyici';

  @override
  String localizeMoodChip(String rawLabel) {
    final trimmed = rawLabel.trim();
    return switch (trimmed.toLowerCase()) {
      'all' => 'Tümü',
      'deep cuts' => 'Gizli cevherler',
      'popular' => 'Popüler',
      'familiar' => 'Tanıdık',
      'familiar songs' => 'Tanıdık şarkılar',
      'discover' => 'Keşfet',
      'romance' => 'Romantik',
      'energize' => 'Enerjik',
      'workout' => 'Antrenman',
      'relax' => 'Rahatla',
      'focus' => 'Odaklan',
      'party' => 'Parti',
      'commute' => 'Yolculuk',
      'sad' => 'Hüzünlü',
      'feel good' => 'İyi hisset',
      'sleep' => 'Uyku',
      _ => trimmed,
    };
  }

  // Player Page & Autoplay
  @override
  String get playerTabUpNext => 'SIRADAKİ';
  @override
  String get playerTabLyrics => 'SÖZLER';
  @override
  String get playerTabRelated => 'BENZER';
  @override
  String get playingFromLabel => 'Çalınan kaynak:';
  @override
  String get queueTrackAdded => 'Eklendi';
  @override
  String get saveQueueButton => 'Kaydet';
  @override
  String get autoplayTitle => 'Otomatik oynatma';
  @override
  String get autoplaySubtitle => 'Sıranın sonuna benzer şarkılar ekle.';
  @override
  String get autoplayOnBanner => 'Otomatik oynatma açık';
  @override
  String get autoplayOffHint =>
      'Otomatik oynatma kapalı — yalnızca sıradaki parçalar çalınacak.';
  @override
  String get toastAddedQueueAutoplayOff =>
      'Sıraya eklendi • Otomatik oynatma kapatıldı';
  @override
  String get relatedLoading => 'Benzer içerikler yükleniyor...';
  @override
  String get relatedEmpty => 'Bu parça için benzer içerik bulunamadı.';
  @override
  String get chipAllFallback => 'Tümü';
  @override
  String get playlistLabel => 'Çalma listesi';
  @override
  String get albumLabel => 'Albüm';
  @override
  String get artistLabel => 'Sanatçı';

  // Profile Settings
  @override
  String get profileSectionTitle => 'Profil';
  @override
  String profileSectionSubtitle(String service) =>
      '$service adını ve fotoğrafını kullan veya özel profil ayarla.';
  @override
  String get profileSourceCustom => 'Özel Profil';
  @override
  String profileSource(String service) => '$service Hesabı';
  @override
  String get profileDisplayNameLabel => 'Görünen ad';
  @override
  String profileDisplayNameHint(String service) =>
      '$service adını kullanmak için boş bırak';
  @override
  String get profileAvatarUrlLabel => 'Fotoğraf dosya yolu veya URL';
  @override
  String get profileAvatarUrlHint =>
      'Yerel bir görsel seç veya https://... bağlantısı yapıştır';
  @override
  String get profileChoosePhoto => 'Fotoğraf Seç';
  @override
  String get profileSave => 'Profili Kaydet';
  @override
  String profileReset(String service) => '$service Profiline Sıfırla';
  @override
  String get profileSavedToast => 'Profil ayarları kaydedildi.';
  @override
  String profileResetToast(String service) =>
      'Artık $service profilin kullanılıyor.';
  @override
  String get profilePhotoUpdatedToast => 'Profil fotoğrafı güncellendi.';
  @override
  String get profilePickerUnavailable =>
      'Bu platformda dosya seçici kullanılamıyor; bunun yerine bir görsel bağlantısı yapıştır.';

  // Watch-History Reporting
  @override
  String get reportYtHistoryTitle => 'YouTube izleme geçmişine bildir';
  @override
  String get reportYtHistorySubtitle =>
      'Dinlediğin parçaları YouTube Music geçmişine bildirir; böylece Ana Sayfa ve miks önerilerin sana göre uyarlanır.';

  // Media mode & layout
  @override
  String get toastDislikedUpdated => 'Beğenilmedi · Öneriler güncellendi';
  @override
  String get mediaModeSong => 'Şarkı';
  @override
  String get mediaModeVideo => 'Video';
  @override
  String get mediaVideoUnavailable => 'Bu parça için video akışı bulunmuyor';
  @override
  String get videoLoadFailed => 'Video kullanılamıyor';
  @override
  String get heatwaveTitle => 'Canlı GPU arka plan efektleri';
  @override
  String get playerBarLayoutTitle => 'Oynatıcı çubuğu düzeni';
  @override
  String get playerBarLayoutSubtitle =>
      'Oynatma kontrollerinin ve parça bilgilerinin yerleşimini seç.';
  @override
  String get sidebarPlaylistLayoutTitle => 'Kenar çubuğu liste düzeni';
  @override
  String get sidebarPlaylistLayoutSubtitle =>
      'Kenar çubuğundaki listelerde kare kapak mı yoksa sade metin mi gösterileceğini seç.';
  @override
  String get layoutYouTubeMusic => 'YouTube Music düzeni';
  @override
  String get layoutCenteredPlayer => 'Ortalanmış düzen';
  @override
  String get layoutArtworkSidebar => 'Kapak görselli düzen';
  @override
  String get heatwaveSubtitle =>
      'Ana Sayfada dalga arka planını ve Şimdi Çalınıyor ekranında akıcı dalga efektlerini açar.';

  // Search
  @override
  String get searchFilterAll => 'Tümü';
  @override
  String get searchFilterSongs => 'Şarkılar';
  @override
  String get searchFilterVideos => 'Videolar';
  @override
  String get searchFilterAlbums => 'Albümler';
  @override
  String get searchFilterArtists => 'Sanatçılar';
  @override
  String get searchFilterPlaylists => 'Listeler';
  @override
  String get searchTopResult => 'En iyi sonuç';
  @override
  String get searchShowingResultsFor => 'Şunun için sonuçlar gösteriliyor:';
  @override
  String get searchInsteadFor => 'Bunun yerine şunu ara:';
  @override
  String get searchDidYouMean => 'Bunu mu demek istedin:';
  @override
  String get searchRecentTitle => 'Son aramalar';
  @override
  String searchResultsTitle(String query) => '“$query” için sonuçlar';
  @override
  String searchEmptyMessage(String query) =>
      '“$query” için YouTube Music sonucu bulunamadı.';
  @override
  String get searchStartHint =>
      'Yukarıya bir şarkı, sanatçı, albüm veya video yazıp Enter tuşuna bas.';
  @override
  String get actionUndo => 'Geri al';
  @override
  String get playAction => 'Çal';
  @override
  String get actionSwipeRemove => 'Kaldır';
  @override
  String toastQueueRemoved(String title) => '“$title” sıradan çıkarıldı';
  @override
  String get toastSyncCompleted => 'Eşitleme tamamlandı';

  // Appearance & Performance
  @override
  String get appearancePerformanceTitle => 'Görünüm ve performans';
  @override
  String get performanceModeTitle => 'Performans modu';
  @override
  String get performanceModeSubtitle =>
      'Oyun oynarken en düşük GPU kullanımı için canlı arka plan efektlerini ve animasyonları kapatır.';
  @override
  String get pauseUnfocusedAnimationsTitle =>
      'Odak dışındayken animasyonları duraklat';
  @override
  String get pauseUnfocusedAnimationsSubtitle =>
      'Pencere odaktan çıktığında GPU kullanımını azaltır. İkinci ekranda canlı kalması için kapat.';
  @override
  String get startupAnimationTitle => 'Başlangıç animasyonu';
  @override
  String get startupAnimationSubtitle =>
      'Sona açılırken giriş animasyonunu oynat.';

  // Artist Page & Actions
  @override
  String get showAllAction => 'Tümünü göster';
  @override
  String get loadMoreResults => 'Daha fazla sonuç yükle';
  @override
  String get artistTopSongs => 'Popüler Şarkılar';
  @override
  String get artistShuffle => 'Karıştır';
  @override
  String get artistRadio => 'Radyo';
  @override
  String get artistAbout => 'Hakkında';

  // Updates
  @override
  String get updatesTitle => 'Hakkında ve güncellemeler';
  @override
  String updateCurrentVersion(String version) => 'Mevcut sürüm: v$version';
  @override
  String get openSourceLicenses => 'Açık kaynak lisansları';
  @override
  String get licenseLegalese =>
      'Telif Hakkı (C) 2026 Sona Katkıda Bulunanlar · Yalnızca GNU GPL v3.0 · Garanti olmaksızın sunulur.';
  @override
  String get updateCheck => 'Güncellemeleri denetle';
  @override
  String get updateChecking => 'Güncellemeler denetleniyor…';
  @override
  String get updateUpToDate => 'Sona güncel';
  @override
  String updateAvailable(String version) => 'Yeni sürüm hazır: v$version';
  @override
  String updateAvailablePatch(String version, String sizeLabel) =>
      'Yeni sürüm hazır: v$version · ~$sizeLabel hızlı yama';
  @override
  String get updateAction => 'Güncelle';
  @override
  String get updateNow => 'Şimdi güncelle';
  @override
  String get updateWhatsNew => 'Yenilikler';
  @override
  String get updateSkipVersion => 'Bu sürümü atla';
  @override
  String get updateDismiss => 'Güncelleme çubuğunu kapat';
  @override
  String updateDownloading(int percent) => 'İndiriliyor… %$percent';
  @override
  String updateDownloadingPatch(int percent, String sizeLabel) =>
      'Hızlı yama indiriliyor… %$percent (~$sizeLabel)';
  @override
  String get updateInstalling => 'Kurulum başlatılıyor…';
  @override
  String get updateApplyingPatch => 'Hızlı güncelleme uygulanıyor…';
  @override
  String get updatePatchFailedNotice =>
      'Hızlı güncelleme uygulanamadı ve Sona güvenle geri alındı. Tam kurulum dosyasıyla tekrar dene.';
  @override
  String get updateRetryFullInstaller => 'Tam kurulumu kullan';
  @override
  String updateCompletedToast(String version) =>
      'Sona v$version sürümüne güncellendi';
  @override
  String get updateRepositoryMissing => 'Güncelleme deposu yapılandırılmadı.';
  @override
  String get updateCheckFailed =>
      'Güncellemeler denetlenemedi. Daha sonra tekrar dene.';
  @override
  String get updateDownloadFailed => 'Güncelleme indirilemedi. Tekrar dene.';
  @override
  String get updateInstallFailed => 'Kurulum başlatılamadı. Tekrar dene.';
  @override
  String get updateWindowsOnly =>
      'Uygulama içi güncellemeler Windows üzerinde kullanılabilir.';
  @override
  String get artistLoadErrorTitle => 'Sanatçı sayfası yüklenemedi';
  @override
  String get removeFromHistoryTooltip => 'Arama geçmişinden kaldır';
  @override
  String get clearSearchHistory => 'Arama geçmişini temizle';
  @override
  String get deletePlaylist => 'Çalma listesini sil';
  @override
  String confirmPlaylistDeletion(String title, String provider) =>
      '“$title” listesi $provider hesabından silinsin mi?';
  @override
  String get playlistNeedsEdit =>
      'Çalma listesi oluşturuldu. Ayrıntıları yeniden kaydetmek için aç.';
  @override
  String get playlistDeleted => 'Çalma listesi silindi.';
  @override
  String get editPlaylist => 'Çalma listesini düzenle';
  @override
  String get chooseCover => 'Kapak seç';
  @override
  String get playlistCoverLocalHint =>
      'Yalnızca bu cihazdaki Sona profilinde görünür. Bir görsel veya GIF sürükleyip bırak.';
  @override
  String get dropCoverHint => 'Görsel veya GIF\'i buraya bırak';
  @override
  String get playlistLinkLabel => 'Çalma listesi bağlantısı';
  @override
  String get copyLinkAction => 'Kopyala';
  @override
  String get copiedAction => 'Kopyalandı';
  @override
  String get playlistLinkCopied => 'Çalma listesi bağlantısı kopyalandı.';
  @override
  String get unsupportedCoverFormat =>
      'Desteklenmeyen dosya. PNG, JPG, WebP veya GIF görseli bırak.';
  @override
  String get coverSaveFailed => 'Kapak kaydedilemedi.';
  @override
  String get hourlyListening => 'Saate göre dinleme';
  @override
  String get allListeningAccounts => 'Tüm hesaplar';
  @override
  String get listeningAccountFilter => 'İstatistikleri hesaba göre filtrele';
  @override
  String get searchHistoryNoMatch => 'Arama geçmişinde eşleşme yok';
  @override
  String get playlistDropNetwork =>
      'Bağlantını kontrol edip parçayı yeniden eklemeyi dene.';
  @override
  String get playlistDropAuth =>
      'Oturum açtığın hesabı ve çalma listesi izinlerini kontrol et.';
  @override
  String get playlistDropFailure =>
      'Parça eklenemedi. Düzenleyebildiğin bir liste seç veya hesabını kontrol et.';
  @override
  String get playlistReadOnly => 'Salt okunur çalma listesi';
  @override
  String hotkeyAlternative(String keys) => 'Şunu dene $keys';
  @override
  String get searchHistoryEmpty => 'Henüz arama geçmişi yok';
  @override
  String get actionPinToSidebar => 'Kenar çubuğuna sabitle';
  @override
  String get actionUnpinFromSidebar => 'Kenar çubuğundan kaldır';
  @override
  String toastPinnedToSidebar(String title) =>
      '"$title" kenar çubuğuna sabitlendi';
  @override
  String toastUnpinnedFromSidebar(String title) =>
      '"$title" kenar çubuğundan kaldırıldı';
  @override
  String get undoAction => 'Geri al';
  @override
  String get tooltipPlayPlaylist => 'Çalma listesini çal';

  @override
  String get removePlaylistItem => 'Çalma listesinden çıkar';
  @override
  String get follow => 'Takip et';
  @override
  String get unfollow => 'Takibi bırak';
  @override
  String get albumUnavailable => 'Albüm bilgisi bulunamadı.';
  @override
  String get openAlbum => 'Albümü aç';

  // Theme Color
  @override
  String get themeColorTitle => 'Tema rengi';
  @override
  String get themeColorSubtitle =>
      'Vurgu rengini çalan albüm kapağına uyarla veya sabit bir renk seç.';
  @override
  String get themeModeDynamic => 'Dinamik (Albüm Kapağı)';
  @override
  String get themeModeStatic => 'Sabit Renk';

  // Feedback
  @override
  String get feedbackTitle => 'Geri Bildirim';
  @override
  String get feedbackSubtitle =>
      'Sona\'yı geliştirmemize yardımcı olmak için hata bildirimi, fikir veya öneri paylaş.';
  @override
  String get feedbackButton => 'Geri Bildirim';
  @override
  String get feedbackDialogTitle => 'Geri Bildirim Gönder';
  @override
  String get feedbackCategoryLabel => 'Kategori';
  @override
  String get feedbackTypeBug => 'Hata Bildirimi';
  @override
  String get feedbackTypeFeature => 'Özellik İsteği';
  @override
  String get feedbackTypeSuggestion => 'Öneri';
  @override
  String get feedbackTypeOther => 'Diğer';
  @override
  String get feedbackMessageLabel => 'Mesaj';
  @override
  String get feedbackMessageHint =>
      'Ne olduğunu veya görmek istediğin özelliği anlat...';
  @override
  String feedbackMessageMinHint(int min) => 'En az $min karakter';
  @override
  String get feedbackContactLabel =>
      'İletişim (isteğe bağlı — Discord, GitHub veya e-posta)';
  @override
  String get feedbackContactHint => '@kullanici veya ad@ornek.com';
  @override
  String get feedbackPrivacyNotice =>
      'Yalnızca mesajın, uygulama sürümü ve işletim sistemi sürümü gönderilir. Hesap verisi, belirteç veya dinleme geçmişi dahil edilmez.';
  @override
  String get feedbackPreferGitHub => 'GitHub Issues\'ı mı tercih edersin?';
  @override
  String get feedbackSubmit => 'Gönder';
  @override
  String get feedbackSending => 'Gönderiliyor...';
  @override
  String get feedbackSentToast => 'Geri bildirim gönderildi. Teşekkürler!';
  @override
  String get feedbackGitHubLinkCopiedToast =>
      'GitHub Issues bağlantısı panoya kopyalandı.';
  @override
  String feedbackCooldownRemaining(int minutes) =>
      '$minutes dakika sonra tekrar geri bildirim gönderebilirsin.';

  // Sign-In Screen
  @override
  String get signInTitle => 'Giriş Yap';
  @override
  String get continueWithGoogle => 'Google ile Devam Et';

  // Smooth Pause/Resume Fade
  @override
  String get smoothPauseFadeTitle => 'Yumuşak duraklatma/devam geçişi';
  @override
  String get smoothPauseFadeSubtitle =>
      'Oynatmayı duraklatırken veya sürdürürken sesi 150 ms içinde yumuşakça azaltır/açar.';

  // Discord Rich Presence
  @override
  String get discordRpcTitle => 'Discord Rich Presence';
  @override
  String get discordRpcSubtitle =>
      'Dinlediğin parçayı yerel IPC üzerinden Discord profilinde göster.';
  @override
  String get discordRpcEnableTitle => 'Discord Rich Presence\'i etkinleştir';
  @override
  String get discordRpcEnableSubtitle =>
      'Discord açıkken parça adı, sanatçı, albüm kapağı ve geçen süreyi canlı gösterir.';
  @override
  String get discordRpcShowPausedTitle => 'Duraklatıldığında göster';
  @override
  String get discordRpcShowPausedSubtitle =>
      'Durumu temizlemek yerine mevcut parçayı Duraklatıldı etiketiyle görünür tutar.';
  @override
  String get discordRpcListenButtonTitle =>
      '"YouTube Music\'te Dinle" düğmesini göster';
  @override
  String get discordRpcListenButtonSubtitle =>
      'Çalan YouTube Music parçasına doğrudan bağlantı düğmesi ekler.';
  @override
  String get discordRpcAppIdLabel =>
      'Discord Uygulama Kimliği (isteğe bağlı geçersiz kılma)';
  @override
  String get discordRpcAppIdHint => 'ör. 1234567890123456789';
  @override
  String get discordRpcAppIdSave => 'Kimliği Kaydet';
  @override
  String get discordRpcAppIdSaved => 'Discord Uygulama Kimliği kaydedildi.';
  @override
  String get discordRpcStatusConnected => 'Discord\'a bağlı';
  @override
  String get discordRpcStatusWaiting => 'Discord bekleniyor';
  @override
  String get discordRpcVisibilityHint =>
      'Discord\'da durumunun Görünmez olmadığından ve Etkinlik Gizliliği paylaşımının açık olduğundan emin ol.';
  @override
  String get discordRpcUnconfiguredNote =>
      'Bu derlemede gömülü bir Discord Uygulama Kimliği yok. Rich Presence\'i açmak için Discord Geliştirici Portalından kendi kimliğini gir.';

  // ListenBrainz Scrobbling
  @override
  String get scrobblingTitle => 'Entegrasyonlar ve Scrobbling';
  @override
  String get scrobblingSubtitle =>
      'Dinlediğin parçaları çevrimdışı kuyruk desteğiyle profil bazında ListenBrainz\'e gönder.';
  @override
  String get listenBrainzEnableTitle =>
      'ListenBrainz scrobbling\'i etkinleştir';
  @override
  String get listenBrainzEnableSubtitle =>
      'Şimdi çalınan ve tamamlanan dinlemeleri ListenBrainz veya uyumlu bir sunucuya iletir.';
  @override
  String get listenBrainzTokenLabel => 'ListenBrainz Kullanıcı Belirteci';
  @override
  String get listenBrainzTokenHint => 'ListenBrainz belirtecini yapıştır';
  @override
  String get listenBrainzBaseUrlLabel => 'API Sunucu URL (isteğe bağlı)';
  @override
  String get listenBrainzConnect => 'Doğrula ve Bağlan';
  @override
  String get listenBrainzDisconnect => 'Bağlantıyı Kes';
  @override
  String listenBrainzConnectedToast(String user) =>
      'ListenBrainz $user olarak bağlandı.';
  @override
  String get listenBrainzDisconnectedToast =>
      'ListenBrainz bağlantısı kesildi.';
  @override
  String scrobbleConnectedAs(String user) => '$user olarak bağlı';
  @override
  String get scrobbleNotConnected => 'Bağlı değil';
  @override
  String scrobblePendingQueue(int count) =>
      '$count çevrimdışı scrobble kuyrukta';
  @override
  String get scrobbleFlushNow => 'Şimdi dene';
  @override
  String scrobbleFlushedToast(int count) =>
      'Kuyruktaki $count scrobble gönderildi.';

  // Global Hotkeys
  @override
  String get globalHotkeysTitle => 'Genel Kısayol Tuşları';
  @override
  String get globalHotkeysSubtitle =>
      'Yerel Windows kısayollarıyla Sona odakta değilken veya tam ekran uygulamalardayken kontrol et.';
  @override
  String get globalHotkeysEnableTitle => 'Genel kısayolları etkinleştir';
  @override
  String get globalHotkeysEnableSubtitle =>
      'Aşağıdaki kısayolları Windows genelinde kaydeder.';
  @override
  String get globalHotkeysReset => 'Varsayılanlara sıfırla';
  @override
  String get globalHotkeysResetToast =>
      'Genel kısayollar varsayılanlara sıfırlandı.';
  @override
  String get globalHotkeysNotSet => 'Atanmadı';
  @override
  String get globalHotkeysPressPrompt => 'Kısayola bas (İptal: Esc)';
  @override
  String get globalHotkeysClearTooltip => 'Kısayolu kaldır';
  @override
  String get globalHotkeysNeedsModifier =>
      'Ctrl, Alt, Shift veya Win ekle (veya bir İşlev ya da Medya tuşu kullan).';
  @override
  String get globalHotkeysUnsupportedKey =>
      'Bu tuş Windows genel kısayolu olarak kullanılamaz.';
  @override
  String globalHotkeysDuplicateConflict(String others) =>
      'Yinelenen kısayol: şu eyleme de atanmış: $others.';
  @override
  String get globalHotkeysOsConflict =>
      'Kaydedilemedi: Windows veya başka bir uygulama tarafından kullanılıyor.';
  @override
  String globalHotkeysActionLabel(String storageKey) => switch (storageKey) {
    'playPause' => 'Oynat / Duraklat',
    'nextTrack' => 'Sonraki parça',
    'previousTrack' => 'Önceki parça',
    'volumeUp' => 'Sesi artır',
    'volumeDown' => 'Sesi azalt',
    'muteToggle' => 'Sesi kapat / aç',
    'likeToggle' => 'Parçayı beğen / kaldır',
    'toggleWindow' => 'Sona penceresini göster / gizle',
    _ => storageKey,
  };

  @override
  String linkResolvingProvider(String provider) =>
      'YouTube Music karşılığı aranıyor ($provider)...';
  @override
  String linkOpened(String label) => 'Açıldı: $label';
  @override
  String get importPlaylistCardTitle => 'Çalma listesi aktar';
  @override
  String get importPlaylistCardSubtitle => 'Spotify · Apple Music';
  @override
  String get importPlaylistDialogTitle => 'Çalma listesi aktar';
  @override
  String get importPlaylistDialogSubtitle =>
      'Herkese açık bir Spotify veya Apple Music çalma listesi bağlantısı yapıştır. Liste YouTube Music hesabında oluşturulur, kapak görseli yalnızca Sona’da görünür.';
  @override
  String get importPlaylistUrlLabel =>
      'Spotify veya Apple Music liste bağlantısı';
  @override
  String get importPlaylistUrlHint =>
      'https://open.spotify.com/playlist/... veya https://music.apple.com/...';
  @override
  String get importPlaylistPasteAction => 'Yapıştır';
  @override
  String get importPlaylistFetchAction => 'Devam et';
  @override
  String get importPlaylistFetching => 'Çalma listesi yükleniyor...';
  @override
  String get importPlaylistOriginalCoverHint =>
      'Listenin kendi kapağı yalnızca Sona’da korunur (değiştirmek için görsel sürükle veya seç)';
  @override
  String get importPlaylistCustomCoverHint =>
      'Özel kapak seçildi (yalnızca Sona’da görünür)';
  @override
  String get importPlaylistDefaultCoverHint =>
      'YouTube Music varsayılan kapağı kullanılacak';
  @override
  String get importPlaylistUseOriginalCover => 'Orijinal kapak';
  @override
  String get importPlaylistTracksPreviewTitle => 'Parçalar';
  @override
  String importPlaylistTruncatedNotice(int loaded, int total) =>
      'Herkese açık Spotify önizlemesi $total parçadan ilk $loaded parçayı içeriyor.';
  @override
  String get importPlaylistStartAction => 'Aktar';
  @override
  String get importPlaylistBackAction => 'Bağlantıyı değiştir';
  @override
  String importPlaylistMatchingStatus(int processed, int total, int matched) =>
      'Parçalar eşleştiriliyor ($processed / $total) · $matched bulundu';
  @override
  String get importPlaylistCreatingStatus =>
      'Çalma listesi oluşturuluyor ve parçalar ekleniyor...';
  @override
  String importPlaylistDoneTitle(int matched, int total) =>
      '$total parçadan $matched tanesi aktarıldı';
  @override
  String get importPlaylistDoneCoverFallback =>
      'Orijinal kapak indirilemedi; varsayılan kapak kullanıldı.';
  @override
  String importPlaylistUnmatchedTitle(int count) =>
      '$count parça eşleştirilemedi';
  @override
  String get importPlaylistOpenAction => 'Listeyi aç';
  @override
  String get importPlaylistCloseAction => 'Kapat';
  @override
  String get importPlaylistCancelled => 'Aktarım iptal edildi.';
  @override
  String get importPlaylistSignInRequired =>
      'Çalma listesi aktarmak için önce YouTube Music hesabına giriş yap.';
  @override
  String get linkPreviewNotFound => 'Bu bağlantı bulunamadı';
  @override
  String get linkPreviewLoading => 'Bağlantı önizlemesi yükleniyor...';

  // Home layout editor & sidebar hover drawer
  @override
  String get editHome => 'Ana sayfayı düzenle';
  @override
  String get editHomeSubtitle =>
      'Ana sayfa raflarını göster, gizle veya sürükleyerek sırala.';
  @override
  String get homeShelfQuickAccess => 'Hızlı Erişim';
  @override
  String get done => 'Bitti';
  @override
  String get resetDefaultOrder => 'Varsayılana sıfırla';
  @override
  String get homeEditorEmpty => 'Ana sayfa rafları yükleniyor…';
  @override
  String get homeMoodFiltersTitle => 'Ruh hali filtreleri';
  @override
  String get homeMoodFiltersSubtitle =>
      'Akışın üstünde yer alan ve onu tek bir ruh haline veya türe daraltan filtre çipleri satırı.';
  @override
  String get homeEditorShelvesSectionTitle => 'Ana sayfa rafları';
  @override
  String get homeShelfQuickAccessSubtitle =>
      'Hızlı erişim kartların ve sabitlenenler';
  @override
  String get homeShelfHighlightsTitle => 'Öne çıkanlar';
  @override
  String get homeShelfHighlightsSubtitle =>
      'Aşağıdaki rafların her birinden seçmeler';
  @override
  String get homeShelfRecentCollectionsTitle => 'Yeniden dinleyin';
  @override
  String get homeShelfRecentCollectionsSubtitle =>
      'Son dinlediğin albümler ve çalma listeleri';
  @override
  String get homeShelfWeeklyArtistsTitle => 'Bu haftaki sanatçıların';
  @override
  String get homeShelfWeeklyArtistsSubtitle => 'En çok dinlediğin sanatçılar';
  @override
  String get homeShelfHeavyRotationTitle => 'Sık dönenler';
  @override
  String get homeShelfHeavyRotationSubtitle => 'Sürekli geri döndüğün albümler';
  @override
  String get homeShelfNewFromArtistsTitle => 'Sanatçılarından en yeniler';
  @override
  String get homeShelfNewFromArtistsSubtitle =>
      'Dinlediğin/takip ettiğin sanatçılardan yeni müzikler';
  @override
  String get homeShelfTimeOfDayTitle => 'Bu saatlerde';
  @override
  String get homeShelfTimeOfDaySubtitle => 'Günün bu saatinde dinlediklerin';
  @override
  String get homeShelfShortcutsTitle => 'Kısayollar';
  @override
  String get homeShelfShortcutsSubtitle => 'Sabitlediklerin, tek tık uzakta';
  @override
  String get homeShelfFillsAsYouListen => 'Dinledikçe dolar';
  @override
  String get homeShelfFromYouTubeMusic => 'YouTube Music’ten';
  @override
  String get homeShelfNotInTodayFeed =>
      'YouTube Music’ten · Bugünkü akışta yok';

  // Multi-select & track menu selection
  @override
  String get actionSelect => 'Seç';
  @override
  String multiSelectCount(int count) => '$count seçili';
  @override
  String get actionRemoveFromList => 'Listeden çıkar';
  @override
  String multiSelectRemoveConfirmTitle(int count) =>
      '$count parçayı listeden çıkar?';
  @override
  String multiSelectRemoveConfirmBody(int count) =>
      'Seçili $count parça bu çalma listesinden çıkarılacak.';
  @override
  String toastAddedTracksToQueue(int count) => '$count parça sıraya eklendi';
  @override
  String toastAddedTracksToPlaylist(int count, String playlistName) =>
      '$count parça “$playlistName” listesine eklendi';
  @override
  String toastRemovedTracksFromList(int count) =>
      '$count parça listeden çıkarıldı';
  @override
  String toastRemovedTracksFromQueue(int count) =>
      '$count parça sıradan çıkarıldı';

  // Sleep Timer
  @override
  String get sleepTimerTitle => 'Uyku zamanlayıcısı';
  @override
  String get sleepTimerBadgeHourSuffix => 's';
  @override
  String sleepTimerTooltipRemaining(String clock) =>
      'Uyku zamanlayıcısı · $clock kaldı';
  @override
  String get sleepTimerTooltipEndOfTrack => 'Bu şarkı bitince duracak';
  @override
  String sleepTimerPresetMinutes(int minutes) => '$minutes dk';
  @override
  String get sleepTimerOneHour => '1 saat';
  @override
  String get sleepTimerEndOfTrack => 'Bu şarkı bitince';
  @override
  String get sleepTimerCustomDuration => 'Özel süre';
  @override
  String get sleepTimerStart => 'Başlat';
  @override
  String get sleepTimerExtendFiveMin => '+5 dk';
  @override
  String get sleepTimerExtendTenMin => '+10 dk';
  @override
  String sleepTimerStopsAt(String time) => 'Müzik $time saatinde duracak';
  @override
  String get sleepTimerCancel => 'Zamanlayıcıyı iptal et';
  @override
  String get sleepTimerRemainingLabel => 'Kalan süre';
}
