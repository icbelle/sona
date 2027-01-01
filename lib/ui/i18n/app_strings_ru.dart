part of 'app_strings.dart';

String _ruPlural(int n, String one, String few, String many) {
  final abs = n.abs();
  final mod100 = abs % 100;
  if (mod100 >= 11 && mod100 <= 14) return many;
  return switch (abs % 10) {
    1 => one,
    2 || 3 || 4 => few,
    _ => many,
  };
}

final class _RuStrings extends AppStrings {
  const _RuStrings() : super._();

  @override
  String get code => 'ru';

  @override
  String get accountTip => 'Добавьте здесь аккаунт YouTube Music.';
  @override
  String get settingsTip =>
      'Включите здесь режим производительности для снижения нагрузки.';
  @override
  String get lyricsPreview => 'Текст песни';
  @override
  String get aboutArtist => 'Об исполнителе';
  @override
  String get following => 'Вы подписаны';
  @override
  String get yourLibrary => 'Ваша библиотека';
  @override
  String get customOrder => 'Свой порядок';
  @override
  String get recentOrder => 'Недавние';
  @override
  String get alphabetical => 'По алфавиту';
  @override
  String get creatorOrder => 'По автору';

  @override
  String streamError(String? detail) {
    final text = detail ?? '';
    if (RegExp(
      r'tls handshake|handshakeexception|tlsexception|decode_error|mbedtls',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'Ошибка TLS-соединения. Проверьте DPI-утилиты (GoodbyeDPI/Zapret), VPN/прокси или HTTPS-проверку антивируса.';
    }
    if (RegExp(
      r'audio output did not respond|wasapi|audio device',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'Аудиовыход не отвечает. Выберите устройство вывода в Настройках и повторите попытку.';
    }
    if (RegExp(
      r'auth_required|login_required|sign in|unauthorized|authenticat',
      caseSensitive: false,
    ).hasMatch(text)) {
      return 'YouTube Music не удалось подтвердить сессию. Переподключите аккаунт и попробуйте снова.';
    }
    return 'Аудио недоступно. Проверьте подключение к сети и повторите попытку.';
  }

  @override
  String get writeFailure =>
      'Изменение не подтверждено. Проверьте аккаунт и права редактирования.';
  @override
  String get writeSuccess => 'Плейлист обновлён';

  // Navigation
  @override
  String get navHome => 'Главная';
  @override
  String get navExplore => 'Навигатор';
  @override
  String get navLibrary => 'Библиотека';
  @override
  String get navDownloads => 'Загрузки';
  @override
  String get navAnalytics => 'Статистика';
  @override
  String get navSettings => 'Настройки';

  @override
  String get toggleSidebarTooltip => 'Свернуть/развернуть боковую панель';
  @override
  String get newPlaylist => 'Новый плейлист';
  @override
  String get autoPlaylistSubtitle => 'Автоплейлист';
  @override
  String get likedMusicTitle => 'Понравившиеся';
  @override
  String get playlistTitleHint => 'Название плейлиста';
  @override
  String get playlistDescHint => 'Описание (необязательно)';
  @override
  String get privacyLabel => 'Доступ';
  @override
  String get privacyPrivate => 'Личный';
  @override
  String get privacyUnlisted => 'По ссылке';
  @override
  String get privacyPublic => 'Открытый';
  @override
  String get createAction => 'Создать';
  @override
  String get playlistCreated => 'Плейлист создан.';
  @override
  String get playlistAuthRequired =>
      'Войдите в аккаунт Google, чтобы открыть библиотеку YouTube Music и создавать плейлисты.';
  @override
  String get sidebarPlaylistsSignInHint => 'Войдите, чтобы загрузить плейлисты';
  @override
  String get exploreSubtitle => 'Новинки, чарты и подборки.';
  @override
  String get librarySubtitle =>
      'Сохранённые плейлисты, понравившиеся треки и библиотека.';
  @override
  String get libraryNoMatchingPlaylists => 'Подходящие плейлисты не найдены.';
  @override
  String get libraryNoPlaylistsYet => 'В библиотеке пока нет плейлистов.';
  @override
  String get playAll => 'Слушать всё';
  @override
  String get shufflePlay => 'Перемешать';
  @override
  String get playlistEmpty => 'В этом плейлисте пока нет треков.';

  // Track & Card Actions
  @override
  String get actionLike => 'Нравится';
  @override
  String get actionUnlike => 'Убрать лайк';
  @override
  String get actionDislike => 'Не нравится';
  @override
  String get actionUndislike => 'Убрать дизлайк';
  @override
  String get actionMore => 'Ещё действия';
  @override
  String get actionStartMix => 'Включить микс';
  @override
  String get actionPlayNext => 'Включить следующим';
  @override
  String get actionAddToQueue => 'Добавить в очередь';
  @override
  String get actionDownload => 'Скачать';
  @override
  String get actionSaveToPlaylist => 'Добавить в плейлист';
  @override
  String get actionRemoveFromQueue => 'Удалить из очереди';
  @override
  String get actionGoToArtist => 'К исполнителю';
  @override
  String get actionPinListenAgain => 'Закрепить в «Послушать снова»';
  @override
  String get actionUnpinListenAgain => 'Открепить из «Послушать снова»';
  @override
  String get actionDismissQueue => 'Очистить очередь';
  @override
  String get actionCopyLink => 'Копировать ссылку';
  @override
  String get actionPlayNow => 'Слушать сейчас';
  @override
  String get toastAddedNext => 'Будет воспроизведён следующим.';
  @override
  String get toastAddedQueue => 'Добавлено в очередь.';
  @override
  String get toastRemovedFromQueue => 'Удалено из очереди.';
  @override
  String get toastPinnedListenAgain => 'Закреплено в «Послушать снова».';
  @override
  String get toastUnpinnedListenAgain => 'Убрано из закреплённых.';
  @override
  String get toastQueueDismissed => 'Очередь очищена.';
  @override
  String get toastArtistUnavailable =>
      'Страница исполнителя недоступна для этого трека.';
  @override
  String get toastLinkCopied => 'Ссылка скопирована в буфер обмена.';
  @override
  String toastAddedToPlaylist(String name) => 'Сохранено в «$name».';
  @override
  String get noEditablePlaylists => 'Нет доступных плейлистов для изменения.';

  // Repeat & Shuffle
  @override
  String get tooltipRepeatOff => 'Повтор выкл.';
  @override
  String get tooltipRepeatAll => 'Повторять всё';
  @override
  String get tooltipRepeatOne => 'Повторять трек';
  @override
  String get tooltipShuffle => 'Перемешать';

  // Sidebar footer & top bar
  @override
  String get offlineReadyTitle => 'Доступно офлайн';
  @override
  String offlineSongsSuffix(int count) =>
      '• $count ${_ruPlural(count, 'трек', 'трека', 'треков')}';
  @override
  String syncStatusLine(bool authenticated, String phase, int pending) {
    if (!authenticated) {
      return 'Локально • Синхр. не настроена';
    }
    final label = switch (phase) {
      'ok' => 'Синхронизировано',
      'syncing' => 'Синхронизация…',
      'error' => 'Ошибка синхр.',
      _ => 'Готово',
    };
    return '$label • в очереди: $pending';
  }

  @override
  String get searchBarHint => 'Поиск треков, исполнителей или ссылка...';
  @override
  String get searchBarHintCompact => 'Поиск или ссылка...';
  @override
  String get accountConnected => 'Аккаунт подключён';
  @override
  String get accountAnonymous => 'Анонимно';
  @override
  String get navBack => 'Назад';
  @override
  String get navForward => 'Вперёд';
  @override
  String get refresh => 'Обновить';
  @override
  String get loading => 'Загрузка...';
  @override
  String get retry => 'Повторить';
  @override
  String get clear => 'Очистить';
  @override
  String get cancel => 'Отмена';
  @override
  String get close => 'Закрыть';

  @override
  String greetingForHour(int hour, {String? displayName}) {
    final String base;
    if (hour < 5) {
      base = 'Ночное прослушивание';
    } else if (hour < 12) {
      base = 'Доброе утро';
    } else if (hour < 18) {
      base = 'Добрый день';
    } else {
      base = 'Добрый вечер';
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
  String get quickAccess => 'Быстрый доступ';
  @override
  String get loadMore => 'Загрузить ещё';
  @override
  String get loadingMore => 'Загрузка...';
  @override
  String get signInWithCookies => 'Войти через cookie';
  @override
  String get signInWithGoogle => 'Войти через Google';
  @override
  String get googleSignInWindowTitle => 'Sona — Вход через Google';
  @override
  String get waitingForGoogleSignIn => 'Ожидание входа через Google…';
  @override
  String get googleSignInFailed => 'Не удалось войти через Google.';
  @override
  String get googleSignInUnavailable =>
      'Окно входа Google недоступно на этой платформе.';
  @override
  String get signInWithCookiesFallback => 'Войти с помощью cookie';
  @override
  String get accountSignedIn => 'Вход через Google выполнен.';
  @override
  String get homeLoadErrorTitle => 'Не удалось загрузить главную';
  @override
  String get homeEmptyTitle => 'Лента рекомендаций пуста';
  @override
  String homeEmptyMessage(bool signedIn) {
    return signedIn
        ? 'Обновите страницу для новых рекомендаций или вставьте ссылку YouTube сверху.'
        : 'Войдите через Google для персональных подборок или вставьте ссылку сверху, чтобы начать прослушивание.';
  }

  @override
  String filterNoMatches(String query) => 'Нет треков по запросу «$query».';
  @override
  String get itemAlbum => 'Альбом';
  @override
  String get itemArtist => 'Исполнитель';
  @override
  String get itemPlaylist => 'Плейлист';
  @override
  String get itemTrack => 'Трек';
  @override
  String get itemVideo => 'Видео';
  @override
  String get scrollLeftTooltip => 'Прокрутить влево';
  @override
  String get scrollRightTooltip => 'Прокрутить вправо';

  // Queue Drawer
  @override
  String get queueDrawerTitle => 'Очередь';
  @override
  String get nowPlayingSection => 'СЕЙЧАС ИГРАЕТ';
  @override
  String get upNextSection => 'ДАЛЕЕ';
  @override
  String get queueEmpty => 'Очередь пуста.';
  @override
  String get queueEmptyHint =>
      'Включите трек на Главной или вставьте ссылку YouTube сверху.';
  @override
  String get loadMoreRadio => 'Загрузить ещё радио';
  @override
  String get removeFromQueue => 'Удалить из очереди';
  @override
  String get badgeOffline => 'Офлайн';
  @override
  String get badgeStream => 'Поток';

  // Bottom Player Bar
  @override
  String get nothingPlaying => 'Ничего не играет';
  @override
  String get playerIdleHint => 'Выберите трек или нажмите Пробел';
  @override
  String get tooltipPrevious => 'Предыдущий (Ctrl+Влево)';
  @override
  String get tooltipNext => 'Следующий (Ctrl+Вправо)';
  @override
  String get tooltipPlayPause => 'Воспроизведение / Пауза (Пробел)';
  @override
  String get tooltipLyrics => 'Синхронизированный текст';
  @override
  String get tooltipQueue => 'Открыть/закрыть очередь';
  @override
  String get tooltipMute => 'Без звука (M)';
  @override
  String get tooltipExpand => 'На весь экран (Esc — закрыть)';
  @override
  String get tooltipDownload => 'Скачать офлайн';
  @override
  String get tooltipDownloaded => 'Скачано';

  // Fullscreen Now Playing & Lyrics
  @override
  String get liveLyricsTitle => 'Текст песни';
  @override
  String get syncLabel => 'Синхр.';
  @override
  String get lyricsTab => 'Текст';
  @override
  String get playerTab => 'Плеер';
  @override
  String get lyricsStartTrackHint =>
      'Включите трек, чтобы увидеть синхронизированный текст.';
  @override
  String get lyricsNotFound => 'Текст для этого трека не найден.';
  @override
  String get lyricsInstrumental => 'Инструментальный трек';
  @override
  String get lyricsBackToCurrentLine => 'К текущей строке';
  @override
  String get lyricsTranslateModeOriginal => 'Оригинал';
  @override
  String get lyricsTranslateModeBoth => 'Оба';
  @override
  String get lyricsTranslateModeTranslated => 'Перевод';
  @override
  String get lyricsTranslateTooltip => 'Перевести текст';
  @override
  String get lyricsTranslating => 'Перевод…';
  @override
  String get lyricsTranslationUnavailable => 'Перевод недоступен';

  // Downloads Screen
  @override
  String get cancelDownload => 'Отмена';
  @override
  String downloadProgress(int count, int total) => 'Скачано: $count / $total';
  @override
  String downloadSkipped(int count) => 'Уже сохранено: $count';
  @override
  String downloadFailedCount(int count) => 'Ошибок: $count';
  @override
  String get downloadAll => 'Скачать всё';
  @override
  String get downloadPageError =>
      'Не удалось загрузить весь список. Попробуйте снова.';
  @override
  String get downloadQueued => 'Добавлено в загрузки.';
  @override
  String get downloadsSubtitle =>
      'Здесь хранятся все треки для прослушивания без интернета.';
  @override
  String get playAllOffline => 'Слушать офлайн';
  @override
  String get clearAllDownloads => 'Очистить всё';
  @override
  String get clearAllConfirmTitle => 'Удалить все офлайн-загрузки?';
  @override
  String get clearAllConfirmBody =>
      'Все скачанные аудиофайлы и локальные записи будут удалены с диска.';
  @override
  String get downloadsTotalSize => 'Общий размер';
  @override
  String get quickDownloadTitle => 'Быстрая загрузка';
  @override
  String get quickDownloadSubtitle =>
      'Скачивание напрямую по ID видео или ссылке YouTube';
  @override
  String get videoIdInputHint =>
      'ID видео или ссылка YouTube (напр. RAut3N1uZul)';
  @override
  String get downloadAction => 'Скачать';
  @override
  String get activeDownloads => 'Активные загрузки';
  @override
  String get pauseAll => 'Пауза для всех';
  @override
  String get resumeAll => 'Возобновить всё';
  @override
  String get downloadingLabel => 'Скачивание…';
  @override
  String get pausedLabel => 'На паузе';
  @override
  String get failedLabel => 'Ошибка';
  @override
  String failedWithReason(String reason) => 'Ошибка — $reason';
  @override
  String get offlineLibrary => 'Офлайн-библиотека';
  @override
  String get colSong => 'Трек';
  @override
  String get colQuality => 'Качество';
  @override
  String get colSize => 'Размер';
  @override
  String get colAction => 'Действие';
  @override
  String get playOffline => 'Слушать';
  @override
  String get pause => 'Пауза';
  @override
  String get resume => 'Продолжить';
  @override
  String get delete => 'Удалить';
  @override
  String get downloadsEmptyTitle => 'Офлайн-треков пока нет';
  @override
  String get downloadsEmptyBody =>
      'Скачайте любой трек с Главной или из нижней панели плеера.';
  @override
  String trackCountLabel(int count) =>
      '$count ${_ruPlural(count, 'трек', 'трека', 'треков')}';

  // Analytics Screen
  @override
  String get analyticsTitle => 'Статистика прослушиваний';
  @override
  String get analyticsSubtitle => 'Ваши привычки, любимые треки и ритм.';
  @override
  String get range7d => '7 дней';
  @override
  String get range30d => '30 дней';
  @override
  String get rangeAll => 'Всё время';
  @override
  String get kpiTotalTime => 'Всего времени';
  @override
  String get kpiSessions => 'Сессии';
  @override
  String get kpiStreak => 'Серия';
  @override
  String get kpiCompletion => 'Дослушано';
  @override
  String streakValue(int days) =>
      '$days ${_ruPlural(days, 'день', 'дня', 'дней')}';
  @override
  String kpiUniqueTracks(int n) =>
      '$n ${_ruPlural(n, 'уникальный трек', 'уникальных трека', 'уникальных треков')}';
  @override
  String kpiUniqueArtists(int n) =>
      '$n ${_ruPlural(n, 'исполнитель', 'исполнителя', 'исполнителей')}';
  @override
  String get kpiConsecutiveDays => 'дней подряд';
  @override
  String kpiSkippedOffline(int skips, int offline) =>
      '$offline офлайн · $skips пропущено';
  @override
  String get dailyListeningChart => 'По дням';
  @override
  String get listeningByAccountTitle => 'Прослушивания по аккаунтам';
  @override
  String listeningByAccountSubtitle(int count) =>
      '$count ${_ruPlural(count, 'сохранённый аккаунт', 'сохранённых аккаунта', 'сохранённых аккаунтов')}';
  @override
  String get accountActiveBadge => 'Активный';
  @override
  String get unknownOrRemovedAccounts => 'Неизвестные или удалённые аккаунты';
  @override
  String get sortByTime => 'Время';
  @override
  String get sortByPlays => 'Просл.';
  @override
  String peakLabel(String formatted) => 'Пик $formatted';

  @override
  String formatAccountListeningDuration(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    if (hours > 0) return '$hours ч $minutes м';
    if (minutes > 0) return '$minutes м';
    if (totalSeconds > 0) return '$totalSeconds с';
    return '0 м';
  }

  @override
  String get minutesAxisLabel => 'минуты';
  @override
  String get dailyListeningEmpty => 'За этот период данных нет.';
  @override
  String get topTracks => 'Топ треков';
  @override
  String get topArtists => 'Топ исполнителей';
  @override
  String get recentSessions => 'Недавние сессии';
  @override
  String get recentSessionsPreviousPage => 'Предыдущая страница';
  @override
  String get recentSessionsNextPage => 'Следующая страница';
  @override
  String get clearAllDataTitle => 'Очистить все данные';
  @override
  String get clearAllDataSubtitle =>
      'Безвозвратно удаляет всю историю прослушиваний и статистику на этом устройстве.';
  @override
  String get clearAllDataButton => 'Очистить все данные';
  @override
  String get clearAllDataDialogTitle => 'Вы уверены?';
  @override
  String get clearAllDataDialogMessage =>
      'Вы действительно хотите удалить всю историю прослушиваний и статистику? Это действие нельзя отменить.';
  @override
  String get clearAllDataConfirm => 'Удалить всё';
  @override
  String get clearAllDataSuccessToast =>
      'История прослушиваний и статистика удалены.';
  @override
  String get noTracksPlayed => 'Треки ещё не воспроизводились.';
  @override
  String get noArtistsRecorded => 'Исполнители ещё не записаны.';
  @override
  String get noSessionsYet => 'За этот период сессий нет.';
  @override
  String playsCount(int count) =>
      '$count ${_ruPlural(count, 'прослушивание', 'прослушивания', 'прослушиваний')}';
  @override
  String minutesUnit(int mins) => '$mins мин';

  @override
  String formatDurationLocalized(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) return '$hours ч $minutes м';
    if (minutes > 0) return '$minutes м';
    return '$seconds с';
  }

  @override
  String formatDurationDetailed(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) return '$hours ч $minutes м';
    if (minutes > 0 && seconds > 0) return '$minutes м $seconds с';
    if (minutes > 0) return '$minutes м';
    return '$seconds с';
  }

  @override
  String outcomeLabel(String outcome) {
    return switch (outcome.trim().toLowerCase()) {
      'open' => 'Идёт',
      'completed' => 'Завершена',
      'skipped' => 'Пропущена',
      'replaced' => 'Заменена',
      'interrupted' => 'Прервана',
      'error' => 'Ошибка',
      _ => outcome.toUpperCase(),
    };
  }

  // Settings Screen
  @override
  String get settingsSubtitle =>
      'Аудио, язык и синхронизация между устройствами.';
  @override
  String get eqSectionTitle => '10-полосный эквалайзер';
  @override
  String get enabledLabel => 'Включён';
  @override
  String get eqPresetCustom => 'Свой';
  @override
  String get eqResetFlat => 'Сброс';

  @override
  String eqPresetLabel(String englishName) => switch (englishName) {
    'Flat' => 'Ровный',
    'Bass Boost' => 'Усиление баса',
    'Vocal' => 'Вокал',
    'Acoustic' => 'Акустика',
    'Electronic' => 'Электроника',
    'Late Night' => 'Ночной',
    _ => englishName,
  };

  @override
  String get generalSectionTitle => 'Основные';
  @override
  String get languageTitle => 'Язык';
  @override
  String get languageLabel => 'Язык интерфейса';
  @override
  String get loudnessTitle => 'Выравнивание громкости';
  @override
  String loudnessSubtitle(double trimDb) {
    final sign = trimDb >= 0 ? '+' : '';
    return 'Выравнивает громкость между треками ($sign${trimDb.toStringAsFixed(1)} дБ)';
  }

  @override
  String get ytAccountTitle => 'Аккаунт YouTube Music';
  @override
  String get youtubeListeningHistory => 'История прослушиваний YouTube Music';
  @override
  String get switchAccount => 'Сменить аккаунт';
  @override
  String get addAccount => 'Добавить аккаунт';
  @override
  String get activeAccount => 'Активный';
  @override
  String get removeAccount => 'Выйти из аккаунта';
  @override
  String get switchingAccount => 'Переключение аккаунта…';
  @override
  String get accountChangeFailed => 'Не удалось обновить аккаунт.';
  @override
  String savedAccountName(int number) => 'Аккаунт YouTube Music $number';

  @override
  String get importCookies => 'Импорт cookie';
  @override
  String get signOut => 'Выйти';
  @override
  String get cookieDialogTitle => 'Импорт cookie YouTube Music';
  @override
  String get cookieDialogHint =>
      'Вставьте заголовок Cookie с music.youtube.com (должен содержать SAPISID или __Secure-3PAPISID). Хранится только в защищённом хранилище ОС.';
  @override
  String get saveCookies => 'Сохранить cookie';
  @override
  String get cookiesSaved => 'Cookie надёжно сохранены.';
  @override
  String get cookiesFailed => 'Ошибка импорта cookie.';
  @override
  String recreateEngineLabel(int instanceId) =>
      'Перезапустить движок (mpv #$instanceId)';
  @override
  String get copyDiagnosticsLabel => 'Копировать диагностику';
  @override
  String get diagnosticsCopiedToast =>
      'Логи диагностики скопированы (без cookie, токенов и данных аккаунта).';

  @override
  String get audioOutputTitle => 'Устройство вывода звука';
  @override
  String get audioOutputEmpty => 'Ожидание аудиоустройств...';
  @override
  String get audioDeviceSystemDefault => 'По умолчанию в системе';

  @override
  String get syncSectionTitle => 'Синхронизация PocketBase';
  @override
  String get syncSectionSubtitle =>
      'История и настройки синхронизируются между устройствами.';
  @override
  String get syncConnected => 'Подключено';
  @override
  String get syncLocalOnly => 'Локально';
  @override
  String get serverUrlLabel => 'URL сервера';
  @override
  String get saveUrl => 'Сохранить';
  @override
  String get saveUrlOk => 'URL сервера сохранён.';
  @override
  String get testConnection => 'Проверить';
  @override
  String get testConnectionOk => 'Подключение успешно.';
  @override
  String get emailLabel => 'Эл. почта';
  @override
  String get passwordLabel => 'Пароль';
  @override
  String get signIn => 'Войти';
  @override
  String get signInOk => 'Вход выполнен.';
  @override
  String get autoSyncTitle => 'Автосинхронизация';
  @override
  String get syncNow => 'Синхронизировать';
  @override
  String get syncNowOk => 'Синхронизация завершена.';
  @override
  String get syncing => 'Синхронизация…';
  @override
  String get thisDeviceLabel => 'Это устройство';
  @override
  String pendingEventsLabel(int count) => 'Ожидает отправки: $count';
  @override
  String get watchtimeGateTitle => 'Отчёты времени (Dev)';
  @override
  String get debugModeHint =>
      'Запустите с --dart-define=UI=debug для панели диагностики.';

  @override
  String linkResolving(String kind) => 'Обработка ссылки ($kind)...';
  @override
  String linkPlaying(String id) => 'Воспроизведение: $id';
  @override
  String get unknownArtist => 'Неизвестный исполнитель';

  @override
  Map<String, String> get _exactShelfTitles => const {
    'quick picks': 'Быстрый выбор',
    'speed dial': 'Быстрый доступ',
    'listen again': 'Послушать снова',
    'song mixes': 'Миксы треков',
    'mixed for you': 'Миксы для вас',
    'daily mixes': 'Миксы дня',
    'mood mixes': 'Миксы по настроению',
    'energy mixes': 'Энергичные миксы',
    'chill mixes': 'Спокойные миксы',
    'relax mixes': 'Миксы для отдыха',
    'workout mixes': 'Миксы для тренировок',
    'focus mixes': 'Миксы для фокуса',
    'commute mixes': 'Миксы в дорогу',
    'party mixes': 'Миксы для вечеринки',
    'sleep mixes': 'Миксы для сна',
    'romance mixes': 'Романтические миксы',
    'start radio from a song': 'Запустить радио по треку',
    'forgotten favorites': 'Забытые любимые',
    'long listens': 'Длинные записи',
    'from your library': 'Из вашей библиотеки',
    'from the community': 'От сообщества',
    'trending': 'В тренде',
    'trending songs': 'Популярные треки',
    'trending songs for you': 'Трендовые треки для вас',
    'trending music videos': 'Популярные клипы',
    'trending shorts': 'Популярные Shorts',
    'recommended music videos': 'Рекомендуемые клипы',
    'recommended albums': 'Рекомендуемые альбомы',
    'recommended radios': 'Рекомендуемое радио',
    'recommended artists': 'Рекомендуемые исполнители',
    'recommended playlists': 'Рекомендуемые плейлисты',
    'recommended for you': 'Рекомендовано для вас',
    'music videos for you': 'Клипы для вас',
    'albums for you': 'Альбомы для вас',
    'playlists for you': 'Плейлисты для вас',
    'episodes for you': 'Выпуски для вас',
    'shows for you': 'Шоу для вас',
    'podcasts for you': 'Подкасты для вас',
    'picked for you': 'Подобрано для вас',
    'your favorites': 'Ваши любимые',
    'all-time favorites': 'Любимые за всё время',
    'new releases': 'Новые релизы',
    'new albums & singles': 'Новые альбомы и синглы',
    'new albums and singles': 'Новые альбомы и синглы',
    'new music videos': 'Новые клипы',
    'fresh finds': 'Свежие находки',
    'new & notable': 'Новое и интересное',
    'charts': 'Чарты',
    'top charts': 'Главные чарты',
    'top songs': 'Популярные треки',
    'top music videos': 'Популярные клипы',
    'top episodes': 'Популярные выпуски',
    'top artists': 'Популярные исполнители',
    'global top songs': 'Мировой топ треков',
    'daily top music videos': 'Топ клипов дня',
    'weekly top songs': 'Топ треков недели',
    "today's biggest hits": 'Главные хиты дня',
    'moods & genres': 'Настроения и жанры',
    'moods and genres': 'Настроения и жанры',
    'covers and remixes': 'Каверы и ремиксы',
    'covers & remixes': 'Каверы и ремиксы',
    'live performances': 'Живые выступления',
    'live concerts': 'Живые концерты',
    'official videos': 'Официальные клипы',
    'fans might also like': 'Поклонникам также нравится',
    'similar artists': 'Похожие исполнители',
    'related artists': 'Связанные исполнители',
    'you might also like': 'Вам может понравиться',
    'artists to watch': 'Исполнители на заметку',
    'more from this artist': 'Ещё от этого исполнителя',
    'featured on': 'Встречается в',
    'community playlists': 'Плейлисты сообщества',
    'featured playlists': 'Подборки плейлистов',
    'songs': 'Треки',
    'videos': 'Видео',
    'albums': 'Альбомы',
    'albums & singles': 'Альбомы и синглы',
    'singles': 'Синглы',
    'singles & eps': 'Синглы и EP',
    'artists': 'Исполнители',
    'playlists': 'Плейлисты',
    'episodes': 'Выпуски',
    'podcasts': 'Подкасты',
    'profiles': 'Профили',
    'other versions': 'Другие версии',
    'other performances': 'Другие выступления',
    'throwbacks': 'Ностальгия',
    'classics': 'Классика',
    'energize': 'Бодрость',
    'feel good': 'Хорошее настроение',
    'workout': 'Тренировка',
    'focus': 'Фокус',
    'relax': 'Отдых',
    'chill': 'Спокойствие',
    'commute': 'В дороге',
    'party': 'Вечеринка',
    'romance': 'Романтика',
    'sleep': 'Сон',
    'sad': 'Грустное',
    'keep listening': 'Продолжить прослушивание',
    'your mixes': 'Ваши миксы',
    'mixes for you': 'Миксы для вас',
    'replay': 'Повтор',
    'on repeat': 'На повторе',
    'your top songs': 'Ваши любимые треки',
    'your favorite artists': 'Любимые исполнители',
    'favorites': 'Избранное',
    'recently played': 'Недавно прослушанные',
    'recently added': 'Недавно добавленные',
    'discover': 'Открытия',
    'music videos': 'Музыкальные клипы',
    'songs for you': 'Треки для вас',
    'artists for you': 'Исполнители для вас',
    'videos for you': 'Видео для вас',
    'radios for you': 'Радио для вас',
    'quick picks for you': 'Быстрый выбор для вас',
    'new releases for you': 'Новинки для вас',
    'popular songs': 'Популярные треки',
    'popular albums': 'Популярные альбомы',
    'popular releases': 'Популярные релизы',
    'popular playlists': 'Популярные плейлисты',
    'popular artists': 'Популярные исполнители',
    'popular music videos': 'Популярные клипы',
    'latest releases': 'Последние релизы',
    'new singles': 'Новые синглы',
    'new albums': 'Новые альбомы',
    'new playlists': 'Новые плейлисты',
    'top albums': 'Топ альбомов',
    'top playlists': 'Топ плейлистов',
    'top tracks': 'Топ треков',
    'top videos': 'Топ видео',
    'viral songs': 'Вирусные треки',
    'viral hits': 'Вирусные хиты',
    'rising artists': 'Восходящие звёзды',
    'discography': 'Дискография',
    'compilations': 'Сборники',
    'appears on': 'Участвует в',
    'based on your listening': 'На основе ваших прослушиваний',
    'music to get you started': 'Музыка для начала',
    'listen to this': 'Послушайте это',
    'hits': 'Хиты',
    'chill out': 'Расслабление',
    'feel-good music': 'Музыка для настроения',
    'late night vibes': 'Ночная атмосфера',
    'soothing tunes': 'Спокойные мелодии',
  };

  @override
  Map<String, String> get _exactMixItemTitles => const {
    'my supermix': 'Мой супермикс',
    'discover mix': 'Микс открытий',
    'new release mix': 'Микс новинок',
    'replay mix': 'Микс повторов',
    'archive mix': 'Архивный микс',
    'liked music': 'Понравившиеся',
    'episodes for later': 'Выпуски на потом',
  };

  @override
  String get itemSingle => 'Сингл';
  @override
  String get itemPodcast => 'Подкаст';
  @override
  String get itemEpisode => 'Выпуск';

  @override
  String _formatSimilarTo(String target) => 'Похоже на $target';
  @override
  String _formatBecauseListened(String target) =>
      'Потому что вы слушали $target';
  @override
  String _formatMoreFrom(String target) => 'Ещё от $target';
  @override
  String _formatMoreLike(String target) => 'Больше похожего на $target';
  @override
  String _formatStartRadioFrom(String target) => 'Радио по треку $target';
  @override
  String _formatTrendingIn(String place) => 'В тренде: $place';
  @override
  String _formatTopSongsIn(String place) => 'Популярные треки: $place';
  @override
  String _formatGenreMixes(String genre) => 'Миксы: $genre';
  @override
  String _formatInspiredBy(String target) => 'Вдохновлено: $target';
  @override
  String _formatPlaylistsFeaturing(String target) => 'Плейлисты с $target';
  @override
  String _formatMyMix(String number) => 'Мой микс $number';
  @override
  String _formatSubtitleSongs(String count, int? numericCount) =>
      numericCount != null
      ? '$count ${_ruPlural(numericCount, 'трек', 'трека', 'треков')}'
      : '$count треков';
  @override
  String _formatSubtitleVideos(String count, int? numericCount) =>
      '$count видео';
  @override
  String _formatSubtitleEpisodes(String count, int? numericCount) =>
      numericCount != null
      ? '$count ${_ruPlural(numericCount, 'выпуск', 'выпуска', 'выпусков')}'
      : '$count выпусков';
  @override
  String _formatSubtitlePlays(String count) => '$count прослушиваний';
  @override
  String _formatSubtitleViews(String count) => '$count просмотров';
  @override
  String _formatSubtitleSubscribers(String count) => '$count подписчиков';
  @override
  String _formatSubtitleMonthlyAudience(String count) =>
      '$count слушателей в месяц';

  @override
  String localizeMoodChip(String rawLabel) {
    final trimmed = rawLabel.trim();
    return switch (trimmed.toLowerCase()) {
      'all' => 'Все',
      'deep cuts' => 'Редкое',
      'popular' => 'Популярное',
      'familiar' => 'Знакомое',
      'familiar songs' => 'Знакомые треки',
      'discover' => 'Открытия',
      'romance' => 'Романтика',
      'energize' => 'Бодрость',
      'workout' => 'Тренировка',
      'relax' => 'Отдых',
      'focus' => 'Фокус',
      'party' => 'Вечеринка',
      'commute' => 'В дороге',
      'sad' => 'Грустное',
      'feel good' => 'Хорошее настроение',
      'sleep' => 'Сон',
      _ => trimmed,
    };
  }

  // Player Page & Autoplay
  @override
  String get playerTabUpNext => 'ДАЛЕЕ';
  @override
  String get playerTabLyrics => 'ТЕКСТ';
  @override
  String get playerTabRelated => 'ПОХОЖИЕ';
  @override
  String get playingFromLabel => 'Источник:';
  @override
  String get queueTrackAdded => 'Добавлен';
  @override
  String get saveQueueButton => 'Сохранить';
  @override
  String get autoplayTitle => 'Автовоспроизведение';
  @override
  String get autoplaySubtitle => 'Добавлять похожие треки в конец очереди.';
  @override
  String get autoplayOnBanner => 'Автовоспроизведение включено';
  @override
  String get autoplayOffHint =>
      'Автовоспроизведение выключено — прозвучат только треки в очереди.';
  @override
  String get toastAddedQueueAutoplayOff =>
      'Добавлено в очередь • Автовоспроизведение выкл.';
  @override
  String get relatedLoading => 'Загрузка похожих...';
  @override
  String get relatedEmpty => 'Для этого трека не найдено похожего контента.';
  @override
  String get chipAllFallback => 'Все';
  @override
  String get playlistLabel => 'Плейлист';
  @override
  String get albumLabel => 'Альбом';
  @override
  String get artistLabel => 'Исполнитель';

  // Profile Settings
  @override
  String get profileSectionTitle => 'Профиль';
  @override
  String profileSectionSubtitle(String service) =>
      'Используйте имя и фото $service или задайте свой профиль.';
  @override
  String get profileSourceCustom => 'Свой профиль';
  @override
  String profileSource(String service) => 'Аккаунт $service';
  @override
  String get profileDisplayNameLabel => 'Отображаемое имя';
  @override
  String profileDisplayNameHint(String service) =>
      'Оставьте пустым для имени $service';
  @override
  String get profileAvatarUrlLabel => 'Путь к фото или URL';
  @override
  String get profileAvatarUrlHint =>
      'Выберите локальное изображение или вставьте ссылку https://...';
  @override
  String get profileChoosePhoto => 'Выбрать фото';
  @override
  String get profileSave => 'Сохранить профиль';
  @override
  String profileReset(String service) => 'Сбросить на профиль $service';
  @override
  String get profileSavedToast => 'Настройки профиля сохранены.';
  @override
  String profileResetToast(String service) =>
      'Теперь используется ваш профиль $service.';
  @override
  String get profilePhotoUpdatedToast => 'Фото профиля обновлено.';
  @override
  String get profilePickerUnavailable =>
      'Системный выбор файлов недоступен; вставьте URL изображения.';

  // Watch-History Reporting
  @override
  String get reportYtHistoryTitle => 'Отправлять в историю YouTube';
  @override
  String get reportYtHistorySubtitle =>
      'Сохраняет прослушанные треки в историю YouTube Music для точных рекомендаций.';

  // Media mode & layout
  @override
  String get toastDislikedUpdated => 'Не нравится · Рекомендации обновлены';
  @override
  String get mediaModeSong => 'Трек';
  @override
  String get mediaModeVideo => 'Видео';
  @override
  String get mediaVideoUnavailable => 'Видеопоток для этого трека недоступен';
  @override
  String get videoLoadFailed => 'Видео недоступно';
  @override
  String get heatwaveTitle => 'Живые GPU-эффекты фона';
  @override
  String get playerBarLayoutTitle => 'Вид панели плеера';
  @override
  String get playerBarLayoutSubtitle =>
      'Выберите расположение кнопок управления и названия трека.';
  @override
  String get sidebarPlaylistLayoutTitle => 'Вид плейлистов слева';
  @override
  String get sidebarPlaylistLayoutSubtitle =>
      'Показывать квадратные обложки или компактный текст в боковой панели.';
  @override
  String get layoutYouTubeMusic => 'Стиль YouTube Music';
  @override
  String get layoutCenteredPlayer => 'По центру';
  @override
  String get layoutArtworkSidebar => 'С обложками';
  @override
  String get heatwaveSubtitle =>
      'Включает плавные волны на Главной и в полноэкранном плеере.';

  // Search
  @override
  String get searchFilterAll => 'Все';
  @override
  String get searchFilterSongs => 'Треки';
  @override
  String get searchFilterVideos => 'Видео';
  @override
  String get searchFilterAlbums => 'Альбомы';
  @override
  String get searchFilterArtists => 'Исполнители';
  @override
  String get searchFilterPlaylists => 'Плейлисты';
  @override
  String get searchTopResult => 'Лучший результат';
  @override
  String get searchShowingResultsFor => 'Показаны результаты по запросу:';
  @override
  String get searchInsteadFor => 'Искать вместо этого:';
  @override
  String get searchDidYouMean => 'Возможно, вы имели в виду:';
  @override
  String get searchRecentTitle => 'Недавние запросы';
  @override
  String searchResultsTitle(String query) => 'Результаты по «$query»';
  @override
  String searchEmptyMessage(String query) =>
      'В YouTube Music ничего не найдено по запросу «$query».';
  @override
  String get searchStartHint =>
      'Введите трек, исполнителя, альбом или видео выше и нажмите Enter.';
  @override
  String get actionUndo => 'Отменить';
  @override
  String get playAction => 'Слушать';
  @override
  String get actionSwipeRemove => 'Удалить';
  @override
  String toastQueueRemoved(String title) => '«$title» удалён из очереди';
  @override
  String get toastSyncCompleted => 'Синхронизация завершена';

  // Appearance & Performance
  @override
  String get appearancePerformanceTitle => 'Оформление и производительность';
  @override
  String get performanceModeTitle => 'Режим производительности';
  @override
  String get performanceModeSubtitle =>
      'Отключает живые шейдеры и анимации для минимальной нагрузки на GPU в играх.';
  @override
  String get pauseUnfocusedAnimationsTitle => 'Пауза анимаций в фоне';
  @override
  String get pauseUnfocusedAnimationsSubtitle =>
      'Снижает нагрузку на GPU, когда окно неактивно. Отключите для второго монитора.';
  @override
  String get startupAnimationTitle => 'Анимация запуска';
  @override
  String get startupAnimationSubtitle =>
      'Показывать вступительную анимацию при запуске Sona.';

  // Artist Page
  @override
  String get showAllAction => 'Показать все';
  @override
  String get loadMoreResults => 'Загрузить ещё';
  @override
  String get artistTopSongs => 'Популярные треки';
  @override
  String get artistShuffle => 'Перемешать';
  @override
  String get artistRadio => 'Радио';
  @override
  String get artistAbout => 'Об исполнителе';

  // Updates
  @override
  String get updatesTitle => 'О программе и обновления';
  @override
  String updateCurrentVersion(String version) => 'Текущая версия: v$version';
  @override
  String get openSourceLicenses => 'Лицензии открытого ПО';
  @override
  String get licenseLegalese =>
      'Copyright (C) 2026 Участники Sona · Только GNU GPL v3.0 · Без гарантий.';
  @override
  String get updateCheck => 'Проверить обновления';
  @override
  String get updateChecking => 'Проверка обновлений…';
  @override
  String get updateUpToDate => 'Установлена последняя версия Sona';
  @override
  String updateAvailable(String version) => 'Доступна новая версия: v$version';
  @override
  String updateAvailablePatch(String version, String sizeLabel) =>
      'Доступна новая версия: v$version · быстрый патч ~$sizeLabel';
  @override
  String get updateAction => 'Обновить';
  @override
  String get updateNow => 'Обновить сейчас';
  @override
  String get updateWhatsNew => 'Что нового';
  @override
  String get updateSkipVersion => 'Пропустить версию';
  @override
  String get updateDismiss => 'Скрыть уведомление';
  @override
  String updateDownloading(int percent) => 'Скачивание… $percent%';
  @override
  String updateDownloadingPatch(int percent, String sizeLabel) =>
      'Скачивание быстрого патча… $percent% (~$sizeLabel)';
  @override
  String get updateInstalling => 'Запуск установки…';
  @override
  String get updateApplyingPatch => 'Применение быстрого обновления…';
  @override
  String get updatePatchFailedNotice =>
      'Быстрое обновление не удалось — Sona безопасно вернула прежнюю версию. Попробуйте полный установщик.';
  @override
  String get updateRetryFullInstaller => 'Полный установщик';
  @override
  String updateCompletedToast(String version) => 'Sona обновлена до v$version';
  @override
  String get updateRepositoryMissing => 'Репозиторий обновлений не настроен.';
  @override
  String get updateCheckFailed =>
      'Не удалось проверить обновления. Попробуйте позже.';
  @override
  String get updateDownloadFailed =>
      'Не удалось скачать обновление. Попробуйте снова.';
  @override
  String get updateInstallFailed =>
      'Не удалось запустить установщик. Попробуйте снова.';
  @override
  String get updateWindowsOnly =>
      'Обновления внутри приложения доступны в Windows.';
  @override
  String get artistLoadErrorTitle =>
      'Не удалось загрузить страницу исполнителя';
  @override
  String get removeFromHistoryTooltip => 'Удалить из истории поиска';
  @override
  String get clearSearchHistory => 'Очистить историю поиска';
  @override
  String get deletePlaylist => 'Удалить плейлист';
  @override
  String confirmPlaylistDeletion(String title, String provider) =>
      'Удалить «$title» из вашего аккаунта $provider?';
  @override
  String get playlistNeedsEdit =>
      'Плейлист создан. Откройте его, чтобы сохранить данные повторно.';
  @override
  String get playlistDeleted => 'Плейлист удалён.';
  @override
  String get editPlaylist => 'Изменить плейлист';
  @override
  String get chooseCover => 'Выбрать обложку';
  @override
  String get playlistCoverLocalHint =>
      'Видно только в этом профиле Sona на этом устройстве. Перетащите изображение или GIF.';
  @override
  String get dropCoverHint => 'Перетащите изображение или GIF сюда';
  @override
  String get playlistLinkLabel => 'Ссылка на плейлист';
  @override
  String get copyLinkAction => 'Копировать';
  @override
  String get copiedAction => 'Скопировано';
  @override
  String get playlistLinkCopied => 'Ссылка на плейлист скопирована.';
  @override
  String get unsupportedCoverFormat =>
      'Неподдерживаемый файл. Перетащите PNG, JPG, WebP или GIF.';
  @override
  String get coverSaveFailed => 'Не удалось сохранить обложку.';
  @override
  String get hourlyListening => 'По часам';
  @override
  String get allListeningAccounts => 'Все аккаунты';
  @override
  String get listeningAccountFilter => 'Фильтр статистики по аккаунту';
  @override
  String get searchHistoryNoMatch => 'В истории нет совпадений';
  @override
  String get playlistDropNetwork =>
      'Проверьте подключение и повторите добавление трека.';
  @override
  String get playlistDropAuth =>
      'Проверьте аккаунт и права на изменение плейлиста.';
  @override
  String get playlistDropFailure =>
      'Не удалось добавить трек. Выберите редактируемый плейлист или проверьте аккаунт.';
  @override
  String get playlistReadOnly => 'Плейлист только для чтения';
  @override
  String hotkeyAlternative(String keys) => 'Попробуйте $keys';
  @override
  String get searchHistoryEmpty => 'История поиска пуста';
  @override
  String get actionPinToSidebar => 'Закрепить слева';
  @override
  String get actionUnpinFromSidebar => 'Открепить слева';
  @override
  String toastPinnedToSidebar(String title) =>
      '«$title» закреплён на боковой панели';
  @override
  String toastUnpinnedFromSidebar(String title) =>
      '«$title» откреплён с боковой панели';
  @override
  String get undoAction => 'Отменить';
  @override
  String get tooltipPlayPlaylist => 'Включить плейлист';

  @override
  String get removePlaylistItem => 'Удалить из плейлиста';
  @override
  String get follow => 'Подписаться';
  @override
  String get unfollow => 'Отписаться';
  @override
  String get albumUnavailable => 'Информация об альбоме недоступна.';
  @override
  String get openAlbum => 'Открыть альбом';

  // Theme Color
  @override
  String get themeColorTitle => 'Цвет темы';
  @override
  String get themeColorSubtitle =>
      'Подстраивать акценты под обложку альбома или выбрать постоянный цвет.';
  @override
  String get themeModeDynamic => 'Динамический (обложка)';
  @override
  String get themeModeStatic => 'Свой цвет';

  // Feedback
  @override
  String get feedbackTitle => 'Обратная связь';
  @override
  String get feedbackSubtitle =>
      'Сообщайте об ошибках, делитесь идеями и предложениями по улучшению Sona.';
  @override
  String get feedbackButton => 'Отзыв';
  @override
  String get feedbackDialogTitle => 'Отправить отзыв';
  @override
  String get feedbackCategoryLabel => 'Категория';
  @override
  String get feedbackTypeBug => 'Ошибка';
  @override
  String get feedbackTypeFeature => 'Новая функция';
  @override
  String get feedbackTypeSuggestion => 'Предложение';
  @override
  String get feedbackTypeOther => 'Другое';
  @override
  String get feedbackMessageLabel => 'Сообщение';
  @override
  String get feedbackMessageHint =>
      'Опишите, что произошло или что вы хотели бы видеть...';
  @override
  String feedbackMessageMinHint(int min) => 'Минимум $min символов';
  @override
  String get feedbackContactLabel =>
      'Контакт (необязательно — Discord, GitHub или email)';
  @override
  String get feedbackContactHint => '@ник или name@example.com';
  @override
  String get feedbackPrivacyNotice =>
      'Отправляются только ваше сообщение, версия приложения и версия ОС. Данные аккаунта, токены и история не передаются.';
  @override
  String get feedbackPreferGitHub => 'Предпочитаете GitHub Issues?';
  @override
  String get feedbackSubmit => 'Отправить';
  @override
  String get feedbackSending => 'Отправка...';
  @override
  String get feedbackSentToast => 'Отзыв отправлен. Спасибо!';
  @override
  String get feedbackGitHubLinkCopiedToast =>
      'Ссылка на GitHub Issues скопирована.';
  @override
  String feedbackCooldownRemaining(int minutes) =>
      'Повторная отправка будет доступна через $minutes ${_ruPlural(minutes, 'минуту', 'минуты', 'минут')}.';

  // Sign-In Screen
  @override
  String get signInTitle => 'Вход';
  @override
  String get continueWithGoogle => 'Продолжить с Google';

  // Smooth Pause/Resume Fade
  @override
  String get smoothPauseFadeTitle => 'Плавное затухание при паузе';
  @override
  String get smoothPauseFadeSubtitle =>
      'Плавно изменяет громкость за 150 мс при паузе и возобновлении.';

  // Discord Rich Presence
  @override
  String get discordRpcTitle => 'Discord Rich Presence';
  @override
  String get discordRpcSubtitle =>
      'Показывать текущий трек в профиле Discord через локальный IPC.';
  @override
  String get discordRpcEnableTitle => 'Включить Discord Rich Presence';
  @override
  String get discordRpcEnableSubtitle =>
      'Отображает название, исполнителя, обложку и прошедшее время, пока открыт Discord.';
  @override
  String get discordRpcShowPausedTitle => 'Показывать на паузе';
  @override
  String get discordRpcShowPausedSubtitle =>
      'Оставлять текущий трек со значком паузы вместо очистки статуса.';
  @override
  String get discordRpcListenButtonTitle => 'Кнопка «Слушать в YouTube Music»';
  @override
  String get discordRpcListenButtonSubtitle =>
      'Добавляет прямую ссылку на текущий трек в YouTube Music.';
  @override
  String get discordRpcAppIdLabel => 'Discord Application ID (необязательно)';
  @override
  String get discordRpcAppIdHint => 'напр. 1234567890123456789';
  @override
  String get discordRpcAppIdSave => 'Сохранить ID';
  @override
  String get discordRpcAppIdSaved => 'Discord Application ID сохранён.';
  @override
  String get discordRpcStatusConnected => 'Подключено к Discord';
  @override
  String get discordRpcStatusWaiting => 'Ожидание Discord';
  @override
  String get discordRpcVisibilityHint =>
      'Убедитесь, что в Discord не включён статус «Невидимый» и разрешён показ активности.';
  @override
  String get discordRpcUnconfiguredNote =>
      'В эту сборку не встроен Discord Application ID. Введите собственный ID из Discord Developer Portal.';

  // ListenBrainz Scrobbling
  @override
  String get scrobblingTitle => 'Интеграции и скробблинг';
  @override
  String get scrobblingSubtitle =>
      'Отправка прослушиваний в ListenBrainz для каждого профиля с офлайн-очередью.';
  @override
  String get listenBrainzEnableTitle => 'Включить скробблинг ListenBrainz';
  @override
  String get listenBrainzEnableSubtitle =>
      'Отправляет текущие и завершённые прослушивания в ListenBrainz или совместимый сервер.';
  @override
  String get listenBrainzTokenLabel => 'Пользовательский токен ListenBrainz';
  @override
  String get listenBrainzTokenHint => 'Вставьте токен ListenBrainz';
  @override
  String get listenBrainzBaseUrlLabel => 'URL API-сервера (необязательно)';
  @override
  String get listenBrainzConnect => 'Проверить и подключить';
  @override
  String get listenBrainzDisconnect => 'Отключить';
  @override
  String listenBrainzConnectedToast(String user) =>
      'ListenBrainz подключён как $user.';
  @override
  String get listenBrainzDisconnectedToast => 'ListenBrainz отключён.';
  @override
  String scrobbleConnectedAs(String user) => 'Подключён: $user';
  @override
  String get scrobbleNotConnected => 'Не подключён';
  @override
  String scrobblePendingQueue(int count) =>
      'В офлайн-очереди: $count ${_ruPlural(count, 'скроббл', 'скроббла', 'скробблов')}';
  @override
  String get scrobbleFlushNow => 'Отправить сейчас';
  @override
  String scrobbleFlushedToast(int count) => 'Отправлено из очереди: $count.';

  // Global Hotkeys
  @override
  String get globalHotkeysTitle => 'Глобальные клавиши';
  @override
  String get globalHotkeysSubtitle =>
      'Управляйте Sona в фоне или в полноэкранных играх с помощью системных сочетаний Windows.';
  @override
  String get globalHotkeysEnableTitle => 'Включить глобальные клавиши';
  @override
  String get globalHotkeysEnableSubtitle =>
      'Регистрирует указанные сочетания клавиш на уровне всей системы Windows.';
  @override
  String get globalHotkeysReset => 'Сбросить';
  @override
  String get globalHotkeysResetToast =>
      'Глобальные клавиши сброшены к значениям по умолчанию.';
  @override
  String get globalHotkeysNotSet => 'Не задано';
  @override
  String get globalHotkeysPressPrompt => 'Нажмите клавиши (Esc — отмена)';
  @override
  String get globalHotkeysClearTooltip => 'Очистить сочетание';
  @override
  String get globalHotkeysNeedsModifier =>
      'Добавьте Ctrl, Alt, Shift или Win (либо функциональную/медиа-клавишу).';
  @override
  String get globalHotkeysUnsupportedKey =>
      'Эту клавишу нельзя использовать как глобальное сочетание Windows.';
  @override
  String globalHotkeysDuplicateConflict(String others) =>
      'Повторяющееся сочетание: уже назначено на «$others».';
  @override
  String get globalHotkeysOsConflict =>
      'Не удалось зарегистрировать: сочетание уже занято Windows или другим приложением.';
  @override
  String globalHotkeysActionLabel(String storageKey) => switch (storageKey) {
    'playPause' => 'Воспроизведение / Пауза',
    'nextTrack' => 'Следующий трек',
    'previousTrack' => 'Предыдущий трек',
    'volumeUp' => 'Громче',
    'volumeDown' => 'Тише',
    'muteToggle' => 'Вкл. / выкл. звук',
    'likeToggle' => 'Лайк / убрать лайк',
    'toggleWindow' => 'Показать / скрыть окно Sona',
    _ => storageKey,
  };

  @override
  String linkResolvingProvider(String provider) =>
      'Поиск в YouTube Music ($provider)...';
  @override
  String linkOpened(String label) => 'Открыто: $label';
  @override
  String get importPlaylistCardTitle => 'Импорт плейлиста';
  @override
  String get importPlaylistCardSubtitle => 'Spotify · Apple Music';
  @override
  String get importPlaylistDialogTitle => 'Импорт плейлиста';
  @override
  String get importPlaylistDialogSubtitle =>
      'Вставьте публичную ссылку Spotify или Apple Music. Плейлист создастся в вашем аккаунте YouTube Music, а обложка сохранится только в Sona.';
  @override
  String get importPlaylistUrlLabel =>
      'Ссылка на плейлист Spotify / Apple Music';
  @override
  String get importPlaylistUrlHint =>
      'https://open.spotify.com/playlist/... или https://music.apple.com/...';
  @override
  String get importPlaylistPasteAction => 'Вставить';
  @override
  String get importPlaylistFetchAction => 'Продолжить';
  @override
  String get importPlaylistFetching => 'Загрузка плейлиста...';
  @override
  String get importPlaylistOriginalCoverHint =>
      'Исходная обложка сохранится только в Sona (перетащите или выберите файл для замены)';
  @override
  String get importPlaylistCustomCoverHint =>
      'Выбрана своя обложка (видна только в Sona)';
  @override
  String get importPlaylistDefaultCoverHint =>
      'Будет использована обложка YouTube Music по умолчанию';
  @override
  String get importPlaylistUseOriginalCover => 'Исходная';
  @override
  String get importPlaylistTracksPreviewTitle => 'Треки';
  @override
  String importPlaylistTruncatedNotice(int loaded, int total) =>
      'Публичный предпросмотр Spotify содержит первые $loaded из $total треков.';
  @override
  String get importPlaylistStartAction => 'Импортировать';
  @override
  String get importPlaylistBackAction => 'Другая ссылка';
  @override
  String importPlaylistMatchingStatus(int processed, int total, int matched) =>
      'Подбор треков ($processed / $total) · найдено: $matched';
  @override
  String get importPlaylistCreatingStatus =>
      'Создание плейлиста и добавление треков...';
  @override
  String importPlaylistDoneTitle(int matched, int total) =>
      'Импортировано $matched из $total треков';
  @override
  String get importPlaylistDoneCoverFallback =>
      'Не удалось загрузить исходную обложку; использована стандартная.';
  @override
  String importPlaylistUnmatchedTitle(int count) =>
      'Не найдено: $count ${_ruPlural(count, 'трек', 'трека', 'треков')}';
  @override
  String get importPlaylistOpenAction => 'Открыть плейлист';
  @override
  String get importPlaylistCloseAction => 'Закрыть';
  @override
  String get importPlaylistCancelled => 'Импорт отменён.';
  @override
  String get importPlaylistSignInRequired =>
      'Сначала войдите в YouTube Music, чтобы импортировать плейлисты.';
  @override
  String get linkPreviewNotFound => 'Эта ссылка не найдена';
  @override
  String get linkPreviewLoading => 'Загрузка предпросмотра...';

  // Home layout editor & sidebar hover drawer
  @override
  String get editHome => 'Изменить главную';
  @override
  String get editHomeSubtitle =>
      'Показывайте, скрывайте или перетаскивайте разделы на главной.';
  @override
  String get homeShelfQuickAccess => 'Быстрый доступ';
  @override
  String get done => 'Готово';
  @override
  String get resetDefaultOrder => 'Сбросить';
  @override
  String get homeEditorEmpty => 'Загрузка разделов главной…';
  @override
  String get homeMoodFiltersTitle => 'Фильтры настроения';
  @override
  String get homeMoodFiltersSubtitle =>
      'Строка фильтров над лентой для выбора одного настроения или жанра.';
  @override
  String get homeEditorShelvesSectionTitle => 'Разделы главной';
  @override
  String get homeShelfQuickAccessSubtitle =>
      'Быстрые подборки и закреплённые треки';
  @override
  String get homeShelfHighlightsTitle => 'Главное';
  @override
  String get homeShelfHighlightsSubtitle => 'Подборка из каждого раздела ниже';
  @override
  String get homeShelfRecentCollectionsTitle => 'Послушать снова';
  @override
  String get homeShelfRecentCollectionsSubtitle =>
      'Недавно прослушанные альбомы и плейлисты';
  @override
  String get homeShelfWeeklyArtistsTitle => 'Ваши исполнители недели';
  @override
  String get homeShelfWeeklyArtistsSubtitle =>
      'Самые прослушиваемые исполнители';
  @override
  String get homeShelfHeavyRotationTitle => 'На повторе';
  @override
  String get homeShelfHeavyRotationSubtitle =>
      'Альбомы, к которым вы часто возвращаетесь';
  @override
  String get homeShelfNewFromArtistsTitle => 'Новое от ваших исполнителей';
  @override
  String get homeShelfNewFromArtistsSubtitle =>
      'Новинки от исполнителей, которых вы слушаете';
  @override
  String get homeShelfTimeOfDayTitle => 'В это время суток';
  @override
  String get homeShelfTimeOfDaySubtitle => 'Что вы слушаете в это время дня';
  @override
  String get homeShelfShortcutsTitle => 'Ярлыки';
  @override
  String get homeShelfShortcutsSubtitle => 'Закреплённое — в одном клике';
  @override
  String get homeShelfFillsAsYouListen => 'Заполняется по мере прослушивания';
  @override
  String get homeShelfFromYouTubeMusic => 'Из YouTube Music';
  @override
  String get homeShelfNotInTodayFeed =>
      'Из YouTube Music · Нет в сегодняшней ленте';

  // Multi-select & track menu selection
  @override
  String get actionSelect => 'Выбрать';
  @override
  String multiSelectCount(int count) => 'Выбрано: $count';
  @override
  String get actionRemoveFromList => 'Удалить из списка';
  @override
  String multiSelectRemoveConfirmTitle(int count) =>
      'Удалить $count ${_ruPlural(count, 'трек', 'трека', 'треков')} из списка?';
  @override
  String multiSelectRemoveConfirmBody(int count) =>
      'Выбранные треки ($count) будут удалены из этого плейлиста.';
  @override
  String toastAddedTracksToQueue(int count) =>
      'Добавлено в очередь: $count ${_ruPlural(count, 'трек', 'трека', 'треков')}';
  @override
  String toastAddedTracksToPlaylist(int count, String playlistName) =>
      'Добавлено ($count) в «$playlistName»';
  @override
  String toastRemovedTracksFromList(int count) =>
      'Удалено из списка: $count ${_ruPlural(count, 'трек', 'трека', 'треков')}';
  @override
  String toastRemovedTracksFromQueue(int count) =>
      'Удалено из очереди: $count ${_ruPlural(count, 'трек', 'трека', 'треков')}';

  // Sleep Timer
  @override
  String get sleepTimerTitle => 'Таймер сна';
  @override
  String get sleepTimerBadgeHourSuffix => 'ч';
  @override
  String sleepTimerTooltipRemaining(String clock) =>
      'Таймер сна · осталось $clock';
  @override
  String get sleepTimerTooltipEndOfTrack => 'Остановится после этого трека';
  @override
  String sleepTimerPresetMinutes(int minutes) => '$minutes мин';
  @override
  String get sleepTimerOneHour => '1 час';
  @override
  String get sleepTimerEndOfTrack => 'Конец трека';
  @override
  String get sleepTimerCustomDuration => 'Своё время';
  @override
  String get sleepTimerStart => 'Запустить';
  @override
  String get sleepTimerExtendFiveMin => '+5 мин';
  @override
  String get sleepTimerExtendTenMin => '+10 мин';
  @override
  String sleepTimerStopsAt(String time) => 'Музыка остановится в $time';
  @override
  String get sleepTimerCancel => 'Отменить таймер';
  @override
  String get sleepTimerRemainingLabel => 'Осталось';

  // ── Расширенная статистика (§1–§11) ───────────────────────────────────────
  @override
  String get statsUnitHour => 'ч';
  @override
  String get statsUnitMinute => 'мин';
  @override
  String get statsUnitSecond => 'с';
  @override
  String get rangeToday => 'Сегодня';
  @override
  String get range3m => '3 мес.';
  @override
  String get range12m => '12 мес.';
  @override
  String get rangeCustom => 'Период';
  @override
  String get customDateRangeTitle => 'Свой период';
  @override
  String get customDateStart => 'Дата начала';
  @override
  String get customDateEnd => 'Дата конца';
  @override
  String get customDateApply => 'Применить';
  @override
  String get customDateClear => 'Сбросить';
  @override
  String get customDateInvalid =>
      'Конечная дата не может быть раньше начальной.';

  @override
  String statsHeroRangeCaption(String rangeLabel) =>
      'Общее время прослушивания за $rangeLabel.';
  @override
  String get statsHeroRangeAllTime => 'Общее время прослушивания за всё время.';
  @override
  String get statsHeroRangeToday => 'Общее время прослушивания за сегодня.';
  @override
  String get statsHeroRange7d => 'Общее время за последние 7 дней.';
  @override
  String get statsHeroRange30d => 'Общее время за последние 30 дней.';
  @override
  String get statsHeroRange3m => 'Общее время за последние 3 месяца.';
  @override
  String get statsHeroRange12m => 'Общее время за последние 12 месяцев.';
  @override
  String statsSingleDayCaption(DateTime day) =>
      'Время прослушивания за ${formatDayMonth(day)}.';
  @override
  String get statsYesterdaySoFar => 'вчера к этому времени';
  @override
  String statsPreviousDays(int days) => 'за предыдущие $days дней';
  @override
  String statsHeroDeltaMore(String amount, String reference) =>
      'Вы слушали музыку на $amount больше, чем $reference.';
  @override
  String statsHeroDeltaLess(String amount, String reference) =>
      'Вы слушали музыку на $amount меньше, чем $reference.';
  @override
  String statsHeroDeltaSame(String reference) =>
      'Время прослушивания примерно такое же, как $reference.';
  @override
  String statsPercent(int pct) => '$pct%';
  @override
  String statsDateReference(String dates) => 'за $dates';
  @override
  String statsDeltaMoreCompact(int pct) => '↑ на $pct% больше';
  @override
  String statsDeltaLessCompact(int pct) => '↓ на $pct% меньше';
  @override
  String statsDeltaNewArtists(int count) => '↑ +$count исполн.';
  @override
  String statsDeltaFewerArtists(int count) => '↓ -$count исполн.';

  @override
  String get kpiTotalPlays => 'Прослушивания';
  @override
  String get kpiDailyAverage => 'Среднее в день';
  @override
  String get kpiListeningStreak => 'Серия дней';
  @override
  String get kpiCompletionRate => 'Дослушивание';
  @override
  String statsDailyAvgPlays(String playsPerDay) => '$playsPerDay / день';
  @override
  String statsActiveDaysSummary(int active, int total) =>
      '$active из $total активных дней';
  @override
  String statsPeakDayLabel(String dateLabel) => 'Пик: $dateLabel';
  @override
  String statsLongestStreakLabel(int days) => 'Рекорд: $days дн.';
  @override
  String statsPeriodBestStreak(int days) => 'За период: $days дн.';
  @override
  String statsStreakStarted(String dateLabel) => 'С $dateLabel';
  @override
  String get statsNewRecordBadge => 'Новый рекорд!';
  @override
  String statsSessionBreakdownTooltip(
    int completed,
    int skipped,
    int interrupted,
  ) => 'Завершено: $completed · Пропущено: $skipped · Прервано: $interrupted';
  @override
  String statsCompletionDetail(int skipped, int offline, int interrupted) =>
      '$skipped пропущ. · $offline офлайн · $interrupted прерв.';

  @override
  String get statsInsightsTitle => 'Находки прослушивания';
  @override
  String get statsInsightsSubtitle =>
      'Личные закономерности, рассчитанные локально';
  @override
  String insightTrackFixation(String artist, int pct, String track) =>
      '$pct% времени с $artist пришлось на трек «$track».';
  @override
  String insightFavoriteHour(String startHour, String endHour) =>
      'Чаще всего вы слушаете музыку с $startHour до $endHour.';
  @override
  String insightNewDiscoveries(int artists, int tracks) =>
      'Вы открыли $artists новых исполнителей и $tracks новых треков.';
  @override
  String insightConsecutiveRepeats(String track, int count) =>
      'Вы прослушали «$track» $count раз подряд.';
  @override
  String insightLongestDay(String dateLabel, String duration) =>
      '$dateLabel вы слушали музыку $duration — ваш самый насыщенный день.';
  @override
  String insightTopArtistShare(int pct, String artist) =>
      '$pct% всей музыки в этом периоде принадлежало $artist.';
  @override
  String insightRediscovered(int days, String track) =>
      'Вы снова вернулись к «$track» спустя $days дней.';
  @override
  String insightHabitMoreListening(int pct) =>
      'Вы слушали на $pct% больше музыки, чем раньше.';
  @override
  String insightHabitLessListening(int pct) =>
      'Вы слушали на $pct% меньше музыки, чем раньше.';
  @override
  String insightHabitNightShift(int pctDelta) =>
      'Ночные прослушивания выросли на +$pctDelta%.';
  @override
  String insightHabitMoreVariety(int extraArtists) =>
      'Вы послушали на $extraArtists исполнителей больше.';
  @override
  String get insightHabitOfflineSurge =>
      'Офлайн-прослушивание выросло почти вдвое.';

  @override
  String get statsActivityTitle => 'Активность прослушивания';
  @override
  String get statsMetricTime => 'Время';
  @override
  String get statsMetricPlays => 'Прослушивания';
  @override
  String get statsBusiestDay => 'Самый активный день';
  @override
  String get statsTotalActiveDays => 'Активных дней';
  @override
  String get statsDrillDownTitle => 'Подробности периода';
  @override
  String get statsTopArtistLabel => 'Главный исполнитель';
  @override
  String get statsTopAlbumLabel => 'Главный альбом';
  @override
  String get statsSaveAsPlaylist => 'Сохранить как плейлист';
  @override
  String get statsGroupRepeated => 'Объединить повторы';
  @override
  String get statsChronologicalView => 'Хронологически';
  @override
  String statsPlaylistCreatedToast(String title) => 'Плейлист «$title» создан';

  @override
  String get statsCreateTopPlaylist => 'Создать плейлист';
  @override
  String statsTopN(int count) => 'Топ $count';
  @override
  String get statsAllTracks => 'Все';
  @override
  String statsShareOfListening(int pct) => '$pct% общего времени прослушивания';
  @override
  String statsFirstListened(String date) => 'Впервые: $date';
  @override
  String statsLastListened(String date) => 'Последний раз: $date';
  @override
  String get statsTopSongOfArtist => 'Ваш главный трек';
  @override
  String get statsArtistStatsAction => 'Статистика исполнителя';
  @override
  String get statsTrackStatsAction => 'Статистика трека';
  @override
  String get statsCollabShareTooltip =>
      'Совместные треки учитываются для каждого участника без удвоения общего времени.';
  @override
  String get statsTopAlbumsTitle => 'Популярные альбомы';
  @override
  String get statsTopAlbumsSubtitle => 'Самые прослушиваемые альбомы за период';
  @override
  String statsAlbumDiscoveryProgress(int played, int total) =>
      'Прослушано $played из $total треков';
  @override
  String statsAlbumTracksPlayed(int played) => 'Прослушано треков: $played';
  @override
  String get statsArtistDetailTitle => 'Статистика исполнителя';
  @override
  String get statsTimelineOverTime => 'Динамика по времени';
  @override
  String get statsMostActiveHours => 'Любимые часы';
  @override
  String get statsRankNew => 'НОВ.';

  @override
  String get statsHabitsTitle => 'Привычки прослушивания';
  @override
  String get statsViewHourly => 'По часам';
  @override
  String get statsViewHeatmap => 'Тепловая карта';
  @override
  String get statsPeakHour => 'Пиковый час';
  @override
  String get statsAvgPerHour => 'В среднем / ч';
  @override
  String get statsBusiestWeekday => 'Самый активный день недели';
  @override
  String get statsScaleLow => 'Мало';
  @override
  String get statsScaleHigh => 'Много';
  @override
  String get statsTodMorning => 'Утро';
  @override
  String get statsTodAfternoon => 'День';
  @override
  String get statsTodEvening => 'Вечер';
  @override
  String get statsTodNight => 'Ночь';
  @override
  String get statsListenerMorning => 'Утренний слушатель';
  @override
  String get statsListenerMorningDesc =>
      'Чаще всего вы слушаете музыку с 06:00 до 12:00.';
  @override
  String get statsListenerAfternoon => 'Дневной слушатель';
  @override
  String get statsListenerAfternoonDesc =>
      'Чаще всего вы слушаете музыку с 12:00 до 17:00.';
  @override
  String get statsListenerEvening => 'Вечерний слушатель';
  @override
  String get statsListenerEveningDesc =>
      'Чаще всего вы слушаете музыку с 17:00 до 22:00.';
  @override
  String get statsListenerNight => 'Ночной слушатель';
  @override
  String get statsListenerNightDesc =>
      'Чаще всего вы слушаете музыку с 22:00 до 06:00.';
  @override
  String get statsListenerAllDay => 'Слушатель на весь день';
  @override
  String get statsListenerAllDayDesc =>
      'Музыка сопровождает вас равномерно в течение дня.';
  @override
  String get statsListenerWeekend => 'Слушатель выходного дня';
  @override
  String get statsListenerWeekendDesc =>
      'Больше всего музыки вы слушаете в субботу и воскресенье.';
  @override
  String get statsListenerBalanced => 'Сбалансированный слушатель';
  @override
  String get statsListenerBalancedDesc =>
      'Ваши прослушивания равномерно распределены по времени суток.';

  @override
  String get statsMemoriesTitle => 'Музыкальные воспоминания';
  @override
  String get statsMemoriesSubtitle =>
      'Вернитесь к прошлым дням и забытым трекам';
  @override
  String get memoryOneWeekAgo => 'Неделю назад';
  @override
  String get memoryOneMonthAgo => 'Месяц назад';
  @override
  String get memoryThreeMonthsAgo => 'Три месяца назад';
  @override
  String get memorySixMonthsAgo => 'Полгода назад';
  @override
  String get memoryOneYearAgo => 'Год назад';
  @override
  String memoryDaySummary(String duration, String artist) =>
      'В тот день вы слушали $duration, чаще всего $artist.';
  @override
  String get memoryReplayDay => 'Повторить тот день';
  @override
  String get memoryForgottenTitle => 'Забытые треки';
  @override
  String memoryForgottenSubtitle(int plays, int days) =>
      'Слушали $plays раз · прошло $days дней';
  @override
  String get memoryTimeMachineTitle => 'Музыкальная машина времени';
  @override
  String get memoryTimeMachineHint =>
      'Выберите дату в календаре, чтобы открыть историю того дня.';
  @override
  String get memoryNoDataForDay => 'За этот день нет записей.';

  @override
  String get statsYourColorsTitle => 'Цвета вашей музыки';
  @override
  String get statsYourColorsSubtitle =>
      'Собрано из обложек вашей любимой музыки';
  @override
  String statsMonthColorsTitle(String monthName) => 'Цвета ($monthName)';
  @override
  String get statsCopyHex => 'Копировать HEX';
  @override
  String statsHexCopiedToast(String hex) => '$hex скопирован';
  @override
  String get statsSetAsThemeColor => 'Сделать цветом темы';
  @override
  String statsThemeColorAppliedToast(String hex) =>
      '$hex установлен цветом темы';
  @override
  String get statsCompareMonths => 'Сравнить месяцы';
  @override
  String get statsSelectedPeriodLabel => 'Выбранный период';

  @override
  String get sessionSearchHint => 'Поиск трека, исполнителя или альбома…';
  @override
  String get sessionFilterAll => 'Все';
  @override
  String get sessionFilterCompleted => 'Завершено';
  @override
  String get sessionFilterSkipped => 'Пропущено';
  @override
  String get sessionFilterAbandoned => 'Не дослушано';
  @override
  String get sessionFilterReplaced => 'Заменено';
  @override
  String get sessionFilterInterrupted => 'Прервано';
  @override
  String get sessionFilterError => 'Ошибка';
  @override
  String get sessionOriginAll => 'Все источники';
  @override
  String get sessionOriginOnline => 'Онлайн';
  @override
  String get sessionOriginOffline => 'Офлайн';
  @override
  String get sessionOriginLocal => 'Локальные файлы';
  @override
  String get sessionDetailTitle => 'Детали сессии';
  @override
  String get sessionDetailStart => 'Начало';
  @override
  String get sessionDetailEnd => 'Окончание';
  @override
  String get sessionDetailActive => 'Прослушано';
  @override
  String get sessionDetailTrackDuration => 'Длительность';
  @override
  String get sessionDetailCompletion => 'Завершённость';
  @override
  String get sessionDetailReason => 'Причина';
  @override
  String get sessionDetailMode => 'Режим';
  @override
  String get sessionDetailPlaylist => 'Источник';

  @override
  List<String> get monthNames => const [
    'Январь',
    'Февраль',
    'Март',
    'Апрель',
    'Май',
    'Июнь',
    'Июль',
    'Август',
    'Сентябрь',
    'Октябрь',
    'Ноябрь',
    'Декабрь',
  ];
  @override
  List<String> get weekdayNames => const [
    'Понедельник',
    'Вторник',
    'Среда',
    'Четверг',
    'Пятница',
    'Суббота',
    'Воскресенье',
  ];
  @override
  List<String> get weekdayShortNames => const [
    'Пн',
    'Вт',
    'Ср',
    'Чт',
    'Пт',
    'Сб',
    'Вс',
  ];
  @override
  String formatDayMonth(DateTime d) => '${d.day} ${monthNames[d.month - 1]}';
  @override
  String formatFullDate(DateTime d) =>
      '${d.day} ${monthNames[d.month - 1]} ${d.year}';

  // ── Расширенная медиатека (§12–§18) ───────────────────────────────────────
  @override
  String get libCatAll => 'Все';
  @override
  String get libCatPlaylists => 'Плейлисты';
  @override
  String get libCatAlbums => 'Альбомы';
  @override
  String get libCatArtists => 'Исполнители';
  @override
  String get libCatSongs => 'Треки';
  @override
  String get libCatLiked => 'Понравившиеся';
  @override
  String get libCatDownloads => 'Загрузки';
  @override
  String get libCatLocal => 'Локальные';

  @override
  String get libSearchHint => 'Поиск в медиатеке…';
  @override
  String get libCustomizeTitle => 'Настройка категорий';
  @override
  String get libCustomizeDefaultCategory => 'Категория по умолчанию';
  @override
  String get libCustomizeRememberLast => 'Запоминать последнюю категорию';
  @override
  String get libCustomizeReset => 'Сбросить';
  @override
  String get libCustomizeHiddenHint =>
      'Меняйте порядок или скрывайте ненужные категории.';

  @override
  String get libSectionQuickAccess => 'Быстрый доступ';
  @override
  String get libSectionRecentlyPlayed => 'Недавно прослушанные';
  @override
  String get libSectionPinned => 'Закреплённые';
  @override
  String get libSectionPlaylists => 'Плейлисты';
  @override
  String get libSectionAlbums => 'Сохранённые альбомы';
  @override
  String get libSectionArtists => 'Подписки на исполнителей';
  @override
  String get libSectionLiked => 'Понравившиеся треки';
  @override
  String get libSectionDownloads => 'Недавние загрузки';
  @override
  String get libSectionLocal => 'Локальная музыка';

  @override
  String get libFilterAll => 'Все';
  @override
  String get libFilterCreated => 'Созданные мной';
  @override
  String get libFilterSaved => 'Сохранённые';
  @override
  String get libFilterPinned => 'Закреплённые';
  @override
  String get libFilterDownloaded => 'Скачанные';
  @override
  String get libFilterAlbums => 'Альбомы';
  @override
  String get libFilterSingles => 'Синглы';
  @override
  String get libFilterEps => 'EP';
  @override
  String get libFilterFollowed => 'Подписки';
  @override
  String get libFilterLibraryArtists => 'Из медиатеки';
  @override
  String get libFilterMostPlayed => 'Часто слушаемые';

  @override
  String get libViewLargeCards => 'Крупные карточки';
  @override
  String get libViewMediumCards => 'Средние карточки';
  @override
  String get libViewSmallCards => 'Малые карточки';
  @override
  String get libViewList => 'Список';
  @override
  String get libViewCompactList => 'Компактный список';
  @override
  String get libCardSizeLabel => 'Размер';

  @override
  String get libSortCustom => 'Свой порядок';
  @override
  String get libSortRecentAdded => 'Недавно добавленные';
  @override
  String get libSortOldestAdded => 'Сначала старые';
  @override
  String get libSortRecentPlayed => 'Недавно прослушанные';
  @override
  String get libSortMostPlayed => 'По числу прослушиваний';
  @override
  String get libSortLongestListening => 'По времени прослушивания';
  @override
  String get libSortAlphaAsc => 'По алфавиту А–Я';
  @override
  String get libSortAlphaDesc => 'По алфавиту Я–А';
  @override
  String get libSortReleaseYear => 'По году выхода';
  @override
  String get libSortTrackCount => 'По числу треков';
  @override
  String get libSortTotalDuration => 'По длительности';

  @override
  String get libColTitle => 'Название';
  @override
  String get libColArtist => 'Исполнитель';
  @override
  String get libColAlbum => 'Альбом';
  @override
  String get libColDateAdded => 'Добавлен';
  @override
  String get libColDuration => 'Длительность';
  @override
  String get libActionRemoveFromLibrary => 'Удалить из медиатеки';
  @override
  String get libActionOpenInExplorer => 'Показать в Проводнике';
  @override
  String get libActionFollow => 'Подписаться';
  @override
  String get libActionUnfollow => 'Вы подписаны';
  @override
  String get libToastRemovedFromLibrary => 'Удалено из медиатеки';
  @override
  String get libEmptyCategory => 'Здесь пока пусто.';

  @override
  String get libLocalAddFolder => 'Добавить папку';
  @override
  String get libLocalRescan => 'Пересканировать';
  @override
  String get libLocalScanning => 'Сканирование папок…';
  @override
  String get libLocalFoldersTitle => 'Папки с музыкой';
  @override
  String get libLocalNoFoldersTitle => 'Локальные папки не добавлены';
  @override
  String get libLocalNoFoldersBody =>
      'Добавьте папки или перетащите сюда файлы MP3, FLAC, WAV, M4A, AAC, OGG, OPUS, WMA и WEBM либо папки, чтобы слушать их в Sona.';
  @override
  String get libLocalDropHint => 'Перетащите аудиофайлы или папки прямо сюда';
  @override
  String get libLocalDropOverlayTitle =>
      'Отпустите аудиофайлы или папки, чтобы добавить';
  @override
  String get libLocalDropOverlaySubtitle =>
      'Поддерживаются MP3, FLAC, WAV, M4A, AAC, OGG, OPUS, WMA, WEBM и папки';
  @override
  String get libLocalDropUnsupportedToast =>
      'Сюда можно перетаскивать только поддерживаемые аудиофайлы или папки.';
  @override
  String libLocalDropAddedToast(int folders, int files) {
    if (folders > 0 && files > 0) {
      return 'Добавлено папок: ${formatInt(folders)}, аудиофайлов: ${formatInt(files)}.';
    }
    if (folders > 0) {
      return 'Добавлено музыкальных папок: ${formatInt(folders)}.';
    }
    return 'Добавлено аудиофайлов: ${formatInt(files)}.';
  }

  @override
  String get libLocalEnterFolderPath => 'Введите путь к папке';
  @override
  String get libLocalGroupSongs => 'Треки';
  @override
  String get libLocalGroupArtists => 'По исполнителям';
  @override
  String get libLocalGroupAlbums => 'По альбомам';
  @override
  String get libLocalRemoveSafeNote =>
      'Удаление скрывает трек только в Sona; файл на диске остаётся нетронутым.';

  @override
  String get decimalSeparator => ',';
  @override
  String get thousandsSeparator => ' ';
  @override
  String showMoreAction(int remaining) =>
      'Показать ещё (${formatInt(remaining)})';
  @override
  String get statsTrackStatsTitle => 'Статистика трека';
  @override
  String statsLongestConsecutiveRun(int count) =>
      'Самая длинная серия подряд: ${formatInt(count)}';
  @override
  String get statsInsightDetailsTitle => 'Наблюдение';
  @override
  String get statsPreviousPeriodLabel => 'Предыдущий период';
  @override
  String get statsRankReturning => 'СНОВА';
  @override
  String formatQuarterShort(int quarter, int year) => 'К$quarter $year';
  @override
  String formatHalfYearShort(int half, int year) => 'П$half $year';
  @override
  String get statsSelectCalendarDayHint =>
      'Выберите день в календаре, чтобы посмотреть сводку.';
  @override
  String get statsInspectFullDay => 'Открыть весь день';
  @override
  String get statsLoadErrorTitle => 'Не удалось загрузить статистику';
  @override
  String get statsLoadErrorAccountBody =>
      'Не удалось загрузить данные прослушивания для этого аккаунта. Пожалуйста, попробуйте снова.';
  @override
  String get statsLoadErrorPeriodBody =>
      'Не удалось загрузить данные прослушивания за этот период. Пожалуйста, попробуйте снова.';
  @override
  String get sessionsEmptySearch =>
      'Нет прослушиваний, соответствующих вашему запросу.';
  @override
  String get sessionsEmptyFilters =>
      'Нет прослушиваний, соответствующих выбранным фильтрам.';
  @override
  String get sessionsEmptySearchAndFilters =>
      'Нет прослушиваний, соответствующих запросу и выбранным фильтрам.';
  @override
  String get sessionsClearSearch => 'Очистить поиск';
  @override
  String get sessionsClearFilters => 'Сбросить фильтры';
  @override
  String get sessionsClearAllFilters => 'Сбросить все фильтры';
  @override
  String get sessionsLoadError =>
      'Не удалось загрузить прослушивания. Попробуйте снова.';
  @override
  String get statsSearchTracksHint =>
      'Поиск треков, исполнителей или альбомов...';
  @override
  String get statsSearchArtistsHint => 'Поиск исполнителей...';
  @override
  String get statsSearchAlbumsHint => 'Поиск альбомов или исполнителей...';
  @override
  String get statsNoSearchMatches => 'Совпадений не найдено.';
}
