import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';

/// The first feed is laid out beneath the splash. Wait for its reveal before
/// starting the entrance, even when the list was already built offstage.
class ContentRevealGate extends InheritedWidget {
  const ContentRevealGate({
    super.key,
    required this.ready,
    this.splashActive = false,
    required super.child,
  });
  final bool ready;

  /// True while the full-screen startup [DawnIntro] shader is still mounted
  /// above the app shell so background shaders (such as `ShoreBackdrop`) pause
  /// and avoid running two full-screen GLSL shaders simultaneously.
  final bool splashActive;

  static bool isSplashActive(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ContentRevealGate>()
          ?.splashActive ??
      false;

  @override
  bool updateShouldNotify(ContentRevealGate oldWidget) =>
      ready != oldWidget.ready || splashActive != oldWidget.splashActive;
}

class FeedEntrance extends StatefulWidget {
  const FeedEntrance({
    super.key,
    required this.padding,
    required this.children,
    this.trailingSlivers = const [],
  });
  final EdgeInsetsGeometry padding;
  final List<Widget> children;

  /// Optional lazy sliver sections (e.g. `SliverList.builder` or
  /// `SliverTactileReorderList`) rendered directly after [children] inside a
  /// single [CustomScrollView] so large track lists virtualize cleanly instead
  /// of eagerly allocating hundreds of rows or `AnimationController`s.
  final List<Widget> trailingSlivers;

  @override
  State<FeedEntrance> createState() => _ContentListState();
}

class _ContentListState extends State<FeedEntrance> {
  final seen = <Object>{};
  final waiting = <_EntranceState>{};
  bool scheduled = false;
  bool ready = false;

  void checkVisibility() {
    if (scheduled || !ready || waiting.isEmpty) return;
    scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduled = false;
      if (!mounted || !ready) return;
      final visible = waiting.where((item) => item.visible).toList()
        ..sort((a, b) => a.widget.index.compareTo(b.widget.index));
      for (final (order, item) in visible.indexed) {
        waiting.remove(item);
        seen.add(item.widget.id);
        item.start(order);
      }
    });
  }

  Widget _buildEntranceItem(int index, Widget child, {required bool reduced}) {
    if (child is SizedBox && child.child == null) {
      return child;
    }
    return _Entrance(
      key: ValueKey(child.key ?? (index, child.runtimeType)),
      owner: this,
      id: child.key ?? (index, child.runtimeType),
      index: index,
      reduced: reduced,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final gate = context
        .dependOnInheritedWidgetOfExactType<ContentRevealGate>();
    ready = (gate?.ready ?? true) && TickerMode.valuesOf(context).enabled;
    checkVisibility();

    final Widget scrollView;
    if (widget.trailingSlivers.isEmpty) {
      scrollView = ListView.builder(
        padding: widget.padding,
        itemCount: widget.children.length,
        itemBuilder: (context, index) =>
            _buildEntranceItem(index, widget.children[index], reduced: reduced),
      );
    } else {
      final resolved = widget.padding.resolve(Directionality.of(context));
      final topPad = EdgeInsets.fromLTRB(
        resolved.left,
        resolved.top,
        resolved.right,
        0,
      );
      final trailingHorizontalPad = EdgeInsets.fromLTRB(
        resolved.left,
        0,
        resolved.right,
        0,
      );
      scrollView = CustomScrollView(
        slivers: [
          SliverPadding(
            padding: topPad,
            sliver: SliverList.builder(
              itemCount: widget.children.length,
              itemBuilder: (context, index) => _buildEntranceItem(
                index,
                widget.children[index],
                reduced: reduced,
              ),
            ),
          ),
          for (final sliver in widget.trailingSlivers)
            SliverPadding(padding: trailingHorizontalPad, sliver: sliver),
          if (resolved.bottom > 0)
            SliverToBoxAdapter(child: SizedBox(height: resolved.bottom)),
        ],
      );
    }

    return NotificationListener<Notification>(
      onNotification: (notice) {
        if (notice is ScrollMetricsNotification ||
            notice is ScrollNotification) {
          checkVisibility();
        }
        return false;
      },
      child: scrollView,
    );
  }
}

class _Entrance extends StatefulWidget {
  const _Entrance({
    super.key,
    required this.owner,
    required this.id,
    required this.index,
    required this.reduced,
    required this.child,
  });
  final _ContentListState owner;
  final Object id;
  final int index;
  final bool reduced;
  final Widget child;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(vsync: this);
  Animation<double>? _motion;
  late bool done;

  @override
  void initState() {
    super.initState();
    done = widget.reduced || widget.owner.seen.contains(widget.id);
    if (done) {
      widget.owner.seen.add(widget.id);
    } else {
      widget.owner.waiting.add(this);
      widget.owner.checkVisibility();
    }
  }

  @override
  void didUpdateWidget(_Entrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!done && widget.reduced) {
      widget.owner.waiting.remove(this);
      widget.owner.seen.add(widget.id);
      _progress.stop();
      done = true;
    }
  }

  // Measure the layout box, not the translated artwork. Tall sections
  // use the viewport height so that their threshold is always reachable.
  bool get visible {
    if (!mounted) return false;
    final box = context.findRenderObject();
    if (box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        box.size.isEmpty) {
      return false;
    }
    final RenderObject? viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport is! RenderBox || !viewport.hasSize) return false;
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final height = box.size.height;
    final limit = viewport.size.height;
    final overlap = math.min(top + height, limit) - math.max(top, 0.0);
    // Cap the trigger overlap at 12 logical px so tall cards (such as Settings'
    // General card) peeking into the bottom of the viewport animate in right
    // away instead of leaving an empty black gap until the user scrolls.
    final threshold = math.min(math.min(height, limit) * .12, 12.0);
    return limit > 0 && overlap >= threshold;
  }

  void start(int order) {
    // Bound the tail on tall windows and after a page-sized scroll.
    final delay = math.min(order, 4) * 68;
    final total = 740 + delay;
    _progress.duration = Duration(milliseconds: total);
    _motion = _progress.drive(
      CurveTween(curve: Interval(delay / total, 1, curve: Curves.easeOutQuart)),
    );
    setState(() {});
    _progress.forward().whenComplete(() {
      if (mounted) setState(() => done = true);
    });
  }

  @override
  void dispose() {
    widget.owner.waiting.remove(this);
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (done) return widget.child;
    // Cache the sliding section in a temporary RepaintBoundary while animating
    // so Fade + Translate composites 1 GPU texture instead of re-rasterizing
    // dozens of cards every frame; dropped immediately once `done == true`.
    return AnimatedBuilder(
      animation: _progress,
      child: RepaintBoundary(child: widget.child),
      builder: (context, child) {
        final value = _motion?.value ?? 0.0;
        return IgnorePointer(
          ignoring: value == 0,
          child: Opacity(
            opacity: Curves.easeOut.transform(value),
            child: Transform.translate(
              offset: Offset(0, 76 * (1 - value)),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
