import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/sleep_timer_state.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';

/// Opens the anchored obsidian Sleep Timer control popover near [globalPosition]
/// (or above [anchor] when provided). Dismisses cleanly on `Esc` or outside tap.
Future<void> showSleepTimerPopover({
  required BuildContext context,
  required AppState appState,
  required AppStrings strings,
  required Color accentColor,
  Offset? globalPosition,
  RenderBox? anchor,
}) async {
  if (!context.mounted) return;
  final navigator = Navigator.of(context);
  final reduced =
      appState.settings.performanceMode ||
      MediaQuery.disableAnimationsOf(context);
  await navigator.push<void>(
    _SleepTimerPopoverRoute(
      anchor: anchor,
      globalPosition: globalPosition,
      appState: appState,
      strings: strings,
      accentColor: accentColor,
      reduced: reduced,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    ),
  );
}

/// Compact crescent-moon sleep timer trigger with a high-contrast miniature
/// corner badge (`15`, `<1`, `2s`/`2h`, or track-end glyph) and an anchored
/// obsidian control popover.
final class SleepTimerButton extends StatefulWidget {
  const SleepTimerButton({
    super.key,
    required this.appState,
    required this.strings,
    required this.accentColor,
    this.surfaceColor = AppColors.bg,
    this.width = 34,
    this.height = 26,
  });

  final AppState appState;
  final AppStrings strings;
  final Color accentColor;
  final Color surfaceColor;
  final double width;
  final double height;

  @override
  State<SleepTimerButton> createState() => _SleepTimerButtonState();
}

final class _SleepTimerButtonState extends State<SleepTimerButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _popoverOpen = false;

  String _tooltipFor(SleepTimerSnapshot snap) {
    if (snap.isCountdown) {
      return widget.strings.sleepTimerTooltipRemaining(
        SleepTimerSnapshot.formatCountdownClock(snap.remaining),
      );
    }
    if (snap.isEndOfTrack) {
      return widget.strings.sleepTimerTooltipEndOfTrack;
    }
    return widget.strings.sleepTimerTitle;
  }

  Future<void> _openPopover() async {
    if (_popoverOpen || !mounted) return;
    final anchor = context.findRenderObject() as RenderBox?;
    if (anchor == null || !anchor.hasSize) return;
    final navigator = Navigator.of(context);
    final reduced =
        widget.appState.settings.performanceMode ||
        MediaQuery.disableAnimationsOf(context);
    setState(() => _popoverOpen = true);
    try {
      await navigator.push<void>(
        _SleepTimerPopoverRoute(
          anchor: anchor,
          appState: widget.appState,
          strings: widget.strings,
          accentColor: widget.accentColor,
          reduced: reduced,
          barrierLabel: MaterialLocalizations.of(context)
              .modalBarrierDismissLabel,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _popoverOpen = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState.sleepTimer,
      builder: (context, _) {
        final snap = widget.appState.sleepTimer.snapshot;
        final active = snap.isActive;
        final badgeText = SleepTimerSnapshot.formatBadgeText(
          snap,
          hourSuffix: widget.strings.sleepTimerBadgeHourSuffix,
        );
        final tooltip = _tooltipFor(snap);
        final disableAnim =
            widget.appState.settings.performanceMode ||
            MediaQuery.disableAnimationsOf(context);

        final iconColor = active
            ? widget.accentColor
            : ((_hovered || _popoverOpen)
                  ? AppColors.iconHover
                  : AppColors.iconMuted);
        final onAccent = AppColors.onAccent(widget.accentColor);
        final bgColor = _pressed
            ? Colors.white.withValues(alpha: 0.14)
            : ((_hovered || _popoverOpen)
                  ? Colors.white.withValues(alpha: 0.09)
                  : Colors.transparent);

        return Semantics(
          container: true,
          button: true,
          label: tooltip,
          child: Tooltip(
            message: tooltip,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() {
                _hovered = false;
                _pressed = false;
              }),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _openPopover,
                onTapDown: (_) => setState(() => _pressed = true),
                onTapCancel: () => setState(() => _pressed = false),
                onTapUp: (_) => setState(() => _pressed = false),
                child: AnimatedContainer(
                  key: const Key('sleep_timer_button'),
                  duration: disableAnim
                      ? Duration.zero
                      : const Duration(milliseconds: 120),
                  width: widget.width,
                  height: widget.height,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: bgColor,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Transform.translate(
                        offset: active ? const Offset(-2.5, 1.0) : Offset.zero,
                        child: Icon(
                          active
                              ? SonaIcons.sleepTimerActive
                              : SonaIcons.sleepTimer,
                          key: ValueKey<bool>(active),
                          size: 17.5,
                          color: iconColor,
                        ),
                      ),
                      if (active)
                        Positioned(
                          top: -2,
                          right: -1,
                          child: IgnorePointer(
                            child: Container(
                              key: const Key('sleep_timer_badge'),
                              constraints: const BoxConstraints(
                                minWidth: 15,
                                minHeight: 13,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: widget.accentColor,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: widget.surfaceColor,
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: snap.isEndOfTrack
                                  ? Icon(
                                      SonaIcons.sleepTimerEndOfTrack,
                                      key: const Key(
                                        'sleep_timer_badge_end_of_track',
                                      ),
                                      size: 8.5,
                                      color: onAccent,
                                    )
                                  : Text(
                                      badgeText ?? '',
                                      key: const Key('sleep_timer_badge_text'),
                                      maxLines: 1,
                                      softWrap: false,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        height: 1.05,
                                        letterSpacing: -0.2,
                                        fontFeatures: AppTheme.tabularNums,
                                        color: onAccent,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

final class _SleepTimerPopoverRoute extends PopupRoute<void> {
  _SleepTimerPopoverRoute({
    this.anchor,
    this.globalPosition,
    required this.appState,
    required this.strings,
    required this.accentColor,
    required this.reduced,
    required this.barrierLabel,
  });

  final RenderBox? anchor;
  final Offset? globalPosition;
  final AppState appState;
  final AppStrings strings;
  final Color accentColor;
  final bool reduced;

  @override
  final String barrierLabel;

  @override
  Color get barrierColor => Colors.transparent;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration =>
      reduced ? Duration.zero : const Duration(milliseconds: 160);

  @override
  Duration get reverseTransitionDuration =>
      reduced ? Duration.zero : const Duration(milliseconds: 110);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final overlay = navigator?.overlay?.context.findRenderObject();
        Rect rect;
        final box = anchor;
        if (box != null && box.attached && box.hasSize) {
          rect = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
        } else if (globalPosition != null) {
          final overlayBox = overlay is RenderBox ? overlay : null;
          final local = overlayBox != null
              ? overlayBox.globalToLocal(globalPosition!)
              : globalPosition!;
          rect = Rect.fromLTWH(local.dx, local.dy, 1, 1);
        } else {
          rect = Rect.fromLTWH(
            constraints.maxWidth / 2,
            constraints.maxHeight - 84,
            1,
            1,
          );
        }
        const desiredWidth = 276.0;
        final width = math.min(desiredWidth, constraints.maxWidth - 16.0);
        final left = (rect.center.dx - width / 2.0)
            .clamp(8.0, math.max(8.0, constraints.maxWidth - width - 8.0))
            .toDouble();
        final openAbove = rect.top > constraints.maxHeight * 0.45;
        final bottom = (constraints.maxHeight - rect.top + 10.0)
            .clamp(8.0, math.max(8.0, constraints.maxHeight - 80.0))
            .toDouble();
        final top = (rect.bottom + 8.0)
            .clamp(8.0, math.max(8.0, constraints.maxHeight - 160.0))
            .toDouble();
        final maxHeight = openAbove
            ? math.max(120.0, rect.top - 18.0)
            : math.max(120.0, constraints.maxHeight - top - 16.0);
        final motion = animation.drive(CurveTween(curve: Curves.easeOutCubic));

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(context).maybePop(),
          },
          child: Focus(
            autofocus: true,
            child: Stack(
              children: [
                Positioned(
                  left: left,
                  top: openAbove ? null : top,
                  bottom: openAbove ? bottom : null,
                  width: width,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxHeight),
                    child: FadeTransition(
                      opacity: motion,
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.96,
                          end: 1.0,
                        ).animate(motion),
                        alignment: openAbove
                            ? Alignment.bottomCenter
                            : Alignment.topCenter,
                        child: _SleepTimerPopoverCard(
                          appState: appState,
                          strings: strings,
                          accentColor: accentColor,
                          onDismiss: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

final class _SleepTimerPopoverCard extends StatelessWidget {
  const _SleepTimerPopoverCard({
    required this.appState,
    required this.strings,
    required this.accentColor,
    required this.onDismiss,
  });

  final AppState appState;
  final AppStrings strings;
  final Color accentColor;
  final VoidCallback onDismiss;

  String _presetLabel(int minutes) {
    if (minutes == 60) return strings.sleepTimerOneHour;
    return strings.sleepTimerPresetMinutes(minutes);
  }

  @override
  Widget build(BuildContext context) {
    final sleepTimer = appState.sleepTimer;
    final onAccent = AppColors.onAccent(accentColor);

    return Material(
      color: Colors.transparent,
      child: Container(
        key: const Key('sleep_timer_popover'),
        decoration: BoxDecoration(
          color: const Color(0xFF141418),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderHover),
          boxShadow: const [
            BoxShadow(
              color: Color(0x99000000),
              blurRadius: 22,
              offset: Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: AnimatedBuilder(
            animation: sleepTimer,
            builder: (context, _) {
              final snap = sleepTimer.snapshot;
              final customMinutes = snap.selectedCustomMinutes;

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    children: [
                      Icon(
                        snap.isActive
                            ? SonaIcons.sleepTimerActive
                            : SonaIcons.sleepTimer,
                        size: 16,
                        color: snap.isActive
                            ? accentColor
                            : AppColors.iconMuted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.sleepTimerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Active timer controls (live countdown / +5 min / Cancel)
                  if (snap.isActive) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.28),
                        ),
                      ),
                      child: snap.isCountdown
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            strings.sleepTimerRemainingLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w500,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            SleepTimerSnapshot.formatCountdownClock(
                                              snap.remaining,
                                            ),
                                            key: const Key(
                                              'sleep_timer_live_countdown',
                                            ),
                                            maxLines: 1,
                                            softWrap: false,
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures:
                                                  AppTheme.tabularNums,
                                              color: accentColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (snap.endsAt != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    strings.sleepTimerStopsAt(
                                      SleepTimerSnapshot.formatStopClockTime(
                                        snap.endsAt!,
                                      ),
                                    ),
                                    key: const Key('sleep_timer_stop_at_label'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      fontFeatures: AppTheme.tabularNums,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _CompactPillButton(
                                        key: const Key(
                                          'sleep_timer_extend_5m_btn',
                                        ),
                                        label: strings.sleepTimerExtendFiveMin,
                                        backgroundColor: accentColor.withValues(
                                          alpha: 0.14,
                                        ),
                                        hoverColor: accentColor.withValues(
                                          alpha: 0.24,
                                        ),
                                        borderColor: accentColor.withValues(
                                          alpha: 0.30,
                                        ),
                                        textColor: accentColor,
                                        onTap: () => unawaited(
                                          sleepTimer.extendBy(
                                            const Duration(minutes: 5),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: _CompactPillButton(
                                        key: const Key(
                                          'sleep_timer_extend_10m_btn',
                                        ),
                                        label: strings.sleepTimerExtendTenMin,
                                        backgroundColor: accentColor.withValues(
                                          alpha: 0.14,
                                        ),
                                        hoverColor: accentColor.withValues(
                                          alpha: 0.24,
                                        ),
                                        borderColor: accentColor.withValues(
                                          alpha: 0.30,
                                        ),
                                        textColor: accentColor,
                                        onTap: () => unawaited(
                                          sleepTimer.extendBy(
                                            const Duration(minutes: 10),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Icon(
                                  SonaIcons.sleepTimerEndOfTrack,
                                  size: 15,
                                  color: accentColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    strings.sleepTimerTooltipEndOfTrack,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: accentColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 6),
                    _CompactActionRow(
                      key: const Key('sleep_timer_cancel_btn'),
                      icon: SonaIcons.close,
                      label: strings.sleepTimerCancel,
                      color: AppColors.danger,
                      onTap: () {
                        unawaited(sleepTimer.cancel());
                        onDismiss();
                      },
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 10),
                  ],

                  // 2x2 Preset grid (15m, 30m, 45m, 1h)
                  Row(
                    children: [
                      Expanded(
                        child: _PresetTile(
                          key: const Key('sleep_timer_preset_15'),
                          label: _presetLabel(15),
                          onTap: () {
                            unawaited(
                              sleepTimer.startCountdown(
                                const Duration(minutes: 15),
                              ),
                            );
                            onDismiss();
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _PresetTile(
                          key: const Key('sleep_timer_preset_30'),
                          label: _presetLabel(30),
                          onTap: () {
                            unawaited(
                              sleepTimer.startCountdown(
                                const Duration(minutes: 30),
                              ),
                            );
                            onDismiss();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: _PresetTile(
                          key: const Key('sleep_timer_preset_45'),
                          label: _presetLabel(45),
                          onTap: () {
                            unawaited(
                              sleepTimer.startCountdown(
                                const Duration(minutes: 45),
                              ),
                            );
                            onDismiss();
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _PresetTile(
                          key: const Key('sleep_timer_preset_60'),
                          label: _presetLabel(60),
                          onTap: () {
                            unawaited(
                              sleepTimer.startCountdown(
                                const Duration(minutes: 60),
                              ),
                            );
                            onDismiss();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // "End of track" mode
                  _CompactActionRow(
                    key: const Key('sleep_timer_end_of_track_btn'),
                    icon: SonaIcons.sleepTimerEndOfTrack,
                    label: strings.sleepTimerEndOfTrack,
                    color: snap.isEndOfTrack
                        ? accentColor
                        : AppColors.textPrimary,
                    selected: snap.isEndOfTrack,
                    accentColor: accentColor,
                    onTap: () {
                      unawaited(sleepTimer.startEndOfTrack());
                      onDismiss();
                    },
                  ),

                  const SizedBox(height: 10),
                  const Divider(height: 1, color: AppColors.border),
                  const SizedBox(height: 10),

                  // Custom duration (5–180 min)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.sleepTimerCustomDuration,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      _StepperIconButton(
                        key: const Key('sleep_timer_custom_dec_btn'),
                        icon: SonaIcons.minus,
                        enabled:
                            customMinutes > SleepTimerState.minCustomMinutes,
                        onTap: () =>
                            sleepTimer.setCustomMinutes(customMinutes - 5),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        child: Text(
                          strings.sleepTimerFormatCustomMinutes(customMinutes),
                          key: const Key('sleep_timer_custom_value'),
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFeatures: AppTheme.tabularNums,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      _StepperIconButton(
                        key: const Key('sleep_timer_custom_inc_btn'),
                        icon: SonaIcons.newPlaylist,
                        enabled:
                            customMinutes < SleepTimerState.maxCustomMinutes,
                        onTap: () =>
                            sleepTimer.setCustomMinutes(customMinutes + 5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            activeTrackColor: accentColor,
                            inactiveTrackColor: AppColors.borderHover,
                            thumbColor: accentColor,
                            overlayColor: accentColor.withValues(alpha: 0.14),
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 12,
                            ),
                          ),
                          child: Slider(
                            key: const Key('sleep_timer_custom_slider'),
                            value: customMinutes.toDouble(),
                            min: SleepTimerState.minCustomMinutes.toDouble(),
                            max: SleepTimerState.maxCustomMinutes.toDouble(),
                            divisions:
                                (SleepTimerState.maxCustomMinutes -
                                    SleepTimerState.minCustomMinutes) ~/
                                5,
                            onChanged: (v) =>
                                sleepTimer.setCustomMinutes(v.round()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _CompactPillButton(
                        key: const Key('sleep_timer_custom_start_btn'),
                        label: strings.sleepTimerStart,
                        backgroundColor: accentColor,
                        hoverColor: accentColor.withValues(alpha: 0.88),
                        borderColor: Colors.transparent,
                        textColor: onAccent,
                        onTap: () {
                          unawaited(
                            sleepTimer.startCountdown(
                              Duration(minutes: customMinutes),
                            ),
                          );
                          onDismiss();
                        },
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

final class _PresetTile extends StatefulWidget {
  const _PresetTile({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_PresetTile> createState() => _PresetTileState();
}

final class _PresetTileState extends State<_PresetTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _hovered
                ? Colors.white.withValues(alpha: 0.10)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: _hovered ? AppColors.borderHover : AppColors.border,
            ),
          ),
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              fontFeatures: AppTheme.tabularNums,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

final class _CompactActionRow extends StatefulWidget {
  const _CompactActionRow({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.selected = false,
    this.accentColor = AppColors.defaultAccent,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool selected;
  final Color accentColor;

  @override
  State<_CompactActionRow> createState() => _CompactActionRowState();
}

final class _CompactActionRowState extends State<_CompactActionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.selected
        ? widget.accentColor.withValues(alpha: _hovered ? 0.18 : 0.12)
        : (_hovered
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.white.withValues(alpha: 0.04));
    final border = widget.selected
        ? widget.accentColor.withValues(alpha: 0.35)
        : (_hovered ? AppColors.borderHover : AppColors.border);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 14, color: widget.color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: widget.selected
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: widget.color,
                  ),
                ),
              ),
              if (widget.selected)
                Icon(SonaIcons.check, size: 14, color: widget.accentColor),
            ],
          ),
        ),
      ),
    );
  }
}

final class _CompactPillButton extends StatefulWidget {
  const _CompactPillButton({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.hoverColor,
    required this.borderColor,
    required this.textColor,
    required this.onTap,
  });

  final String label;
  final Color backgroundColor;
  final Color hoverColor;
  final Color borderColor;
  final Color textColor;
  final VoidCallback onTap;

  @override
  State<_CompactPillButton> createState() => _CompactPillButtonState();
}

final class _CompactPillButtonState extends State<_CompactPillButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _hovered ? widget.hoverColor : widget.backgroundColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: widget.borderColor),
          ),
          child: Text(
            widget.label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFeatures: AppTheme.tabularNums,
              color: widget.textColor,
            ),
          ),
        ),
      ),
    );
  }
}

final class _StepperIconButton extends StatefulWidget {
  const _StepperIconButton({
    super.key,
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_StepperIconButton> createState() => _StepperIconButtonState();
}

final class _StepperIconButtonState extends State<_StepperIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? widget.onTap : null,
        child: Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.enabled && _hovered
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(
            widget.icon,
            size: 12,
            color: widget.enabled
                ? AppColors.textPrimary
                : AppColors.textDim.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }
}
