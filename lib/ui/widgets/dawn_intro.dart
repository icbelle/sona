import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'sona_logo_mark.dart';

class DawnIntro extends StatefulWidget {
  const DawnIntro({
    super.key,
    required this.isReady,
    required this.reducedMotion,
    this.startAnimation = true,
    this.onContentVisible,
    this.waitForStartup = false,
    this.minShowcaseDuration = const Duration(milliseconds: 920),
    this.revealDuration = const Duration(milliseconds: 1740),
    required this.onFinished,
  });

  static ui.FragmentProgram? _cachedProgram;
  static bool _gpuWarmed = false;

  /// Pre-loads the compiled `shaders/dawn.frag` program and forces an actual
  /// offscreen GPU rasterization pass (`Picture.toImage`) before the first
  /// splash frame so ANGLE/D3D11 compiles the full HLSL pipeline offscreen
  /// instead of freezing mid-wave on the first frame with `clock > 0`.
  static Future<void> warmUpShader() async {
    try {
      final program = _cachedProgram ??= await ui.FragmentProgram.fromAsset(
        'shaders/dawn.frag',
      );
      if (!_gpuWarmed && WidgetsBinding.instance is WidgetsFlutterBinding) {
        _gpuWarmed = true;
        final shader = program.fragmentShader();
        final recorder = ui.PictureRecorder();
        try {
          var i = 0;
          for (final v in const [
            16.0,
            16.0,
            0.5,
            0.0,
            0.5,
            0.5,
            0.0,
            0.0,
            10.0,
          ]) {
            shader.setFloat(i++, v);
          }
          ui.Canvas(recorder).drawRect(
            const ui.Rect.fromLTWH(0, 0, 16, 16),
            ui.Paint()..shader = shader,
          );
          final picture = recorder.endRecording();
          final imageFuture = picture.toImage(16, 16);
          picture.dispose();
          try {
            final image = await imageFuture.timeout(
              const Duration(milliseconds: 250),
            );
            image.dispose();
          } on TimeoutException {
            unawaited(
              imageFuture.then((img) => img.dispose(), onError: (_) {}),
            );
          }
        } catch (_) {
          // Non-fatal: GPU pipeline compiles lazily on first real paint.
        } finally {
          shader.dispose();
        }
      }
    } on Exception {
      // Fall back cleanly to solid backdrop when shader assets are unavailable.
    }
  }

  final bool isReady, reducedMotion, startAnimation;
  final VoidCallback onFinished;
  final VoidCallback? onContentVisible;
  final bool waitForStartup;
  final Duration minShowcaseDuration, revealDuration;
  @override
  State<DawnIntro> createState() => _IntroState();
}

class _IntroState extends State<DawnIntro> with SingleTickerProviderStateMixin {
  late final clock = AnimationController.unbounded(vsync: this);
  final ValueNotifier<double> _logoFade = ValueNotifier<double>(0.0);
  ui.FragmentShader? effect;
  Offset pointer = const Offset(-1024, -1024);
  Offset tap = Offset.zero;
  double tappedAt = -10;
  bool finished = false, revealing = false, _motionStarted = false;

  double get revealProgress => revealing
      ? Curves.easeInOutSine.transform(
          ((clock.value - begin) / 1.74).clamp(0, 1),
        )
      : 0.0;

  void _syncLogoFade() {
    final nextFade = revealing ? (revealProgress / .16).clamp(0.0, 1.0) : 0.0;
    if ((nextFade - _logoFade.value).abs() > 0.0005 ||
        (nextFade == 1.0 && _logoFade.value != 1.0)) {
      _logoFade.value = nextFade;
    }
  }

  void _startOpeningMotion() {
    if (_motionStarted || finished) return;
    _motionStarted = true;
    if (widget.reducedMotion && (!widget.waitForStartup || widget.isReady)) {
      finish();
      return;
    }
    clock.animateTo(
      .92,
      duration: widget.reducedMotion
          ? const Duration(milliseconds: 125)
          : widget.minShowcaseDuration,
    );
  }

  @override
  void initState() {
    super.initState();
    if (!widget.reducedMotion &&
        WidgetsBinding.instance is WidgetsFlutterBinding) {
      final cached = DawnIntro._cachedProgram;
      if (cached != null) {
        effect = cached.fragmentShader();
      } else {
        load();
      }
    }
    clock.addListener(_syncLogoFade);
    clock.addStatusListener((status) {
      if (!mounted || finished || status != AnimationStatus.completed) return;
      if (widget.waitForStartup && !widget.isReady) {
        clock.animateTo(clock.value + 1, duration: const Duration(seconds: 1));
      } else if (widget.reducedMotion || revealing) {
        finish();
      } else if (widget.isReady || clock.value >= 2.34) {
        release();
      } else {
        clock.animateTo(2.35, duration: const Duration(milliseconds: 1430));
      }
    });
    if (widget.startAnimation) {
      _startOpeningMotion();
    }
  }

  Future<void> load() async {
    try {
      final program = DawnIntro._cachedProgram ??=
          await ui.FragmentProgram.fromAsset('shaders/dawn.frag');
      if (mounted) setState(() => effect = program.fragmentShader());
    } on Exception {
      /* Keep the solid backdrop. */
    }
  }

  double begin = 0;
  void release() {
    if (revealing) return;
    revealing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onContentVisible?.call();
    });
    begin = clock.value;
    clock.animateTo(begin + 1.74, duration: widget.revealDuration);
  }

  void finish() {
    if (finished) return;
    finished = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        if (!revealing) widget.onContentVisible?.call();
        widget.onFinished();
      }
    });
  }

  @override
  void didUpdateWidget(DawnIntro old) {
    super.didUpdateWidget(old);
    if (widget.reducedMotion &&
        !finished &&
        (!widget.waitForStartup || widget.isReady)) {
      clock.stop();
      finish();
    } else if (!_motionStarted && widget.startAnimation) {
      _startOpeningMotion();
    } else if (!revealing &&
        !finished &&
        _motionStarted &&
        widget.isReady &&
        clock.value >= .92) {
      release();
    }
  }

  @override
  void dispose() {
    clock.removeListener(_syncLogoFade);
    clock.dispose();
    _logoFade.dispose();
    effect?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (event.buttons != 1 ||
            widget.reducedMotion ||
            finished ||
            !_motionStarted) {
          return;
        }
        tap = event.localPosition;
        tappedAt = clock.value;
      },
      child: MouseRegion(
        onHover: (e) => pointer = e.localPosition,
        onExit: (_) => pointer = const Offset(-1024, -1024),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Repaint the shader directly on the RenderObject repaint listenable
            // (`clock`) inside its own RepaintBoundary so 0 widgets rebuild per frame.
            RepaintBoundary(
              child: CustomPaint(
                painter: _DawnPainter(this),
                size: Size.infinite,
              ),
            ),
            // Isolate and cache the static logo mark so it never re-rasterizes
            // text/shadows per frame, and only rebuild during the brief fade-out.
            Center(
              child: ValueListenableBuilder<double>(
                valueListenable: _logoFade,
                child: const RepaintBoundary(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SonaLogoMark(size: 52),
                      SizedBox(width: 14),
                      Text(
                        'Sona',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 34,
                          fontFamily: 'Inter',
                          letterSpacing: -1.4,
                          shadows: [
                            Shadow(color: Color(0xcc070611), blurRadius: 14),
                          ],
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
                builder: (_, fadeT, mark) {
                  final logoAlpha = 1.0 - fadeT;
                  if (logoAlpha <= 0.001) {
                    return const SizedBox.shrink();
                  }
                  if (fadeT <= 0.001) {
                    return mark!;
                  }
                  return Opacity(
                    opacity: logoAlpha,
                    child: Transform.translate(
                      offset: Offset(0, -10 * fadeT),
                      child: mark,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DawnPainter extends CustomPainter {
  _DawnPainter(this.state) : super(repaint: state.clock);
  final _IntroState state;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final reveal = state.revealProgress;
    final program = state.effect;
    if (program == null) {
      final alpha = (1.0 - reveal).clamp(0.0, 1.0);
      if (alpha <= 0.001) return;
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xff110e16).withValues(alpha: alpha),
      );
      return;
    }
    // Even while `_motionStarted` is still false (`clock == 0, reveal == 0`),
    // paint once through the real FragmentShader (which outputs solid #110E16)
    // so ANGLE/D3D11 binds the compiled GPU pipeline on the live swapchain
    // BEFORE `clock.animateTo(.92)` begins its opening wave.
    final time = state._motionStarted ? state.clock.value : 0.0;
    final pointer = state.pointer;
    final tap = state.tap;
    final age = time - state.tappedAt;
    var i = 0;
    for (final v in [
      size.width,
      size.height,
      time,
      reveal,
      pointer.dx / size.width,
      pointer.dy / size.height,
      tap.dx - size.width / 2,
      tap.dy - size.height / 2,
      age,
    ]) {
      program.setFloat(i++, v);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = program);
  }

  @override
  bool shouldRepaint(_DawnPainter old) => !identical(old.state, state);
}
