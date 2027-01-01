/// Listening Habits (24h Bar + 7x24 Heatmap + Time-of-Day Donut + Listener Type — `§8`),
/// Listening Memories (On This Day + Forgotten Tracks + Musical Time Machine — `§9`),
/// Your Colors Palette (`§10`), and Filterable/Searchable Recent Sessions (`§11`).
///
/// Ownership: `lib/ui/widgets/analytics/`. Imports `lib/state/` and `lib/ui/` only.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_dialogs.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/motion/sliding_tabs.dart';
import 'package:ytmusic_client/ui/widgets/status_pill.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';

// ── §8. Listening Habits, 7x24 Heatmap, Time-of-Day Donut & Listener Type ───

final class ListeningHabitsCard extends StatefulWidget {
  const ListeningHabitsCard({
    super.key,
    required this.appState,
    required this.summary,
    required this.strings,
    required this.accentColor,
    required this.onTapHour,
    required this.onTapHeatmapCell,
  });

  final AppState appState;
  final AnalyticsSummary summary;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<int> onTapHour;
  final void Function(int weekday, int hour) onTapHeatmapCell;

  @override
  State<ListeningHabitsCard> createState() => _ListeningHabitsCardState();
}

class _ListeningHabitsCardState extends State<ListeningHabitsCard> {
  TimeOfDayBlock? _hoveredBlock;
  (List<HeatmapCell>, AppStrings, Color, bool)? _gridInputs;
  Widget? _grid;

  String _listenerTitle(AppStrings s, ListenerType t) => switch (t) {
    ListenerType.morning => s.statsListenerMorning,
    ListenerType.afternoon => s.statsListenerAfternoon,
    ListenerType.evening => s.statsListenerEvening,
    ListenerType.night => s.statsListenerNight,
    ListenerType.allDay => s.statsListenerAllDay,
    ListenerType.weekend => s.statsListenerWeekend,
    ListenerType.balanced => s.statsListenerBalanced,
  };

  String _listenerDesc(AppStrings s, ListenerType t) => switch (t) {
    ListenerType.morning => s.statsListenerMorningDesc,
    ListenerType.afternoon => s.statsListenerAfternoonDesc,
    ListenerType.evening => s.statsListenerEveningDesc,
    ListenerType.night => s.statsListenerNightDesc,
    ListenerType.allDay => s.statsListenerAllDayDesc,
    ListenerType.weekend => s.statsListenerWeekendDesc,
    ListenerType.balanced => s.statsListenerBalancedDesc,
  };

  String _blockLabel(AppStrings s, TimeOfDayBlock b) => switch (b) {
    TimeOfDayBlock.morning => s.statsTodMorning,
    TimeOfDayBlock.afternoon => s.statsTodAfternoon,
    TimeOfDayBlock.evening => s.statsTodEvening,
    TimeOfDayBlock.night => s.statsTodNight,
  };

  Color _blockColor(TimeOfDayBlock b, Color accent) => switch (b) {
    TimeOfDayBlock.morning => const Color(0xFFFBBF24),
    TimeOfDayBlock.afternoon => const Color(0xFF38BDF8),
    TimeOfDayBlock.evening => accent,
    TimeOfDayBlock.night => const Color(0xFF818CF8),
  };

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    if (summary.hourlyBuckets.isEmpty && summary.plays == 0) {
      return const SizedBox.shrink();
    }
    final strings = widget.strings;
    final mode = widget.appState.analytics.habitsViewMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isWide = availW >= 780;
        final compactCard = availW < 440;
        final donutPanel = _buildDonutAndListenerPanel(strings, summary);
        final rawRightPanel = mode == AnalyticsHabitsViewMode.hourly
            ? _buildHourlyChart(strings, summary)
            : _buildHeatmap(strings, summary);
        final rightPanel = !isWide && availW < 460
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(width: 440, child: rawRightPanel),
              )
            : rawRightPanel;

        return Container(
          padding: EdgeInsets.all(compactCard ? 14 : 20),
          decoration: BoxDecoration(
            color: const Color(0xFF0C0C10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    strings.statsHabitsTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SlidingTabs<AnalyticsHabitsViewMode>(
                    key: const Key('analytics_habits_view_toggle'),
                    selected: mode,
                    compact: true,
                    equalSlots: false,
                    onSelected: widget.appState.analytics.setHabitsViewMode,
                    options: [
                      SlidingTabsOption(
                        value: AnalyticsHabitsViewMode.hourly,
                        label: strings.statsViewHourly,
                      ),
                      SlidingTabsOption(
                        value: AnalyticsHabitsViewMode.heatmap,
                        label: strings.statsViewHeatmap,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 248, child: donutPanel),
                    const SizedBox(width: 24),
                    Expanded(child: rightPanel),
                  ],
                )
              else ...[
                donutPanel,
                const SizedBox(height: 20),
                rightPanel,
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildDonutAndListenerPanel(
    AppStrings strings,
    AnalyticsSummary summary,
  ) {
    final slices = summary.timeOfDaySlices;
    final dominant = slices.isEmpty
        ? null
        : slices.reduce((a, b) => a.ratio >= b.ratio ? a : b);
    final activeSlice = _hoveredBlock != null
        ? slices.firstWhere(
            (s) => s.block == _hoveredBlock,
            orElse: () => dominant!,
          )
        : dominant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 152,
          height: 152,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(152, 152),
                painter: _TimeOfDayDonutPainter(
                  slices: slices,
                  hoveredBlock: _hoveredBlock,
                  colorFor: (b) => _blockColor(b, widget.accentColor),
                ),
              ),
              if (activeSlice != null)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      strings.completionPercent(activeSlice.displayPercent),
                      key: const Key('analytics_donut_center_percent'),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      _blockLabel(strings, activeSlice.block),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final slice in slices)
              MouseRegion(
                onEnter: (_) => setState(() => _hoveredBlock = slice.block),
                onExit: (_) => setState(() {
                  if (_hoveredBlock == slice.block) _hoveredBlock = null;
                }),
                child: SizedBox(
                  width: 108,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _blockColor(slice.block, widget.accentColor),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _blockLabel(strings, slice.block),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      Text(
                        strings.completionPercent(slice.displayPercent),
                        key: ValueKey(
                          'analytics_donut_legend_${slice.block.name}',
                        ),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _listenerTitle(strings, summary.listenerType),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: widget.accentColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _listenerDesc(strings, summary.listenerType),
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHourlyChart(AppStrings strings, AnalyticsSummary summary) {
    final buckets = summary.hourlyBuckets;
    if (buckets.isEmpty) return const SizedBox.shrink();
    final maxMs = math.max(
      1,
      buckets.map((b) => b.totalListenedMs).reduce(math.max),
    );
    final totalMs = buckets.fold<int>(0, (s, b) => s + b.totalListenedMs);
    final avgPerHour = Duration(milliseconds: totalMs ~/ 24);
    final peakHour = summary.busiestHour ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 20,
          runSpacing: 6,
          children: [
            _HeaderMetric(
              label: strings.statsPeakHour,
              value: '${peakHour.toString().padLeft(2, '0')}:00',
            ),
            _HeaderMetric(
              label: strings.statsAvgPerHour,
              value: strings.formatDurationDetailed(avgPerHour),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 172,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var h = 0; h < buckets.length; h++)
                Expanded(
                  child: Tooltip(
                    message:
                        '${h.toString().padLeft(2, '0')}:00 – ${((h + 1) % 24).toString().padLeft(2, '0')}:00\n'
                        '${strings.formatDurationDetailed(buckets[h].activeListening)} · '
                        '${strings.playsCount(buckets[h].sessions)}',
                    child: InkWell(
                      onTap: buckets[h].totalListenedMs > 0
                          ? () => widget.onTapHour(h)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: buckets[h].totalListenedMs <= 0
                                ? 0.03
                                : math.max(
                                    0.07,
                                    buckets[h].totalListenedMs / maxMs,
                                  ),
                            child: Container(
                              decoration: BoxDecoration(
                                color:
                                    buckets[h].totalListenedMs == maxMs &&
                                        maxMs > 1
                                    ? widget.accentColor
                                    : (buckets[h].totalListenedMs > 0
                                          ? const Color(0xFF343642)
                                          : Colors.white.withValues(
                                              alpha: 0.06,
                                            )),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var h = 0; h < 24; h++)
              Expanded(
                child: Center(
                  child: Text(
                    h % 3 == 0 ? h.toString().padLeft(2, '0') : '',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeatmap(AppStrings strings, AnalyticsSummary summary) {
    final cells = summary.heatmapCells;
    if (cells.length != 168) return const SizedBox.shrink();
    final reducedMotion =
        widget.appState.settings.reduceVisualMotion ||
        MediaQuery.disableAnimationsOf(context);
    // Loading notifications, avatar updates and donut hover don't change the
    // grid. Reuse its widgets and the 168 formatted tooltips in those cases.
    final inputs = (cells, strings, widget.accentColor, reducedMotion);
    if (_gridInputs != inputs) {
      _gridInputs = inputs;
      _grid = null;
    }
    final busiestDayLabel = summary.busiestWeekday != null
        ? strings.weekdayNames[summary.busiestWeekday! - 1]
        : '—';
    final busiestHourLabel = summary.busiestHour != null
        ? '${summary.busiestHour!.toString().padLeft(2, '0')}:00'
        : '—';

    Color colorForIntensity(double v) {
      if (v <= 0.001) return Colors.white.withValues(alpha: 0.05);
      if (v < 0.25) return widget.accentColor.withValues(alpha: 0.22);
      if (v < 0.50) return widget.accentColor.withValues(alpha: 0.45);
      if (v < 0.80) return widget.accentColor.withValues(alpha: 0.72);
      return widget.accentColor;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 24,
          runSpacing: 6,
          children: [
            _HeaderMetric(
              label: strings.statsBusiestWeekday,
              value: busiestDayLabel,
            ),
            _HeaderMetric(
              label: strings.statsPeakHour,
              value: busiestHourLabel,
            ),
          ],
        ),
        const SizedBox(height: 14),
        // 7x24 grid
        _grid ??= RepaintBoundary(
          child: Column(
            children: [
              // Hour labels header
              Padding(
                padding: const EdgeInsets.only(left: 38, bottom: 4),
                child: Row(
                  children: [
                    for (var h = 0; h < 24; h++)
                      Expanded(
                        child: Center(
                          child: Text(
                            h % 3 == 0 ? h.toString().padLeft(2, '0') : '',
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: AppColors.textMuted,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (var wd = 0; wd < 7; wd++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 36,
                        child: Text(
                          strings.weekdayShortNames[wd],
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      for (var h = 0; h < 24; h++)
                        Expanded(
                          child: () {
                            final cell = cells[wd * 24 + h];
                            final nextH = (h + 1) % 24;
                            final tip =
                                '${strings.weekdayNames[wd]} · '
                                '${h.toString().padLeft(2, '0')}:00 – ${nextH.toString().padLeft(2, '0')}:00\n'
                                '${strings.formatDurationDetailed(cell.activeListening)} · ${strings.playsCount(cell.plays)}\n'
                                '${strings.kpiUniqueTracks(cell.uniqueTracks)}'
                                '${cell.topArtistName != null ? '\n${strings.statsTopArtistLabel}: ${cell.topArtistName}' : ''}';
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 1.5,
                              ),
                              child: Tooltip(
                                message: tip,
                                waitDuration: const Duration(milliseconds: 120),
                                child: _HeatmapTile(
                                  key: ValueKey('heatmap-${wd + 1}-$h'),
                                  color: colorForIntensity(cell.intensity),
                                  reducedMotion: reducedMotion,
                                  onTap: cell.plays > 0
                                      ? () => widget.onTapHeatmapCell(wd + 1, h)
                                      : null,
                                ),
                              ),
                            );
                          }(),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              strings.statsScaleLow,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(width: 6),
            for (final level in const [0.0, 0.2, 0.45, 0.72, 1.0]) ...[
              Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: colorForIntensity(level),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
            const SizedBox(width: 6),
            Text(
              strings.statsScaleHigh,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// Hover and press are local to one tile. Updating a period changes the base
// colors directly, without starting up to 168 simultaneous animations.
final class _HeatmapTile extends StatefulWidget {
  const _HeatmapTile({
    required super.key,
    required this.color,
    required this.reducedMotion,
    required this.onTap,
  });

  final Color color;
  final bool reducedMotion;
  final VoidCallback? onTap;

  @override
  State<_HeatmapTile> createState() => _HeatmapTileState();
}

final class _HeatmapTileState extends State<_HeatmapTile> {
  bool _hovered = false;
  bool _pressed = false;

  void _release() {
    if (_pressed) setState(() => _pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final pressed = enabled && _pressed;
    const radius = BorderRadius.all(Radius.circular(4));
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: Listener(
        onPointerDown: enabled
            ? (event) {
                if (event.buttons == kPrimaryButton) {
                  setState(() => _pressed = true);
                }
              }
            : null,
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapCancel: enabled ? _release : null,
          child: AnimatedContainer(
            duration: widget.reducedMotion
                ? Duration.zero
                : Duration(milliseconds: pressed ? 60 : 125),
            curve: Curves.easeOutCubic,
            height: 18,
            transformAlignment: Alignment.center,
            transform: pressed && !widget.reducedMotion
                ? Matrix4.diagonal3Values(0.94, 0.88, 1)
                : Matrix4.identity(),
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: _hovered && enabled
                  ? const [BoxShadow(color: Color(0x48FFFFFF), blurRadius: 5)]
                  : const [],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: radius,
              color: Colors.white.withValues(
                alpha: pressed
                    ? 0.31
                    : _hovered
                    ? (enabled ? 0.16 : 0.06)
                    : 0,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: radius,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _HeaderMetric extends StatelessWidget {
  const _HeaderMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

final class _TimeOfDayDonutPainter extends CustomPainter {
  _TimeOfDayDonutPainter({
    required this.slices,
    required this.hoveredBlock,
    required this.colorFor,
  });

  final List<TimeOfDaySlice> slices;
  final TimeOfDayBlock? hoveredBlock;
  final Color Function(TimeOfDayBlock) colorFor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final baseRadius = math.min(size.width, size.height) * 0.42;
    const strokeW = 16.0;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..color = Colors.white.withValues(alpha: 0.06);
    canvas.drawCircle(center, baseRadius, trackPaint);

    var startAngle = -math.pi / 2;
    for (final s in slices) {
      if (s.ratio <= 0.001) continue;
      final sweep = s.ratio * math.pi * 2;
      final isHovered = hoveredBlock == s.block;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = isHovered ? strokeW + 4 : strokeW
        ..color = colorFor(s.block)
            .withValues(alpha: hoveredBlock == null || isHovered ? 0.95 : 0.40);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: baseRadius),
        startAngle,
        math.max(0.02, sweep - 0.03),
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(_TimeOfDayDonutPainter old) =>
      old.slices != slices || old.hoveredBlock != hoveredBlock;
}

// ── §9. Listening Memories & Musical Time Machine ───────────────────────────

final class ListeningMemoriesCard extends StatefulWidget {
  const ListeningMemoriesCard({
    super.key,
    required this.appState,
    required this.summary,
    required this.strings,
    required this.accentColor,
    required this.onInspectDate,
  });

  final AppState appState;
  final AnalyticsSummary summary;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<DateTime> onInspectDate;

  @override
  State<ListeningMemoriesCard> createState() => _ListeningMemoriesCardState();
}

class _ListeningMemoriesCardState extends State<ListeningMemoriesCard> {
  late final ScrollController _memoriesScrollCtrl;
  late final ScrollController _forgottenScrollCtrl;

  @override
  void initState() {
    super.initState();
    _memoriesScrollCtrl = ScrollController(
      initialScrollOffset: widget.appState.analytics.memoriesScrollOffset,
    )..addListener(_onMemoriesScroll);
    _forgottenScrollCtrl = ScrollController(
      initialScrollOffset: widget.appState.analytics.forgottenScrollOffset,
    )..addListener(_onForgottenScroll);
  }

  void _onMemoriesScroll() {
    if (_memoriesScrollCtrl.hasClients) {
      widget.appState.analytics.memoriesScrollOffset =
          _memoriesScrollCtrl.offset;
    }
  }

  void _onForgottenScroll() {
    if (_forgottenScrollCtrl.hasClients) {
      widget.appState.analytics.forgottenScrollOffset =
          _forgottenScrollCtrl.offset;
    }
  }

  @override
  void dispose() {
    _memoriesScrollCtrl.removeListener(_onMemoriesScroll);
    _memoriesScrollCtrl.dispose();
    _forgottenScrollCtrl.removeListener(_onForgottenScroll);
    _forgottenScrollCtrl.dispose();
    super.dispose();
  }

  String _offsetLabel(AppStrings s, MemoryOffsetKind kind) => switch (kind) {
    MemoryOffsetKind.oneWeek => s.memoryOneWeekAgo,
    MemoryOffsetKind.oneMonth => s.memoryOneMonthAgo,
    MemoryOffsetKind.threeMonths => s.memoryThreeMonthsAgo,
    MemoryOffsetKind.sixMonths => s.memorySixMonthsAgo,
    MemoryOffsetKind.oneYear => s.memoryOneYearAgo,
  };

  String _dayKeyFor(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  Widget _buildMemoryCard(
    AppStrings strings,
    MemoryOnThisDay mem, {
    double? width,
  }) {
    final thumb =
        mem.topTrack.thumbnailUrl ??
        pickBestThumbnailUrl(const [], videoId: mem.topTrack.videoId);
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _offsetLabel(strings, mem.offsetKind),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: widget.accentColor,
                  ),
                ),
              ),
              Text(
                strings.formatFullDate(mem.dateLocal),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            strings.memoryDaySummary(
              strings.formatDurationDetailed(mem.totalListening),
              mem.topArtistName,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TrackArtwork(url: thumb, size: 42, borderRadius: 6),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mem.topTrack.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      strings.localizeArtist(mem.topTrack.artistLabel),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => unawaited(
              widget.appState.queue.loadTracks(
                mem.dayTracksChronological,
                origin: QueueOrigin.home,
                autoPlay: true,
                sourceLabel: strings.formatFullDate(mem.dateLocal),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(SonaIcons.play, size: 13, color: widget.accentColor),
                  const SizedBox(width: 6),
                  Text(
                    strings.memoryReplayDay,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: widget.accentColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOnThisDaySection(AppStrings strings, AnalyticsSummary summary) {
    final memories = summary.memoriesOnThisDay;
    if (memories.isEmpty) return const SizedBox.shrink();
    if (memories.length == 1) {
      return _buildMemoryCard(strings, memories.first);
    }
    return SizedBox(
      height: 174,
      child: ListView.separated(
        controller: _memoriesScrollCtrl,
        scrollDirection: Axis.horizontal,
        itemCount: memories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, idx) =>
            _buildMemoryCard(strings, memories[idx], width: 300),
      ),
    );
  }

  Widget _buildSelectedDayPreview(
    AppStrings strings,
    AnalyticsSummary summary,
    DateTime calendarMonth,
  ) {
    final analytics = widget.appState.analytics;
    DateTime? previewDate = analytics.memoriesSelectedDayLocal;
    CalendarDayActivity? activity = previewDate != null
        ? summary.calendarActivity[_dayKeyFor(previewDate)]
        : null;

    if (activity == null && summary.calendarActivity.isNotEmpty) {
      final monthPrefix =
          '${calendarMonth.year.toString().padLeft(4, '0')}-'
          '${calendarMonth.month.toString().padLeft(2, '0')}-';
      final matchingKeys =
          summary.calendarActivity.keys
              .where((k) => k.startsWith(monthPrefix))
              .toList()
            ..sort();
      final fallbackKey = matchingKeys.isNotEmpty
          ? matchingKeys.last
          : (summary.calendarActivity.keys.toList()..sort()).last;
      activity = summary.calendarActivity[fallbackKey];
      final parts = fallbackKey.split('-');
      if (parts.length == 3) {
        previewDate = DateTime(
          int.parse(parts[0]),
          int.parse(parts[1]),
          int.parse(parts[2]),
        );
      }
    }

    if (previewDate == null || activity == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          strings.statsSelectCalendarDayHint,
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
      );
    }

    final targetDate = previewDate;
    return Container(
      key: const Key('analytics_calendar_day_preview'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.accentColor.withValues(alpha: 0.25)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.formatFullDate(targetDate),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${strings.formatDurationDetailed(activity.activeListening)} · '
                '${strings.playsCount(activity.plays)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          OutlinedButton.icon(
            onPressed: () => widget.onInspectDate(targetDate),
            icon: Icon(SonaIcons.history, size: 13, color: widget.accentColor),
            label: Text(
              strings.statsInspectFullDay,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: widget.accentColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarSection(
    AppStrings strings,
    AnalyticsSummary summary,
    DateTime calendarMonth,
    DateTime today,
    bool canNextMonth,
  ) {
    final analytics = widget.appState.analytics;
    final selectedDayKey = analytics.memoriesSelectedDayLocal != null
        ? _dayKeyFor(analytics.memoriesSelectedDayLocal!)
        : null;
    final firstWeekday = calendarMonth.weekday;
    final daysInMonth = DateTime(
      calendarMonth.year,
      calendarMonth.month + 1,
      0,
    ).day;
    final blanks = firstWeekday - 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.memoryTimeMachineTitle,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  strings.memoryTimeMachineHint,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(SonaIcons.back, size: 15),
                  onPressed: () => analytics.setMemoriesCalendarMonth(
                    DateTime(calendarMonth.year, calendarMonth.month - 1),
                  ),
                ),
                Text(
                  '${strings.monthNames[calendarMonth.month - 1]} ${calendarMonth.year}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                IconButton(
                  icon: const Icon(SonaIcons.forward, size: 15),
                  onPressed: canNextMonth
                      ? () => analytics.setMemoriesCalendarMonth(
                          DateTime(calendarMonth.year, calendarMonth.month + 1),
                        )
                      : null,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Column(
          children: [
            Row(
              children: [
                for (final wd in strings.weekdayShortNames)
                  Expanded(
                    child: Center(
                      child: Text(
                        wd,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: blanks + daysInMonth,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                childAspectRatio: 1.45,
              ),
              itemBuilder: (_, idx) {
                if (idx < blanks) return const SizedBox.shrink();
                final day = idx - blanks + 1;
                final dt = DateTime(
                  calendarMonth.year,
                  calendarMonth.month,
                  day,
                );
                final key = _dayKeyFor(dt);
                final act = summary.calendarActivity[key];
                final isFuture = dt.isAfter(today);
                final isSelected = selectedDayKey == key;
                final bg = act != null
                    ? widget.accentColor.withValues(
                        alpha: (0.18 + act.intensity * 0.72).clamp(0.18, 0.90),
                      )
                    : Colors.white.withValues(alpha: 0.03);
                return Tooltip(
                  message: act != null
                      ? '${strings.formatFullDate(dt)}\n${strings.formatDurationDetailed(act.activeListening)} · ${strings.playsCount(act.plays)}'
                      : strings.formatFullDate(dt),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: isFuture
                        ? null
                        : () {
                            analytics.setMemoriesSelectedDay(dt);
                            widget.onInspectDate(dt);
                          },
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(6),
                        border: isSelected
                            ? Border.all(color: Colors.white, width: 1.4)
                            : null,
                      ),
                      child: Text(
                        '$day',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: act != null
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: isFuture
                              ? AppColors.textMuted.withValues(alpha: 0.3)
                              : (act != null && act.intensity > 0.65
                                    ? AppColors.bg
                                    : AppColors.textPrimary),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildForgottenSection(AppStrings strings, AnalyticsSummary summary) {
    if (summary.forgottenTracks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              strings.memoryForgottenTitle,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => unawaited(
                    widget.appState.queue.loadTracks(
                      summary.forgottenTracks
                          .map((f) => f.toTrack())
                          .toList(growable: false),
                      origin: QueueOrigin.home,
                      autoPlay: true,
                      sourceLabel: strings.memoryForgottenTitle,
                    ),
                  ),
                  icon: const Icon(SonaIcons.play, size: 13),
                  label: Text(strings.playAll),
                ),
                TextButton.icon(
                  onPressed: () => unawaited(
                    createPlaylistFromAnalyticsTracks(
                      context: context,
                      appState: widget.appState,
                      strings: strings,
                      suggestedTitle: strings.memoryForgottenTitle,
                      tracks: summary.forgottenTracks
                          .map((f) => f.toTrack())
                          .toList(growable: false),
                      accentColor: widget.accentColor,
                    ),
                  ),
                  icon: const Icon(SonaIcons.playlist, size: 13),
                  label: Text(strings.statsSaveAsPlaylist),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 86,
          child: ListView.separated(
            controller: _forgottenScrollCtrl,
            scrollDirection: Axis.horizontal,
            itemCount: summary.forgottenTracks.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, idx) {
              final f = summary.forgottenTracks[idx];
              final thumb =
                  f.thumbnailUrl ??
                  pickBestThumbnailUrl(const [], videoId: f.videoId);
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => unawaited(
                  widget.appState.queue.startRadio(f.toTrack(), autoPlay: true),
                ),
                child: Container(
                  width: 280,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      TrackArtwork(url: thumb, size: 50, borderRadius: 6),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              f.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              strings.localizeArtist(f.artistLabel),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              strings.memoryForgottenSubtitle(
                                f.historicalPlays,
                                f.daysSinceLastPlayed,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: widget.accentColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final hasMemories = summary.memoriesOnThisDay.isNotEmpty;
    final hasForgotten = summary.forgottenTracks.isNotEmpty;
    final hasCalendar = summary.calendarActivity.isNotEmpty;
    if (!hasMemories && !hasForgotten && !hasCalendar) {
      return const SizedBox.shrink();
    }

    final strings = widget.strings;
    final analytics = widget.appState.analytics;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final calendarMonth =
        analytics.memoriesCalendarMonth ?? DateTime(now.year, now.month, 1);
    final canNextMonth =
        calendarMonth.year < today.year ||
        (calendarMonth.year == today.year && calendarMonth.month < today.month);

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isWide = availW >= 740;
        final compactCard = availW < 440;

        return Container(
          key: const Key('analytics_memories_card'),
          padding: EdgeInsets.all(compactCard ? 14 : 20),
          decoration: BoxDecoration(
            color: const Color(0xFF0C0C10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(SonaIcons.history, size: 17, color: widget.accentColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.statsMemoriesTitle,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          strings.statsMemoriesSubtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Dynamic responsive placement (`§10`): on wide screens place
              // Calendar + On This Day / Selected Day Summary side-by-side so a
              // single memory card never leaves a huge empty void on the right.
              if (isWide && hasCalendar) ...[
                Row(
                  key: const Key('analytics_memories_wide_split'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: math.min(360.0, availW * 0.45),
                      child: _buildCalendarSection(
                        strings,
                        summary,
                        calendarMonth,
                        today,
                        canNextMonth,
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (hasMemories) ...[
                            _buildOnThisDaySection(strings, summary),
                            const SizedBox(height: 12),
                          ],
                          _buildSelectedDayPreview(
                            strings,
                            summary,
                            calendarMonth,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (hasForgotten) ...[
                  const SizedBox(height: 20),
                  _buildForgottenSection(strings, summary),
                ],
              ] else ...[
                if (hasMemories) _buildOnThisDaySection(strings, summary),
                if (hasForgotten) ...[
                  if (hasMemories) const SizedBox(height: 20),
                  _buildForgottenSection(strings, summary),
                ],
                if (hasCalendar) ...[
                  if (hasMemories || hasForgotten) const SizedBox(height: 20),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: _buildCalendarSection(
                      strings,
                      summary,
                      calendarMonth,
                      today,
                      canNextMonth,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildSelectedDayPreview(strings, summary, calendarMonth),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

// ── §10. Your Colors Palette ────────────────────────────────────────────────

final class YourColorsCard extends StatefulWidget {
  const YourColorsCard({
    super.key,
    required this.appState,
    required this.summary,
    required this.strings,
  });

  final AppState appState;
  final AnalyticsSummary summary;
  final AppStrings strings;

  @override
  State<YourColorsCard> createState() => _YourColorsCardState();
}

class _YourColorsCardState extends State<YourColorsCard> {
  int _hoveredIdx = -1;

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final analytics = widget.appState.analytics;
    final monthly = summary.monthlyColorPalettes;
    final selectedMonthKey =
        monthly.any((m) => m.key == analytics.selectedColorMonthKey)
        ? analytics.selectedColorMonthKey
        : null;
    List<ListeningColorSwatch> activeSwatches = summary.colorSwatches;
    String title = widget.strings.statsYourColorsTitle;

    if (selectedMonthKey != null) {
      for (final m in monthly) {
        if (m.key == selectedMonthKey) {
          activeSwatches = m.swatches;
          title = widget.strings.statsMonthColorsTitle(
            widget.strings.monthNames[m.month - 1],
          );
          break;
        }
      }
    }
    if (activeSwatches.isEmpty) return const SizedBox.shrink();

    final strings = widget.strings;
    final gradientColors = activeSwatches.length >= 2
        ? [
            for (final s in activeSwatches.take(5))
              Color(s.argb).withValues(alpha: 0.16),
          ]
        : [
            Color(activeSwatches.first.argb).withValues(alpha: 0.16),
            AppColors.bg,
          ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    strings.statsYourColorsSubtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
              if (monthly.length > 1)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      selected: selectedMonthKey == null,
                      label: Text(
                        strings.statsSelectedPeriodLabel,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      onSelected: (_) =>
                          analytics.setSelectedColorMonthKey(null),
                    ),
                    for (final m in monthly)
                      ChoiceChip(
                        selected: selectedMonthKey == m.key,
                        label: Text(
                          '${strings.monthNames[m.month - 1]} ${m.year}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onSelected: (_) =>
                            analytics.setSelectedColorMonthKey(m.key),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, stripConstraints) {
              final totalFlex = activeSwatches.fold<int>(
                0,
                (sum, sw) => sum + math.max(10, (sw.weightRatio * 100).round()),
              );
              return SizedBox(
                height: 76,
                child: Row(
                  children: [
                    for (var i = 0; i < activeSwatches.length; i++)
                      Expanded(
                        flex: math.max(
                          10,
                          (activeSwatches[i].weightRatio * 100).round(),
                        ),
                        child: () {
                          final sw = activeSwatches[i];
                          final flexVal = math.max(
                            10,
                            (sw.weightRatio * 100).round(),
                          );
                          final estSliceW = totalFlex > 0
                              ? (stripConstraints.maxWidth *
                                    flexVal /
                                    totalFlex)
                              : 0.0;
                          final showHex = estSliceW >= 62;
                          final hovered = _hoveredIdx == i;
                          return MouseRegion(
                            cursor: SystemMouseCursors.click,
                            onEnter: (_) => setState(() => _hoveredIdx = i),
                            onExit: (_) => setState(() {
                              if (_hoveredIdx == i) _hoveredIdx = -1;
                            }),
                            child: Tooltip(
                              message:
                                  '${sw.hex}${sw.sourceAlbums.isNotEmpty ? '\n${sw.sourceAlbums.join(' · ')}' : ''}',
                              child: GestureDetector(
                                onTap: () =>
                                    _showColorActions(context, sw, strings),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Color(sw.argb),
                                    borderRadius: BorderRadius.circular(
                                      hovered ? 12 : 9,
                                    ),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: hovered ? 0.65 : 0.14,
                                      ),
                                      width: hovered ? 2 : 1,
                                    ),
                                  ),
                                  alignment: Alignment.bottomLeft,
                                  padding: const EdgeInsets.all(8),
                                  child: showHex
                                      ? AnimatedOpacity(
                                          duration: const Duration(
                                            milliseconds: 140,
                                          ),
                                          opacity: hovered ? 1.0 : 0.78,
                                          child: Text(
                                            sw.hex,
                                            maxLines: 1,
                                            softWrap: false,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color:
                                                  wcagContrastRatio(
                                                        sw.argb,
                                                        0xFFFFFFFF,
                                                      ) >=
                                                      3.0
                                                  ? Colors.white
                                                  : Colors.black,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          );
                        }(),
                      ),
                  ],
                ),
              );
            },
          ),
          if (_hoveredIdx >= 0 && _hoveredIdx < activeSwatches.length) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  activeSwatches[_hoveredIdx].hex,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                if (activeSwatches[_hoveredIdx].sourceAlbums.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      activeSwatches[_hoveredIdx].sourceAlbums.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showColorActions(
    BuildContext context,
    ListeningColorSwatch swatch,
    AppStrings strings,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.borderHover),
        ),
        title: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(swatch.argb),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              swatch.hex,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        content: swatch.sourceAlbums.isNotEmpty
            ? Text(
                swatch.sourceAlbums.join(' · '),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              )
            : null,
        actions: [
          TextButton.icon(
            onPressed: () {
              unawaited(Clipboard.setData(ClipboardData(text: swatch.hex)));
              Navigator.of(ctx).pop();
              AppToastHost.show(
                context,
                message: strings.statsHexCopiedToast(swatch.hex),
                icon: SonaIcons.copy,
              );
            },
            icon: const Icon(SonaIcons.copy, size: 14),
            label: Text(strings.statsCopyHex),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Color(swatch.argb),
              foregroundColor: wcagContrastRatio(swatch.argb, 0xFFFFFFFF) >= 3.0
                  ? Colors.white
                  : Colors.black,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await widget.appState.settings.setCustomStaticThemeColor(
                swatch.argb,
              );
              if (!context.mounted) return;
              AppToastHost.show(
                context,
                message: strings.statsThemeColorAppliedToast(swatch.hex),
                icon: SonaIcons.palette,
                stripeColor: Color(swatch.argb),
              );
            },
            icon: const Icon(SonaIcons.palette, size: 14),
            label: Text(strings.statsSetAsThemeColor),
          ),
        ],
      ),
    );
  }
}

// ── §11. Filterable & Searchable Recent Sessions Card ───────────────────────

final class RecentSessionsFilterCard extends StatefulWidget {
  const RecentSessionsFilterCard({
    super.key,
    required this.appState,
    required this.strings,
    required this.accentColor,
  });

  final AppState appState;
  final AppStrings strings;
  final Color accentColor;

  @override
  State<RecentSessionsFilterCard> createState() =>
      _RecentSessionsFilterCardState();
}

class _RecentSessionsFilterCardState extends State<RecentSessionsFilterCard> {
  late final TextEditingController _searchCtrl;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(
      text: widget.appState.analytics.sessionSearchQuery,
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  String _outcomeFilterLabel(AppStrings s, SessionOutcomeFilter f) =>
      switch (f) {
        SessionOutcomeFilter.all => s.sessionFilterAll,
        SessionOutcomeFilter.completed => s.sessionFilterCompleted,
        SessionOutcomeFilter.skipped => s.sessionFilterSkipped,
        SessionOutcomeFilter.abandoned => s.sessionFilterAbandoned,
        SessionOutcomeFilter.replaced => s.sessionFilterReplaced,
        SessionOutcomeFilter.interrupted => s.sessionFilterInterrupted,
        SessionOutcomeFilter.error => s.sessionFilterError,
      };

  String _originFilterLabel(AppStrings s, SessionPlaybackOriginFilter f) =>
      switch (f) {
        SessionPlaybackOriginFilter.all => s.sessionOriginAll,
        SessionPlaybackOriginFilter.online => s.sessionOriginOnline,
        SessionPlaybackOriginFilter.offline => s.sessionOriginOffline,
        SessionPlaybackOriginFilter.local => s.sessionOriginLocal,
      };

  @override
  Widget build(BuildContext context) {
    final analytics = widget.appState.analytics;
    final strings = widget.strings;
    final sessions = analytics.pagedRecentSessions;
    if (!(_debounce?.isActive ?? false) &&
        _searchCtrl.text != analytics.sessionSearchQuery) {
      _searchCtrl.value = TextEditingValue(
        text: analytics.sessionSearchQuery,
        selection: TextSelection.collapsed(
          offset: analytics.sessionSearchQuery.length,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 600.0;
        final compactCard = availW < 440;
        final searchW = math.min(
          260.0,
          math.max(160.0, availW - (compactCard ? 28 : 40)),
        );
        final hasSearch = analytics.hasActiveSessionSearch;
        final hasFilters = analytics.hasActiveSessionChipFilters;

        Widget buildEmptyState() {
          final String message;
          String? actionLabel;
          Key? emptyKey;
          Key? buttonKey;
          VoidCallback? onClear;

          if (hasSearch && hasFilters) {
            message = strings.sessionsEmptySearchAndFilters;
            actionLabel = strings.sessionsClearAllFilters;
            emptyKey = const Key('recent_sessions_empty_search_and_filters');
            buttonKey = const Key('recent_sessions_clear_all_btn');
            onClear = () {
              _debounce?.cancel();
              _searchCtrl.clear();
              unawaited(analytics.clearAllSessionFilters());
              setState(() {});
            };
          } else if (hasSearch) {
            message = strings.sessionsEmptySearch;
            actionLabel = strings.sessionsClearSearch;
            emptyKey = const Key('recent_sessions_empty_search');
            buttonKey = const Key('recent_sessions_clear_search_btn');
            onClear = () {
              _debounce?.cancel();
              _searchCtrl.clear();
              unawaited(analytics.clearSessionSearch());
              setState(() {});
            };
          } else if (hasFilters) {
            message = strings.sessionsEmptyFilters;
            actionLabel = strings.sessionsClearFilters;
            emptyKey = const Key('recent_sessions_empty_filters');
            buttonKey = const Key('recent_sessions_clear_filters_btn');
            onClear = () => unawaited(analytics.clearSessionChipFilters());
          } else {
            message = strings.noSessionsYet;
            emptyKey = const Key('recent_sessions_empty_timeframe');
          }

          return Padding(
            key: emptyKey,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  if (actionLabel != null && onClear != null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      key: buttonKey,
                      onPressed: onClear,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: widget.accentColor,
                        side: BorderSide(
                          color: widget.accentColor.withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Text(
                        actionLabel,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        return Container(
          padding: EdgeInsets.all(compactCard ? 14 : 20),
          decoration: BoxDecoration(
            color: const Color(0xFF0C0C10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          strings.recentSessions,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '(${strings.formatInt(analytics.totalRecentSessions)})',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    width: searchW,
                    height: 34,
                    child: TextField(
                      key: const Key('recent_sessions_search_field'),
                      controller: _searchCtrl,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        prefixIcon: const Icon(
                          SonaIcons.search,
                          size: 14,
                          color: AppColors.textMuted,
                        ),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(SonaIcons.close, size: 14),
                                onPressed: () {
                                  _debounce?.cancel();
                                  _searchCtrl.clear();
                                  unawaited(analytics.clearSessionSearch());
                                  setState(() {});
                                },
                              )
                            : null,
                        hintText: strings.sessionSearchHint,
                        hintStyle: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                        filled: true,
                        fillColor: AppColors.card,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                      onChanged: (v) {
                        setState(() {});
                        _debounce?.cancel();
                        _debounce = Timer(
                          const Duration(milliseconds: 180),
                          () {
                            unawaited(analytics.setSessionSearchQuery(v));
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Status & playback origin filters
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in SessionOutcomeFilter.values)
                    _MiniFilterChip(
                      label: _outcomeFilterLabel(strings, f),
                      selected: analytics.sessionOutcomeFilter == f,
                      accent: widget.accentColor,
                      onTap: () =>
                          unawaited(analytics.setSessionOutcomeFilter(f)),
                    ),
                  const SizedBox(width: 8),
                  for (final o in SessionPlaybackOriginFilter.values)
                    _MiniFilterChip(
                      label: _originFilterLabel(strings, o),
                      selected: analytics.sessionOriginFilter == o,
                      accent: const Color(0xFF38BDF8),
                      onTap: () =>
                          unawaited(analytics.setSessionOriginFilter(o)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (analytics.loadingSessionsPage)
                Padding(
                  key: const Key('recent_sessions_loading'),
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      strings.loading,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                )
              else if (analytics.sessionsPageError)
                Padding(
                  key: const Key('recent_sessions_error'),
                  padding: const EdgeInsets.symmetric(
                    vertical: 24,
                    horizontal: 12,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          strings.sessionsLoadError,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          key: const Key('recent_sessions_retry_button'),
                          onPressed: () =>
                              unawaited(analytics.retryRecentSessionsPage()),
                          icon: const Icon(SonaIcons.refresh, size: 14),
                          label: Text(strings.retry),
                        ),
                      ],
                    ),
                  ),
                )
              else if (sessions.isEmpty)
                buildEmptyState()
              else ...[
                for (final s in sessions)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => unawaited(
                      showSessionDetailDialog(
                        context: context,
                        session: s,
                        strings: strings,
                        accentColor: widget.accentColor,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 7,
                      ),
                      child: Row(
                        children: [
                          TrackArtwork(
                            url:
                                s.thumbnailUrl ??
                                pickBestThumbnailUrl(
                                  const [],
                                  videoId: s.videoId,
                                ),
                            size: 38,
                            borderRadius: 6,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Tooltip(
                                  message: s.title,
                                  waitDuration: const Duration(
                                    milliseconds: 450,
                                  ),
                                  child: Text(
                                    s.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${strings.localizeArtist(s.artistLabel, fallback: strings.unknownArtist)} · '
                                  '${strings.formatDurationDetailed(Duration(milliseconds: s.activeMs))} · '
                                  '${strings.formatDateTimeShort(DateTime.fromMillisecondsSinceEpoch(s.startedAtMs, isUtc: true).toLocal())}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusPill(
                            label: strings.outcomeLabel(s.outcome.name),
                            filled: true,
                            color: switch (s.outcome) {
                              PlayEventOutcome.completed =>
                                AppColors.statusGreen,
                              PlayEventOutcome.error => AppColors.danger,
                              PlayEventOutcome.skipped => AppColors.warning,
                              _ => AppColors.textMuted,
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  key: const Key('recent_sessions_pagination_bar'),
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      key: const Key('recent_sessions_prev_page'),
                      onPressed:
                          analytics.hasPreviousSessionsPage &&
                              !analytics.loadingSessionsPage
                          ? () => unawaited(
                              analytics.previousRecentSessionsPage(),
                            )
                          : null,
                      icon: const Icon(SonaIcons.back, size: 16),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '${analytics.recentSessionsPage + 1} / ${analytics.totalRecentSessionPages}',
                        key: const Key('recent_sessions_page_indicator'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('recent_sessions_next_page'),
                      onPressed:
                          analytics.hasNextSessionsPage &&
                              !analytics.loadingSessionsPage
                          ? () => unawaited(analytics.nextRecentSessionsPage())
                          : null,
                      icon: const Icon(SonaIcons.forward, size: 16),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

final class _MiniFilterChip extends StatelessWidget {
  const _MiniFilterChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : AppColors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? accent.withValues(alpha: 0.55) : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}
