/// Statistics Hero Banner (with calm `ShoreBackdrop`, animated numeric count,
/// 7-option timeframe selector + custom date picker, previous-period comparison),
/// 4 KPI Summary Cards, and Listening Insights Carousel (`§1`, `§2`, `§3`).
///
/// Ownership: `lib/ui/widgets/analytics/`. Imports `lib/state/` and `lib/ui/` only.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_comparison.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_dialogs.dart';
import 'package:ytmusic_client/ui/widgets/analytics_account_filter.dart';
import 'package:ytmusic_client/ui/widgets/motion/sliding_tabs.dart';
import 'package:ytmusic_client/ui/widgets/performance_backdrop.dart';
import 'package:ytmusic_client/ui/widgets/shore_backdrop.dart';

/// Hero banner (`§1.1`, `§1.2`, `§1.3`, `§1.4`) featuring Sona's calm Shore wave
/// strictly behind the top summary block, pausing GPU ticks when scrolled away.
final class AnalyticsHeroHeader extends StatefulWidget {
  const AnalyticsHeroHeader({
    super.key,
    required this.appState,
    required this.strings,
    required this.summary,
    required this.heroPalette,
    required this.accentColor,
    required this.statsRevision,
    required this.heroVisible,
    required this.reducedMotion,
  });

  final AppState appState;
  final AppStrings strings;
  final AnalyticsSummary summary;
  final TrackPalette heroPalette;
  final Color accentColor;
  final int statsRevision;
  final bool heroVisible;
  final bool reducedMotion;

  @override
  State<AnalyticsHeroHeader> createState() => _AnalyticsHeroHeaderState();
}

class _AnalyticsHeroHeaderState extends State<AnalyticsHeroHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _countCtrl;
  int _fromSeconds = 0;
  int _toSeconds = 0;
  int _lastAnimatedRevision = -1;

  @override
  void initState() {
    super.initState();
    _countCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _toSeconds = widget.summary.activeListening.inSeconds;
    _lastAnimatedRevision = widget.statsRevision;
    if (widget.reducedMotion || _toSeconds == 0) {
      _fromSeconds = _toSeconds;
      _countCtrl.value = 1.0;
    } else {
      _fromSeconds = 0;
      _countCtrl.forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(covariant AnalyticsHeroHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    final analytics = widget.appState.analytics;
    final nextSec = widget.summary.activeListening.inSeconds;
    final hideHeroStats =
        analytics.hasError ||
        analytics.isRetrying ||
        analytics.isSwitchingAccount ||
        analytics.hasAccountMismatch ||
        analytics.hidesStaleContent ||
        (analytics.hasLoadedOnce &&
            !analytics.loading &&
            !analytics.isRequestedScopeCommitted);
    // Animate ONLY when the underlying statistics revision changed (initial load
    // or timeframe/account update), NEVER on unrelated UI rebuilds (`§1.1`, `§5`).
    if (hideHeroStats) {
      _countCtrl.stop();
      _fromSeconds = 0;
      _toSeconds = 0;
      _lastAnimatedRevision = -1;
      _countCtrl.value = 1.0;
      return;
    }
    if (widget.statsRevision != _lastAnimatedRevision) {
      _lastAnimatedRevision = widget.statsRevision;
      final cur = _lerpedSeconds();
      _countCtrl.stop();
      _fromSeconds = cur;
      _toSeconds = nextSec;
      if (widget.reducedMotion || _fromSeconds == _toSeconds) {
        _fromSeconds = _toSeconds;
        _countCtrl.value = 1.0;
      } else {
        _countCtrl.forward(from: 0.0);
      }
    }
  }

  int _lerpedSeconds() {
    final t = Curves.easeOutCubic.transform(_countCtrl.value);
    return (_fromSeconds + (_toSeconds - _fromSeconds) * t).round().clamp(
      0,
      1 << 40,
    );
  }

  @override
  void dispose() {
    _countCtrl.dispose();
    super.dispose();
  }

  String _rangeCaption(AppStrings s, AnalyticsTimeframe tf) {
    return switch (tf) {
      AnalyticsTimeframe.today => s.statsHeroRangeToday,
      AnalyticsTimeframe.last7Days => s.statsHeroRange7d,
      AnalyticsTimeframe.last30Days => s.statsHeroRange30d,
      AnalyticsTimeframe.last3Months => s.statsHeroRange3m,
      AnalyticsTimeframe.last12Months => s.statsHeroRange12m,
      AnalyticsTimeframe.allTime => s.statsHeroRangeAllTime,
      AnalyticsTimeframe.custom => () {
        final f =
            widget.appState.analytics.displayedCustomFromLocal ??
            widget.appState.analytics.customFromLocal;
        final t =
            widget.appState.analytics.displayedCustomToLocal ??
            widget.appState.analytics.customToLocal;
        if (f != null && t != null) {
          if (AnalyticsComparison.sameDay(f, t)) {
            return s.statsSingleDayCaption(f);
          }
          return s.statsHeroRangeCaption(
            f.year == t.year
                ? '${s.formatDayMonth(f)} – ${s.formatDayMonth(t)}'
                : s.formatDateRange(f, t),
          );
        }
        return s.statsHeroRangeCaption(s.rangeCustom);
      }(),
    };
  }

  Future<void> _openCustomRangePicker() async {
    final analytics = widget.appState.analytics;
    final picked = await showCustomDateRangeDialog(
      context: context,
      strings: widget.strings,
      accentColor: widget.accentColor,
      initialStart: analytics.customFromLocal,
      initialEnd: analytics.customToLocal,
      onClear: analytics.timeframe == AnalyticsTimeframe.custom
          ? () => unawaited(analytics.clearCustomDateRange())
          : null,
    );
    if (picked != null && mounted) {
      await analytics.setCustomDateRange(
        startLocalDay: picked.start,
        endLocalDay: picked.end,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final analytics = app.analytics;
    final strings = widget.strings;
    final summary = widget.summary;
    final liveEnabled =
        !app.settings.performanceMode &&
        !widget.reducedMotion &&
        app.settings.liveBackdrop.value;

    final staticGradient = AnimatedAmbientGradient(
      center: const Alignment(-0.4, -0.5),
      radius: 1.45,
      reducedMotion: widget.reducedMotion,
      duration: const Duration(milliseconds: 600),
      colors: [
        Color(widget.heroPalette.dominantArgb).withValues(alpha: 0.42),
        Color(widget.heroPalette.darkSurfaceArgb).withValues(alpha: 0.72),
        AppColors.bg,
      ],
    );

    final comparison = AnalyticsComparison(summary, strings);
    final deltaPct = comparison.change(ComparisonMetric.listening)?.round();

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isCompactHero = availW < 520;
        final compactTabs = availW < 860;
        final heroNumFont = availW >= 560
            ? 52.0
            : (availW >= 380 ? 40.0 : 32.0);
        final heroUnitFont = availW >= 560
            ? 22.0
            : (availW >= 380 ? 17.0 : 15.0);

        return Padding(
          padding: EdgeInsets.fromLTRB(
            isCompactHero ? 16 : 22,
            isCompactHero ? 18 : 22,
            isCompactHero ? 16 : 22,
            isCompactHero ? 20 : 26,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top controls row: Title + Account filter + Timeframe selector
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    strings.analyticsTitle,
                    style: TextStyle(
                      fontSize: isCompactHero ? 19 : 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (app.settings.accounts.isNotEmpty)
                        AnalyticsAccountFilter(
                          key: const Key('analytics-account-scope'),
                          settings: app.settings,
                          strings: strings,
                          selectedId: analytics.selectedAccountId,
                          onSelected: analytics.selectAccount,
                        ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: math.max(
                            180.0,
                            availW - (isCompactHero ? 32 : 44),
                          ),
                        ),
                        child: RepaintBoundary(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SlidingTabs<AnalyticsTimeframe>(
                              key: const Key(
                                'analytics_timeframe_sliding_tabs',
                              ),
                              selected:
                                  analytics.timeframe ==
                                      AnalyticsTimeframe.custom
                                  ? AnalyticsTimeframe.custom
                                  : analytics.timeframe,
                              equalSlots: false,
                              allowReselect: true,
                              canSelectOptimistically: (tf) =>
                                  tf != AnalyticsTimeframe.custom,
                              compact: compactTabs,
                              onSelected: (tf) {
                                if (tf == AnalyticsTimeframe.custom) {
                                  unawaited(_openCustomRangePicker());
                                } else if (tf == analytics.timeframe) {
                                  if (analytics.hasError) {
                                    unawaited(analytics.retry());
                                  }
                                } else {
                                  unawaited(analytics.setTimeframe(tf));
                                }
                              },
                              options: [
                                SlidingTabsOption(
                                  value: AnalyticsTimeframe.today,
                                  label: strings.rangeToday,
                                ),
                                SlidingTabsOption(
                                  value: AnalyticsTimeframe.last7Days,
                                  label: strings.range7d,
                                ),
                                SlidingTabsOption(
                                  value: AnalyticsTimeframe.last30Days,
                                  label: strings.range30d,
                                ),
                                SlidingTabsOption(
                                  value: AnalyticsTimeframe.last3Months,
                                  label: strings.range3m,
                                ),
                                SlidingTabsOption(
                                  value: AnalyticsTimeframe.last12Months,
                                  label: strings.range12m,
                                ),
                                SlidingTabsOption(
                                  value: AnalyticsTimeframe.allTime,
                                  label: strings.rangeAll,
                                ),
                                SlidingTabsOption(
                                  value: AnalyticsTimeframe.custom,
                                  label: strings.rangeCustom,
                                  icon: SonaIcons.calendar,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Big animated hero duration (`28 sa 57 dk`, or `14 dk 22 sn` if <1h).
              // Hidden completely during error, retry, account switch, or scope mismatch
              // so stale personal stats from a previous account or period NEVER appear.
              if (analytics.hasError)
                const SizedBox.shrink()
              else if (analytics.isSwitchingAccount ||
                  analytics.isRetrying ||
                  analytics.hasAccountMismatch ||
                  analytics.hidesStaleContent ||
                  (analytics.hasLoadedOnce &&
                      !analytics.loading &&
                      !analytics.isRequestedScopeCommitted)) ...[
                Text(
                  strings.loading,
                  key: const Key('analytics_hero_switching_account'),
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary.withValues(alpha: 0.55),
                  ),
                ),
              ] else ...[
                RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _countCtrl,
                    builder: (context, _) {
                      final sec = _lerpedSeconds();
                      final hours = sec ~/ 3600;
                      final minutes = (sec % 3600) ~/ 60;
                      final remSec = sec % 60;

                      final numStyle = TextStyle(
                        fontSize: heroNumFont,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.6,
                        height: 1.05,
                        color: AppColors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      );
                      final unitStyle = TextStyle(
                        fontSize: heroUnitFont,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary.withValues(alpha: 0.65),
                      );

                      if (hours > 0) {
                        return Text.rich(
                          key: const Key('analytics_hero_duration'),
                          TextSpan(
                            children: [
                              TextSpan(
                                text: strings.formatInt(hours),
                                style: numStyle,
                              ),
                              TextSpan(
                                text: ' ${strings.statsUnitHour}  ',
                                style: unitStyle,
                              ),
                              TextSpan(text: '$minutes', style: numStyle),
                              TextSpan(
                                text: ' ${strings.statsUnitMinute}',
                                style: unitStyle,
                              ),
                            ],
                          ),
                        );
                      }
                      return Text.rich(
                        key: const Key('analytics_hero_duration'),
                        TextSpan(
                          children: [
                            TextSpan(text: '$minutes', style: numStyle),
                            TextSpan(
                              text: ' ${strings.statsUnitMinute}  ',
                              style: unitStyle,
                            ),
                            TextSpan(text: '$remSec', style: numStyle),
                            TextSpan(
                              text: ' ${strings.statsUnitSecond}',
                              style: unitStyle,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _rangeCaption(strings, analytics.displayedTimeframe),
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary.withValues(alpha: 0.82),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${strings.kpiUniqueTracks(summary.uniqueTracksCount)} · '
                  '${strings.kpiUniqueArtists(summary.uniqueArtistsCount)}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                  ),
                ),
                if (deltaPct != null) ...[
                  const SizedBox(height: 10),
                  Tooltip(
                    message: comparison.tooltip(ComparisonMetric.listening),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (deltaPct != 0) ...[
                          Icon(
                            deltaPct >= 0
                                ? SonaIcons.trendUp
                                : SonaIcons.trendDown,
                            size: 14,
                            color: deltaPct >= 0
                                ? const Color(0xFF4ADE80)
                                : const Color(0xFFF87171),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            comparison.listeningMessage!,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: deltaPct >= 0
                                  ? const Color(0xFF4ADE80)
                                  : const Color(0xFFF87171),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: liveEnabled
                  ? ShoreBackdrop(
                      key: const Key('analytics_hero_shore'),
                      palette: widget.heroPalette,
                      enabled: true,
                      isPlaying: false,
                      hasTrack: true,
                      calmMode: true,
                      useSceneMemory: false,
                      pausedByVisibility: !widget.heroVisible,
                      colorLerpDuration: const Duration(milliseconds: 600),
                      reducedMotion: widget.reducedMotion,
                      fallback: staticGradient,
                      child: const SizedBox.expand(),
                    )
                  : staticGradient,
            ),
            // Smooth bottom fade blending into page background (`§1.2`)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.55, 1.0],
                      colors: [
                        Colors.black.withValues(alpha: 0.18),
                        Colors.black.withValues(alpha: 0.40),
                        AppColors.bg,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            content,
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  duration: widget.reducedMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  opacity: (analytics.isSwitchingFilter && !analytics.hasError)
                      ? 1.0
                      : 0.0,
                  child: Container(
                    height: 2,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          widget.accentColor.withValues(alpha: 0.0),
                          widget.accentColor.withValues(alpha: 0.75),
                          widget.accentColor.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 4 KPI Summary Cards (`§2.1`–`§2.4`) directly under the hero banner.
final class AnalyticsKpiRow extends StatelessWidget {
  const AnalyticsKpiRow({
    super.key,
    required this.summary,
    required this.strings,
    required this.accentColor,
  });

  final AnalyticsSummary summary;
  final AppStrings strings;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final comparison = AnalyticsComparison(summary, strings);
    final completionPct = (summary.completionRate * 100).round();
    final playTip = comparison.tooltip(ComparisonMetric.plays);
    final avgTip = comparison.tooltip(ComparisonMetric.dailyAverage);

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 820
            ? 4
            : (constraints.maxWidth >= 340 ? 2 : 1);
        const gap = 12.0;
        final cardWidth = (constraints.maxWidth - (cols - 1) * gap) / cols;

        final cards = [
          // 2.1 Total Plays
          _EnhancedKpiCard(
            icon: SonaIcons.headphones,
            label: strings.kpiTotalPlays,
            value: strings.formatInt(summary.plays),
            detail: strings.kpiUniqueTracks(summary.uniqueTracksCount),
            deltaBadge: comparison.badge(ComparisonMetric.plays),
            tooltip: [
              if (playTip.isNotEmpty) playTip,
              strings.statsSessionBreakdownTooltip(
                summary.completedCount,
                summary.skips,
                summary.interruptedCount,
              ),
            ].join('\n'),
          ),
          // 2.2 Daily Average
          _EnhancedKpiCard(
            icon: SonaIcons.clock,
            label: strings.kpiDailyAverage,
            value: strings.formatDurationDetailed(
              summary.dailyAverageListening,
            ),
            detail: strings.statsDailyAvgPlays(
              strings.formatDecimal(summary.dailyAveragePlays),
            ),
            subDetail: summary.peakDayDate != null
                ? strings.statsPeakDayLabel(
                    strings.formatDayMonth(summary.peakDayDate!),
                  )
                : strings.statsActiveDaysSummary(
                    summary.activeDaysCount,
                    summary.totalSpanDays,
                  ),
            deltaBadge: comparison.badge(ComparisonMetric.dailyAverage),
            tooltip:
                '${avgTip.isEmpty ? '' : '$avgTip\n'}'
                '${strings.statsActiveDaysSummary(summary.activeDaysCount, summary.totalSpanDays)}'
                '${summary.peakDayDate != null ? '\n${strings.statsPeakDayLabel(strings.formatFullDate(summary.peakDayDate!))} (${strings.formatDurationDetailed(summary.peakDayListening)})' : ''}',
          ),
          // 2.3 Listening Streak
          _EnhancedKpiCard(
            icon: summary.isNewStreakRecord ? SonaIcons.fire : SonaIcons.flame,
            iconColor: summary.isNewStreakRecord ? accentColor : null,
            label: strings.kpiListeningStreak,
            value: strings.streakValue(summary.currentStreakDays),
            detail: strings.statsLongestStreakLabel(summary.longestStreakDays),
            subDetail:
                summary.timeframe != AnalyticsTimeframe.allTime &&
                    summary.periodLongestStreakDays > 0
                ? strings.statsPeriodBestStreak(summary.periodLongestStreakDays)
                : (summary.currentStreakStartDate != null
                      ? strings.statsStreakStarted(
                          strings.formatDayMonth(
                            summary.currentStreakStartDate!,
                          ),
                        )
                      : strings.kpiConsecutiveDays),
            highlightBadge: summary.isNewStreakRecord
                ? strings.statsNewRecordBadge
                : null,
            accentColor: accentColor,
            tooltip:
                '${strings.statsLongestStreakLabel(summary.longestStreakDays)}'
                '${summary.currentStreakStartDate != null ? '\n${strings.statsStreakStarted(strings.formatFullDate(summary.currentStreakStartDate!))}' : ''}',
          ),
          // 2.4 Completion Rate
          _EnhancedKpiCard(
            icon: SonaIcons.checkCircle,
            label: strings.kpiCompletionRate,
            value: strings.completionPercent(completionPct),
            detail: strings.kpiSkippedOffline(
              summary.skippedCount,
              summary.offlinePlays,
            ),
            subDetail: summary.interruptedCount > 0
                ? '${summary.interruptedCount} ${strings.sessionFilterInterrupted.toLowerCase()}'
                : null,
            tooltip: strings.statsCompletionDetail(
              summary.skippedCount,
              summary.offlinePlays,
              summary.interruptedCount,
            ),
          ),
        ];

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final card in cards) SizedBox(width: cardWidth, child: card),
          ],
        );
      },
    );
  }
}

final class _EnhancedKpiCard extends StatelessWidget {
  const _EnhancedKpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.tooltip,
    this.subDetail,
    this.deltaBadge,
    this.highlightBadge,
    this.iconColor,
    this.accentColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final String? subDetail;
  final String tooltip;
  final ({bool positive, String text})? deltaBadge;
  final String? highlightBadge;
  final Color? iconColor;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 220),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF0C0C10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highlightBadge != null && accentColor != null
                ? accentColor!.withValues(alpha: 0.35)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: iconColor ?? AppColors.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                if (highlightBadge != null) ...[
                  const SizedBox(width: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 74),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: (accentColor ?? AppColors.textPrimary)
                            .withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        highlightBadge!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: accentColor ?? AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.7,
                      color: AppColors.textPrimary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (deltaBadge != null) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      deltaBadge!.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: deltaBadge!.positive
                            ? const Color(0xFF4ADE80)
                            : const Color(0xFFF87171),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF4ADE80),
                fontWeight: FontWeight.w500,
              ),
            ),
            if (subDetail != null && subDetail!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                subDetail!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Horizontal scrollable Listening Insights strip (`§3`).
final class ListeningInsightsCarousel extends StatefulWidget {
  const ListeningInsightsCarousel({
    super.key,
    required this.appState,
    required this.insights,
    required this.strings,
    required this.accentColor,
    required this.onTapInsight,
  });

  final AppState appState;
  final List<ListeningInsight> insights;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<ListeningInsight> onTapInsight;

  @override
  State<ListeningInsightsCarousel> createState() =>
      _ListeningInsightsCarouselState();
}

class _ListeningInsightsCarouselState extends State<ListeningInsightsCarousel> {
  late final ScrollController _scrollCtrl;

  @override
  void initState() {
    super.initState();
    final saved = widget.appState.analytics.insightsScrollOffset;
    _scrollCtrl = ScrollController(initialScrollOffset: saved > 0 ? saved : 0.0)
      ..addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollCtrl.hasClients) {
      widget.appState.analytics.insightsScrollOffset = _scrollCtrl.offset;
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollBy(double delta) {
    if (!_scrollCtrl.hasClients) return;
    final next = (_scrollCtrl.offset + delta).clamp(
      0.0,
      _scrollCtrl.position.maxScrollExtent,
    );
    _scrollCtrl.animateTo(
      next,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  String _renderInsightText(AppStrings s, ListeningInsight i) {
    return switch (i.kind) {
      ListeningInsightKind.trackFixation => s.insightTrackFixation(
        i.primaryLabel ?? '',
        i.percentValue ?? 0,
        i.secondaryLabel ?? '',
      ),
      ListeningInsightKind.favoriteHour => s.insightFavoriteHour(
        '${(i.hourValue ?? 0).toString().padLeft(2, '0')}:00',
        '${(((i.hourValue ?? 0) + 1) % 24).toString().padLeft(2, '0')}:00',
      ),
      ListeningInsightKind.newDiscoveries => s.insightNewDiscoveries(
        i.countValue ?? 0,
        i.secondaryCountValue ?? 0,
      ),
      ListeningInsightKind.consecutiveRepeats => s.insightConsecutiveRepeats(
        i.primaryLabel ?? '',
        i.countValue ?? 0,
      ),
      ListeningInsightKind.longestDay => s.insightLongestDay(
        i.dateValue != null ? s.formatDayMonth(i.dateValue!) : '',
        s.formatDurationDetailed(i.durationValue ?? Duration.zero),
      ),
      ListeningInsightKind.topArtistShare => s.insightTopArtistShare(
        i.percentValue ?? 0,
        i.primaryLabel ?? '',
      ),
      ListeningInsightKind.rediscoveredTrack => s.insightRediscovered(
        i.countValue ?? 0,
        i.primaryLabel ?? '',
      ),
      ListeningInsightKind.habitShiftListening =>
        AnalyticsComparison(
              widget.appState.analytics.current,
              s,
            ).listeningMessage ??
            s.statsInsightDetailsTitle,
      ListeningInsightKind.habitShiftNight => s.insightHabitNightShift(
        i.percentValue ?? 0,
      ),
      ListeningInsightKind.habitShiftVariety => s.insightHabitMoreVariety(
        i.countValue ?? 0,
      ),
      ListeningInsightKind.habitShiftOffline => s.insightHabitOfflineSurge,
    };
  }

  IconData _iconFor(ListeningInsightKind kind) => switch (kind) {
    ListeningInsightKind.trackFixation => SonaIcons.repeatOne,
    ListeningInsightKind.favoriteHour => SonaIcons.clock,
    ListeningInsightKind.newDiscoveries => SonaIcons.sparkle,
    ListeningInsightKind.consecutiveRepeats => SonaIcons.flame,
    ListeningInsightKind.longestDay => SonaIcons.trophy,
    ListeningInsightKind.topArtistShare => SonaIcons.artistActive,
    ListeningInsightKind.rediscoveredTrack => SonaIcons.history,
    ListeningInsightKind.habitShiftListening => SonaIcons.chartLine,
    ListeningInsightKind.habitShiftNight => SonaIcons.sleepTimer,
    ListeningInsightKind.habitShiftVariety => SonaIcons.explore,
    ListeningInsightKind.habitShiftOffline => SonaIcons.offline,
  };

  @override
  Widget build(BuildContext context) {
    if (widget.insights.isEmpty) return const SizedBox.shrink();
    final strings = widget.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(SonaIcons.sparkle, size: 17, color: widget.accentColor),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.statsInsightsTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    strings.statsInsightsSubtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.insights.length > 3) ...[
              IconButton(
                icon: const Icon(SonaIcons.back, size: 16),
                onPressed: () => _scrollBy(-320),
              ),
              IconButton(
                icon: const Icon(SonaIcons.forward, size: 16),
                onPressed: () => _scrollBy(320),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardW = math.min(
              288.0,
              math.max(210.0, constraints.maxWidth - 20),
            );
            return SizedBox(
              height: 112,
              child: ListView.separated(
                controller: _scrollCtrl,
                scrollDirection: Axis.horizontal,
                itemCount: widget.insights.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, idx) {
                  final insight = widget.insights[idx];
                  return _InsightCard(
                    width: cardW,
                    icon: _iconFor(insight.kind),
                    text: _renderInsightText(strings, insight),
                    accentColor: widget.accentColor,
                    onTap: () => widget.onTapInsight(insight),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

final class _InsightCard extends StatefulWidget {
  const _InsightCard({
    required this.width,
    required this.icon,
    required this.text,
    required this.accentColor,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String text;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  State<_InsightCard> createState() => _InsightCardState();
}

class _InsightCardState extends State<_InsightCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: widget.width,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: _hovered ? const Color(0xFF15161D) : const Color(0xFF0D0E13),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _hovered
                  ? widget.accentColor.withValues(alpha: 0.42)
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: widget.accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      widget.icon,
                      size: 15,
                      color: widget.accentColor,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    SonaIcons.forward,
                    size: 13,
                    color: _hovered
                        ? widget.accentColor
                        : AppColors.textMuted.withValues(alpha: 0.5),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Text(
                  widget.text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
