/// Smooth scrub bar (4px track, white fill turning accent on hover, hover knob, monospace timestamps).
///
/// Ownership: `lib/ui/widgets/`. NEVER imports `lib/core/`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/playback_state.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/widgets/visual_effects_preferences.dart';

/// Lifecycle- and Performance-Mode-aware builder for seek bars and progress
/// strips listening to [PlaybackState].
///
/// Prevents high-frequency `libmpv` position/buffer updates from forcing
/// 30–60 FPS full-window D3D11 GPU swapchain presents on Windows:
/// - **Hidden / minimized (`hidden`, `paused`, `detached`)**: 0 repaints.
/// - **Unfocused (`inactive`)** when Performance Mode or "Pause animations when
///   unfocused" is enabled: 0 repaints (snaps immediately upon refocus).
/// - **Focused in Performance Mode**: updates once per displayed second (`1 Hz`)
///   plus immediate updates on track/phase/duration changes or seeks.
/// - **Focused in Normal Mode**: updates at most every `250 ms` (`4 Hz`) plus
///   immediate updates on structural changes or seeks.
final class LivePlaybackProgressBuilder extends StatefulWidget {
  const LivePlaybackProgressBuilder({
    super.key,
    required this.playback,
    required this.builder,
    @visibleForTesting this.now,
    @visibleForTesting this.enforceThrottleForTest,
  });

  final PlaybackState playback;
  final Widget Function(BuildContext context, PlaybackSnapshot snapshot)
  builder;
  final DateTime Function()? now;
  final bool? enforceThrottleForTest;

  static const Duration normalThrottleInterval = Duration(milliseconds: 250);
  static const Duration unfocusedThrottleInterval = Duration(seconds: 1);
  static const Duration bufferedThrottleInterval = Duration(milliseconds: 500);
  static const Duration seekJumpThreshold = Duration(milliseconds: 1200);

  @override
  State<LivePlaybackProgressBuilder> createState() =>
      _LivePlaybackProgressBuilderState();
}

final class _LivePlaybackProgressBuilderState
    extends State<LivePlaybackProgressBuilder>
    with WidgetsBindingObserver {
  late PlaybackSnapshot _rendered;
  DateTime _lastRenderAt = DateTime.fromMillisecondsSinceEpoch(0);
  AppLifecycleState? _lifecycleState;
  bool _performanceMode = false;
  bool _pauseWhenUnfocused = true;
  bool _tickerEnabled = true;

  bool get _throttleActive =>
      widget.enforceThrottleForTest ??
      (WidgetsBinding.instance is WidgetsFlutterBinding);

  DateTime _now() => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _lifecycleState = WidgetsBinding.instance.lifecycleState;
    _rendered = widget.playback.snapshot;
    _lastRenderAt = _now();
    WidgetsBinding.instance.addObserver(this);
    widget.playback.addListener(_onPlaybackChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final prefs = VisualEffectsPreferences.maybeOf(context);
    final nextPerf = prefs?.performanceMode ?? false;
    final nextPauseUnfocused = prefs?.pauseAnimationsWhenUnfocused ?? true;
    final nextTicker = TickerMode.valuesOf(context).enabled;
    final resumedFromPause =
        (!_tickerEnabled && nextTicker) || (_performanceMode && !nextPerf);
    _performanceMode = nextPerf;
    _pauseWhenUnfocused = nextPauseUnfocused;
    _tickerEnabled = nextTicker;
    if (resumedFromPause) {
      _syncIfStale();
    }
  }

  @override
  void didUpdateWidget(covariant LivePlaybackProgressBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.playback, widget.playback)) {
      oldWidget.playback.removeListener(_onPlaybackChanged);
      widget.playback.addListener(_onPlaybackChanged);
      _rendered = widget.playback.snapshot;
      _lastRenderAt = _now();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final prev = _lifecycleState;
    _lifecycleState = state;
    if (state == AppLifecycleState.resumed && prev != state) {
      _syncIfStale();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.playback.removeListener(_onPlaybackChanged);
    super.dispose();
  }

  bool _sameVisualSnapshot(PlaybackSnapshot a, PlaybackSnapshot b) =>
      a.track?.videoId == b.track?.videoId &&
      a.phase == b.phase &&
      a.duration == b.duration &&
      a.position == b.position &&
      a.bufferedPosition == b.bufferedPosition;

  void _syncIfStale() {
    if (!mounted) return;
    final live = widget.playback.snapshot;
    if (_sameVisualSnapshot(_rendered, live)) return;
    setState(() {
      _rendered = live;
      _lastRenderAt = _now();
    });
  }

  void _onPlaybackChanged() {
    if (!mounted) return;
    final live = widget.playback.snapshot;
    if (_sameVisualSnapshot(_rendered, live)) return;

    final structuralChange =
        live.track?.videoId != _rendered.track?.videoId ||
        live.phase != _rendered.phase ||
        live.duration != _rendered.duration;

    // Never repaint while hidden/minimized, offstage (`!TickerMode`), or while
    // unfocused with pause-on-unfocused / Performance Mode active.
    final hiddenByLifecycle =
        _lifecycleState == AppLifecycleState.hidden ||
        _lifecycleState == AppLifecycleState.paused ||
        _lifecycleState == AppLifecycleState.detached;
    if (!_tickerEnabled || hiddenByLifecycle) {
      return;
    }

    final unfocused = _lifecycleState == AppLifecycleState.inactive;
    if (unfocused && (_performanceMode || _pauseWhenUnfocused)) {
      return;
    }

    if (structuralChange) {
      setState(() {
        _rendered = live;
        _lastRenderAt = _now();
      });
      return;
    }

    final posDelta = (live.position - _rendered.position).abs();
    final isSeekJump =
        posDelta >= LivePlaybackProgressBuilder.seekJumpThreshold;
    if (isSeekJump) {
      setState(() {
        _rendered = live;
        _lastRenderAt = _now();
      });
      return;
    }

    if (!_throttleActive) {
      setState(() {
        _rendered = live;
        _lastRenderAt = _now();
      });
      return;
    }

    final now = _now();
    final elapsed = now.difference(_lastRenderAt);

    // Performance Mode or unfocused visible window: tick strictly at 1 Hz
    // (when the visible MM:SS clock second advances).
    if (_performanceMode || unfocused) {
      final secondChanged =
          live.position.inSeconds != _rendered.position.inSeconds;
      if (!secondChanged &&
          elapsed < LivePlaybackProgressBuilder.unfocusedThrottleInterval) {
        return;
      }
      if (!secondChanged && live.position == _rendered.position) {
        // Ignore buffer-only churn in Performance Mode / unfocused state.
        return;
      }
      setState(() {
        _rendered = live;
        _lastRenderAt = now;
      });
      return;
    }

    // Normal focused mode: smooth 4 Hz progress bar (250ms), or buffered jump.
    if (live.position != _rendered.position) {
      if (elapsed < LivePlaybackProgressBuilder.normalThrottleInterval) {
        return;
      }
      setState(() {
        _rendered = live;
        _lastRenderAt = now;
      });
      return;
    }

    // Buffered-only update: only repaint if buffered shifted meaningfully.
    final bufDelta = (live.bufferedPosition - _rendered.bufferedPosition).abs();
    if (bufDelta >= const Duration(seconds: 1) &&
        elapsed >= LivePlaybackProgressBuilder.bufferedThrottleInterval) {
      setState(() {
        _rendered = live;
        _lastRenderAt = now;
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _rendered);
}

final class InteractiveSeekBar extends StatefulWidget {
  const InteractiveSeekBar({
    super.key,
    required this.position,
    required this.duration,
    required this.buffered,
    required this.accentColor,
    required this.onSeek,
    this.compact = false,
    this.showTimestamps = true,
    this.horizontalPadding = 12.0,
    this.trackBoxHeight = 24.0,
    this.enabled = true,
  });

  final Duration position;
  final Duration duration;
  final Duration buffered;
  final Color accentColor;
  final ValueChanged<Duration> onSeek;
  final bool compact;
  final bool showTimestamps;
  final double horizontalPadding;
  final double trackBoxHeight;
  final bool enabled;

  @override
  State<InteractiveSeekBar> createState() => _InteractiveSeekBarState();
}

final class _InteractiveSeekBarState extends State<InteractiveSeekBar> {
  double? _dragFraction;
  double? _hoverFraction;

  bool get _canSeek => widget.enabled && widget.duration.inMilliseconds > 0;

  @override
  void didUpdateWidget(covariant InteractiveSeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_canSeek) {
      _dragFraction = null;
      _hoverFraction = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalMs = widget.duration.inMilliseconds;
    final safeTotalMs = totalMs > 0 ? totalMs : 1;
    final liveFraction = (widget.position.inMilliseconds / safeTotalMs).clamp(
      0.0,
      1.0,
    );
    final fraction = totalMs > 0 ? _dragFraction ?? liveFraction : 0.0;
    final displayMs = fraction * totalMs;
    final bufferedFraction = (widget.buffered.inMilliseconds / safeTotalMs)
        .clamp(0.0, 1.0);
    final canSeek = _canSeek;

    final elapsedText = formatClockDuration(
      Duration(milliseconds: displayMs.round()),
    );
    final totalText = formatClockDuration(widget.duration);

    final previewFraction = canSeek ? _dragFraction ?? _hoverFraction : null;
    final isHot = previewFraction != null;
    final activeColor = isHot ? widget.accentColor : AppColors.textPrimary;
    final trackHeight = isHot ? 6.0 : 4.0;
    final thumbRadius = (isHot || !widget.compact) ? 6.5 : 0.0;
    final horizontalPad = widget.horizontalPadding;

    final pct = (fraction * 100).round();
    final incPct = (pct + 5).clamp(0, 100);
    final decPct = (pct - 5).clamp(0, 100);
    final slider = Semantics(
      container: true,
      slider: true,
      enabled: canSeek,
      value: '$pct%',
      increasedValue: canSeek ? '$incPct%' : null,
      decreasedValue: canSeek ? '$decPct%' : null,
      onIncrease: canSeek
          ? () {
              final next = (displayMs + safeTotalMs * 0.05)
                  .clamp(0.0, safeTotalMs.toDouble())
                  .round();
              widget.onSeek(Duration(milliseconds: next));
            }
          : null,
      onDecrease: canSeek
          ? () {
              final next = (displayMs - safeTotalMs * 0.05)
                  .clamp(0.0, safeTotalMs.toDouble())
                  .round();
              widget.onSeek(Duration(milliseconds: next));
            }
          : null,
      child: SizedBox(
        height: widget.trackBoxHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final boxWidth = constraints.maxWidth;
            final trackWidth = (boxWidth - horizontalPad * 2).clamp(
              0.0,
              double.infinity,
            );
            final fillWidth = trackWidth * fraction;
            final bufWidth = totalMs > 0 ? trackWidth * bufferedFraction : 0.0;
            final thumbCenterX = horizontalPad + fillWidth;

            final canPointSeek = canSeek && trackWidth > 0;
            double fractionAt(double dx) =>
                ((dx - horizontalPad) / trackWidth).clamp(0.0, 1.0);

            void updateHover(double dx) {
              final next = fractionAt(dx);
              if (next != _hoverFraction) {
                setState(() => _hoverFraction = next);
              }
            }

            void updateDrag(double dx) {
              final next = fractionAt(dx);
              setState(() {
                _dragFraction = next;
                if (_hoverFraction != null) _hoverFraction = next;
              });
            }

            return MouseRegion(
              cursor: canPointSeek
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              onEnter: canPointSeek
                  ? (event) => updateHover(event.localPosition.dx)
                  : null,
              onHover: canPointSeek
                  ? (event) => updateHover(event.localPosition.dx)
                  : null,
              onExit: (_) {
                if (_hoverFraction != null) {
                  setState(() => _hoverFraction = null);
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                onTapDown: canPointSeek
                    ? (d) => widget.onSeek(
                        Duration(
                          milliseconds:
                              (fractionAt(d.localPosition.dx) * totalMs)
                                  .round(),
                        ),
                      )
                    : null,
                onHorizontalDragStart: canPointSeek
                    ? (d) => updateDrag(d.localPosition.dx)
                    : null,
                onHorizontalDragUpdate: canPointSeek
                    ? (d) => updateDrag(d.localPosition.dx)
                    : null,
                onHorizontalDragEnd: canPointSeek
                    ? (_) {
                        final targetMs = ((_dragFraction ?? fraction) * totalMs)
                            .round();
                        setState(() => _dragFraction = null);
                        widget.onSeek(Duration(milliseconds: targetMs));
                      }
                    : null,
                onHorizontalDragCancel: canPointSeek
                    ? () => setState(() => _dragFraction = null)
                    : null,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: [
                    // Background track
                    Positioned(
                      left: horizontalPad,
                      right: horizontalPad,
                      child: Container(
                        height: trackHeight,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    // Buffered segment
                    if (bufWidth > 0)
                      Positioned(
                        left: horizontalPad,
                        child: Container(
                          width: bufWidth,
                          height: trackHeight,
                          decoration: BoxDecoration(
                            color: AppColors.textDim.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    // Active played segment (width updates instantaneously for
                    // crisp scrubbing; only the color smoothly transitions on
                    // theme/track changes).
                    if (fillWidth > 0)
                      Positioned(
                        left: horizontalPad,
                        child: TweenAnimationBuilder<Color?>(
                          tween: ColorTween(end: activeColor),
                          duration: AppTheme.effectiveAccentControlDuration(
                            disableAnimations: MediaQuery.disableAnimationsOf(
                              context,
                            ),
                          ),
                          curve: Curves.easeInOutCubic,
                          builder: (context, animatedColor, _) => Container(
                            width: fillWidth,
                            height: trackHeight,
                            decoration: BoxDecoration(
                              color: animatedColor ?? activeColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    // Hover/active thumb
                    if (thumbRadius > 0)
                      Positioned(
                        left: (thumbCenterX - thumbRadius).clamp(
                          0.0,
                          (boxWidth - thumbRadius * 2).clamp(
                            0.0,
                            double.infinity,
                          ),
                        ),
                        child: Container(
                          width: thumbRadius * 2,
                          height: thumbRadius * 2,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.textPrimary,
                            boxShadow: [
                              BoxShadow(
                                color: widget.accentColor.withValues(
                                  alpha: isHot ? 0.35 : 0.0,
                                ),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (previewFraction != null && trackWidth > 0) ...[
                      Positioned(
                        left: horizontalPad + trackWidth * previewFraction - 1,
                        child: IgnorePointer(
                          child: SizedBox(
                            width: 2,
                            height: 10,
                            child: ColoredBox(
                              color: Colors.white.withValues(alpha: 0.40),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        left: horizontalPad,
                        right: horizontalPad,
                        // The local stack paints above the track without adding
                        // a hit target or a node to the accessibility tree.
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: CustomSingleChildLayout(
                              delegate: _SeekPreviewPosition(
                                fraction: previewFraction,
                                trackHeight: trackHeight,
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF16161B),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppColors.borderHover,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black38,
                                      blurRadius: 6,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    formatClockDuration(
                                      Duration(
                                        milliseconds:
                                            (totalMs * previewFraction).round(),
                                      ),
                                      showHours: widget.duration.inHours >= 1,
                                    ),
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: AppTheme.tabularNums,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );

    if (!widget.showTimestamps) {
      return RepaintBoundary(child: slider);
    }

    if (widget.compact) {
      return RepaintBoundary(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 34),
              child: Text(
                elapsedText,
                textAlign: TextAlign.right,
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(
                  fontSize: 11,
                  fontFeatures: AppTheme.tabularNums,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            Expanded(child: slider),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 34),
              child: Text(
                totalText,
                textAlign: TextAlign.left,
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(
                  fontSize: 11,
                  fontFeatures: AppTheme.tabularNums,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          slider,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  elapsedText,
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontSize: 12,
                    fontFeatures: AppTheme.tabularNums,
                    color: AppColors.textMuted,
                  ),
                ),
                Text(
                  totalText,
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontSize: 12,
                    fontFeatures: AppTheme.tabularNums,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _SeekPreviewPosition extends SingleChildLayoutDelegate {
  const _SeekPreviewPosition({
    required this.fraction,
    required this.trackHeight,
  });

  final double fraction;
  final double trackHeight;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: constraints.maxWidth);

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    (size.width * fraction - childSize.width / 2).clamp(
      0.0,
      size.width - childSize.width,
    ),
    (size.height - trackHeight) / 2 - 10 - childSize.height,
  );

  @override
  bool shouldRelayout(covariant _SeekPreviewPosition oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.trackHeight != trackHeight;
}
