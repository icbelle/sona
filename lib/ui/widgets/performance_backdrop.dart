import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';

/// Isolated, zero-child-rebuild radial gradient backdrop that smoothly
/// interpolates between theme/album-art color palettes inside its own
/// [RepaintBoundary] and settles back to 0 FPS once complete.
final class AnimatedAmbientGradient extends StatefulWidget {
  const AnimatedAmbientGradient({
    super.key,
    required this.colors,
    required this.center,
    required this.radius,
    this.reducedMotion = false,
    this.duration,
    this.child,
  });

  final List<Color> colors;
  final AlignmentGeometry center;
  final double radius;
  final bool reducedMotion;
  final Duration? duration;
  final Widget? child;

  @override
  State<AnimatedAmbientGradient> createState() =>
      _AnimatedAmbientGradientState();
}

final class _AnimatedAmbientGradientState extends State<AnimatedAmbientGradient>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;
  late List<Color> _fromColors;
  late List<Color> _toColors;
  late AlignmentGeometry _fromCenter;
  late AlignmentGeometry _toCenter;
  late double _fromRadius;
  late double _toRadius;

  @visibleForTesting
  List<Color> get debugCurrentColors => _lerpColors(_curved.value);

  @visibleForTesting
  bool get debugIsAnimating => _controller.isAnimating;

  @override
  void initState() {
    super.initState();
    _fromColors = List<Color>.of(widget.colors);
    _toColors = List<Color>.of(widget.colors);
    _fromCenter = widget.center;
    _toCenter = widget.center;
    _fromRadius = widget.radius;
    _toRadius = widget.radius;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration ?? AppTheme.backdropTransitionDuration,
      value: 1.0,
    );
    _curved = CurvedAnimation(parent: _controller, curve: AppTheme.accentCurve);
  }

  List<Color> _lerpColors(double t) {
    final count = _toColors.length;
    if (count == 0) return const [];
    return List<Color>.generate(count, (i) {
      final a = i < _fromColors.length ? _fromColors[i] : _fromColors.last;
      final b = _toColors[i];
      return Color.lerp(a, b, t) ?? b;
    }, growable: false);
  }

  @override
  void didUpdateWidget(covariant AnimatedAmbientGradient oldWidget) {
    super.didUpdateWidget(oldWidget);
    final colorsChanged = !listEquals(widget.colors, _toColors);
    final geometryChanged =
        widget.center != _toCenter || widget.radius != _toRadius;
    if (!colorsChanged && !geometryChanged) return;

    final t = _curved.value;
    _fromColors = _lerpColors(t);
    _toColors = List<Color>.of(widget.colors);
    _fromCenter =
        AlignmentGeometry.lerp(_fromCenter, _toCenter, t) ?? _toCenter;
    _toCenter = widget.center;
    _fromRadius = _fromRadius + (_toRadius - _fromRadius) * t;
    _toRadius = widget.radius;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final targetDuration = disableAnimations
        ? Duration.zero
        : (widget.duration ??
              AppTheme.effectiveBackdropTransitionDuration(
                reducedMotion: widget.reducedMotion,
                disableAnimations: false,
              ));

    if (targetDuration == Duration.zero) {
      _fromColors = List<Color>.of(_toColors);
      _fromCenter = _toCenter;
      _fromRadius = _toRadius;
      _controller.value = 1.0;
    } else {
      _controller.duration = targetDuration;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final backdrop = RepaintBoundary(
      child: AnimatedBuilder(
        animation: _curved,
        builder: (context, _) {
          final t = _curved.value;
          final colors = t >= 1.0 ? _toColors : _lerpColors(t);
          final center = t >= 1.0
              ? _toCenter
              : (AlignmentGeometry.lerp(_fromCenter, _toCenter, t) ??
                    _toCenter);
          final radius = t >= 1.0
              ? _toRadius
              : _fromRadius + (_toRadius - _fromRadius) * t;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: center,
                radius: radius,
                colors: colors,
              ),
            ),
          );
        },
      ),
    );

    final child = widget.child;
    if (child == null) return backdrop;
    return Stack(fit: StackFit.expand, children: [backdrop, child]);
  }
}

/// Lightweight GPU-free gradient backdrop used in Performance Mode; smoothly
/// cross-fades theme and track palette colors inside an isolated
/// [RepaintBoundary] and rests at 0 FPS once settled.
final class PerformanceBackdrop extends StatelessWidget {
  const PerformanceBackdrop({
    super.key,
    required this.palette,
    required this.child,
    this.reducedMotion = false,
  });

  final AppPaletteColors palette;
  final Widget child;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return AnimatedAmbientGradient(
      center: const Alignment(-0.45, 0.65),
      radius: 1.25,
      reducedMotion: reducedMotion,
      duration: disableAnimations
          ? Duration.zero
          : (reducedMotion
                ? AppTheme.reducedBackdropTransitionDuration
                : const Duration(milliseconds: 420)),
      colors: [
        Color.alphaBlend(
          palette.accent.withValues(alpha: 0.20),
          palette.darkSurface,
        ),
        Color.alphaBlend(
          palette.dominant.withValues(alpha: 0.25),
          AppColors.panelDeep,
        ),
        AppColors.bg,
      ],
      child: child,
    );
  }
}
