import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/widgets/motion/tactile_reorder_list.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/player_motion.dart';

List<LibraryPlaylist> ytCollections(AppState app) => app.settings.ordered(
  app.library.orderedSidebarPlaylists,
  (p) => p.playlistId,
  (p) => p.isPinned,
);

class TrackDestination extends StatefulWidget {
  const TrackDestination({
    super.key,
    required this.app,
    required this.child,
    required this.accent,
    required this.yt,
  });
  final AppState app;
  final Widget child;
  final Color accent;
  final LibraryPlaylist yt;
  @override
  State<TrackDestination> createState() => _Destination();
}

class _Destination extends State<TrackDestination>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 530),
    value: 1,
  );
  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  Future<bool?>? _permission;
  bool _readOnly = false;
  bool get canDrop =>
      widget.yt.isLikedMusic || (widget.yt.canManage && !_readOnly);

  @override
  void didUpdateWidget(TrackDestination oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.yt.playlistId != widget.yt.playlistId ||
        oldWidget.yt.isEditable != widget.yt.isEditable ||
        oldWidget.app != widget.app) {
      _permission = null;
      _readOnly = false;
    }
  }

  bool enter(DragTargetDetails<SonaTrackDragData> details) {
    if (details.data.scope != widget.app.settings.libraryScope || !canDrop) {
      return false;
    }
    if (!widget.yt.isLikedMusic && widget.yt.isEditable == null) {
      final scope = details.data.scope;
      final pending = widget.app.library.checkDropPermission(widget.yt);
      _permission = pending;
      pending.then((value) {
        if (mounted &&
            identical(_permission, pending) &&
            scope == widget.app.settings.libraryScope &&
            value == false) {
          setState(() => _readOnly = true);
        }
      });
    }
    return true;
  }

  Future<void> accept(SonaTrackDragData d) async {
    final app = widget.app;
    final y = widget.yt;
    final generation = app.library.accountGeneration;
    bool current() =>
        identical(app, widget.app) &&
        generation == app.library.accountGeneration &&
        d.scope == app.settings.libraryScope &&
        widget.yt.playlistId == y.playlistId;
    if (!mounted || !current()) return;
    final allowed = await _permission;
    if (!mounted || !current()) return;
    final strings = AppStrings.ofCode(app.settings.localeCode);
    if (allowed == false || !canDrop) {
      AppToastHost.show(context, message: strings.playlistReadOnly);
      return;
    }
    final t = d.track;
    final result = y.isLikedMusic
        ? app.library.isLiked(t.videoId)
              ? const CommandSuccess<void>()
              : await app.library.setTrackRating(t, TrackRating.liked)
        : await app.library.addTrackToPlaylist(playlist: y, videoId: t.videoId);
    if (!mounted || !current()) return;
    if (result.ok && !MediaQuery.disableAnimationsOf(context)) {
      pulse.forward(from: 0);
    }
    final message = switch (result) {
      CommandSuccess() => strings.writeSuccess,
      CommandFailure(failure: InvalidState()) => strings.playlistReadOnly,
      CommandFailure(failure: NetworkFailure()) => strings.playlistDropNetwork,
      CommandFailure(failure: AuthRequired()) => strings.playlistDropAuth,
      _ => strings.playlistDropFailure,
    };
    AppToastHost.show(context, message: message);
  }

  @override
  Widget build(BuildContext context) {
    return DragTarget<SonaTrackDragData>(
      onWillAcceptWithDetails: enter,
      onLeave: (_) {
        _permission = null;
        _readOnly = false;
      },
      onAcceptWithDetails: (d) => accept(d.data),
      builder: (_, list, rejected) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 140),
          color: widget.accent.withValues(
            alpha: list.isEmpty || !canDrop ? 0 : .25,
          ),
          child: CustomPaint(
            foregroundPainter: _Wave(pulse, widget.accent),
            child: (rejected.isNotEmpty || list.isNotEmpty) && !canDrop
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      Opacity(opacity: 0.45, child: widget.child),
                      Icon(
                        SonaIcons.removeCircle,
                        size: 20,
                        color: AppColors.danger,
                        semanticLabel: AppStrings.ofCode(
                          widget.app.settings.localeCode,
                        ).playlistReadOnly,
                      ),
                    ],
                  )
                : widget.child,
          ),
        ),
      ),
    );
  }
}

class _Wave extends CustomPainter {
  _Wave(this.pulse, this.color) : super(repaint: pulse);
  final Animation<double> pulse;
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    if (pulse.value == 1) return;
    c.drawCircle(
      s.center(Offset.zero),
      s.width * .65 * Curves.easeOut.transform(pulse.value),
      Paint()
        ..color = color.withValues(alpha: .65 * (1 - pulse.value))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10,
    );
  }

  @override
  bool shouldRepaint(_Wave old) => color != old.color;
}

class SelectionRail extends StatefulWidget {
  const SelectionRail({super.key, required this.child});
  final Widget child;

  /// Requests an immediate snap re-measurement of the active rail pill (for
  /// example when an animated sidebar drawer shifts items below it).
  static void remeasure(BuildContext context) {
    context.findAncestorStateOfType<_Rail>()?.measure(scrolling: true);
  }

  @override
  State<SelectionRail> createState() => _Rail();
}

class _Rail extends State<SelectionRail> with SingleTickerProviderStateMixin {
  late final spring = AnimationController.unbounded(vsync: this, value: 1);
  Rect? start, end, clip;
  BuildContext? selected;
  BuildContext? _lastMeasured;
  bool scheduled = false, scroll = false;

  @visibleForTesting
  Rect? get debugCurrentRect => Rect.lerp(start, end, spring.value);

  @visibleForTesting
  bool get debugIsAnimating => spring.isAnimating;

  @override
  void dispose() {
    spring.dispose();
    super.dispose();
  }

  void measure({bool scrolling = false}) {
    scroll |= scrolling;
    if (scheduled) return;
    scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduled = false;
      if (!mounted) return;
      final ctx = selected;
      final root = context.findRenderObject();
      if (root is! RenderBox || !root.attached || !root.hasSize) return;
      final target = ctx != null && ctx.mounted
          ? ctx.findRenderObject() as RenderBox?
          : null;
      final sameItem = identical(ctx, _lastMeasured);
      final snap =
          (scroll && sameItem) || MediaQuery.disableAnimationsOf(context);
      scroll = false;
      if (target == null || !target.attached || !target.hasSize) {
        _lastMeasured = null;
        if (end != null) setState(() => end = null);
        return;
      }
      final box =
          Scrollable.maybeOf(ctx!)?.context.findRenderObject() as RenderBox?;
      final rect =
          target.localToGlobal(Offset.zero, ancestor: root) & target.size;
      final bounds = box == null
          ? null
          : box.localToGlobal(Offset.zero, ancestor: root) & box.size;
      if (rect == end && bounds == clip && !snap) return;
      if (rect == end && bounds == clip && !spring.isAnimating) return;
      _lastMeasured = ctx;
      setState(() {
        start = Rect.lerp(start, end, spring.value) ?? rect;
        clip = bounds;
        if (end == null || snap) {
          spring.value = 1;
        } else {
          spring.animateWith(
            SpringSimulation(
              const SpringDescription(mass: 1, stiffness: 340, damping: 25),
              0,
              1,
              0,
            ),
          );
        }
        end = rect;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    measure();
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        measure(scrolling: true);
        return false;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: spring,
                builder: (_, _) => CustomPaint(
                  key: const Key('rail-pill'),
                  painter: _Pill(
                    Rect.lerp(start, end, spring.value),
                    spring.isAnimating ? null : clip,
                  ),
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _Pill extends CustomPainter {
  _Pill(this.rect, this.clip);
  final Rect? rect, clip;
  @override
  void paint(Canvas c, Size s) {
    if (rect == null) return;
    c.save();
    if (clip != null) c.clipRect(clip!);
    c.drawRRect(
      RRect.fromRectAndRadius(rect!, const Radius.circular(10)),
      Paint()..color = AppColors.activeNavPill,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_Pill old) => rect != old.rect || clip != old.clip;
}

class RailItem extends StatelessWidget {
  const RailItem({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final rail = context.findAncestorStateOfType<_Rail>();
    if (rail != null) {
      if (active) {
        rail.selected = context;
      } else if (rail.selected == context) {
        rail.selected = null;
      }
      rail.measure();
    }
    return child;
  }
}

class LibraryGrid extends StatefulWidget {
  const LibraryGrid({
    super.key,
    required this.ids,
    required this.pinned,
    this.onMove,
    required this.cards,
    required this.accent,
    this.trailingCard,
  });
  final List<String> ids;
  final bool Function(String) pinned;
  final void Function(int, int)? onMove;
  final List<Widget> cards;
  final Color accent;

  /// Optional non-draggable card permanently anchored at the very end of the grid
  /// (e.g. "Import playlist" box).
  final Widget? trailingCard;
  @override
  State<LibraryGrid> createState() => _Grid();
}

class _Grid extends State<LibraryGrid> {
  int? source, target;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) {
      final width = constraints.maxWidth;
      final columns = max(1, (width / 180).floor());
      final cell = width / columns;
      final height = max(254.0, cell * 1.38);
      final duration = MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 240);
      final order = List.generate(widget.ids.length, (i) => i);
      if (source != null &&
          target != null &&
          source! < order.length &&
          target! < order.length) {
        order.insert(target!, order.removeAt(source!));
      }
      Widget card(int i) => Padding(
        padding: const EdgeInsets.all(4),
        child: Align(alignment: Alignment.topCenter, child: widget.cards[i]),
      );
      final trailing = widget.trailingCard;
      final totalCells = order.length + (trailing != null ? 1 : 0);
      return ClipRect(
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          height: totalCells == 0 ? 0 : (totalCells / columns).ceil() * height,
          child: Stack(
            children: [
              for (final (pos, i) in order.indexed)
                AnimatedPositioned(
                  key: ValueKey(widget.ids[i]),
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  left: pos % columns * cell,
                  top: pos ~/ columns * height,
                  width: cell,
                  height: height,
                  child: DragTarget<int>(
                    onWillAcceptWithDetails: (d) {
                      if (d.data != source ||
                          widget.pinned(widget.ids[i]) !=
                              widget.pinned(widget.ids[d.data])) {
                        return false;
                      }
                      if (i != source) {
                        setState(() => target = i);
                      }
                      return true;
                    },
                    onAcceptWithDetails: (d) =>
                        widget.onMove?.call(d.data, target ?? i),
                    builder: (_, _, _) {
                      final cardWidget = Stack(
                        fit: StackFit.expand,
                        children: [
                          Opacity(
                            opacity: source == i ? .22 : 1,
                            child: card(i),
                          ),
                          if (widget.pinned(widget.ids[i]))
                            Positioned(
                              right: 12,
                              top: 14,
                              child: Icon(
                                SonaIcons.pinActive,
                                size: 18,
                                color: widget.accent,
                              ),
                            ),
                        ],
                      );
                      if (widget.onMove == null) {
                        return cardWidget;
                      }
                      return _HoldCardDraggable(
                        data: i,
                        maxSimultaneousDrags: 1,
                        onDragStarted: () =>
                            setState(() => source = target = i),
                        onDragEnd: (_) {
                          if (mounted) {
                            setState(() => source = target = null);
                          }
                        },
                        feedback: ExcludeSemantics(
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: duration,
                            builder: (_, t, child) => tactileProxy(
                              child!,
                              AlwaysStoppedAnimation(t),
                              widget.accent,
                            ),
                            child: SizedBox(
                              width: cell,
                              height: height,
                              child: card(i),
                            ),
                          ),
                        ),
                        child: cardWidget,
                      );
                    },
                  ),
                ),
              if (trailing != null)
                AnimatedPositioned(
                  key: const ValueKey('library_grid_trailing_card'),
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  left: order.length % columns * cell,
                  top: order.length ~/ columns * height,
                  width: cell,
                  height: height,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: trailing,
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

final class _HoldCardDraggable extends LongPressDraggable<int> {
  const _HoldCardDraggable({
    required super.data,
    required super.feedback,
    required super.child,
    super.maxSimultaneousDrags,
    super.onDragStarted,
    super.onDragEnd,
  }) : super(delay: kTactileReorderHoldDelay, hapticFeedbackOnStart: false);

  @override
  DelayedMultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) {
    return ForgivingDelayedMultiDragGestureRecognizer(
      delay: delay,
      allowedButtonsFilter: (int buttons) => buttons == kPrimaryButton,
    )..onStart = onStart;
  }
}
