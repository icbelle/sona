import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';

enum ComparisonMetric { listening, plays, dailyAverage }

/// Comparison labels always use the committed snapshot, including during a
/// pending filter change. Both stored ranges have exclusive upper bounds.
final class AnalyticsComparison {
  const AnalyticsComparison(this.summary, this.strings);

  final AnalyticsSummary summary;
  final AppStrings strings;

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _range(DateTime from, DateTime to) {
    final start = from.toLocal();
    if (summary.timeframe == AnalyticsTimeframe.today) {
      final time = summary.comparison!.previousTo.toLocal();
      final clock =
          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
      return '${strings.formatFullDate(start)} · 00:00 – $clock';
    }
    final end = to.subtract(const Duration(milliseconds: 1)).toLocal();
    return strings.formatDateRange(start, end);
  }

  String get previousRange {
    final c = summary.comparison!;
    return _range(c.previousFrom, c.previousTo);
  }

  String get _reference {
    final c = summary.comparison!;
    return switch (summary.timeframe) {
      AnalyticsTimeframe.today => strings.statsYesterdaySoFar,
      AnalyticsTimeframe.last7Days => strings.statsPreviousDays(7),
      AnalyticsTimeframe.last30Days => strings.statsPreviousDays(30),
      AnalyticsTimeframe.last3Months => strings.statsPreviousDays(90),
      AnalyticsTimeframe.last12Months => strings.statsPreviousDays(365),
      AnalyticsTimeframe.custom => () {
        final start = c.previousFrom.toLocal();
        final end = c.previousTo
            .subtract(const Duration(milliseconds: 1))
            .toLocal();
        final dates =
            sameDay(start, end) && start.year == summary.from.toLocal().year
            ? strings.formatDayMonth(start)
            : previousRange;
        return strings.statsDateReference(dates);
      }(),
      AnalyticsTimeframe.allTime => '',
    };
  }

  double? change(ComparisonMetric metric) {
    if (summary.timeframe == AnalyticsTimeframe.allTime) return null;
    final c = summary.comparison;
    return switch (metric) {
      ComparisonMetric.listening => c?.listeningDeltaPercent,
      ComparisonMetric.plays => c?.playsDeltaPercent,
      ComparisonMetric.dailyAverage => c?.dailyAverageDeltaPercent,
    };
  }

  String _difference(ComparisonMetric metric) {
    final c = summary.comparison!;
    if (metric == ComparisonMetric.plays) {
      return strings.playsCount((summary.plays - c.previousPlays).abs());
    }
    final delta = metric == ComparisonMetric.listening
        ? summary.activeListening - c.previousListening
        : summary.dailyAverageListening - c.previousDailyAverage;
    return strings.formatDurationDetailed(delta.abs());
  }

  String? get listeningMessage {
    const metric = ComparisonMetric.listening;
    final delta = change(metric);
    if (delta == null) return null;
    if (delta.round() == 0) return strings.statsHeroDeltaSame(_reference);
    final amount = delta > 500
        ? _difference(metric)
        : strings.statsPercent(delta.round().abs());
    return delta > 0
        ? strings.statsHeroDeltaMore(amount, _reference)
        : strings.statsHeroDeltaLess(amount, _reference);
  }

  ({bool positive, String text})? badge(ComparisonMetric metric) {
    final delta = change(metric);
    if (delta == null || delta.round() == 0) return null;
    final text = delta > 500
        ? '↑ ${_difference(metric)}'
        : delta > 0
        ? strings.statsDeltaMoreCompact(delta.round())
        : strings.statsDeltaLessCompact(delta.round().abs());
    return (positive: delta > 0, text: text);
  }

  String tooltip(ComparisonMetric metric) {
    if (change(metric) == null) return '';
    final c = summary.comparison!;
    final (current, prior) = switch (metric) {
      ComparisonMetric.listening => (
        strings.formatDurationDetailed(summary.activeListening),
        strings.formatDurationDetailed(c.previousListening),
      ),
      ComparisonMetric.plays => (
        strings.playsCount(summary.plays),
        strings.playsCount(c.previousPlays),
      ),
      ComparisonMetric.dailyAverage => (
        strings.formatDurationDetailed(summary.dailyAverageListening),
        strings.formatDurationDetailed(c.previousDailyAverage),
      ),
    };
    return '${_range(summary.from, summary.to)} · $current\n$previousRange · $prior';
  }
}
