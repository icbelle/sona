/// Best-effort YouTube Music watch-history & recommendation algorithm reporter
/// (`playbackTracking.videostatsPlaybackUrl` + `videostatsWatchtimeUrl`).
///
/// Ownership: `lib/core/innertube/`. Pure Dart; never blocks playback or throws into callers.
/// Emits ZERO HTTP requests when disabled, anonymous, or playing purely offline files.
library;

import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/innertube/watchtime_urls.dart';

final class PlaybackTracker {
  PlaybackTracker({
    required this._httpClient,
    required this._auth,
    required this._config,
    required this._isEnabled,
    DateTime Function()? now,
    String Function()? cpnGenerator,
    this.startReportThreshold = const Duration(seconds: 3),
    this.firstWatchtimeInterval = const Duration(seconds: 30),
    this.periodicWatchtimeInterval = const Duration(seconds: 40),
    this.minFinalReportActive = const Duration(seconds: 5),
  }) : _now = now ?? DateTime.now,
       _cpnGenerator = cpnGenerator ?? generateCpn;

  final http.Client _httpClient;
  final AuthStrategy _auth;
  final AppConfig _config;
  final bool Function() _isEnabled;
  final DateTime Function() _now;
  final String Function() _cpnGenerator;

  final Duration startReportThreshold;
  final Duration firstWatchtimeInterval;
  final Duration periodicWatchtimeInterval;
  final Duration minFinalReportActive;

  bool _disposed = false;
  Track? _activeTrack;
  PlaybackTrackingInfo? _activeTracking;
  StreamOrigin _activeOrigin = StreamOrigin.stream;
  String? _sessionCpn;
  DateTime? _sessionWallStart;

  Duration _totalActive = Duration.zero;
  Duration _activeSinceLastWatchtime = Duration.zero;
  Duration _segmentStart = Duration.zero;
  Duration _lastPosition = Duration.zero;
  bool _hasOpenSegment = false;
  bool _startReported = false;
  bool _firstWatchtimeReported = false;

  int _startPingsSent = 0;
  int _watchtimePingsSent = 0;

  int get startPingsSent => _startPingsSent;
  int get watchtimePingsSent => _watchtimePingsSent;
  String? get activeSessionCpn => _sessionCpn;

  /// Pure URI builder for the initial `videostatsPlaybackUrl` ping.
  static Uri? buildStartPingUri({
    required String? baseUrl,
    required String cpn,
    required String videoId,
    required Duration trackDuration,
    required Duration currentPosition,
    String clientName = 'WEB_REMIX',
    String? clientVersion,
  }) {
    if (!isValidCpn(cpn) || videoId.trim().isEmpty) {
      return null;
    }
    final base = parseValidTrackingUrl(baseUrl);
    if (base == null) {
      return null;
    }
    final lenSec = _formatSeconds(_clampNonNegativeSeconds(trackDuration));
    final cmtSec = _formatSeconds(_clampNonNegativeSeconds(currentPosition));
    final merged = <String, String>{
      ...base.queryParameters,
      'ver': '2',
      'cpn': cpn,
      'c': clientName,
      if (clientVersion != null && clientVersion.isNotEmpty)
        'cver': clientVersion,
      'el': 'detailpage',
      'docid': videoId,
      'len': lenSec,
      'cmt': cmtSec,
    };
    return base.replace(queryParameters: merged);
  }

  /// Pure URI builder for periodic and `final=1` `videostatsWatchtimeUrl` pings.
  static Uri? buildWatchtimePingUri({
    required String? baseUrl,
    required String cpn,
    required String videoId,
    required Duration trackDuration,
    required Duration segmentStart,
    required Duration segmentEnd,
    required Duration currentPosition,
    required Duration realTimeElapsed,
    required bool isFinal,
    String state = 'playing',
    String clientName = 'WEB_REMIX',
    String? clientVersion,
  }) {
    if (!isValidCpn(cpn) || videoId.trim().isEmpty) {
      return null;
    }
    final base = parseValidTrackingUrl(baseUrl);
    if (base == null) {
      return null;
    }
    final startSec = _clampNonNegativeSeconds(segmentStart);
    final endSec = _clampNonNegativeSeconds(segmentEnd);
    final safeEnd = endSec < startSec ? startSec : endSec;

    final merged = <String, String>{
      ...base.queryParameters,
      'ver': '2',
      'cpn': cpn,
      'c': clientName,
      if (clientVersion != null && clientVersion.isNotEmpty)
        'cver': clientVersion,
      'el': 'detailpage',
      'docid': videoId,
      'st': _formatSeconds(startSec),
      'et': _formatSeconds(safeEnd),
      'cmt': _formatSeconds(_clampNonNegativeSeconds(currentPosition)),
      'len': _formatSeconds(_clampNonNegativeSeconds(trackDuration)),
      'rt': _formatSeconds(_clampNonNegativeSeconds(realTimeElapsed)),
      'state': isFinal ? 'paused' : state,
      if (isFinal) 'final': '1',
    };
    return base.replace(queryParameters: merged);
  }

  bool get _canReport =>
      !_disposed &&
      _isEnabled() &&
      _auth.isAuthenticated &&
      _activeOrigin == StreamOrigin.stream &&
      _activeTrack != null &&
      _activeTracking != null &&
      _sessionCpn != null;

  /// Begins a new playback tracking session for [track].
  void startSession({
    required Track track,
    required StreamInfo streamInfo,
    Duration startPosition = Duration.zero,
  }) {
    if (_disposed) return;
    _activeTrack = track;
    _activeTracking = streamInfo.playbackTracking;
    _activeOrigin = streamInfo.origin;

    final rawCpn = streamInfo.playbackTracking?.cpn ?? '';
    _sessionCpn = isValidCpn(rawCpn) ? rawCpn : _cpnGenerator();
    _sessionWallStart = _now().toUtc();
    _totalActive = Duration.zero;
    _activeSinceLastWatchtime = Duration.zero;
    _segmentStart = startPosition;
    _lastPosition = startPosition;
    _hasOpenSegment = true;
    _startReported = false;
    _firstWatchtimeReported = false;
  }

  /// Advances active playback accounting and fires start (~3s) & periodic (~30s/40s) pings.
  Future<void> onPositionTick(
    Duration position, {
    required bool playing,
  }) async {
    if (_disposed || !playing || _activeTrack == null) {
      return;
    }

    if (!_hasOpenSegment) {
      _segmentStart = position;
      _lastPosition = position;
      _hasOpenSegment = true;
      return;
    }

    final delta = position - _lastPosition;
    if (delta > Duration.zero && delta <= const Duration(seconds: 5)) {
      _totalActive += delta;
      _activeSinceLastWatchtime += delta;
      _lastPosition = position;
    } else if (delta > const Duration(seconds: 5)) {
      // Large jump without explicit seek callback: reset current segment anchor.
      _segmentStart = position;
      _lastPosition = position;
      return;
    } else {
      return;
    }

    if (!_canReport) {
      return;
    }

    if (!_startReported && _totalActive >= startReportThreshold) {
      _startReported = true;
      await _sendStartPing(currentPosition: position);
    }

    final threshold = _firstWatchtimeReported
        ? periodicWatchtimeInterval
        : firstWatchtimeInterval;
    if (_activeSinceLastWatchtime >= threshold) {
      _firstWatchtimeReported = true;
      await _sendWatchtimePing(
        endPosition: position,
        isFinal: false,
        state: 'playing',
      );
      _segmentStart = position;
      _activeSinceLastWatchtime = Duration.zero;
    }
  }

  Future<void> onPause(Duration position) async {
    if (!_hasOpenSegment) return;
    final endPos = position >= _segmentStart ? position : _lastPosition;
    if (_canReport && _totalActive >= minFinalReportActive) {
      if (!_startReported && _totalActive >= startReportThreshold) {
        _startReported = true;
        await _sendStartPing(currentPosition: endPos);
      }
      await _sendWatchtimePing(
        endPosition: endPos,
        isFinal: false,
        state: 'paused',
      );
      _activeSinceLastWatchtime = Duration.zero;
    }
    _hasOpenSegment = false;
  }

  Future<void> onSeek(Duration fromPosition, Duration toPosition) async {
    if (_hasOpenSegment &&
        _canReport &&
        fromPosition > _segmentStart &&
        _totalActive >= minFinalReportActive) {
      await _sendWatchtimePing(
        endPosition: fromPosition,
        isFinal: false,
        state: 'playing',
      );
      _activeSinceLastWatchtime = Duration.zero;
    }
    _segmentStart = toPosition;
    _lastPosition = toPosition;
    _hasOpenSegment = true;
  }

  /// Finishes the current track session, emitting a `final=1` watchtime ping when
  /// at least [minFinalReportActive] (default 5s) was played.
  ///
  /// Snapshots and resets session state synchronously BEFORE performing network I/O
  /// so callers can invoke this with `unawaited(...)` right before `startSession(...)`
  /// without ever racing or blocking the next track's startup.
  Future<void> finishSession(Duration finalPosition) async {
    final shouldSend =
        _hasOpenSegment && _canReport && _totalActive >= minFinalReportActive;
    Uri? startUri;
    Uri? watchtimeUri;

    if (shouldSend) {
      final track = _activeTrack;
      final tracking = _activeTracking;
      final cpn = _sessionCpn;
      if (track != null && tracking != null && cpn != null) {
        final endPos = finalPosition >= _segmentStart
            ? finalPosition
            : _lastPosition;
        if (!_startReported && _totalActive >= startReportThreshold) {
          _startReported = true;
          startUri = buildStartPingUri(
            baseUrl: tracking.videostatsPlaybackUrl,
            cpn: cpn,
            videoId: track.videoId,
            trackDuration: track.duration,
            currentPosition: endPos,
            clientName: _config.browseIdentity.clientName,
            clientVersion: _config.browseIdentity.clientVersion,
          );
        }
        if (endPos > _segmentStart) {
          final wallStart = _sessionWallStart ?? _now().toUtc();
          final elapsed = _now().toUtc().difference(wallStart);
          watchtimeUri = buildWatchtimePingUri(
            baseUrl: tracking.videostatsWatchtimeUrl,
            cpn: cpn,
            videoId: track.videoId,
            trackDuration: track.duration,
            segmentStart: _segmentStart,
            segmentEnd: endPos,
            currentPosition: endPos,
            realTimeElapsed: elapsed.isNegative ? Duration.zero : elapsed,
            isFinal: true,
            state: 'paused',
            clientName: _config.browseIdentity.clientName,
            clientVersion: _config.browseIdentity.clientVersion,
          );
        }
      }
    }

    _resetSession();

    if (startUri != null) {
      final ok = await _sendGetDetached(startUri);
      if (ok) _startPingsSent++;
    }
    if (watchtimeUri != null) {
      final ok = await _sendGetDetached(watchtimeUri);
      if (ok) _watchtimePingsSent++;
    }
  }

  void dispose() {
    _disposed = true;
    _resetSession();
  }

  void _resetSession() {
    _activeTrack = null;
    _activeTracking = null;
    _sessionCpn = null;
    _sessionWallStart = null;
    _totalActive = Duration.zero;
    _activeSinceLastWatchtime = Duration.zero;
    _segmentStart = Duration.zero;
    _lastPosition = Duration.zero;
    _hasOpenSegment = false;
    _startReported = false;
    _firstWatchtimeReported = false;
  }

  Future<void> _sendStartPing({required Duration currentPosition}) async {
    final track = _activeTrack;
    final tracking = _activeTracking;
    final cpn = _sessionCpn;
    if (track == null || tracking == null || cpn == null) return;

    final uri = buildStartPingUri(
      baseUrl: tracking.videostatsPlaybackUrl,
      cpn: cpn,
      videoId: track.videoId,
      trackDuration: track.duration,
      currentPosition: currentPosition,
      clientName: _config.browseIdentity.clientName,
      clientVersion: _config.browseIdentity.clientVersion,
    );
    if (uri == null) return;

    final ok = await _sendGet(uri);
    if (ok) {
      _startPingsSent++;
    }
  }

  Future<void> _sendWatchtimePing({
    required Duration endPosition,
    required bool isFinal,
    required String state,
  }) async {
    final track = _activeTrack;
    final tracking = _activeTracking;
    final cpn = _sessionCpn;
    if (track == null || tracking == null || cpn == null) return;
    if (endPosition <= _segmentStart) return;

    final wallStart = _sessionWallStart ?? _now().toUtc();
    final elapsed = _now().toUtc().difference(wallStart);

    final uri = buildWatchtimePingUri(
      baseUrl: tracking.videostatsWatchtimeUrl,
      cpn: cpn,
      videoId: track.videoId,
      trackDuration: track.duration,
      segmentStart: _segmentStart,
      segmentEnd: endPosition,
      currentPosition: endPosition,
      realTimeElapsed: elapsed.isNegative ? Duration.zero : elapsed,
      isFinal: isFinal,
      state: state,
      clientName: _config.browseIdentity.clientName,
      clientVersion: _config.browseIdentity.clientVersion,
    );
    if (uri == null) return;

    final ok = await _sendGet(uri);
    if (ok) {
      _watchtimePingsSent++;
    }
  }

  Future<bool> _sendGet(Uri uri) async {
    if (!_canReport) return false;
    return _sendGetDetached(uri);
  }

  Future<bool> _sendGetDetached(Uri uri) async {
    if (_disposed || !_isEnabled() || !_auth.isAuthenticated) return false;
    final headers = <String, String>{
      'User-Agent': _config.browseIdentity.userAgent,
      if (_config.browseIdentity.origin != null)
        'Origin': _config.browseIdentity.origin!,
      if (_config.browseIdentity.referer != null)
        'Referer': _config.browseIdentity.referer!,
      ..._auth.buildHeaders(origin: _config.musicOrigin),
    };
    try {
      final res = await _httpClient
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 6));
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      // Best-effort: fail silently when offline or rate-limited.
      return false;
    }
  }

  static double _clampNonNegativeSeconds(Duration d) {
    final ms = d.inMilliseconds;
    return ms <= 0 ? 0.0 : ms / 1000.0;
  }

  static String _formatSeconds(double seconds) {
    final fixed = seconds.toStringAsFixed(3);
    var trimmed = fixed.replaceFirst(RegExp(r'0+$'), '');
    if (trimmed.endsWith('.')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
