import 'dart:async';
import 'dart:math';
import 'dart:ui' show FrameTiming;

import 'package:ytmusic_client/ui/widgets/motion/feed_entrance.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/widgets/dawn_intro.dart';

class StartupGate extends StatefulWidget {
  const StartupGate({
    super.key,
    this.reducedMotion,
    required this.startup,
    this.initialRoot,
    this.skipIntro = false,
    this.minimum = Duration.zero,
    this.onRevealComplete,
  });
  final bool Function()? reducedMotion;
  final Future<Widget> startup;

  /// Optional already-initialized root widget built before `runApp()` so
  /// Frame 1 mounts and rasterizes the real app shell immediately (while the
  /// Win32 window is still hidden) without wasting a waiting `FutureBuilder`
  /// frame.
  final Widget? initialRoot;

  /// When `true` (user disabled the Startup animation setting), skips mounting
  /// [DawnIntro] completely and reveals [initialRoot] directly on Frame 1.
  final bool skipIntro;
  final Duration minimum;
  final VoidCallback? onRevealComplete;
  @override
  State<StartupGate> createState() => _Startup();
}

class _Startup extends State<StartupGate> {
  late final Future<Widget> ready = widget.minimum <= Duration.zero
      ? widget.startup
      : Future.wait<Object?>([
          widget.startup,
          Future<void>.delayed(widget.minimum),
        ]).then((results) => results.first as Widget);

  bool get _usePreloadedRoot =>
      widget.initialRoot != null && widget.minimum <= Duration.zero;

  late bool shown = !(widget.skipIntro && _usePreloadedRoot);
  late bool _visible = widget.skipIntro && _usePreloadedRoot;
  late bool _rootPainted = widget.skipIntro && _usePreloadedRoot;
  bool _settleScheduled = false;
  bool _timingListenerAttached = false;
  Timer? _timingFallbackTimer;

  @override
  void initState() {
    super.initState();
    if (!shown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onRevealComplete?.call();
      });
    }
  }

  void _markRootSettled() {
    _detachTimingWait();
    if (!mounted || _rootPainted) return;
    setState(() => _rootPainted = true);
  }

  void _onFirstFrameTiming(List<FrameTiming> timings) {
    if (timings.isEmpty) return;
    _detachTimingWait();
    // Wait one extra vsync after Frame 1's GPU rasterization & Win32
    // ShowWindow() / WM_ACTIVATE settle so DawnIntro's opening wave starts on
    // a completely idle frame with zero initial jump.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _markRootSettled();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _attachTimingWait() {
    if (!mounted || _rootPainted || _timingListenerAttached) return;
    _timingListenerAttached = true;
    WidgetsBinding.instance.addTimingsCallback(_onFirstFrameTiming);
    _timingFallbackTimer = Timer(
      const Duration(milliseconds: 220),
      _markRootSettled,
    );
    WidgetsBinding.instance.scheduleFrame();
  }

  void _detachTimingWait() {
    _timingFallbackTimer?.cancel();
    _timingFallbackTimer = null;
    if (_timingListenerAttached) {
      _timingListenerAttached = false;
      WidgetsBinding.instance.removeTimingsCallback(_onFirstFrameTiming);
    }
  }

  @override
  void dispose() {
    _detachTimingWait();
    super.dispose();
  }

  void _scheduleRevealAfterFirstRootFrame() {
    if (_settleScheduled || _rootPainted) return;
    _settleScheduled = true;
    // On live desktop runs, wait for the GPU raster thread's actual FrameTiming
    // confirmation that the root frame (cold AppShell layout, Inter/Phosphor
    // font atlas upload, and DawnIntro's clock=0 D3D11 bind) has finished
    // rasterizing before starting DawnIntro's opening wave. This prevents the
    // animation from freezing mid-wave at ~0.06 on half-open vertical slits.
    if (WidgetsBinding.instance is WidgetsFlutterBinding) {
      if (_usePreloadedRoot) {
        // Frame 1 itself mounts `initialRoot`, so there is no earlier Frame 0
        // timing to skip — listen immediately for Frame 1's GPU completion.
        _attachTimingWait();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _attachTimingWait();
        });
        WidgetsBinding.instance.scheduleFrame();
      }
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _markRootSettled();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Widget _buildGate({
    required Widget? root,
    required bool startupDone,
    required bool hasError,
  }) {
    if (startupDone && root != null && !_rootPainted) {
      _scheduleRevealAfterFirstRootFrame();
    }
    final rootSettled = startupDone && (root == null || _rootPainted);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (root != null)
          Visibility(
            // Paint root once on Frame 1 (`!_rootPainted`) to warm fonts
            // and layout, then skip painting while DawnIntro is 100% opaque
            // (`!_visible && shown`) so incoming cover downloads never
            // repaint AppShell behind the splash wave.
            visible: !_rootPainted || _visible || !shown,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: RepaintBoundary(
              child: TickerMode(
                enabled: _visible || !shown,
                child: ContentRevealGate(
                  ready: _visible || !shown,
                  splashActive: shown,
                  child: root,
                ),
              ),
            ),
          )
        else
          const ColoredBox(color: Color(0xff110e16)),
        if (shown)
          DawnIntro(
            startAnimation: rootSettled,
            isReady: rootSettled,
            waitForStartup: true,
            minShowcaseDuration: const Duration(milliseconds: 420),
            revealDuration: const Duration(milliseconds: 1150),
            reducedMotion: widget.reducedMotion?.call() ?? false,
            onContentVisible: () => setState(() => _visible = true),
            onFinished: () {
              setState(() => shown = false);
              widget.onRevealComplete?.call();
            },
          ),
        if (hasError)
          const Center(child: Icon(Icons.error_outline, color: Colors.white)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: _usePreloadedRoot
        ? _buildGate(
            root: widget.initialRoot,
            startupDone: true,
            hasError: false,
          )
        : FutureBuilder<Widget>(
            future: ready,
            builder: (context, snapshot) => _buildGate(
              root: snapshot.data,
              startupDone: snapshot.connectionState == ConnectionState.done,
              hasError: snapshot.hasError,
            ),
          ),
  );
}

class GuideHost extends StatefulWidget {
  const GuideHost({
    super.key,
    required this.child,
    required this.link,
    required this.text,
    required this.onShown,
    this.timeout = const Duration(seconds: 8),
    this.shortened = const Duration(seconds: 3),
  });
  final Widget child;
  final LayerLink link;
  final String? text;
  final VoidCallback onShown;
  final Duration timeout, shortened;
  @override
  State<GuideHost> createState() => _Guide();
}

class _Guide extends State<GuideHost> {
  Timer? expiry, click;
  String? message;
  @override
  void initState() {
    super.initState();
    start();
  }

  @override
  void didUpdateWidget(GuideHost old) {
    super.didUpdateWidget(old);
    if (old.link != widget.link) start();
  }

  void start() {
    expiry?.cancel();
    click?.cancel();
    click = null;
    message = widget.text;
    if (message == null) return;
    final link = widget.link;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.link != link || link.leaderSize == null) return;
      expiry = Timer(widget.timeout, hide);
      widget.onShown();
    });
  }

  void hide() {
    expiry?.cancel();
    click?.cancel();
    if (mounted) setState(() => message = null);
  }

  @override
  void dispose() {
    expiry?.cancel();
    click?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final simple = MediaQuery.disableAnimationsOf(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (message != null) click ??= Timer(widget.shortened, hide);
      },
      child: Stack(
        children: [
          widget.child,
          Positioned(
            left: 0,
            top: 0,
            child: IgnorePointer(
              child: CompositedTransformFollower(
                link: widget.link,
                showWhenUnlinked: false,
                targetAnchor: Alignment.bottomRight,
                followerAnchor: Alignment.topRight,
                child: AnimatedSwitcher(
                  duration: simple
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: message == null
                      ? const SizedBox.shrink()
                      : TweenAnimationBuilder<double>(
                          key: ValueKey(message),
                          duration: simple ? Duration.zero : widget.timeout,
                          tween: Tween(begin: 0, end: 1),
                          builder: (_, v, child) => Transform.translate(
                            offset: Offset(0, 3 + 2 * sin(v * 8 * pi)),
                            child: Opacity(
                              opacity: simple ? 1 : (v * 6).clamp(0, 1),
                              child: child,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(right: 14),
                                child: Icon(
                                  Icons.arrow_upward_rounded,
                                  color: Colors.white,
                                  size: 21,
                                ),
                              ),
                              Container(
                                width: 248,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xff202025),
                                  border: Border.all(color: Colors.white24),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  message!,
                                  style: const TextStyle(
                                    inherit: false,
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    height: 1.45,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
