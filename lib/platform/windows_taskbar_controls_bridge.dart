/// Windows Taskbar thumbnail toolbar bridge (`ITaskbarList3` Previous / Play-Pause / Next).
///
/// Syncs playback transport state and localized button tooltips over the
/// `sona/taskbar_controls` MethodChannel and routes taskbar thumbnail button
/// clicks back into [AppState].
///
/// Ownership: `lib/platform/`.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';

final class WindowsTaskbarControlsBridge {
  WindowsTaskbarControlsBridge({required this.appState, MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('sona/taskbar_controls');

  final AppState appState;
  final MethodChannel _channel;
  bool _attached = false;
  bool _disposed = false;
  String? _lastSignature;

  /// Attaches playback/queue/settings listeners and pushes initial toolbar state.
  void attach() {
    if (_disposed || _attached) return;
    _attached = true;
    _channel.setMethodCallHandler(_handleNativeCall);
    appState.playback.transport.addListener(_syncState);
    appState.queue.addListener(_syncState);
    appState.settings.addListener(_syncState);
    _syncState();
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (_disposed || call.method != 'onTaskbarAction') return null;
    final action = call.arguments;
    if (action is! String) return null;
    switch (action) {
      case 'previous':
        unawaited(appState.queue.previous());
      case 'playPause':
        unawaited(appState.togglePlayPauseOrResumeLast());
      case 'next':
        unawaited(appState.queue.next());
    }
    return null;
  }

  void _syncState() {
    if (_disposed || !_attached) return;

    final pb = appState.playback.snapshot;
    final q = appState.queue.snapshot;
    final settings = appState.settings;
    final strings = AppStrings.ofCode(settings.localeCode);

    final track = pb.track ?? q.currentItem?.track;
    final hasTrack = track != null;
    final isPlaying = pb.phase == PlaybackPhase.playing;
    final canPlayPause = hasTrack || settings.hasSignedInSession;
    final canSkip = hasTrack || q.items.isNotEmpty;

    final prevTooltip = strings.globalHotkeysActionLabel('previousTrack');
    final playPauseTooltip = isPlaying ? strings.pause : strings.playAction;
    final nextTooltip = strings.globalHotkeysActionLabel('nextTrack');

    final thumbnailTooltip = track == null
        ? 'Sona'
        : () {
            final artist = track.artistLabel.trim();
            final title = track.title.trim();
            if (title.isEmpty) return 'Sona';
            return artist.isNotEmpty ? '$title — $artist' : title;
          }();

    final signature =
        '$isPlaying|$canSkip|$canPlayPause|$canSkip|'
        '$prevTooltip|$playPauseTooltip|$nextTooltip|$thumbnailTooltip';
    if (signature == _lastSignature) return;
    _lastSignature = signature;

    unawaited(
      _pushState({
        'isPlaying': isPlaying,
        'canPrevious': canSkip,
        'canPlayPause': canPlayPause,
        'canNext': canSkip,
        'prevTooltip': prevTooltip,
        'playPauseTooltip': playPauseTooltip,
        'nextTooltip': nextTooltip,
        'thumbnailTooltip': thumbnailTooltip,
      }),
    );
  }

  Future<void> _pushState(Map<String, Object> payload) async {
    try {
      await _channel.invokeMethod<void>('updateState', payload);
    } on MissingPluginException {
      // Non-Windows or headless tests without native runner.
    } on PlatformException {
      // Best-effort UI sync.
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_attached) {
      _attached = false;
      appState.playback.transport.removeListener(_syncState);
      appState.queue.removeListener(_syncState);
      appState.settings.removeListener(_syncState);
      _channel.setMethodCallHandler(null);
    }
  }
}
