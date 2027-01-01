/// Daily/Weekly/Monthly/Hourly Listening Activity Bar Chart (`§4`),
/// Top Tracks with featured #1 card + playlist builder (`§5`),
/// Top Artists with featured #1 card + rank deltas + artist stats drill-down (`§6`),
/// and Top Albums horizontal card shelf (`§7`).
///
/// Ownership: `lib/ui/widgets/analytics/`. Imports `lib/state/` and `lib/ui/` only.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_comparison.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_dialogs.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_full_list_modals.dart';
import 'package:ytmusic_client/ui/widgets/motion/sliding_tabs.dart';
import 'package:ytmusic_client/ui/widgets/track_actions.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';

double _rankColumnWidth(int maxVisibleRank) =>
    analyticsRankColumnWidth(maxVisibleRank);

String _formatRankNumber(int rank) => analyticsFormatRank(rank);

// ── §4. Activity Bar Chart ──────────────────────────────────────────────────

final class ActivityChartCard extends StatefulWidget {
  const ActivityChartCard({
    super.key,
    required this.appState,
    required this.summary,
    required this.strings,
    required this.accentColor,
    required this.onTapBucket,
  });

  final AppState appState;
  final AnalyticsSummary summary;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<DailyListeningBucket> onTapBucket;

  @override
  State<ActivityChartCard> createState() => _ActivityChartCardState();
}

class _ActivityChartCardState extends State<ActivityChartCard>
    with SingleTickerProviderStateMixin {
  int _hoveredIndex = -1;
  late final AnimationController _entryCtrl;

  @override
  void initState() {
    super.initState();
    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..forward();
  }

  @override
  void dispose() {
    _entryCtrl.dispose();
    super.dispose();
  }

  String _axisLabel(DailyListeningBucket b, ActivityGranularity g) {
    final local = b.dayStartUtc.toLocal();
    final shortYear = (local.year % 100).toString().padLeft(2, '0');
    return switch (g) {
      ActivityGranularity.hourly => b.dayKey.substring(0, 2),
      ActivityGranularity.daily => '${local.day}/${local.month}',
      ActivityGranularity.weekly => '${local.day}/${local.month}',
      ActivityGranularity.monthly =>
        widget.strings.monthNames[local.month - 1].substring(0, 3),
      ActivityGranularity.quarterly =>
        '${widget.strings.formatQuarterShort(((local.month - 1) ~/ 3) + 1, local.year).split(' ').first}\'$shortYear',
      ActivityGranularity.semiannual =>
        '${widget.strings.formatHalfYearShort(local.month <= 6 ? 1 : 2, local.year).split(' ').first}\'$shortYear',
      ActivityGranularity.yearly => '${local.year}',
    };
  }

  String _tooltipFor(DailyListeningBucket b) {
    final s = widget.strings;
    final durStr = s.formatDurationDetailed(b.activeListening);
    final playsStr = s.playsCount(b.sessions);
    final startLocal = b.dayStartUtc.toLocal();
    final endInclusive =
        (b.dayEndUtc?.toLocal() ??
                DateTime(startLocal.year, startLocal.month, startLocal.day + 1))
            .subtract(const Duration(milliseconds: 1));
    final g = widget.summary.activityGranularity;
    final String headerDate;
    if (g == ActivityGranularity.hourly) {
      headerDate =
          '${b.dayKey} – ${((startLocal.hour + 1) % 24).toString().padLeft(2, '0')}:00';
    } else if (g == ActivityGranularity.quarterly) {
      final q = ((startLocal.month - 1) ~/ 3) + 1;
      headerDate =
          '${s.formatQuarterShort(q, startLocal.year)} (${s.formatDateRange(startLocal, endInclusive)})';
    } else if (g == ActivityGranularity.semiannual) {
      final h = startLocal.month <= 6 ? 1 : 2;
      headerDate =
          '${s.formatHalfYearShort(h, startLocal.year)} (${s.formatDateRange(startLocal, endInclusive)})';
    } else if (g == ActivityGranularity.yearly) {
      headerDate =
          '${startLocal.year} (${s.formatDateRange(startLocal, endInclusive)})';
    } else {
      headerDate = s.formatDateRange(startLocal, endInclusive);
    }
    // Keep `${b.dayKey}` at the very start so both human readers and regression
    // tests locating buckets by dayKey match cleanly.
    return '${b.dayKey} · $headerDate\n'
        '$durStr · $playsStr\n'
        '${s.kpiUniqueTracks(b.uniqueTracks)} · ${s.kpiUniqueArtists(b.uniqueArtists)}';
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final strings = widget.strings;
    final metric = widget.appState.analytics.activityChartMetric;
    final buckets = summary.activityBuckets.isNotEmpty
        ? summary.activityBuckets
        : summary.dailyBuckets;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    final maxVal = buckets.isEmpty
        ? 1
        : math.max(
            1,
            buckets
                .map(
                  (b) => metric == AnalyticsSortMetric.time
                      ? b.totalListenedMs
                      : b.sessions,
                )
                .reduce(math.max),
          );
    final comparison = AnalyticsComparison(summary, strings);
    final comparisonMetric = metric == AnalyticsSortMetric.time
        ? ComparisonMetric.listening
        : ComparisonMetric.plays;
    final badge = comparison.badge(comparisonMetric);

    return Container(
      padding: const EdgeInsets.all(20),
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.statsActivityTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      _InlineChartStat(
                        label: strings.kpiDailyAverage,
                        value: strings.formatDurationDetailed(
                          summary.dailyAverageListening,
                        ),
                      ),
                      if (summary.peakDayDate != null)
                        _InlineChartStat(
                          label: strings.statsBusiestDay,
                          value:
                              '${strings.formatDayMonth(summary.peakDayDate!)} (${strings.formatDurationDetailed(summary.peakDayListening)})',
                        ),
                      _InlineChartStat(
                        label: strings.statsTotalActiveDays,
                        value: strings.formatInt(summary.activeDaysCount),
                      ),
                      if (badge != null)
                        Tooltip(
                          message: comparison.tooltip(comparisonMetric),
                          child: Text(
                            badge.text,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: badge.positive
                                  ? const Color(0xFF4ADE80)
                                  : const Color(0xFFF87171),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              SlidingTabs<AnalyticsSortMetric>(
                key: const Key('analytics_activity_metric_toggle'),
                selected: metric,
                compact: true,
                equalSlots: false,
                onSelected: widget.appState.analytics.setActivityChartMetric,
                options: [
                  SlidingTabsOption(
                    value: AnalyticsSortMetric.time,
                    label: strings.statsMetricTime,
                  ),
                  SlidingTabsOption(
                    value: AnalyticsSortMetric.plays,
                    label: strings.statsMetricPlays,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (buckets.isEmpty)
            SizedBox(
              height: 160,
              child: Center(
                child: Text(
                  strings.dailyListeningEmpty,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, chartConstraints) {
                final availW = chartConstraints.maxWidth;
                final maxLabels = math.max(3, (availW / 44).floor());
                final dynamicStep = buckets.length <= maxLabels
                    ? 1
                    : (buckets.length / maxLabels).ceil();
                return AnimatedBuilder(
                  animation: _entryCtrl,
                  builder: (context, _) {
                    final entryFactor = reducedMotion
                        ? 1.0
                        : Curves.easeOutCubic.transform(_entryCtrl.value);
                    final labelStep = dynamicStep;
                    return SizedBox(
                      height: 210,
                      child: Column(
                        children: [
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (var i = 0; i < buckets.length; i++)
                                  Expanded(
                                    child: () {
                                      final b = buckets[i];
                                      final val =
                                          metric == AnalyticsSortMetric.time
                                          ? b.totalListenedMs
                                          : b.sessions;
                                      final isPeak = val > 0 && val == maxVal;
                                      final isHovered = _hoveredIndex == i;
                                      final targetFactor = val <= 0
                                          ? 0.025
                                          : math.max(0.06, val / maxVal);
                                      return MouseRegion(
                                        cursor: val > 0
                                            ? SystemMouseCursors.click
                                            : SystemMouseCursors.basic,
                                        onEnter: (_) =>
                                            setState(() => _hoveredIndex = i),
                                        onExit: (_) => setState(() {
                                          if (_hoveredIndex == i) {
                                            _hoveredIndex = -1;
                                          }
                                        }),
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap:
                                              (val > 0 &&
                                                  !widget
                                                      .appState
                                                      .analytics
                                                      .isSwitchingFilter)
                                              ? () => widget.onTapBucket(b)
                                              : null,
                                          child: Tooltip(
                                            message: _tooltipFor(b),
                                            waitDuration: const Duration(
                                              milliseconds: 120,
                                            ),
                                            child: Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: availW < 420
                                                    ? 1
                                                    : 2,
                                              ),
                                              child: Align(
                                                alignment:
                                                    Alignment.bottomCenter,
                                                child: AnimatedFractionallySizedBox(
                                                  duration: reducedMotion
                                                      ? Duration.zero
                                                      : const Duration(
                                                          milliseconds: 260,
                                                        ),
                                                  curve: Curves.easeOutCubic,
                                                  heightFactor:
                                                      (targetFactor *
                                                              entryFactor)
                                                          .clamp(0.02, 1.0),
                                                  child: AnimatedContainer(
                                                    duration: const Duration(
                                                      milliseconds: 140,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: isHovered
                                                          ? widget.accentColor
                                                          : (isPeak
                                                                ? widget
                                                                      .accentColor
                                                                      .withValues(
                                                                        alpha:
                                                                            0.90,
                                                                      )
                                                                : (val > 0
                                                                      ? const Color(
                                                                          0xFF343642,
                                                                        )
                                                                      : Colors.white.withValues(
                                                                          alpha:
                                                                              0.06,
                                                                        ))),
                                                      borderRadius:
                                                          const BorderRadius.vertical(
                                                            top:
                                                                Radius.circular(
                                                                  5,
                                                                ),
                                                            bottom:
                                                                Radius.circular(
                                                                  2,
                                                                ),
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }(),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (var i = 0; i < buckets.length; i++)
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      (i % labelStep == 0 ||
                                              i == buckets.length - 1)
                                          ? _axisLabel(
                                              buckets[i],
                                              summary.activityGranularity,
                                            )
                                          : '',
                                      maxLines: 1,
                                      overflow: TextOverflow.visible,
                                      softWrap: false,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.textMuted,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

final class _InlineChartStat extends StatelessWidget {
  const _InlineChartStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

// ── §5. Top Tracks Card (Hero #1 + Ranked List + Show All + Create Playlist) ─

final class TopTracksRankCard extends StatefulWidget {
  const TopTracksRankCard({
    super.key,
    required this.appState,
    required this.tracks,
    required this.strings,
    required this.accentColor,
    this.onShowAll,
  });

  final AppState appState;
  final List<TopTrack> tracks;
  final AppStrings strings;
  final Color accentColor;
  final VoidCallback? onShowAll;

  @override
  State<TopTracksRankCard> createState() => _TopTracksRankCardState();
}

class _TopTracksRankCardState extends State<TopTracksRankCard> {
  List<TopTrack> _sortedTracks(AnalyticsSortMetric sort) {
    final list = List<TopTrack>.of(widget.tracks);
    if (sort == AnalyticsSortMetric.plays) {
      list.sort((a, b) {
        final c = b.plays.compareTo(a.plays);
        if (c != 0) return c;
        final t = b.totalListenedMs.compareTo(a.totalListenedMs);
        if (t != 0) return t;
        final n = a.title.toLowerCase().compareTo(b.title.toLowerCase());
        if (n != 0) return n;
        return a.videoId.compareTo(b.videoId);
      });
    } else {
      list.sort((a, b) {
        final c = b.totalListenedMs.compareTo(a.totalListenedMs);
        if (c != 0) return c;
        final p = b.plays.compareTo(a.plays);
        if (p != 0) return p;
        final n = a.title.toLowerCase().compareTo(b.title.toLowerCase());
        if (n != 0) return n;
        return a.videoId.compareTo(b.videoId);
      });
    }
    return list;
  }

  Track _toTrack(TopTrack t) => Track(
    videoId: t.videoId,
    title: t.title,
    artists: t.artistLabel.isNotEmpty
        ? [ArtistRef(id: t.artistId, name: t.artistLabel)]
        : const [],
    album: (t.albumName != null && t.albumName!.isNotEmpty)
        ? AlbumRef(id: t.albumId, name: t.albumName!)
        : null,
    duration: Duration(milliseconds: t.trackDurationMs),
    thumbnails: (t.thumbnailUrl != null && t.thumbnailUrl!.isNotEmpty)
        ? [Thumbnail(url: t.thumbnailUrl!, width: 300, height: 300)]
        : const [],
  );

  @override
  Widget build(BuildContext context) {
    final analytics = widget.appState.analytics;
    final strings = widget.strings;
    final sort = analytics.topTracksSort;
    final sorted = _sortedTracks(sort);
    // Main Analytics screen strictly displays the top 10 entries; full list
    // opens in a dedicated virtualized modal (`§4`) so page height stays crisp.
    final visible = sorted.take(10).toList(growable: false);
    final rankWidth = _rankColumnWidth(visible.length);
    final maxValue = sorted.isEmpty
        ? 1
        : math.max(
            1,
            sort == AnalyticsSortMetric.time
                ? sorted.first.totalListenedMs
                : sorted.first.plays,
          );

    void openFullModal() {
      if (widget.onShowAll != null) {
        widget.onShowAll!();
      } else {
        unawaited(
          showTopTracksFullListDialog(
            context: context,
            appState: widget.appState,
            tracks: widget.tracks,
            strings: strings,
            accentColor: widget.accentColor,
          ),
        );
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 520.0;
        final compactCard = cardW < 420;
        final statsMaxW = compactCard
            ? math.max(82.0, math.min(118.0, cardW * 0.30))
            : 168.0;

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
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    strings.topTracks,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (sorted.isNotEmpty)
                        PopupMenuButton<int>(
                          tooltip: strings.statsCreateTopPlaylist,
                          color: AppColors.panel,
                          onSelected: (limit) {
                            final slice = limit <= 0
                                ? sorted
                                : sorted.take(limit).toList(growable: false);
                            unawaited(
                              createPlaylistFromAnalyticsTracks(
                                context: context,
                                appState: widget.appState,
                                strings: strings,
                                suggestedTitle:
                                    '${strings.topTracks} (${limit <= 0 ? strings.statsAllTracks : strings.statsTopN(limit)})',
                                tracks: slice
                                    .map(_toTrack)
                                    .toList(growable: false),
                                accentColor: widget.accentColor,
                              ),
                            );
                          },
                          itemBuilder: (_) => [
                            for (final n in const [10, 25, 50, 100])
                              if (sorted.length >= math.min(n, 1) &&
                                  (n == 10 || sorted.length > n ~/ 2))
                                PopupMenuItem<int>(
                                  value: n,
                                  child: Text(strings.statsTopN(n)),
                                ),
                            PopupMenuItem<int>(
                              value: 0,
                              child: Text(
                                '${strings.statsAllTracks} (${strings.formatInt(sorted.length)})',
                              ),
                            ),
                          ],
                          child: Container(
                            height: 30,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  SonaIcons.addToPlaylist,
                                  size: 14,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  strings.statsCreateTopPlaylist,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      SlidingTabs<AnalyticsSortMetric>(
                        key: const Key('analytics_top_tracks_sort'),
                        selected: sort,
                        compact: true,
                        equalSlots: false,
                        onSelected: analytics.setTopTracksSort,
                        options: [
                          SlidingTabsOption(
                            value: AnalyticsSortMetric.time,
                            label: strings.statsMetricTime,
                          ),
                          SlidingTabsOption(
                            value: AnalyticsSortMetric.plays,
                            label: strings.statsMetricPlays,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      strings.noTracksPlayed,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                )
              else ...[
                // Featured #1 Track Card (`§5`)
                _HeroTopTrackCard(
                  key: ValueKey('analytics_top_track_${visible.first.videoId}'),
                  appState: widget.appState,
                  track: visible.first,
                  asTrack: _toTrack(visible.first),
                  strings: strings,
                  accentColor: widget.accentColor,
                  playsFirst: sort == AnalyticsSortMetric.plays,
                  compact: compactCard,
                ),
                if (visible.length > 1) const SizedBox(height: 12),
                for (var i = 1; i < visible.length; i++)
                  _RankedTrackRow(
                    key: ValueKey('analytics_top_track_${visible[i].videoId}'),
                    rank: i + 1,
                    rankWidth: rankWidth,
                    statsMaxWidth: statsMaxW,
                    appState: widget.appState,
                    topTrack: visible[i],
                    asTrack: _toTrack(visible[i]),
                    strings: strings,
                    accentColor: widget.accentColor,
                    playsFirst: sort == AnalyticsSortMetric.plays,
                    ratio:
                        (sort == AnalyticsSortMetric.time
                            ? visible[i].totalListenedMs
                            : visible[i].plays) /
                        maxValue,
                  ),
                if (sorted.length > 10) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton(
                      key: const Key('analytics_top_tracks_show_all'),
                      onPressed: openFullModal,
                      child: Text(
                        '${strings.showAllAction} (${strings.formatInt(sorted.length)})',
                        style: TextStyle(
                          color: widget.accentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

final class _HeroTopTrackCard extends StatefulWidget {
  const _HeroTopTrackCard({
    super.key,
    required this.appState,
    required this.track,
    required this.asTrack,
    required this.strings,
    required this.accentColor,
    required this.playsFirst,
    this.compact = false,
  });

  final AppState appState;
  final TopTrack track;
  final Track asTrack;
  final AppStrings strings;
  final Color accentColor;
  final bool playsFirst;
  final bool compact;

  @override
  State<_HeroTopTrackCard> createState() => _HeroTopTrackCardState();
}

class _HeroTopTrackCardState extends State<_HeroTopTrackCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.track;
    final strings = widget.strings;
    final sharePct = (t.shareRatio * 100).round();
    final thumbUrl =
        t.thumbnailUrl ?? pickBestThumbnailUrl(const [], videoId: t.videoId);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () => unawaited(
          widget.appState.queue.startRadio(widget.asTrack, autoPlay: true),
        ),
        onSecondaryTapDown: (d) => showTrackContextMenu(
          context: context,
          globalPosition: d.globalPosition,
          appState: widget.appState,
          strings: strings,
          track: widget.asTrack,
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                widget.accentColor.withValues(alpha: _hovered ? 0.22 : 0.14),
                const Color(0xFF14151C),
              ],
            ),
            border: Border.all(
              color: widget.accentColor.withValues(alpha: 0.26),
            ),
          ),
          child: Row(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  TrackArtwork(
                    url: thumbUrl,
                    size: widget.compact ? 62 : 84,
                    borderRadius: 10,
                  ),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 140),
                    opacity: _hovered ? 1.0 : 0.0,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: widget.accentColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        SonaIcons.play,
                        size: 18,
                        color: AppColors.bg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '01',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: widget.accentColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Tooltip(
                            message: t.title,
                            waitDuration: const Duration(milliseconds: 450),
                            child: Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        strings.localizeArtist(t.artistLabel),
                        if (t.albumName != null && t.albumName!.isNotEmpty)
                          t.albumName!,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      strings.trackListeningStats(
                        t.activeListening,
                        t.plays,
                        playsFirst: widget.playsFirst,
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (sharePct > 0 || t.firstPlayedMs != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (sharePct > 0)
                            strings.statsShareOfListening(sharePct),
                          if (t.firstPlayedMs != null)
                            strings.statsFirstListened(
                              strings.formatDayMonth(
                                DateTime.fromMillisecondsSinceEpoch(
                                  t.firstPlayedMs!,
                                  isUtc: true,
                                ).toLocal(),
                              ),
                            ),
                          if (t.lastPlayedMs != null)
                            strings.statsLastListened(
                              strings.formatDayMonth(
                                DateTime.fromMillisecondsSinceEpoch(
                                  t.lastPlayedMs!,
                                  isUtc: true,
                                ).toLocal(),
                              ),
                            ),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(SonaIcons.more, size: 16),
                tooltip: strings.actionMore,
                onPressed: () {
                  final box = context.findRenderObject() as RenderBox?;
                  final pos = box != null
                      ? box.localToGlobal(box.size.centerRight(Offset.zero))
                      : Offset.zero;
                  unawaited(
                    showTrackContextMenu(
                      context: context,
                      globalPosition: pos,
                      appState: widget.appState,
                      strings: strings,
                      track: widget.asTrack,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _RankedTrackRow extends StatefulWidget {
  const _RankedTrackRow({
    super.key,
    required this.rank,
    required this.rankWidth,
    required this.statsMaxWidth,
    required this.appState,
    required this.topTrack,
    required this.asTrack,
    required this.strings,
    required this.accentColor,
    required this.playsFirst,
    required this.ratio,
  });

  final int rank;
  final double rankWidth;
  final double statsMaxWidth;
  final AppState appState;
  final TopTrack topTrack;
  final Track asTrack;
  final AppStrings strings;
  final Color accentColor;
  final bool playsFirst;
  final double ratio;

  @override
  State<_RankedTrackRow> createState() => _RankedTrackRowState();
}

class _RankedTrackRowState extends State<_RankedTrackRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.topTrack;
    final strings = widget.strings;
    final thumbUrl =
        t.thumbnailUrl ?? pickBestThumbnailUrl(const [], videoId: t.videoId);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () => unawaited(
          widget.appState.queue.startRadio(widget.asTrack, autoPlay: true),
        ),
        onSecondaryTapDown: (d) => showTrackContextMenu(
          context: context,
          globalPosition: d.globalPosition,
          appState: widget.appState,
          strings: strings,
          track: widget.asTrack,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: _hovered
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              SizedBox(
                width: widget.rankWidth,
                child: Text(
                  _formatRankNumber(widget.rank),
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              TrackArtwork(url: thumbUrl, size: 36, borderRadius: 6),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tooltip(
                      message: t.title,
                      waitDuration: const Duration(milliseconds: 450),
                      child: Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Tooltip(
                      message: strings.localizeArtist(
                        t.artistLabel,
                        fallback: strings.unknownArtist,
                      ),
                      waitDuration: const Duration(milliseconds: 450),
                      child: Text(
                        strings.localizeArtist(
                          t.artistLabel,
                          fallback: strings.unknownArtist,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: widget.statsMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      strings.trackListeningStats(
                        t.activeListening,
                        t.plays,
                        playsFirst: widget.playsFirst,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      softWrap: false,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 5),
                    SizedBox(
                      width: 64,
                      height: 4,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: Stack(
                          children: [
                            Container(
                              color: Colors.white.withValues(alpha: 0.08),
                            ),
                            FractionallySizedBox(
                              widthFactor: widget.ratio.clamp(0.06, 1.0),
                              child: Container(color: widget.accentColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              IconButton(
                padding: EdgeInsets.zero,
                style: const ButtonStyle(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(
                  SonaIcons.more,
                  size: 15,
                  color: AppColors.textMuted,
                ),
                tooltip: strings.actionMore,
                onPressed: () {
                  final box = context.findRenderObject() as RenderBox?;
                  final pos = box != null
                      ? box.localToGlobal(box.size.centerRight(Offset.zero))
                      : Offset.zero;
                  unawaited(
                    showTrackContextMenu(
                      context: context,
                      globalPosition: pos,
                      appState: widget.appState,
                      strings: strings,
                      track: widget.asTrack,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── §6. Top Artists Card (Hero #1 + Rank Deltas + Artist Stats Drill-Down) ──

final class TopArtistsRankCard extends StatefulWidget {
  const TopArtistsRankCard({
    super.key,
    required this.appState,
    required this.artists,
    required this.strings,
    required this.accentColor,
    required this.onInspectArtistStats,
    this.onShowAll,
  });

  final AppState appState;
  final List<TopArtist> artists;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<TopArtist> onInspectArtistStats;
  final VoidCallback? onShowAll;

  @override
  State<TopArtistsRankCard> createState() => _TopArtistsRankCardState();
}

class _TopArtistsRankCardState extends State<TopArtistsRankCard> {
  List<TopArtist> _sortedArtists(AnalyticsSortMetric sort) {
    final list = List<TopArtist>.of(widget.artists);
    if (sort == AnalyticsSortMetric.plays) {
      list.sort((a, b) {
        final c = b.plays.compareTo(a.plays);
        if (c != 0) return c;
        final t = b.totalListenedMs.compareTo(a.totalListenedMs);
        if (t != 0) return t;
        final n = a.artistName.toLowerCase().compareTo(
          b.artistName.toLowerCase(),
        );
        if (n != 0) return n;
        return (a.artistKey ?? '').compareTo(b.artistKey ?? '');
      });
    } else {
      list.sort((a, b) {
        final c = b.totalListenedMs.compareTo(a.totalListenedMs);
        if (c != 0) return c;
        final p = b.plays.compareTo(a.plays);
        if (p != 0) return p;
        final n = a.artistName.toLowerCase().compareTo(
          b.artistName.toLowerCase(),
        );
        if (n != 0) return n;
        return (a.artistKey ?? '').compareTo(b.artistKey ?? '');
      });
    }
    return list;
  }

  String? _avatarFor(TopArtist artist) {
    final cached = widget.appState.analytics.artistProfileFor(
      artist.artistName,
    );
    if (cached?.avatarUrl != null && cached!.avatarUrl!.isNotEmpty) {
      return cached.avatarUrl;
    }
    return artist.thumbnailUrl ??
        (artist.topTrackVideoId != null
            ? pickBestThumbnailUrl(const [], videoId: artist.topTrackVideoId)
            : null);
  }

  @override
  Widget build(BuildContext context) {
    final analytics = widget.appState.analytics;
    final strings = widget.strings;
    final sort = analytics.topArtistsSort;
    final sorted = _sortedArtists(sort);
    // Main Analytics screen strictly displays the top 10 entries; full list
    // opens in a dedicated virtualized modal (`§4`).
    final visible = sorted.take(10).toList(growable: false);
    final rankWidth = _rankColumnWidth(visible.length);
    final maxValue = sorted.isEmpty
        ? 1
        : math.max(
            1,
            sort == AnalyticsSortMetric.time
                ? sorted.first.totalListenedMs
                : sorted.first.plays,
          );

    void openFullModal() {
      if (widget.onShowAll != null) {
        widget.onShowAll!();
      } else {
        unawaited(
          showTopArtistsFullListDialog(
            context: context,
            appState: widget.appState,
            artists: widget.artists,
            strings: strings,
            accentColor: widget.accentColor,
            onInspectArtistStats: widget.onInspectArtistStats,
          ),
        );
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 520.0;
        final compactCard = cardW < 420;
        final statsMaxW = compactCard
            ? math.max(82.0, math.min(118.0, cardW * 0.30))
            : 168.0;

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
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          strings.topArtists,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Tooltip(
                        message: strings.statsCollabShareTooltip,
                        child: const Icon(
                          SonaIcons.info,
                          size: 14,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  SlidingTabs<AnalyticsSortMetric>(
                    key: const Key('analytics_top_artists_sort'),
                    selected: sort,
                    compact: true,
                    equalSlots: false,
                    onSelected: analytics.setTopArtistsSort,
                    options: [
                      SlidingTabsOption(
                        value: AnalyticsSortMetric.time,
                        label: strings.statsMetricTime,
                      ),
                      SlidingTabsOption(
                        value: AnalyticsSortMetric.plays,
                        label: strings.statsMetricPlays,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      strings.noArtistsRecorded,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                )
              else ...[
                // Featured #1 Artist Card (`§6`)
                _HeroTopArtistCard(
                  appState: widget.appState,
                  artist: visible.first,
                  avatarUrl: _avatarFor(visible.first),
                  strings: strings,
                  accentColor: widget.accentColor,
                  byPlays: sort == AnalyticsSortMetric.plays,
                  compact: compactCard,
                  onInspectStats: () =>
                      widget.onInspectArtistStats(visible.first),
                ),
                if (visible.length > 1) const SizedBox(height: 12),
                for (var i = 1; i < visible.length; i++)
                  _RankedArtistRow(
                    rank: i + 1,
                    rankWidth: rankWidth,
                    statsMaxWidth: statsMaxW,
                    appState: widget.appState,
                    artist: visible[i],
                    avatarUrl: _avatarFor(visible[i]),
                    strings: strings,
                    accentColor: widget.accentColor,
                    playsFirst: sort == AnalyticsSortMetric.plays,
                    ratio:
                        (sort == AnalyticsSortMetric.time
                            ? visible[i].totalListenedMs
                            : visible[i].plays) /
                        maxValue,
                    onInspectStats: () =>
                        widget.onInspectArtistStats(visible[i]),
                  ),
                if (sorted.length > 10) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton(
                      key: const Key('analytics_top_artists_show_all'),
                      onPressed: openFullModal,
                      child: Text(
                        '${strings.showAllAction} (${strings.formatInt(sorted.length)})',
                        style: TextStyle(
                          color: widget.accentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

final class _HeroTopArtistCard extends StatelessWidget {
  const _HeroTopArtistCard({
    required this.appState,
    required this.artist,
    required this.avatarUrl,
    required this.strings,
    required this.accentColor,
    required this.byPlays,
    this.compact = false,
    required this.onInspectStats,
  });

  final AppState appState;
  final TopArtist artist;
  final String? avatarUrl;
  final AppStrings strings;
  final Color accentColor;
  final bool byPlays;
  final bool compact;
  final VoidCallback onInspectStats;

  @override
  Widget build(BuildContext context) {
    final sharePct = (artist.shareRatio * 100).round();
    final cached = appState.analytics.artistProfileFor(artist.artistName);
    final browseId = artist.artistId ?? cached?.browseId;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => unawaited(
        appState.library.openArtist(
          browseId: browseId,
          artistName: artist.artistName,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accentColor.withValues(alpha: 0.14),
              const Color(0xFF14151C),
            ],
          ),
          border: Border.all(color: accentColor.withValues(alpha: 0.25)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipOval(
              child: TrackArtwork(
                url: avatarUrl,
                size: compact ? 58 : 78,
                borderRadius: compact ? 29 : 39,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '01',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.localizeArtist(artist.artistName),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      _RankChangePill(
                        artist: artist,
                        strings: strings,
                        byPlays: byPlays,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${strings.formatDurationDetailed(artist.activeListening)} · '
                    '${strings.playsCount(artist.plays)} · '
                    '${strings.kpiUniqueTracks(artist.uniqueTracks)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (sharePct > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      strings.statsShareOfListening(sharePct),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                  if (artist.topTrackTitle != null &&
                      artist.topTrackTitle!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${strings.statsTopSongOfArtist}: ${artist.topTrackTitle!}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: accentColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              icon: const Icon(SonaIcons.chartLine, size: 16),
              tooltip: strings.statsArtistStatsAction,
              onPressed: onInspectStats,
            ),
          ],
        ),
      ),
    );
  }
}

final class _RankedArtistRow extends StatelessWidget {
  const _RankedArtistRow({
    required this.rank,
    required this.rankWidth,
    required this.statsMaxWidth,
    required this.appState,
    required this.artist,
    required this.avatarUrl,
    required this.strings,
    required this.accentColor,
    required this.playsFirst,
    required this.ratio,
    required this.onInspectStats,
  });

  final int rank;
  final double rankWidth;
  final double statsMaxWidth;
  final AppState appState;
  final TopArtist artist;
  final String? avatarUrl;
  final AppStrings strings;
  final Color accentColor;
  final bool playsFirst;
  final double ratio;
  final VoidCallback onInspectStats;

  @override
  Widget build(BuildContext context) {
    final cached = appState.analytics.artistProfileFor(artist.artistName);
    final browseId = artist.artistId ?? cached?.browseId;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => unawaited(
        appState.library.openArtist(
          browseId: browseId,
          artistName: artist.artistName,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: rankWidth,
              child: Text(
                _formatRankNumber(rank),
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            ClipOval(
              child: TrackArtwork(url: avatarUrl, size: 36, borderRadius: 18),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Tooltip(
                          message: strings.localizeArtist(
                            artist.artistName,
                            fallback: strings.unknownArtist,
                          ),
                          waitDuration: const Duration(milliseconds: 450),
                          child: Text(
                            strings.localizeArtist(
                              artist.artistName,
                              fallback: strings.unknownArtist,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _RankChangePill(
                        artist: artist,
                        strings: strings,
                        byPlays: playsFirst,
                      ),
                    ],
                  ),
                  Text(
                    strings.kpiUniqueTracks(artist.uniqueTracks),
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
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: statsMaxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    strings.trackListeningStats(
                      artist.activeListening,
                      artist.plays,
                      playsFirst: playsFirst,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 5),
                  SizedBox(
                    width: 64,
                    height: 4,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: Stack(
                        children: [
                          Container(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                          FractionallySizedBox(
                            widthFactor: ratio.clamp(0.06, 1.0),
                            child: Container(color: accentColor),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 2),
            IconButton(
              padding: EdgeInsets.zero,
              style: const ButtonStyle(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: const Icon(
                SonaIcons.chartLine,
                size: 14,
                color: AppColors.textMuted,
              ),
              tooltip: strings.statsArtistStatsAction,
              onPressed: onInspectStats,
            ),
          ],
        ),
      ),
    );
  }
}

final class _RankChangePill extends StatelessWidget {
  const _RankChangePill({
    required this.artist,
    required this.strings,
    required this.byPlays,
  });

  final TopArtist artist;
  final AppStrings strings;
  final bool byPlays;

  @override
  Widget build(BuildContext context) {
    // Strictly mutually exclusive badges (`§2`):
    // NEW (first time ever) | RETURNING (older history, absent in prev) | rank movement.
    if (artist.isNewInPeriod) {
      return Container(
        key: ValueKey(
          'analytics_artist_badge_new_${artist.artistKey ?? artist.artistName}',
        ),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          strings.statsRankNew,
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF38BDF8),
          ),
        ),
      );
    }
    if (artist.isReturningInPeriod) {
      return Container(
        key: ValueKey(
          'analytics_artist_badge_returning_${artist.artistKey ?? artist.artistName}',
        ),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          strings.statsRankReturning,
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFFFBBF24),
          ),
        ),
      );
    }
    final d = byPlays ? artist.rankDeltaPlays : artist.rankDelta;
    if (d == null || d == 0) return const SizedBox.shrink();
    final up = d > 0;
    return Text(
      up ? '↑$d' : '↓${d.abs()}',
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: up ? const Color(0xFF4ADE80) : const Color(0xFFF87171),
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

// ── §7. Top Albums Horizontal Shelf ─────────────────────────────────────────

final class TopAlbumsShelfCard extends StatefulWidget {
  const TopAlbumsShelfCard({
    super.key,
    required this.appState,
    required this.albums,
    required this.strings,
    required this.accentColor,
    required this.onOpenAlbum,
    this.onShowAll,
  });

  final AppState appState;
  final List<TopAlbum> albums;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<TopAlbum> onOpenAlbum;
  final VoidCallback? onShowAll;

  @override
  State<TopAlbumsShelfCard> createState() => _TopAlbumsShelfCardState();
}

class _TopAlbumsShelfCardState extends State<TopAlbumsShelfCard> {
  late final ScrollController _scrollCtrl;

  @override
  void initState() {
    super.initState();
    _scrollCtrl = ScrollController(
      initialScrollOffset: widget.appState.analytics.topAlbumsScrollOffset,
    )..addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollCtrl.hasClients) {
      widget.appState.analytics.topAlbumsScrollOffset = _scrollCtrl.offset;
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

  @override
  Widget build(BuildContext context) {
    if (widget.albums.isEmpty) return const SizedBox.shrink();
    final analytics = widget.appState.analytics;
    final strings = widget.strings;
    final sort = analytics.topAlbumsSort;
    final sorted = List<TopAlbum>.of(widget.albums);
    if (sort == AnalyticsSortMetric.plays) {
      sorted.sort((a, b) {
        final c = b.plays.compareTo(a.plays);
        if (c != 0) return c;
        final t = b.totalListenedMs.compareTo(a.totalListenedMs);
        if (t != 0) return t;
        return a.albumName.toLowerCase().compareTo(b.albumName.toLowerCase());
      });
    } else {
      sorted.sort((a, b) {
        final c = b.totalListenedMs.compareTo(a.totalListenedMs);
        if (c != 0) return c;
        final p = b.plays.compareTo(a.plays);
        if (p != 0) return p;
        return a.albumName.toLowerCase().compareTo(b.albumName.toLowerCase());
      });
    }

    return Container(
      padding: const EdgeInsets.all(20),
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.statsTopAlbumsTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    strings.statsTopAlbumsSubtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (sorted.length > 1)
                    TextButton(
                      key: const Key('analytics_top_albums_show_all'),
                      onPressed: () {
                        if (widget.onShowAll != null) {
                          widget.onShowAll!();
                        } else {
                          unawaited(
                            showTopAlbumsFullListDialog(
                              context: context,
                              appState: widget.appState,
                              albums: widget.albums,
                              strings: strings,
                              accentColor: widget.accentColor,
                              onOpenAlbum: widget.onOpenAlbum,
                            ),
                          );
                        }
                      },
                      child: Text(
                        '${strings.showAllAction} (${strings.formatInt(sorted.length)})',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: widget.accentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  SlidingTabs<AnalyticsSortMetric>(
                    key: const Key('analytics_top_albums_sort'),
                    selected: sort,
                    compact: true,
                    equalSlots: false,
                    onSelected: analytics.setTopAlbumsSort,
                    options: [
                      SlidingTabsOption(
                        value: AnalyticsSortMetric.time,
                        label: strings.statsMetricTime,
                      ),
                      SlidingTabsOption(
                        value: AnalyticsSortMetric.plays,
                        label: strings.statsMetricPlays,
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(SonaIcons.back, size: 16),
                    onPressed: () => _scrollBy(-380),
                  ),
                  IconButton(
                    icon: const Icon(SonaIcons.forward, size: 16),
                    onPressed: () => _scrollBy(380),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Listener(
            onPointerSignal: (event) {
              if (event is PointerScrollEvent && _scrollCtrl.hasClients) {
                final delta = event.scrollDelta.dx.abs() > 0.1
                    ? event.scrollDelta.dx
                    : event.scrollDelta.dy;
                final next = (_scrollCtrl.offset + delta).clamp(
                  0.0,
                  _scrollCtrl.position.maxScrollExtent,
                );
                _scrollCtrl.jumpTo(next);
              }
            },
            child: SizedBox(
              height: 256,
              child: ListView.separated(
                controller: _scrollCtrl,
                scrollDirection: Axis.horizontal,
                itemCount: sorted.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (_, idx) => _TopAlbumCard(
                  appState: widget.appState,
                  album: sorted[idx],
                  strings: strings,
                  accentColor: widget.accentColor,
                  onTap: () => widget.onOpenAlbum(sorted[idx]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _TopAlbumCard extends StatefulWidget {
  const _TopAlbumCard({
    required this.appState,
    required this.album,
    required this.strings,
    required this.accentColor,
    required this.onTap,
  });

  final AppState appState;
  final TopAlbum album;
  final AppStrings strings;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  State<_TopAlbumCard> createState() => _TopAlbumCardState();
}

class _TopAlbumCardState extends State<_TopAlbumCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final al = widget.album;
    final strings = widget.strings;
    final thumbUrl =
        al.thumbnailUrl ??
        (al.sampleVideoIds.isNotEmpty
            ? pickBestThumbnailUrl(const [], videoId: al.sampleVideoIds.first)
            : null);
    final progress = al.discoveryProgress;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 176,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _hovered ? const Color(0xFF171820) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  TrackArtwork(url: thumbUrl, size: 156, borderRadius: 8),
                  if (_hovered)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: InkWell(
                        onTap: () {
                          if (al.albumId != null && al.albumId!.isNotEmpty) {
                            unawaited(
                              widget.appState.library.playAlbumById(
                                al.albumId!,
                                title: al.albumName,
                              ),
                            );
                          } else {
                            widget.onTap();
                          }
                        },
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: widget.accentColor,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            SonaIcons.play,
                            size: 18,
                            color: AppColors.bg,
                          ),
                        ),
                      ),
                    ),
                  if (progress != null && _hovered)
                    Positioned(
                      left: 6,
                      right: 6,
                      bottom: 4,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 3,
                          backgroundColor: Colors.black54,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            widget.accentColor,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                al.albumName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                strings.localizeArtist(al.artistName),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                strings.trackListeningStats(al.activeListening, al.plays),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                al.knownTrackCount != null && al.knownTrackCount! > 0
                    ? strings.statsAlbumDiscoveryProgress(
                        al.uniqueTracksPlayed,
                        al.knownTrackCount!,
                      )
                    : strings.statsAlbumTracksPlayed(al.uniqueTracksPlayed),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
