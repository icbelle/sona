import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/beat_indicator.dart';

final class PlayPauseHoverButton extends StatefulWidget {
  const PlayPauseHoverButton({
    super.key,
    required this.tooltip,
    required this.isPlaying,
    required this.isBusy,
    required this.onTap,
    this.size = 44.0,
    this.iconSize = 20.0,
    this.iconColor = AppColors.onOffWhite,
    this.reducedMotion = false,
  });

  /// Corner-radius ratio when playing (soft Material 3 Expressive squircle).
  static const double playingRadiusFactor = 0.29;

  /// Corner-radius ratio when paused/stopped (exact circle).
  static const double pausedRadiusFactor = 0.50;

  final String tooltip;
  final bool isPlaying;
  final bool isBusy;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final Color iconColor;
  final bool reducedMotion;

  @override
  State<PlayPauseHoverButton> createState() => _PlayPauseHoverButtonState();
}

final class _PlayPauseHoverButtonState extends State<PlayPauseHoverButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _morphController;
  late final Animation<double> _morphAnimation;
  bool _hovered = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _morphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 260),
      value: widget.isPlaying ? 1.0 : 0.0,
    );
    _morphAnimation = CurvedAnimation(
      parent: _morphController,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didUpdateWidget(covariant PlayPauseHoverButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      final still =
          widget.reducedMotion || MediaQuery.disableAnimationsOf(context);
      if (still) {
        _morphController.value = widget.isPlaying ? 1.0 : 0.0;
      } else if (widget.isPlaying) {
        _morphController.forward();
      } else {
        _morphController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _morphController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim =
        widget.reducedMotion || MediaQuery.disableAnimationsOf(context);
    final bgColor = _pressed
        ? AppColors.textPrimary.withValues(alpha: 0.85)
        : (_hovered ? Colors.white : AppColors.textPrimary);

    final pausedRadius = widget.size * PlayPauseHoverButton.pausedRadiusFactor;
    final playingRadius =
        widget.size * PlayPauseHoverButton.playingRadiusFactor;
    final minRadius = widget.size * 0.22;

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: (_) => setState(() => _pressed = false),
          child: AnimatedScale(
            scale: _pressed ? 0.93 : 1.0,
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 95),
            curve: Curves.easeOutCubic,
            child: AnimatedBuilder(
              animation: _morphAnimation,
              builder: (context, child) {
                final t = disableAnim
                    ? (widget.isPlaying ? 1.0 : 0.0)
                    : _morphAnimation.value;
                final radius = lerpDouble(
                  pausedRadius,
                  playingRadius,
                  t,
                )!.clamp(minRadius, pausedRadius);
                final borderRadius = BorderRadius.circular(radius);

                return InkWell(
                  onTap: widget.onTap,
                  borderRadius: borderRadius,
                  child: AnimatedContainer(
                    key: const Key('play_pause_morph_surface'),
                    duration: disableAnim
                        ? Duration.zero
                        : const Duration(milliseconds: 120),
                    curve: Curves.easeOutCubic,
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      borderRadius: borderRadius,
                      color: bgColor,
                      boxShadow: _hovered && !_pressed
                          ? [
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.16),
                                blurRadius: 12,
                              ),
                            ]
                          : null,
                    ),
                    child: child,
                  ),
                );
              },
              child: widget.isBusy
                  ? Center(
                      child: BeatIndicator.compact(
                        size: widget.iconSize * 0.9,
                        color: widget.iconColor,
                      ),
                    )
                  : AnimatedSwitcher(
                      duration: disableAnim
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        if (disableAnim) return child;
                        return FadeTransition(
                          opacity: animation,
                          child: ScaleTransition(
                            scale: Tween<double>(
                              begin: 0.78,
                              end: 1.0,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: Icon(
                        widget.isPlaying ? SonaIcons.pause : SonaIcons.play,
                        key: ValueKey<bool>(widget.isPlaying),
                        size: widget.iconSize,
                        color: widget.iconColor,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

final class PlayerBarIconButton extends StatefulWidget {
  const PlayerBarIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.size = 38,
    this.height,
    this.iconSize = 20,
    this.color,
    this.active = false,
    this.showActiveDot = true,
    this.accentColor = AppColors.defaultAccent,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final double? height;
  final double iconSize;
  final Color? color;
  final bool active;
  final bool showActiveDot;
  final Color accentColor;

  @override
  State<PlayerBarIconButton> createState() => _PlayerBarIconButtonState();
}

final class _PlayerBarIconButtonState extends State<PlayerBarIconButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final resolvedColor = widget.active
        ? widget.accentColor
        : (widget.color ??
              (_hovered && enabled
                  ? AppColors.iconHover
                  : AppColors.iconMuted));

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      child: Tooltip(
        message: widget.tooltip,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() {
            _hovered = false;
            _pressed = false;
          }),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? null : () {},
            onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
            onTapCancel: () => setState(() => _pressed = false),
            onTapUp: (_) => setState(() => _pressed = false),
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                InkWell(
                  onTap: widget.onPressed,
                  borderRadius: BorderRadius.circular(999),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: widget.size,
                    height: widget.height ?? widget.size,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: enabled && _pressed
                          ? Colors.white.withValues(alpha: 0.14)
                          : (enabled && _hovered
                                ? Colors.white.withValues(alpha: 0.09)
                                : Colors.transparent),
                    ),
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(end: resolvedColor),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      builder: (_, color, _) => Icon(
                        widget.icon,
                        size: widget.iconSize,
                        color: color,
                      ),
                    ),
                  ),
                ),
                if (widget.active && widget.showActiveDot)
                  Positioned(
                    bottom: 3,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.accentColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
