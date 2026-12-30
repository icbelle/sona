/// Sleep Timer state controller (`countdown` with smooth 5-second fade-out &
/// volume preservation, plus `endOfTrack` pause without advancing).
///
/// Ownership: `lib/state/`. Foundation-only reactivity (`ChangeNotifier`).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/state/models/sleep_timer.dart';

final class SleepTimerState extends ChangeNotifier {
  SleepTimerState({
    DateTime Function()? now,
    this.fadeOutDuration = defaultFadeOutDuration,
    this.countdownTickInterval = const Duration(seconds: 1),
    this.fadeTickInterval = const Duration(milliseconds: 100),
    bool Function()? isPlaying,
    this._onApplyFadeFactor,
    this._onRestoreFadeVolume,
    this._onCountdownExpired,
    this._onEndOfTrackModeChanged,
  }) : _now = now ?? DateTime.now,
       _isPlaying = isPlaying ?? (() => false);

  static const Duration defaultFadeOutDuration = Duration(seconds: 5);
  static const int minCustomMinutes = 5;
  static const int maxCustomMinutes = 180;
  static const List<int> presetMinutes = [15, 30, 45, 60];

  final DateTime Function() _now;
  final Duration fadeOutDuration;
  final Duration countdownTickInterval;
  final Duration fadeTickInterval;
  final bool Function() _isPlaying;
  final Future<void> Function(double factor01)? _onApplyFadeFactor;
  final Future<void> Function()? _onRestoreFadeVolume;
  final Future<void> Function()? _onCountdownExpired;
  final Future<void> Function(bool enabled)? _onEndOfTrackModeChanged;

  SleepTimerSnapshot _snapshot = SleepTimerSnapshot.off;
  Duration _activeFadeDuration = defaultFadeOutDuration;
  Timer? _tickTimer;
  int _generation = 0;
  bool _fadeApplied = false;
  bool _disposed = false;

  SleepTimerSnapshot get snapshot => _snapshot;
  bool get isActive => _snapshot.isActive;
  bool get isCountdown => _snapshot.isCountdown;
  bool get isEndOfTrack => _snapshot.isEndOfTrack;
  Duration get remaining => _snapshot.remaining;
  int get selectedCustomMinutes => _snapshot.selectedCustomMinutes;

  /// Updates the custom picker selection (5–180 min) without starting a timer.
  void setCustomMinutes(int minutes) {
    if (_disposed) return;
    final clamped = minutes.clamp(minCustomMinutes, maxCustomMinutes);
    if (clamped == _snapshot.selectedCustomMinutes) return;
    _snapshot = _snapshot.copyWith(selectedCustomMinutes: clamped);
    notifyListeners();
  }

  /// Starts (or replaces) a timed sleep countdown. Independent of track changes.
  Future<void> startCountdown(Duration duration) async {
    if (_disposed) return;
    final safeDuration = duration < const Duration(seconds: 1)
        ? const Duration(seconds: 1)
        : duration;

    final wasEndOfTrack = _snapshot.isEndOfTrack;
    final wasFading = _fadeApplied || _snapshot.isFadingOut;
    _stopTickTimer();
    final gen = ++_generation;

    if (wasFading) {
      _fadeApplied = false;
      await _onRestoreFadeVolume?.call();
      if (_disposed || gen != _generation) return;
    }

    _activeFadeDuration =
        fadeOutDuration > Duration.zero && safeDuration < fadeOutDuration
        ? safeDuration
        : fadeOutDuration;

    final endsAt = _now().add(safeDuration);
    final enteringFade =
        _activeFadeDuration > Duration.zero &&
        safeDuration <= _activeFadeDuration;

    _snapshot = SleepTimerSnapshot(
      mode: SleepTimerMode.countdown,
      remaining: safeDuration,
      endsAt: endsAt,
      isFadingOut: enteringFade,
      selectedCustomMinutes: _snapshot.selectedCustomMinutes,
    );
    notifyListeners();

    if (wasEndOfTrack) {
      await _onEndOfTrackModeChanged?.call(false);
      if (_disposed || gen != _generation) return;
    }

    _scheduleNextTick(gen);
  }

  /// Extends an active countdown by [delta] (e.g. `+5 min`), restoring volume
  /// immediately if the timer had already entered the final fade-out window.
  Future<void> extendBy(Duration delta) async {
    if (_disposed || !_snapshot.isCountdown || delta <= Duration.zero) return;
    final currentEndsAt = _snapshot.endsAt;
    if (currentEndsAt == null) return;

    final now = _now();
    final currentRemaining = currentEndsAt.difference(now);
    final baseRemaining = currentRemaining > Duration.zero
        ? currentRemaining
        : Duration.zero;
    final nextRemaining = baseRemaining + delta;
    final nextEndsAt = now.add(nextRemaining);

    _stopTickTimer();
    final gen = ++_generation;

    if (nextRemaining > fadeOutDuration) {
      _activeFadeDuration = fadeOutDuration;
    }
    final stillFading =
        _activeFadeDuration > Duration.zero &&
        nextRemaining <= _activeFadeDuration;

    if (!stillFading && (_fadeApplied || _snapshot.isFadingOut)) {
      _fadeApplied = false;
      await _onRestoreFadeVolume?.call();
      if (_disposed || gen != _generation) return;
    }

    _snapshot = _snapshot.copyWith(
      remaining: nextRemaining,
      endsAt: nextEndsAt,
      isFadingOut: stillFading,
    );
    notifyListeners();
    _scheduleNextTick(gen);
  }

  /// Activates "End of track" mode: pauses cleanly when the current song ends
  /// without advancing to the next queue item.
  Future<void> startEndOfTrack() async {
    if (_disposed) return;
    final wasFading = _fadeApplied || _snapshot.isFadingOut;
    _stopTickTimer();
    final gen = ++_generation;

    if (wasFading) {
      _fadeApplied = false;
      await _onRestoreFadeVolume?.call();
      if (_disposed || gen != _generation) return;
    }

    _snapshot = SleepTimerSnapshot(
      mode: SleepTimerMode.endOfTrack,
      remaining: Duration.zero,
      endsAt: null,
      isFadingOut: false,
      selectedCustomMinutes: _snapshot.selectedCustomMinutes,
    );
    notifyListeners();
    await _onEndOfTrackModeChanged?.call(true);
  }

  /// Cancels any active sleep timer and immediately restores volume if fading.
  Future<void> cancel() async {
    if (_disposed) return;
    if (!_snapshot.isActive && !_fadeApplied) return;
    final wasFading = _fadeApplied || _snapshot.isFadingOut;
    final wasEndOfTrack = _snapshot.isEndOfTrack;
    _stopTickTimer();
    final gen = ++_generation;
    _fadeApplied = false;

    _snapshot = SleepTimerSnapshot(
      mode: SleepTimerMode.off,
      remaining: Duration.zero,
      endsAt: null,
      isFadingOut: false,
      selectedCustomMinutes: _snapshot.selectedCustomMinutes,
    );
    notifyListeners();

    if (wasFading) {
      await _onRestoreFadeVolume?.call();
      if (_disposed || gen != _generation) return;
    }
    if (wasEndOfTrack) {
      await _onEndOfTrackModeChanged?.call(false);
    }
  }

  /// Invoked by [PlaybackState] when a track finishes naturally.
  /// Returns `true` when "End of track" mode intercepted the completion and
  /// cleared the timer (caller must pause instead of advancing).
  Future<bool> handleTrackEnded() async {
    if (_disposed || !_snapshot.isEndOfTrack) return false;
    _stopTickTimer();
    _generation++;
    _fadeApplied = false;
    _snapshot = SleepTimerSnapshot(
      mode: SleepTimerMode.off,
      remaining: Duration.zero,
      endsAt: null,
      isFadingOut: false,
      selectedCustomMinutes: _snapshot.selectedCustomMinutes,
    );
    notifyListeners();
    return true;
  }

  /// Advances one tick manually (or automatically from the internal [Timer]).
  /// Useful for deterministic clock-driven unit tests as well as live ticking.
  @visibleForTesting
  Future<void> tickNow() async {
    await _onTick(_generation);
  }

  void _stopTickTimer() {
    _tickTimer?.cancel();
    _tickTimer = null;
  }

  void _scheduleNextTick(int generation) {
    _stopTickTimer();
    if (_disposed ||
        generation != _generation ||
        !_snapshot.isCountdown ||
        _snapshot.endsAt == null) {
      return;
    }
    final remaining = _snapshot.endsAt!.difference(_now());
    if (remaining <= Duration.zero) {
      unawaited(_onTick(generation));
      return;
    }

    Duration delay;
    if (_activeFadeDuration > Duration.zero &&
        remaining <= _activeFadeDuration) {
      delay = remaining < fadeTickInterval ? remaining : fadeTickInterval;
    } else {
      final untilFade = _activeFadeDuration > Duration.zero
          ? remaining - _activeFadeDuration
          : remaining;
      delay = untilFade < countdownTickInterval
          ? untilFade
          : countdownTickInterval;
    }
    if (delay < const Duration(milliseconds: 10)) {
      delay = const Duration(milliseconds: 10);
    }

    _tickTimer = Timer(delay, () {
      unawaited(_onTick(generation));
    });
  }

  Future<void> _onTick(int generation) async {
    if (_disposed || generation != _generation || !_snapshot.isCountdown) {
      return;
    }
    final endsAt = _snapshot.endsAt;
    if (endsAt == null) return;

    final remaining = endsAt.difference(_now());
    if (remaining <= Duration.zero) {
      _stopTickTimer();
      final expireGen = ++_generation;
      final hadFade = _fadeApplied;
      _fadeApplied = false;
      _snapshot = SleepTimerSnapshot(
        mode: SleepTimerMode.off,
        remaining: Duration.zero,
        endsAt: null,
        isFadingOut: false,
        selectedCustomMinutes: _snapshot.selectedCustomMinutes,
      );
      notifyListeners();

      if (_onCountdownExpired != null) {
        await _onCountdownExpired();
      } else if (hadFade) {
        await _onRestoreFadeVolume?.call();
      }
      if (_disposed || expireGen != _generation) return;
      return;
    }

    final inFadeWindow =
        _activeFadeDuration > Duration.zero && remaining <= _activeFadeDuration;

    if (inFadeWindow && _isPlaying()) {
      final factor =
          (remaining.inMilliseconds / _activeFadeDuration.inMilliseconds)
              .clamp(0.0, 1.0)
              .toDouble();
      _fadeApplied = true;
      await _onApplyFadeFactor?.call(factor);
      if (_disposed || generation != _generation) return;
    }

    _snapshot = _snapshot.copyWith(
      remaining: remaining,
      isFadingOut: inFadeWindow,
    );
    notifyListeners();
    _scheduleNextTick(generation);
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _stopTickTimer();
    super.dispose();
  }
}
