/// `media_kit` / libmpv implementation of [AudioEngine].
///
/// Ownership: `lib/core/playback/`. Uses mpv's native playlist queue for gapless transitions,
/// `NativePlayer.setProperty('af', ...)` for `format=floatp,lavfi=[equalizer=...]`,
/// native mpv `volume` (`volume-max=300`) via [effectiveMpvVolume] for loudness trim,
/// `NativePlayer.setProperty('user-agent', ...)` so `User-Agent` is never duplicated in
/// `http-header-fields`, and captures filtered `libmpv` log messages into a 25-line ring buffer.
library;

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:media_kit/media_kit.dart' as mk;
import 'package:ytmusic_client/core/playback/audio_engine.dart';
import 'package:ytmusic_client/core/playback/diagnostics_formatter.dart';
import 'package:ytmusic_client/core/playback/loudness.dart';

void _prewarmLibmpvDllOnWorker() {
  for (final name in const ['libmpv-2.dll', 'mpv-2.dll', 'mpv-1.dll']) {
    try {
      DynamicLibrary.open(name);
      return;
    } catch (_) {}
  }
}

final class MpvAudioEngine implements AudioEngine {
  MpvAudioEngine({this.maxRecentLogs = 80, this.tlsCaFile});

  static bool _nativeLibraryPrewarmed = false;

  /// Pre-maps `libmpv-2.dll` into the process address space on a background
  /// worker isolate so Windows DLL disk I/O, Defender scanning, and `DllMain`
  /// run completely off the UI thread. Subsequent `MediaKit.ensureInitialized()`
  /// calls on the main isolate resolve the already-loaded module instantly.
  static Future<void> prewarmNativeLibrary() async {
    if (_nativeLibraryPrewarmed || !Platform.isWindows) return;
    _nativeLibraryPrewarmed = true;
    try {
      await Isolate.run(_prewarmLibmpvDllOnWorker);
    } catch (_) {
      // Non-fatal: `MediaKit.ensureInitialized()` still loads normally on demand.
    }
  }

  static const Duration positionMinEmitInterval = Duration(milliseconds: 200);
  static const Duration positionJumpThreshold = Duration(milliseconds: 500);
  static const Duration bufferedMinEmitInterval = Duration(milliseconds: 500);
  static const Duration bufferedJumpThreshold = Duration(seconds: 2);

  /// Pure throttle predicate for `libmpv`'s high-frequency `time-pos` stream
  /// (which otherwise fires 30–60+ times/sec on every audio buffer callback).
  /// Always passes through initial ticks, resets to zero, and seeks/jumps.
  static bool shouldEmitPositionUpdate({
    required Duration next,
    required Duration? lastEmitted,
    required DateTime? lastEmittedAt,
    required DateTime now,
  }) {
    if (lastEmitted == null || lastEmittedAt == null) return true;
    if (next == Duration.zero && lastEmitted != Duration.zero) return true;
    if ((next - lastEmitted).abs() >= positionJumpThreshold) return true;
    return now.difference(lastEmittedAt) >= positionMinEmitInterval;
  }

  /// Pure throttle predicate for `libmpv`'s `demuxer-cache-time` buffer stream.
  static bool shouldEmitBufferedUpdate({
    required Duration next,
    required Duration? lastEmitted,
    required DateTime? lastEmittedAt,
    required DateTime now,
  }) {
    if (lastEmitted == null || lastEmittedAt == null) return true;
    if (next == lastEmitted) return false;
    if (next == Duration.zero && lastEmitted != Duration.zero) return true;
    if ((next - lastEmitted).abs() >= bufferedJumpThreshold) return true;
    return now.difference(lastEmittedAt) >= bufferedMinEmitInterval;
  }

  final int maxRecentLogs;

  /// Optional CA bundle path for mpv's mbedTLS layer.
  ///
  /// Bundled `libmpv` (`media_kit_libs_audio` on Windows/Android) links mbedTLS without
  /// OS root-store integration, so forcing `tls-verify=yes` without a CA file fails with
  /// `mbedtls_ssl_handshake returned -0x2700`. When [tlsCaFile] is null, mpv keeps its
  /// default (`tls-verify=no`) after `InnerTubeClient` / `PlayerAdapter` have already
  /// verified OS-trusted HTTPS reachability on the stream URL.
  final String? tlsCaFile;

  mk.Player? _player;
  final List<StreamSubscription<dynamic>> _subs = [];

  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();
  final StreamController<bool> _bufferingController =
      StreamController<bool>.broadcast();
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _durationController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _bufferedController =
      StreamController<Duration>.broadcast();
  final StreamController<void> _completedController =
      StreamController<void>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();
  final StreamController<String> _logController =
      StreamController<String>.broadcast();
  final StreamController<AudioTrackTransition> _trackChangedController =
      StreamController<AudioTrackTransition>.broadcast();
  final StreamController<List<AudioDevice>> _audioDevicesController =
      StreamController<List<AudioDevice>>.broadcast();

  final List<String> _recentLogs = [];

  int _instanceId = 0;
  bool _initialized = false;
  Future<void>? _initFuture;
  bool _disposed = false;
  double _volume = 1.0;
  double _loudnessTrimDb = 0.0;
  String _activeAudioFilter = '';
  bool _applyingAudioFilter = false;
  String? _queuedAudioFilter;
  String _selectedAudioDeviceId = AudioDevice.auto.id;
  List<AudioDevice> _currentAudioDevices = const [AudioDevice.auto];

  Uri? _currentUri;
  Map<String, String>? _currentHeaders;
  String? _currentUserAgent;
  String? _currentStreamLavfOptions;
  Uri? _preloadedUri;
  int _activePlaylistIndex = -1;
  bool _isPlaying = false;
  Duration _lastPosition = Duration.zero;
  Duration? _lastEmittedPosition;
  DateTime? _lastPositionEmitAt;
  Duration? _lastEmittedBuffered;
  DateTime? _lastBufferedEmitAt;
  bool _openingFresh = false;
  bool _advancingManually = false;
  String? _lastFatalOpenLog;
  bool _emittedOpenError = false;

  @override
  int get instanceId => _instanceId;

  @override
  String get activeAudioFilter => _activeAudioFilter;

  @override
  double get volume => _volume;

  @override
  double get loudnessTrimDb => _loudnessTrimDb;

  @override
  String get selectedAudioDeviceId => _selectedAudioDeviceId;

  @override
  List<AudioDevice> get currentAudioDevices => _currentAudioDevices;

  @override
  List<String> get recentLogs => List<String>.unmodifiable(_recentLogs);

  @override
  Stream<bool> get playingStream => _playingController.stream;

  @override
  Stream<bool> get bufferingStream => _bufferingController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<Duration> get durationStream => _durationController.stream;

  @override
  Stream<Duration> get bufferedStream => _bufferedController.stream;

  @override
  Stream<void> get completedStream => _completedController.stream;

  @override
  Stream<String> get errorStream => _errorController.stream;

  @override
  Stream<String> get logStream => _logController.stream;

  @override
  Stream<AudioTrackTransition> get trackChangedStream =>
      _trackChangedController.stream;

  @override
  Stream<List<AudioDevice>> audioDevices() => _audioDevicesController.stream;

  @override
  Future<void> initialize() async {
    if (_disposed || _initialized) {
      return;
    }
    final existing = _initFuture;
    if (existing != null) {
      await existing;
      return;
    }
    final future = _createPlayerInstance().then((_) {
      if (!_disposed) _initialized = true;
    });
    _initFuture = future;
    try {
      await future;
    } finally {
      if (identical(_initFuture, future)) {
        _initFuture = null;
      }
    }
  }

  Future<void> _createPlayerInstance() async {
    mk.MediaKit.ensureInitialized();
    final player = mk.Player(
      configuration: const mk.PlayerConfiguration(
        title: 'ytmusic_client',
        osc: false,
        logLevel: mk.MPVLogLevel.v,
      ),
    );
    _player = player;
    _instanceId++;
    _activePlaylistIndex = -1;
    _preloadedUri = null;

    await _configureNativeProperties(player);
    await player.setPlaylistMode(mk.PlaylistMode.none);
    await _applyEffectiveVolume(player);
    await _applyDeviceToPlayer(player, _selectedAudioDeviceId);

    _wireStreams(player);
    _updateDevicesSnapshot(player.state.audioDevices);
  }

  Future<void> _setPropertyAsync(
    mk.NativePlayer platform,
    String key,
    String value,
  ) async {
    if (_disposed) return;
    // Route through mpv_command_async (`set`) instead of NativePlayer.setProperty
    // (synchronous mpv_set_property_string) so libmpv never stalls the UI thread
    // while acquiring its core lock during stream open or track transitions.
    try {
      await platform.command(['set', key, value]);
    } catch (_) {
      await platform.setProperty(key, value);
    }
  }

  Future<void> _configureNativeProperties(mk.Player player) async {
    if (_disposed) return;
    final platform = player.platform;
    if (platform is mk.NativePlayer) {
      Future<void> safeSet(String key, String value) async {
        if (_disposed) return;
        try {
          await _setPropertyAsync(platform, key, value);
        } catch (e) {
          _recordLog('[mpv:warn/prop] setProperty($key) failed: $e');
        }
      }

      final caFile = tlsCaFile?.trim();
      final props = <Future<void>>[
        safeSet('vid', 'no'),
        safeSet('gapless-audio', 'yes'),
        safeSet('prefetch-playlist', 'yes'),
        safeSet('cache', 'yes'),
        safeSet('cache-pause-initial', 'no'),
        safeSet('cache-secs', '30'),
        safeSet('demuxer-readahead-secs', '20'),
        safeSet('demuxer-max-bytes', '16MiB'),
        safeSet('demuxer-max-back-bytes', '4MiB'),
        safeSet('network-timeout', '12'),
        // Omit `reconnect_streamed=1`: FFmpeg treats normal YouTube HLS segment
        // EOF as a broken live stream and loops `Will reconnect at 712 -> 0`,
        // corrupting HLS init sections and stalling playback.
        safeSet('stream-lavf-o', 'reconnect=1,reconnect_delay_max=3'),
        if (caFile != null && caFile.isNotEmpty) ...[
          safeSet('tls-ca-file', caFile),
          safeSet('tls-verify', 'yes'),
        ] else
          safeSet('tls-verify', 'no'),
        safeSet('volume-max', '${kMaxMpvVolume.toInt()}'),
        safeSet('af', _activeAudioFilter),
        if (_currentUserAgent != null && _currentUserAgent!.isNotEmpty)
          safeSet('user-agent', _currentUserAgent!),
      ];
      await Future.wait<void>(props);
    }
  }

  Future<void> _applyEffectiveVolume(mk.Player player) async {
    if (_disposed) return;
    final mpvVolume = effectiveMpvVolume(
      userVolume01: _volume,
      loudnessTrimDb: _loudnessTrimDb,
    );
    try {
      await player.setVolume(mpvVolume);
    } catch (e) {
      _recordLog('[mpv:warn/volume] setVolume failed: $e');
    }
  }

  void _wireStreams(mk.Player player) {
    _subs.addAll([
      player.stream.playing.listen((playing) {
        _isPlaying = playing;
        if (!_playingController.isClosed) {
          _playingController.add(playing);
        }
      }),
      player.stream.buffering.listen((buffering) {
        if (!_bufferingController.isClosed) {
          _bufferingController.add(buffering);
        }
      }),
      player.stream.position.listen((position) {
        _lastPosition = position;
        final now = DateTime.now();
        if (!shouldEmitPositionUpdate(
          next: position,
          lastEmitted: _lastEmittedPosition,
          lastEmittedAt: _lastPositionEmitAt,
          now: now,
        )) {
          return;
        }
        _lastEmittedPosition = position;
        _lastPositionEmitAt = now;
        if (!_positionController.isClosed) {
          _positionController.add(position);
        }
      }),
      player.stream.duration.listen((duration) {
        if (!_durationController.isClosed) {
          _durationController.add(duration);
        }
      }),
      player.stream.buffer.listen((buffered) {
        final now = DateTime.now();
        if (!shouldEmitBufferedUpdate(
          next: buffered,
          lastEmitted: _lastEmittedBuffered,
          lastEmittedAt: _lastBufferedEmitAt,
          now: now,
        )) {
          return;
        }
        _lastEmittedBuffered = buffered;
        _lastBufferedEmitAt = now;
        if (!_bufferedController.isClosed) {
          _bufferedController.add(buffered);
        }
      }),
      player.stream.playlist.listen((playlist) {
        if (_openingFresh || _advancingManually) {
          return;
        }
        final newIndex = playlist.index;
        if (newIndex >= 0 &&
            _activePlaylistIndex >= 0 &&
            newIndex > _activePlaylistIndex &&
            newIndex < playlist.medias.length) {
          final nextMedia = playlist.medias[newIndex];
          final nextUri = Uri.tryParse(nextMedia.uri);
          _activePlaylistIndex = newIndex;
          _currentUri = nextUri;
          _currentHeaders = nextMedia.httpHeaders;
          _preloadedUri = null;
          _lastPosition = Duration.zero;
          _resetStreamThrottles();
          if (!_trackChangedController.isClosed) {
            _trackChangedController.add(
              AudioTrackTransition(
                index: newIndex,
                uri: nextUri,
                gapless: true,
              ),
            );
          }
        }
      }),
      player.stream.completed.listen((completed) {
        if (!completed) return;
        final playlist = player.state.playlist;
        final atEnd =
            playlist.medias.isEmpty ||
            playlist.index >= playlist.medias.length - 1;
        if (atEnd && !_completedController.isClosed) {
          _completedController.add(null);
        }
      }),
      player.stream.error.listen((error) {
        final cleaned = _sanitizeLogText(error);
        if (cleaned.isEmpty) return;
        if (cleaned.toLowerCase().startsWith('failed to open')) {
          _activePlaylistIndex = -1;
          _emittedOpenError = true;
        }
        _recordLog('[mpv:error] $cleaned');
        if (!_errorController.isClosed) {
          _errorController.add(cleaned);
        }
      }),
      player.stream.log.listen(_handleMpvLog),
      player.stream.audioDevices.listen(_updateDevicesSnapshot),
    ]);
  }

  void _handleMpvLog(mk.PlayerLog log) {
    final level = log.level.trim().toLowerCase();
    final prefix = log.prefix.trim().toLowerCase();
    final text = _sanitizeLogText(log.text);
    if (text.isEmpty) return;

    final isErrorOrWarn =
        level == 'fatal' || level == 'error' || level == 'warn';
    final lowerText = text.toLowerCase();
    // Ignore media_kit's internal on_unload MPV_FORMAT_NONE header reset noise.
    if (lowerText.contains('http-header-fields=null')) {
      return;
    }
    final isRelevantDiagnostic =
        prefix == 'ffmpeg' ||
        prefix == 'af' ||
        prefix == 'lavfi' ||
        prefix == 'stream' ||
        prefix == 'ao' ||
        lowerText.contains('http') ||
        lowerText.contains('tls') ||
        lowerText.contains('tcp') ||
        lowerText.contains('lavfi') ||
        lowerText.contains('filter') ||
        lowerText.contains('403') ||
        lowerText.startsWith('opening failed or was aborted:');

    if (!isErrorOrWarn && !isRelevantDiagnostic) {
      return;
    }

    _recordLog('[mpv:$level/$prefix] $text');

    if ((level == 'error' || level == 'fatal') &&
        (prefix == 'ffmpeg' ||
            prefix == 'lavf' ||
            lowerText.contains('mbedtls') ||
            lowerText.contains('tls:'))) {
      _lastFatalOpenLog = text;
    }

    if (prefix == 'cplayer' &&
        lowerText.startsWith('opening failed or was aborted:') &&
        !_openingFresh &&
        !_emittedOpenError &&
        _activePlaylistIndex >= 0) {
      _emittedOpenError = true;
      _activePlaylistIndex = -1;
      final detail = _lastFatalOpenLog != null && _lastFatalOpenLog!.isNotEmpty
          ? '${_lastFatalOpenLog!} ($text)'
          : text;
      if (!_errorController.isClosed) {
        _errorController.add(detail);
      }
    }
  }

  void _recordLog(String line) {
    _recentLogs.add(line);
    if (_recentLogs.length > maxRecentLogs) {
      _recentLogs.removeRange(0, _recentLogs.length - maxRecentLogs);
    }
    if (!_logController.isClosed) {
      _logController.add(line);
    }
  }

  static String _sanitizeLogText(String raw) => sanitizeDiagnosticLine(raw);

  void _updateDevicesSnapshot(List<mk.AudioDevice> rawDevices) {
    final mapped = <AudioDevice>[];
    var hasAuto = false;
    for (final d in rawDevices) {
      if (d.name.isEmpty) continue;
      final isAuto = d.name == 'auto';
      if (isAuto) hasAuto = true;
      mapped.add(
        AudioDevice(
          id: d.name,
          description: d.description.trim().isNotEmpty
              ? d.description.trim()
              : (isAuto ? 'System Default' : d.name),
          isDefault: isAuto,
        ),
      );
    }
    if (!hasAuto) {
      mapped.insert(0, AudioDevice.auto);
    }
    _currentAudioDevices = List<AudioDevice>.unmodifiable(mapped);
    if (!_audioDevicesController.isClosed) {
      _audioDevicesController.add(_currentAudioDevices);
    }
  }

  Future<mk.Player> _ensurePlayer() async {
    if (_disposed) {
      throw StateError('MpvAudioEngine has been disposed.');
    }
    if (!_initialized || _player == null) {
      await initialize();
    }
    return _player!;
  }

  /// Splits `User-Agent` into mpv's dedicated `user-agent` property so `media_kit`
  /// does not emit a duplicate `User-Agent` header via `http-header-fields`.
  /// Clears `http-header-fields` with `""` (never `null`) when no extra headers remain.
  Future<Map<String, String>?> _applyHeadersForNative(
    mk.Player player,
    Map<String, String>? httpHeaders, {
    bool touchGlobalHttpHeaders = true,
  }) async {
    final platform = player.platform;
    if (httpHeaders == null || httpHeaders.isEmpty) {
      if (touchGlobalHttpHeaders && platform is mk.NativePlayer) {
        await _setPropertyAsync(platform, 'http-header-fields', '');
      }
      return null;
    }
    String? userAgent;
    final filtered = <String, String>{};
    for (final entry in httpHeaders.entries) {
      final key = entry.key.trim();
      final val = entry.value.trim();
      if (key.isEmpty || val.isEmpty) continue;
      if (key.toLowerCase() == 'user-agent') {
        userAgent = val;
      } else {
        filtered[key] = val;
      }
    }

    if (userAgent != null &&
        userAgent.isNotEmpty &&
        userAgent != _currentUserAgent) {
      _currentUserAgent = userAgent;
      if (platform is mk.NativePlayer) {
        await _setPropertyAsync(platform, 'user-agent', userAgent);
      }
    }

    if (filtered.isEmpty) {
      if (touchGlobalHttpHeaders && platform is mk.NativePlayer) {
        await _setPropertyAsync(platform, 'http-header-fields', '');
      }
      return null;
    }
    return filtered;
  }

  static bool _isHlsUri(Uri uri) {
    final lower = uri.toString().toLowerCase();
    return lower.contains('.m3u8') ||
        lower.contains('/api/manifest/hls_') ||
        lower.contains('hls_variant') ||
        lower.contains('hls_playlist');
  }

  Future<void> _syncStreamLavfOptionsForUri(mk.Player player, Uri uri) async {
    final platform = player.platform;
    if (platform is! mk.NativePlayer) return;
    // Direct seekable HTTP streams benefit from `reconnect=1`; HLS playlists
    // manage segment fetches natively and break under reconnect overrides.
    final desired = (uri.isScheme('file') || _isHlsUri(uri))
        ? ''
        : 'reconnect=1,reconnect_delay_max=3';
    if (desired == _currentStreamLavfOptions) return;
    _currentStreamLavfOptions = desired;
    await _setPropertyAsync(platform, 'stream-lavf-o', desired);
  }

  void _resetStreamThrottles() {
    _lastEmittedPosition = null;
    _lastPositionEmitAt = null;
    _lastEmittedBuffered = null;
    _lastBufferedEmitAt = null;
  }

  static String _resourceFromUri(Uri uri) =>
      uri.isScheme('file') ? uri.toFilePath() : uri.toString();

  @override
  Future<void> open(
    Uri streamUri, {
    Map<String, String>? httpHeaders,
    Duration? startPosition,
    bool autoPlay = true,
  }) async {
    final player = await _ensurePlayer();
    _openingFresh = true;
    _lastFatalOpenLog = null;
    _emittedOpenError = false;
    _resetStreamThrottles();
    try {
      final effectiveStart =
          (startPosition != null && startPosition > Duration.zero)
          ? startPosition
          : null;
      _currentUri = streamUri;
      _currentHeaders = streamUri.isScheme('file') ? null : httpHeaders;
      _preloadedUri = null;
      _lastPosition = effectiveStart ?? Duration.zero;
      await _syncStreamLavfOptionsForUri(player, streamUri);
      final remainingHeaders = streamUri.isScheme('file')
          ? await _applyHeadersForNative(player, null)
          : await _applyHeadersForNative(player, httpHeaders);
      await player.open(
        mk.Playlist([
          mk.Media(
            _resourceFromUri(streamUri),
            httpHeaders: remainingHeaders,
            start: effectiveStart,
          ),
        ]),
        play: autoPlay,
      );
      _activePlaylistIndex = 0;
    } finally {
      _openingFresh = false;
    }
  }

  @override
  Future<void> preloadNext(
    Uri streamUri, {
    Map<String, String>? httpHeaders,
  }) async {
    final player = await _ensurePlayer();
    if (_activePlaylistIndex < 0) {
      return;
    }
    if (_preloadedUri == streamUri) {
      return;
    }

    await clearPreloadedNext();
    final remainingHeaders = streamUri.isScheme('file')
        ? await _applyHeadersForNative(
            player,
            null,
            touchGlobalHttpHeaders: false,
          )
        : await _applyHeadersForNative(
            player,
            httpHeaders,
            touchGlobalHttpHeaders: false,
          );
    await player.add(
      mk.Media(_resourceFromUri(streamUri), httpHeaders: remainingHeaders),
    );
    _preloadedUri = streamUri;
  }

  @override
  Future<bool> advanceToPreloaded({Uri? expectedUri}) async {
    final player = _player;
    final preloaded = _preloadedUri;
    if (player == null ||
        _disposed ||
        preloaded == null ||
        _activePlaylistIndex < 0) {
      return false;
    }
    if (expectedUri != null && preloaded != expectedUri) {
      return false;
    }
    final medias = player.state.playlist.medias;
    final nextIndex = _activePlaylistIndex + 1;
    if (nextIndex >= medias.length) {
      return false;
    }

    _advancingManually = true;
    _lastFatalOpenLog = null;
    _emittedOpenError = false;
    try {
      final nextMedia = medias[nextIndex];
      _activePlaylistIndex = nextIndex;
      _currentUri = preloaded;
      _currentHeaders = nextMedia.httpHeaders;
      _preloadedUri = null;
      _lastPosition = Duration.zero;
      _resetStreamThrottles();
      await player.next();
      if (_activePlaylistIndex >= 8) {
        final toTrim = _activePlaylistIndex - 1;
        for (var i = 0; i < toTrim; i++) {
          await player.remove(0);
          _activePlaylistIndex--;
        }
      }
      return true;
    } catch (e) {
      _recordLog('[mpv:warn/next] advanceToPreloaded failed: $e');
      return false;
    } finally {
      _advancingManually = false;
    }
  }

  @override
  Future<void> clearPreloadedNext() async {
    final player = _player;
    if (player == null || _activePlaylistIndex < 0) {
      _preloadedUri = null;
      return;
    }
    final count = player.state.playlist.medias.length;
    for (var i = count - 1; i > _activePlaylistIndex; i--) {
      await player.remove(i);
    }
    _preloadedUri = null;
  }

  @override
  Future<void> play() async {
    final player = await _ensurePlayer();
    await player.play();
  }

  @override
  Future<void> pause() async {
    final player = await _ensurePlayer();
    await player.pause();
  }

  @override
  Future<void> stop() async {
    final player = _player;
    _currentUri = null;
    _currentHeaders = null;
    _preloadedUri = null;
    _activePlaylistIndex = -1;
    _lastPosition = Duration.zero;
    _resetStreamThrottles();
    if (player != null) {
      await player.stop();
    }
  }

  @override
  Future<void> seek(Duration position) async {
    final player = _player;
    if (player == null || _activePlaylistIndex < 0 || _currentUri == null) {
      return;
    }
    final safePos = position.isNegative ? Duration.zero : position;
    _lastPosition = safePos;
    _resetStreamThrottles();
    await player.seek(safePos);
  }

  @override
  Future<void> setVolume(double volume01) async {
    _volume = volume01.clamp(0.0, 1.0).toDouble();
    final player = _player;
    if (player != null) {
      await _applyEffectiveVolume(player);
    }
  }

  @override
  Future<void> setLoudnessTrimDb(double trimDb) async {
    _loudnessTrimDb = trimDb.isFinite
        ? trimDb
              .clamp(kDefaultLoudnessTrimMinDb, kDefaultLoudnessTrimMaxDb)
              .toDouble()
        : 0.0;
    final player = _player;
    if (player != null) {
      await _applyEffectiveVolume(player);
    }
  }

  @override
  Future<void> setAudioFilter(String afString) async {
    if (afString == _activeAudioFilter && !_applyingAudioFilter) {
      return;
    }
    _activeAudioFilter = afString;
    final player = _player;
    if (player == null || _disposed) {
      return;
    }
    final platform = player.platform;
    if (platform is! mk.NativePlayer) {
      return;
    }

    // Latest-wins coalescing so rapid EQ drags never stack overlapping filter
    // rebuilds inside libmpv. Uses `command(['set', 'af', ...])` which routes
    // through non-blocking `mpv_command_async` instead of `setProperty`'s
    // synchronous UI-thread-blocking `mpv_set_property_string`.
    _queuedAudioFilter = afString;
    if (_applyingAudioFilter) {
      return;
    }
    _applyingAudioFilter = true;
    try {
      while (!_disposed && _queuedAudioFilter != null) {
        final targetAf = _queuedAudioFilter!;
        _queuedAudioFilter = null;
        final currentPlayer = _player;
        if (currentPlayer == null || _disposed) break;
        final currentPlatform = currentPlayer.platform;
        if (currentPlatform is! mk.NativePlayer) break;
        try {
          await currentPlatform.command(['set', 'af', targetAf]);
        } catch (e) {
          try {
            await currentPlatform.setProperty('af', targetAf);
          } catch (fallbackErr) {
            _recordLog('[mpv:warn/af] set af failed: $e / $fallbackErr');
          }
        }
      }
    } finally {
      _applyingAudioFilter = false;
    }
  }

  @override
  Future<void> setAudioDevice(String deviceId) async {
    final normalized = deviceId.trim().isEmpty
        ? AudioDevice.auto.id
        : deviceId.trim();
    _selectedAudioDeviceId = normalized;
    final player = _player;
    if (player != null) {
      await _applyDeviceToPlayer(player, normalized);
    }
  }

  Future<void> _applyDeviceToPlayer(mk.Player player, String deviceId) async {
    final mkDevice = deviceId == AudioDevice.auto.id
        ? mk.AudioDevice.auto()
        : mk.AudioDevice(deviceId, '');
    await player.setAudioDevice(mkDevice);
  }

  @override
  Future<void> recreate({Duration? resumePosition, bool? autoPlay}) async {
    if (_disposed) {
      return;
    }
    final savedUri = _currentUri;
    final savedHeaders = _currentHeaders;
    final savedPos = resumePosition ?? _lastPosition;
    final shouldPlay = autoPlay ?? _isPlaying;

    await _teardownPlayerOnly();
    await _createPlayerInstance();
    _initialized = true;

    if (savedUri != null) {
      await open(
        savedUri,
        httpHeaders: savedHeaders,
        startPosition: savedPos > Duration.zero ? savedPos : null,
        autoPlay: shouldPlay,
      );
    }
  }

  Future<void> _teardownPlayerOnly() async {
    _queuedAudioFilter = null;
    _currentStreamLavfOptions = null;
    for (final sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();
    final old = _player;
    _player = null;
    if (old != null) {
      await old.dispose();
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _teardownPlayerOnly();
    await _playingController.close();
    await _bufferingController.close();
    await _positionController.close();
    await _durationController.close();
    await _bufferedController.close();
    await _completedController.close();
    await _errorController.close();
    await _logController.close();
    await _trackChangedController.close();
    await _audioDevicesController.close();
  }
}
