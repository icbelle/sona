/// Listening Statistics Dashboard (`§1`–`§11`, `§18`–`§21`).
///
/// Exact section order (`§21`):
/// 1. Dynamic listening summary hero + date/account filters (`ShoreBackdrop`).
/// 2. Four KPI summary cards (Total Plays, Daily Avg, Streak, Completion Rate).
/// 3. Personal Listening Insights carousel.
/// 4. Daily/Weekly/Monthly/Hourly Listening Activity chart + drill-down.
/// 5. Top Tracks & Top Artists side-by-side rankings + artist deep stats.
/// 6. Top Albums horizontal shelf.
/// 7. Listening Habits (Hourly bar + 7x24 Heatmap + Time-of-Day Donut + Listener Type).
/// 8. Listening Memories (On This Day + Forgotten Tracks + Musical Time Machine).
/// 9. Your Colors weighted cover-art palette + month comparison.
/// 10. Filterable & searchable paginated Recent Sessions + session inspector.
/// 11. Clear all listening statistics and history.
///
/// Ownership: `lib/ui/screens/`. Imports `lib/state/` and `lib/ui/` only.
/// NEVER imports `lib/core/`.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_charts_and_rankings.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_dialogs.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_full_list_modals.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_habits_memories_colors.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_hero_and_kpis.dart';
import 'package:ytmusic_client/ui/widgets/beat_indicator.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/profile_avatar.dart';

final class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({
    super.key,
    required this.appState,
    required this.strings,
    this.onOpenPlaylist,
  });

  final AppState appState;
  final AppStrings strings;
  final ValueChanged<LibraryPlaylist>? onOpenPlaylist;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

final class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late final ScrollController _scrollCtrl;
  final GlobalKey _habitsKey = GlobalKey();
  bool _heroVisible = true;

  @override
  void initState() {
    super.initState();
    final savedOffset = widget.appState.analytics.savedScrollOffset;
    _scrollCtrl = ScrollController(
      initialScrollOffset: savedOffset > 0 ? savedOffset : 0.0,
    );
    _heroVisible = savedOffset < 320.0;
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.appState.analytics.refresh();
      }
    });
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final offset = _scrollCtrl.offset;
    widget.appState.analytics.savedScrollOffset = offset;
    final nextVisible = offset < 320.0;
    if (nextVisible != _heroVisible && mounted) {
      setState(() => _heroVisible = nextVisible);
    }
  }

  @override
  void dispose() {
    widget.appState.analytics.cancelPendingDetailRequests();
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  TrackPalette _resolveHeroPalette(AppState app) {
    // Priority (`§1.2`, Audit #3):
    // 1. User's static theme color (if enabled).
    // 2. Neutral app palette whenever an error, retry, account switch, or
    //    uncommitted scope mismatch is active so prior account/period colors
    //    NEVER leak onto the backdrop.
    // 3. Period's #1 Album / #1 Track palette from AnalyticsState.
    // 4. Active app theme fallback.
    final staticPal = app.settings.activeStaticThemePalette;
    if (staticPal != null) return staticPal;
    final analytics = app.analytics;
    if (analytics.hasError ||
        analytics.isRetrying ||
        analytics.isSwitchingAccount ||
        analytics.hasAccountMismatch ||
        analytics.hidesStaleContent ||
        (analytics.hasLoadedOnce &&
            !analytics.loading &&
            !analytics.isRequestedScopeCommitted)) {
      return app.palette.palette;
    }
    return analytics.heroPalette ?? app.palette.palette;
  }

  bool _canOpenDrillDown() {
    final analytics = widget.appState.analytics;
    return !analytics.hasError &&
        !analytics.isRetrying &&
        !analytics.isSwitchingFilter &&
        !analytics.isSwitchingAccount &&
        !analytics.hasAccountMismatch &&
        !analytics.hidesStaleContent &&
        (!analytics.hasLoadedOnce || analytics.isRequestedScopeCommitted);
  }

  String _formatBucketDrillDownTitle(
    DailyListeningBucket bucket,
    DateTime fromLocal,
    DateTime toLocal,
    ActivityGranularity granularity,
  ) {
    final s = widget.strings;
    final endInclusive = toLocal.subtract(const Duration(milliseconds: 1));
    return switch (granularity) {
      ActivityGranularity.hourly =>
        '${bucket.dayKey} – ${((fromLocal.hour + 1) % 24).toString().padLeft(2, '0')}:00',
      ActivityGranularity.quarterly =>
        '${s.formatQuarterShort(((fromLocal.month - 1) ~/ 3) + 1, fromLocal.year)} (${s.formatDateRange(fromLocal, endInclusive)})',
      ActivityGranularity.semiannual =>
        '${s.formatHalfYearShort(fromLocal.month <= 6 ? 1 : 2, fromLocal.year)} (${s.formatDateRange(fromLocal, endInclusive)})',
      ActivityGranularity.yearly =>
        '${fromLocal.year} (${s.formatDateRange(fromLocal, endInclusive)})',
      _ => s.formatDateRange(fromLocal, endInclusive),
    };
  }

  Future<void> _openBucketDrillDown(
    DailyListeningBucket bucket,
    Color accentColor,
  ) async {
    final analytics = widget.appState.analytics;
    if (!_canOpenDrillDown()) return;
    final req = analytics.beginDetailRequest();
    final startRev = analytics.statsRevision;
    final fromLocal = bucket.dayStartUtc.toLocal();
    final toLocal =
        bucket.dayEndUtc?.toLocal() ??
        DateTime(fromLocal.year, fromLocal.month, fromLocal.day + 1);
    final label = _formatBucketDrillDownTitle(
      bucket,
      fromLocal,
      toLocal,
      analytics.current.activityGranularity,
    );
    final detail = await analytics.loadRangeDrillDown(
      label: label,
      fromLocal: fromLocal,
      toLocal: toLocal,
    );
    if (!mounted ||
        detail == null ||
        !analytics.isDetailRequestCurrent(req) ||
        analytics.statsRevision != startRev) {
      return;
    }
    await showPeriodDrillDownDialog(
      context: context,
      appState: widget.appState,
      strings: widget.strings,
      detail: detail,
      accentColor: accentColor,
    );
  }

  Future<void> _openHourDrillDown(
    int hour,
    Color accentColor, {
    int? weekday,
  }) async {
    final analytics = widget.appState.analytics;
    if (!_canOpenDrillDown()) return;
    final req = analytics.beginDetailRequest();
    final startRev = analytics.statsRevision;
    final nextH = (hour + 1) % 24;
    final rangeStr =
        '${hour.toString().padLeft(2, '0')}:00 – ${nextH.toString().padLeft(2, '0')}:00';
    final label = weekday != null
        ? '${widget.strings.weekdayNames[weekday - 1]} · $rangeStr'
        : rangeStr;
    final detail = await analytics.loadHourDrillDown(
      label: label,
      hour: hour,
      weekday: weekday,
    );
    if (!mounted ||
        detail == null ||
        !analytics.isDetailRequestCurrent(req) ||
        analytics.statsRevision != startRev) {
      return;
    }
    await showPeriodDrillDownDialog(
      context: context,
      appState: widget.appState,
      strings: widget.strings,
      detail: detail,
      accentColor: accentColor,
    );
  }

  Future<void> _openDateDrillDown(DateTime localDate, Color accentColor) async {
    final analytics = widget.appState.analytics;
    if (!_canOpenDrillDown()) return;
    final req = analytics.beginDetailRequest();
    final startRev = analytics.statsRevision;
    final label = widget.strings.formatFullDate(localDate);
    final detail = await analytics.loadDayDrillDown(
      label: label,
      localDate: localDate,
    );
    if (!mounted ||
        detail == null ||
        !analytics.isDetailRequestCurrent(req) ||
        analytics.statsRevision != startRev) {
      return;
    }
    await showPeriodDrillDownDialog(
      context: context,
      appState: widget.appState,
      strings: widget.strings,
      detail: detail,
      accentColor: accentColor,
    );
  }

  Future<void> _openArtistStats(TopArtist artist, Color accentColor) async {
    final analytics = widget.appState.analytics;
    if (!_canOpenDrillDown()) return;
    final req = analytics.beginDetailRequest();
    final startRev = analytics.statsRevision;
    final cached = analytics.artistProfileFor(artist.artistName);
    final detail = await analytics.loadArtistDetail(
      artistName: artist.artistName,
      artistKey: artist.artistKey,
      artistId: artist.artistId ?? cached?.browseId,
      thumbnailUrl: cached?.avatarUrl ?? artist.thumbnailUrl,
    );
    if (!mounted ||
        detail == null ||
        !analytics.isDetailRequestCurrent(req) ||
        analytics.statsRevision != startRev) {
      return;
    }
    await showArtistStatsDialog(
      context: context,
      appState: widget.appState,
      strings: widget.strings,
      detail: detail,
      accentColor: accentColor,
    );
  }

  /// Opens the relevant Statistics detail view for [insight] WITHOUT ever
  /// auto-starting playback or modifying the active queue (`§7`).
  Future<void> _handleTapInsight(
    ListeningInsight insight,
    Color accentColor,
  ) async {
    final analytics = widget.appState.analytics;
    if (!_canOpenDrillDown()) return;
    switch (insight.kind) {
      case ListeningInsightKind.consecutiveRepeats:
      case ListeningInsightKind.trackFixation:
      case ListeningInsightKind.rediscoveredTrack:
        final vid = insight.targetVideoId;
        if (vid != null && vid.isNotEmpty) {
          final req = analytics.beginDetailRequest();
          final startRev = analytics.statsRevision;
          final detail = await analytics.loadTrackDetail(videoId: vid);
          if (!mounted ||
              detail == null ||
              !analytics.isDetailRequestCurrent(req) ||
              analytics.statsRevision != startRev) {
            return;
          }
          await showTrackStatsDialog(
            context: context,
            appState: widget.appState,
            strings: widget.strings,
            detail: detail,
            accentColor: accentColor,
          );
          return;
        }
      case ListeningInsightKind.topArtistShare:
        if (insight.targetArtistName != null &&
            insight.targetArtistName!.isNotEmpty) {
          final req = analytics.beginDetailRequest();
          final startRev = analytics.statsRevision;
          final cached = analytics.artistProfileFor(insight.targetArtistName!);
          final detail = await analytics.loadArtistDetail(
            artistName: insight.targetArtistName!,
            artistKey: insight.targetArtistKey,
            artistId: insight.targetArtistId ?? cached?.browseId,
            thumbnailUrl: cached?.avatarUrl ?? insight.thumbnailUrl,
          );
          if (!mounted ||
              detail == null ||
              !analytics.isDetailRequestCurrent(req) ||
              analytics.statsRevision != startRev) {
            return;
          }
          await showArtistStatsDialog(
            context: context,
            appState: widget.appState,
            strings: widget.strings,
            detail: detail,
            accentColor: accentColor,
          );
          return;
        }
      case ListeningInsightKind.longestDay:
        if (insight.dateValue != null) {
          await _openDateDrillDown(insight.dateValue!, accentColor);
          return;
        }
      case ListeningInsightKind.favoriteHour:
        if (insight.hourValue != null) {
          await _openHourDrillDown(insight.hourValue!, accentColor);
          return;
        }
      case ListeningInsightKind.newDiscoveries:
      case ListeningInsightKind.habitShiftListening:
      case ListeningInsightKind.habitShiftNight:
      case ListeningInsightKind.habitShiftVariety:
      case ListeningInsightKind.habitShiftOffline:
        await showInsightDetailDialog(
          context: context,
          insight: insight,
          summary: analytics.current,
          strings: widget.strings,
          accentColor: accentColor,
        );
        return;
    }
  }

  Future<void> _openAlbum(TopAlbum album) async {
    if (album.albumId != null && album.albumId!.isNotEmpty) {
      if (widget.onOpenPlaylist != null) {
        widget.onOpenPlaylist!(
          LibraryPlaylist(
            browseId: album.albumId!,
            title: album.albumName,
            subtitle: album.artistName,
            thumbnails:
                (album.thumbnailUrl != null && album.thumbnailUrl!.isNotEmpty)
                ? [Thumbnail(url: album.thumbnailUrl!, width: 300, height: 300)]
                : const [],
          ),
        );
        return;
      }
      await widget.appState.links.resolveAndPlay(
        'https://music.youtube.com/browse/${album.albumId}',
      );
      return;
    }
    if (album.sampleVideoIds.isNotEmpty) {
      await widget.appState.queue.startRadio(
        Track(
          videoId: album.sampleVideoIds.first,
          title: album.albumName,
          artists: [ArtistRef(id: album.artistId, name: album.artistName)],
        ),
        autoPlay: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final strings = widget.strings;

    return AnimatedBuilder(
      animation: Listenable.merge([
        app.analytics,
        app.settings,
        app.settings.liveBackdrop,
      ]),
      builder: (context, _) {
        final analytics = app.analytics;
        final summary = analytics.current;
        final heroPalette = _resolveHeroPalette(app);
        final paletteColors = AppPaletteColors.of(context, heroPalette);
        final accentColor = paletteColors.accent;
        final reducedMotion =
            app.settings.reduceVisualMotion ||
            MediaQuery.disableAnimationsOf(context);

        if (analytics.loadStatus == AnalyticsLoadStatus.loading &&
            !analytics.hasLoadedOnce) {
          return Center(
            child: BeatIndicator(
              color: accentColor,
              label: strings.loading,
              showTimer: true,
            ),
          );
        }

        final showLoadingPanel =
            analytics.isSwitchingAccount ||
            analytics.isRetrying ||
            analytics.hasAccountMismatch ||
            analytics.hidesStaleContent ||
            (analytics.hasLoadedOnce &&
                !analytics.loading &&
                !analytics.isRequestedScopeCommitted);

        return LayoutBuilder(
          builder: (context, constraints) {
            final availWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            final horizontalPad = availWidth >= 860
                ? 28.0
                : (availWidth >= 520 ? 18.0 : 12.0);
            final contentWidth = math.max(0.0, availWidth - horizontalPad * 2);
            // Two side-by-side ranking cards require >= 442px each (884 + 16 gap)
            // so titles, stats, and actions never squeeze or stack letter-by-letter
            // even while sidebar or right Play Queue panel animates open/closed.
            final twoColRankings = contentWidth >= 900;

            return SingleChildScrollView(
              controller: _scrollCtrl,
              padding: EdgeInsets.fromLTRB(horizontalPad, 8, horizontalPad, 44),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Dynamic Listening Summary Hero & Date/Account Filters
                  AnalyticsHeroHeader(
                    appState: app,
                    strings: strings,
                    summary: summary,
                    heroPalette: heroPalette,
                    accentColor: accentColor,
                    statsRevision: analytics.statsRevision,
                    heroVisible: _heroVisible,
                    reducedMotion: reducedMotion,
                  ),
                  const SizedBox(height: 20),

                  if (analytics.hasError)
                    _AnalyticsErrorCard(
                      key: const Key('analytics_error_card'),
                      strings: strings,
                      scope: analytics.errorScope,
                      accentColor: accentColor,
                      onRetry: () => unawaited(analytics.retry()),
                    )
                  else if (showLoadingPanel)
                    Container(
                      key: const Key('analytics_account_switching_loader'),
                      padding: const EdgeInsets.symmetric(
                        vertical: 72,
                        horizontal: 24,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C0C10),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          strings.loading,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    )
                  else
                    IgnorePointer(
                      ignoring: analytics.isSwitchingFilter,
                      child: AnimatedOpacity(
                        duration: reducedMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 160),
                        opacity: analytics.isSwitchingFilter ? 0.55 : 1.0,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (analytics.showPerAccountAnalytics &&
                                analytics.allAccounts) ...[
                              _AccountListeningBreakdownCard(
                                key: const ValueKey(
                                  'analytics-per-account-breakdown',
                                ),
                                breakdowns: analytics.accountBreakdowns,
                                strings: strings,
                              ),
                              const SizedBox(height: 20),
                            ],

                            // 2. Four Main KPI Cards
                            AnalyticsKpiRow(
                              summary: summary,
                              strings: strings,
                              accentColor: accentColor,
                            ),
                            const SizedBox(height: 22),

                            // 3. Personal Listening Insights
                            if (summary.insights.isNotEmpty) ...[
                              ListeningInsightsCarousel(
                                appState: app,
                                insights: summary.insights,
                                strings: strings,
                                accentColor: accentColor,
                                onTapInsight: (i) => unawaited(
                                  _handleTapInsight(i, accentColor),
                                ),
                              ),
                              const SizedBox(height: 22),
                            ],

                            // 4. Daily/Weekly/Monthly/Quarterly/Yearly Listening Activity
                            ActivityChartCard(
                              appState: app,
                              summary: summary,
                              strings: strings,
                              accentColor: accentColor,
                              onTapBucket: (b) => unawaited(
                                _openBucketDrillDown(b, accentColor),
                              ),
                            ),
                            const SizedBox(height: 22),

                            // 5. Top Tracks & Top Artists (strictly top 10 inline;
                            //    "Show All" opens dedicated virtualized modals)
                            if (twoColRankings)
                              Row(
                                key: const Key(
                                  'analytics_rankings_two_column_row',
                                ),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: TopTracksRankCard(
                                      appState: app,
                                      tracks: summary.topTracks,
                                      strings: strings,
                                      accentColor: accentColor,
                                      onShowAll: () {
                                        if (!_canOpenDrillDown()) return;
                                        unawaited(
                                          showTopTracksFullListDialog(
                                            context: context,
                                            appState: app,
                                            tracks: summary.topTracks,
                                            strings: strings,
                                            accentColor: accentColor,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: TopArtistsRankCard(
                                      appState: app,
                                      artists: summary.topArtists,
                                      strings: strings,
                                      accentColor: accentColor,
                                      onInspectArtistStats: (a) => unawaited(
                                        _openArtistStats(a, accentColor),
                                      ),
                                      onShowAll: () {
                                        if (!_canOpenDrillDown()) return;
                                        unawaited(
                                          showTopArtistsFullListDialog(
                                            context: context,
                                            appState: app,
                                            artists: summary.topArtists,
                                            strings: strings,
                                            accentColor: accentColor,
                                            onInspectArtistStats: (a) =>
                                                unawaited(
                                                  _openArtistStats(
                                                    a,
                                                    accentColor,
                                                  ),
                                                ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              )
                            else ...[
                              TopTracksRankCard(
                                appState: app,
                                tracks: summary.topTracks,
                                strings: strings,
                                accentColor: accentColor,
                                onShowAll: () {
                                  if (!_canOpenDrillDown()) return;
                                  unawaited(
                                    showTopTracksFullListDialog(
                                      context: context,
                                      appState: app,
                                      tracks: summary.topTracks,
                                      strings: strings,
                                      accentColor: accentColor,
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 16),
                              TopArtistsRankCard(
                                appState: app,
                                artists: summary.topArtists,
                                strings: strings,
                                accentColor: accentColor,
                                onInspectArtistStats: (a) =>
                                    unawaited(_openArtistStats(a, accentColor)),
                                onShowAll: () {
                                  if (!_canOpenDrillDown()) return;
                                  unawaited(
                                    showTopArtistsFullListDialog(
                                      context: context,
                                      appState: app,
                                      artists: summary.topArtists,
                                      strings: strings,
                                      accentColor: accentColor,
                                      onInspectArtistStats: (a) => unawaited(
                                        _openArtistStats(a, accentColor),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                            const SizedBox(height: 22),

                            // 6. Top Albums Horizontal Shelf + Show All Grid Modal
                            if (summary.topAlbums.isNotEmpty) ...[
                              TopAlbumsShelfCard(
                                appState: app,
                                albums: summary.topAlbums,
                                strings: strings,
                                accentColor: accentColor,
                                onOpenAlbum: (al) => unawaited(_openAlbum(al)),
                                onShowAll: () {
                                  if (!_canOpenDrillDown()) return;
                                  unawaited(
                                    showTopAlbumsFullListDialog(
                                      context: context,
                                      appState: app,
                                      albums: summary.topAlbums,
                                      strings: strings,
                                      accentColor: accentColor,
                                      onOpenAlbum: (al) =>
                                          unawaited(_openAlbum(al)),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 22),
                            ],

                            // 7. Listening Habits, Hourly Chart & 7x24 Heatmap
                            if (summary.hourlyBuckets.isNotEmpty ||
                                summary.plays > 0) ...[
                              KeyedSubtree(
                                key: _habitsKey,
                                child: ListeningHabitsCard(
                                  appState: app,
                                  summary: summary,
                                  strings: strings,
                                  accentColor: accentColor,
                                  onTapHour: (h) => unawaited(
                                    _openHourDrillDown(h, accentColor),
                                  ),
                                  onTapHeatmapCell: (wd, h) => unawaited(
                                    _openHourDrillDown(
                                      h,
                                      accentColor,
                                      weekday: wd,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),
                            ],

                            // 8. Listening Memories & Musical Time Machine
                            if (summary.memoriesOnThisDay.isNotEmpty ||
                                summary.forgottenTracks.isNotEmpty ||
                                summary.calendarActivity.isNotEmpty) ...[
                              ListeningMemoriesCard(
                                appState: app,
                                summary: summary,
                                strings: strings,
                                accentColor: accentColor,
                                onInspectDate: (dt) => unawaited(
                                  _openDateDrillDown(dt, accentColor),
                                ),
                              ),
                              const SizedBox(height: 22),
                            ],

                            // 9. Your Colors
                            if (summary.colorSwatches.isNotEmpty) ...[
                              YourColorsCard(
                                appState: app,
                                summary: summary,
                                strings: strings,
                              ),
                              const SizedBox(height: 22),
                            ],

                            // 10. Filterable & Searchable Recent Sessions
                            RecentSessionsFilterCard(
                              key: const Key('recent_sessions_card'),
                              appState: app,
                              strings: strings,
                              accentColor: accentColor,
                            ),
                            const SizedBox(height: 22),

                            // 11. Clear All Listening Data
                            _ClearAllAnalyticsCard(
                              strings: strings,
                              onRequestClear: () => _confirmAndClearAllData(
                                context,
                                app,
                                strings,
                                accentColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmAndClearAllData(
    BuildContext context,
    AppState app,
    AppStrings strings,
    Color accentColor,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: AppColors.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.borderHover),
          ),
          title: Text(
            strings.clearAllDataDialogTitle,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          content: Text(
            strings.clearAllDataDialogMessage,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: AppColors.textMuted,
            ),
          ),
          actions: [
            TextButton(
              key: const Key('analytics_cancel_clear_all_data'),
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(
                strings.cancel,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ),
            FilledButton(
              key: const Key('analytics_confirm_clear_all_data'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text(strings.clearAllDataConfirm),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) return;
    final res = await app.analytics.clearAllData();
    if (!context.mounted) return;
    if (res.ok) {
      AppToastHost.show(
        context,
        message: strings.clearAllDataSuccessToast,
        icon: SonaIcons.trash,
        stripeColor: accentColor,
      );
    }
  }
}

final class _AccountListeningBreakdownCard extends StatelessWidget {
  const _AccountListeningBreakdownCard({
    super.key,
    required this.breakdowns,
    required this.strings,
  });

  final List<AccountListeningBreakdown> breakdowns;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final totalDuration = breakdowns.fold<Duration>(
      Duration.zero,
      (acc, item) => acc + item.listenedDuration,
    );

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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.listeningByAccountTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      strings.listeningByAccountSubtitle(
                        breakdowns
                            .where((a) => a.accountId != '__unassigned__')
                            .length,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                strings.formatAccountListeningDuration(totalDuration),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < breakdowns.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            _AccountBreakdownRow(
              item: breakdowns[i],
              fallbackIndex: i + 1,
              strings: strings,
            ),
          ],
        ],
      ),
    );
  }
}

final class _AccountBreakdownRow extends StatelessWidget {
  const _AccountBreakdownRow({
    required this.item,
    required this.fallbackIndex,
    required this.strings,
  });

  final AccountListeningBreakdown item;
  final int fallbackIndex;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final isUnassigned = item.accountId == '__unassigned__';
    final name = isUnassigned
        ? strings.unknownOrRemovedAccounts
        : (item.displayName.isNotEmpty
              ? item.displayName
              : strings.savedAccountName(fallbackIndex + 1));
    final durationLabel = strings.formatAccountListeningDuration(
      item.listenedDuration,
    );
    final initials = name.trim().isNotEmpty
        ? name.trim().substring(0, 1).toUpperCase()
        : '?';

    return Row(
      key: ValueKey('analytics-account-row-${item.accountId}'),
      children: [
        isUnassigned
            ? Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  SonaIcons.history,
                  size: 16,
                  color: AppColors.textMuted,
                ),
              )
            : ProfileAvatar(
                source: item.avatarUrl,
                initials: initials,
                size: 32,
              ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (item.isActive) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4ADE80).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        strings.accountActiveBadge,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF4ADE80),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 5,
                  child: Stack(
                    children: [
                      Container(color: Colors.white.withValues(alpha: 0.07)),
                      FractionallySizedBox(
                        widthFactor: item.shareRatio.clamp(0.02, 1.0),
                        child: Container(
                          color: item.isActive
                              ? const Color(0xFF4ADE80)
                              : Colors.white.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Text(
          durationLabel,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

final class _AnalyticsErrorCard extends StatelessWidget {
  const _AnalyticsErrorCard({
    super.key,
    required this.strings,
    required this.scope,
    required this.accentColor,
    required this.onRetry,
  });

  final AppStrings strings;
  final AnalyticsErrorScope scope;
  final Color accentColor;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final body = scope == AnalyticsErrorScope.account
        ? strings.statsLoadErrorAccountBody
        : strings.statsLoadErrorPeriodBody;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0C10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: const Icon(
                  SonaIcons.warning,
                  size: 22,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                strings.statsLoadErrorTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const Key('analytics_error_retry_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: accentColor.computeLuminance() > 0.55
                      ? const Color(0xFF09090B)
                      : Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                onPressed: onRetry,
                icon: const Icon(SonaIcons.refresh, size: 15),
                label: Text(
                  strings.retry,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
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

final class _ClearAllAnalyticsCard extends StatelessWidget {
  const _ClearAllAnalyticsCard({
    required this.strings,
    required this.onRequestClear,
  });

  final AppStrings strings;
  final VoidCallback onRequestClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0C10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.clearAllDataTitle,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.clearAllDataSubtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            key: const Key('analytics_clear_all_data_button'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: BorderSide(color: AppColors.danger.withValues(alpha: 0.45)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            onPressed: onRequestClear,
            icon: const Icon(SonaIcons.trash, size: 15),
            label: Text(strings.clearAllDataButton),
          ),
        ],
      ),
    );
  }
}
