/// Immutable sleep timer value models and badge/clock formatters.
///
/// Ownership: `lib/state/models/`. Pure Dart / Foundation-only; zero UI imports.
library;

import 'package:flutter/foundation.dart';

enum SleepTimerMode { off, countdown, endOfTrack }

@immutable
final class SleepTimerSnapshot {
  const SleepTimerSnapshot({
    this.mode = SleepTimerMode.off,
    this.remaining = Duration.zero,
    this.endsAt,
    this.isFadingOut = false,
    this.selectedCustomMinutes = 25,
  });

  static const SleepTimerSnapshot off = SleepTimerSnapshot();

  final SleepTimerMode mode;
  final Duration remaining;
  final DateTime? endsAt;
  final bool isFadingOut;
  final int selectedCustomMinutes;

  bool get isActive => mode != SleepTimerMode.off;
  bool get isCountdown => mode == SleepTimerMode.countdown;
  bool get isEndOfTrack => mode == SleepTimerMode.endOfTrack;

  /// Formats [remaining] as `M:SS` (under 1 hour) or `H:MM:SS` (1 hour+).
  static String formatCountdownClock(Duration remaining) {
    final totalSeconds = remaining.inMilliseconds <= 0
        ? 0
        : (remaining.inMilliseconds / 1000).ceil();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final mm = minutes.toString().padLeft(2, '0');
      return '$hours:$mm:$ss';
    }
    return '$minutes:$ss';
  }

  /// Formats the local wall-clock time at which playback will pause (24-hour
  /// `HH:mm`, e.g. `03:47`).
  static String formatStopClockTime(DateTime endsAt) {
    final local = endsAt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Compact badge text shown in the crescent moon's upper-right nook:
  /// - `< 1 min` -> `'<1'`
  /// - `1–99 min` -> `'1'`..`'99'` (e.g. `'15'`, `'45'`, `'60'`)
  /// - `>= 100 min` -> abbreviated hours using [hourSuffix] (e.g. `'2s'`, `'2h'`, `'2ч'`)
  /// Returns `null` when off or in `endOfTrack` mode (which renders a mini track-end icon).
  static String? formatBadgeText(
    SleepTimerSnapshot snapshot, {
    required String hourSuffix,
  }) {
    if (!snapshot.isCountdown) return null;
    final totalSeconds = snapshot.remaining.inMilliseconds <= 0
        ? 0
        : (snapshot.remaining.inMilliseconds / 1000).ceil();
    if (totalSeconds < 60) return '<1';
    final minutes = totalSeconds ~/ 60;
    if (minutes < 100) return '$minutes';
    final hours = (minutes / 60).round().clamp(2, 99);
    return '$hours$hourSuffix';
  }

  SleepTimerSnapshot copyWith({
    SleepTimerMode? mode,
    Duration? remaining,
    DateTime? endsAt,
    bool clearEndsAt = false,
    bool? isFadingOut,
    int? selectedCustomMinutes,
  }) {
    return SleepTimerSnapshot(
      mode: mode ?? this.mode,
      remaining: remaining ?? this.remaining,
      endsAt: clearEndsAt ? null : (endsAt ?? this.endsAt),
      isFadingOut: isFadingOut ?? this.isFadingOut,
      selectedCustomMinutes:
          selectedCustomMinutes ?? this.selectedCustomMinutes,
    );
  }
}
