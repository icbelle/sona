/// Interactive Statistics dialogs & drill-down modals: custom date range
/// picker (`§1.3`), period/hour/heatmap/day drill-down (`§4`, `§8`, `§9.3`),
/// artist deep analytics (`§6`), session details (`§11`), and playlist export.
///
/// Ownership: `lib/ui/widgets/analytics/`. Imports `lib/state/` and `lib/ui/` only.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/commands.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_comparison.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';

/// Creates a new YouTube Music playlist populated with [tracks] (skipping local
/// files that cannot be uploaded to YouTube) and shows a confirmation toast.
Future<void> createPlaylistFromAnalyticsTracks({
  required BuildContext context,
  required AppState appState,
  required AppStrings strings,
  required String suggestedTitle,
  required List<Track> tracks,
  required Color accentColor,
}) async {
  if (!appState.settings.authStatus.isAuthenticated) {
    AppToastHost.show(context, message: strings.playlistAuthRequired);
    return;
  }
  final ytIds = <String>[];
  final seen = <String>{};
  for (final t in tracks) {
    final id = t.videoId.trim();
    if (id.isNotEmpty && !isLocalTrackVideoId(id) && seen.add(id)) {
      ytIds.add(id);
    }
  }
  if (ytIds.isEmpty) {
    AppToastHost.show(context, message: strings.libEmptyCategory);
    return;
  }
  final controller = TextEditingController(text: suggestedTitle);
  final confirmedTitle = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.borderHover),
      ),
      title: Text(
        strings.statsSaveAsPlaylist,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.trackCountLabel(ytIds.length),
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                hintText: strings.playlistTitleHint,
              ),
              onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: accentColor,
            foregroundColor: AppColors.bg,
          ),
          onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
          child: Text(strings.createAction),
        ),
      ],
    ),
  );
  controller.dispose();
  if (confirmedTitle == null || confirmedTitle.isEmpty || !context.mounted) {
    return;
  }

  final created = await appState.library.createPlaylist(
    title: confirmedTitle,
    privacyStatus: 'PRIVATE',
  );
  if (!context.mounted) return;
  if (created case CommandSuccess<LibraryPlaylist>(:final value)
      when value != null) {
    await appState.library.addTracksToPlaylist(
      playlist: value,
      videoIds: ytIds,
    );
    if (!context.mounted) return;
    AppToastHost.show(
      context,
      message: strings.statsPlaylistCreatedToast(confirmedTitle),
      icon: SonaIcons.playlist,
      stripeColor: accentColor,
    );
  } else {
    AppToastHost.show(context, message: strings.writeFailure);
  }
}

/// Custom inclusive start/end calendar picker (`§1.3`).
Future<({DateTime start, DateTime end})?> showCustomDateRangeDialog({
  required BuildContext context,
  required AppStrings strings,
  required Color accentColor,
  DateTime? initialStart,
  DateTime? initialEnd,
  VoidCallback? onClear,
}) {
  return showDialog<({DateTime start, DateTime end})>(
    context: context,
    builder: (ctx) => _CustomDateRangeDialog(
      strings: strings,
      accentColor: accentColor,
      initialStart: initialStart,
      initialEnd: initialEnd,
      onClear: onClear,
    ),
  );
}

final class _CustomDateRangeDialog extends StatefulWidget {
  const _CustomDateRangeDialog({
    required this.strings,
    required this.accentColor,
    this.initialStart,
    this.initialEnd,
    this.onClear,
  });

  final AppStrings strings;
  final Color accentColor;
  final DateTime? initialStart;
  final DateTime? initialEnd;
  final VoidCallback? onClear;

  @override
  State<_CustomDateRangeDialog> createState() => _CustomDateRangeDialogState();
}

class _CustomDateRangeDialogState extends State<_CustomDateRangeDialog> {
  late DateTime _today;
  late DateTime _displayedMonth;
  DateTime? _start;
  DateTime? _end;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    _start = widget.initialStart != null
        ? DateTime(
            widget.initialStart!.year,
            widget.initialStart!.month,
            widget.initialStart!.day,
          )
        : _today.subtract(const Duration(days: 6));
    _end = widget.initialEnd != null
        ? DateTime(
            widget.initialEnd!.year,
            widget.initialEnd!.month,
            widget.initialEnd!.day,
          )
        : _today;
    if (_end!.isAfter(_today)) _end = _today;
    if (_start!.isAfter(_end!)) _start = _end;
    _displayedMonth = DateTime(_end!.year, _end!.month, 1);
  }

  void _onTapDay(DateTime day) {
    if (day.isAfter(_today)) return;
    setState(() {
      if (_start == null || (_start != null && _end != null)) {
        _start = day;
        _end = null;
      } else if (day.isBefore(_start!)) {
        _end = _start;
        _start = day;
      } else {
        _end = day;
      }
    });
  }

  void _stepMonth(int delta) {
    final next = DateTime(_displayedMonth.year, _displayedMonth.month + delta);
    final maxMonth = DateTime(_today.year, _today.month, 1);
    if (next.isAfter(maxMonth)) return;
    setState(() => _displayedMonth = next);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final firstWeekday = _displayedMonth.weekday; // 1 = Mon .. 7 = Sun
    final daysInMonth = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + 1,
      0,
    ).day;
    final leadingBlanks = firstWeekday - 1;
    final totalCells = leadingBlanks + daysInMonth;
    final effectiveEnd = _end ?? _start;
    final canGoNext =
        _displayedMonth.year < _today.year ||
        (_displayedMonth.year == _today.year &&
            _displayedMonth.month < _today.month);

    return AlertDialog(
      key: const Key('analytics_custom_date_dialog'),
      backgroundColor: AppColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.borderHover),
      ),
      title: Row(
        children: [
          Icon(SonaIcons.calendar, size: 18, color: widget.accentColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              strings.customDateRangeTitle,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: _DatePillReadout(
                    label: strings.customDateStart,
                    value: _start != null
                        ? strings.formatFullDate(_start!)
                        : '—',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DatePillReadout(
                    label: strings.customDateEnd,
                    value: effectiveEnd != null
                        ? strings.formatFullDate(effectiveEnd)
                        : '—',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(SonaIcons.back, size: 16),
                  onPressed: () => _stepMonth(-1),
                ),
                Text(
                  '${strings.monthNames[_displayedMonth.month - 1]} ${_displayedMonth.year}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                IconButton(
                  icon: const Icon(SonaIcons.forward, size: 16),
                  onPressed: canGoNext ? () => _stepMonth(1) : null,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final wd in strings.weekdayShortNames)
                  Expanded(
                    child: Center(
                      child: Text(
                        wd,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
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
              itemCount: totalCells,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
              ),
              itemBuilder: (_, idx) {
                if (idx < leadingBlanks) return const SizedBox.shrink();
                final dayNum = idx - leadingBlanks + 1;
                final date = DateTime(
                  _displayedMonth.year,
                  _displayedMonth.month,
                  dayNum,
                );
                final isFuture = date.isAfter(_today);
                final isEdge =
                    (_start != null && date == _start) ||
                    (effectiveEnd != null && date == effectiveEnd);
                final inRange =
                    _start != null &&
                    effectiveEnd != null &&
                    !date.isBefore(_start!) &&
                    !date.isAfter(effectiveEnd);
                return InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: isFuture ? null : () => _onTapDay(date),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isEdge
                          ? widget.accentColor
                          : (inRange
                                ? widget.accentColor.withValues(alpha: 0.22)
                                : Colors.transparent),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$dayNum',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isEdge ? FontWeight.w700 : FontWeight.w500,
                        color: isFuture
                            ? AppColors.textMuted.withValues(alpha: 0.28)
                            : (isEdge ? AppColors.bg : AppColors.textPrimary),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
      actions: [
        if (widget.onClear != null)
          TextButton(
            onPressed: () {
              widget.onClear!();
              Navigator.of(context).pop();
            },
            child: Text(
              strings.customDateClear,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          key: const Key('analytics_custom_date_apply'),
          style: FilledButton.styleFrom(
            backgroundColor: widget.accentColor,
            foregroundColor: AppColors.bg,
          ),
          onPressed: _start == null
              ? null
              : () =>
                    Navigator.of(context)
                        .pop((start: _start!, end: effectiveEnd ?? _start!)),
          child: Text(strings.customDateApply),
        ),
      ],
    );
  }
}

final class _DatePillReadout extends StatelessWidget {
  const _DatePillReadout({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Period / Activity bar / Hour / Heatmap cell / Calendar day drill-down modal.
Future<void> showPeriodDrillDownDialog({
  required BuildContext context,
  required AppState appState,
  required AppStrings strings,
  required PeriodDrillDown detail,
  required Color accentColor,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _PeriodDrillDownDialog(
      appState: appState,
      strings: strings,
      detail: detail,
      accentColor: accentColor,
    ),
  );
}

final class _PeriodDrillDownDialog extends StatefulWidget {
  const _PeriodDrillDownDialog({
    required this.appState,
    required this.strings,
    required this.detail,
    required this.accentColor,
  });

  final AppState appState;
  final AppStrings strings;
  final PeriodDrillDown detail;
  final Color accentColor;

  @override
  State<_PeriodDrillDownDialog> createState() => _PeriodDrillDownDialogState();
}

class _PeriodDrillDownDialogState extends State<_PeriodDrillDownDialog> {
  bool _combineRepeats = true;

  List<Track> _buildQueueTracks() {
    if (_combineRepeats) {
      return [
        for (final t in widget.detail.tracks)
          Track(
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
          ),
      ];
    }
    return [
      for (final s in widget.detail.sessionsChronological)
        Track(
          videoId: s.videoId,
          title: s.title,
          artists: (s.artistLabel != null && s.artistLabel!.isNotEmpty)
              ? [ArtistRef(name: s.artistLabel!)]
              : const [],
          album: (s.albumName != null && s.albumName!.isNotEmpty)
              ? AlbumRef(id: s.albumId, name: s.albumName!)
              : null,
          duration: Duration(milliseconds: s.trackDurationMs),
          thumbnails: (s.thumbnailUrl != null && s.thumbnailUrl!.isNotEmpty)
              ? [Thumbnail(url: s.thumbnailUrl!, width: 300, height: 300)]
              : const [],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final strings = widget.strings;
    final tracks = _buildQueueTracks();

    final screenSize = MediaQuery.sizeOf(context);
    final maxDialogWidth = math.min(
      640.0,
      math.max(300.0, screenSize.width - 32),
    );
    final maxDialogHeight = math.min(680.0, screenSize.height * 0.82);

    return Dialog(
      backgroundColor: AppColors.panel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.borderHover),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxDialogWidth,
          maxHeight: maxDialogHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          detail.label,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${strings.formatDurationDetailed(detail.totalListening)} · '
                          '${strings.playsCount(detail.plays)} · '
                          '${strings.kpiUniqueTracks(detail.uniqueTracks)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(SonaIcons.close, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              if (detail.topArtistName != null ||
                  detail.topAlbumName != null) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    if (detail.topArtistName != null)
                      _MiniHighlightChip(
                        icon: SonaIcons.artist,
                        label: strings.statsTopArtistLabel,
                        value: detail.topArtistName!,
                        accent: widget.accentColor,
                      ),
                    if (detail.topAlbumName != null)
                      _MiniHighlightChip(
                        icon: SonaIcons.album,
                        label: strings.statsTopAlbumLabel,
                        value: detail.topAlbumName!,
                        accent: widget.accentColor,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: widget.accentColor,
                      foregroundColor: AppColors.bg,
                    ),
                    onPressed: tracks.isEmpty
                        ? null
                        : () {
                            unawaited(
                              widget.appState.queue.loadTracks(
                                tracks,
                                origin: QueueOrigin.home,
                                autoPlay: true,
                                sourceLabel: detail.label,
                              ),
                            );
                            Navigator.of(context).pop();
                          },
                    icon: const Icon(SonaIcons.play, size: 14),
                    label: Text(strings.playAll),
                  ),
                  OutlinedButton.icon(
                    onPressed: tracks.isEmpty
                        ? null
                        : () {
                            final shuffled = List<Track>.of(tracks)..shuffle();
                            unawaited(
                              widget.appState.queue.loadTracks(
                                shuffled,
                                origin: QueueOrigin.home,
                                autoPlay: true,
                                sourceLabel: detail.label,
                              ),
                            );
                            Navigator.of(context).pop();
                          },
                    icon: const Icon(SonaIcons.shuffle, size: 14),
                    label: Text(strings.shufflePlay),
                  ),
                  OutlinedButton.icon(
                    onPressed: tracks.isEmpty
                        ? null
                        : () {
                            unawaited(
                              widget.appState.queue.addTracksToQueue(
                                tracks,
                                origin: QueueOrigin.home,
                              ),
                            );
                            AppToastHost.show(
                              context,
                              message: strings.toastAddedTracksToQueue(
                                tracks.length,
                              ),
                            );
                          },
                    icon: const Icon(SonaIcons.queue, size: 14),
                    label: Text(strings.actionAddToQueue),
                  ),
                  OutlinedButton.icon(
                    onPressed: tracks.isEmpty
                        ? null
                        : () => unawaited(
                            createPlaylistFromAnalyticsTracks(
                              context: context,
                              appState: widget.appState,
                              strings: strings,
                              suggestedTitle: detail.label,
                              tracks: tracks,
                              accentColor: widget.accentColor,
                            ),
                          ),
                    icon: const Icon(SonaIcons.playlist, size: 14),
                    label: Text(strings.statsSaveAsPlaylist),
                  ),
                  FilterChip(
                    selected: !_combineRepeats,
                    label: Text(
                      _combineRepeats
                          ? strings.statsGroupRepeated
                          : strings.statsChronologicalView,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onSelected: (_) =>
                        setState(() => _combineRepeats = !_combineRepeats),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 8),
              Flexible(
                child: tracks.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            strings.memoryNoDataForDay,
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      )
                    : _combineRepeats
                    ? ListView.builder(
                        shrinkWrap: true,
                        itemCount: detail.tracks.length,
                        itemBuilder: (_, idx) {
                          final t = detail.tracks[idx];
                          return Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              leading: TrackArtwork(
                                url:
                                    t.thumbnailUrl ??
                                    pickBestThumbnailUrl(
                                      const [],
                                      videoId: t.videoId,
                                    ),
                                size: 40,
                                borderRadius: 6,
                              ),
                              title: Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                strings.localizeArtist(t.artistLabel),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              trailing: Text(
                                strings.trackListeningStats(
                                  t.activeListening,
                                  t.plays,
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              onTap: () => unawaited(
                                widget.appState.queue.startRadio(
                                  tracks[idx],
                                  autoPlay: true,
                                ),
                              ),
                            ),
                          );
                        },
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: detail.sessionsChronological.length,
                        itemBuilder: (_, idx) {
                          final s = detail.sessionsChronological[idx];
                          final local = DateTime.fromMillisecondsSinceEpoch(
                            s.startedAtMs,
                            isUtc: true,
                          ).toLocal();
                          final hhmm =
                              '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
                          return Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              leading: SizedBox(
                                width: 44,
                                child: Text(
                                  hhmm,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              title: Text(
                                s.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                '${strings.localizeArtist(s.artistLabel, fallback: strings.unknownArtist)} · ${strings.formatDurationDetailed(Duration(milliseconds: s.activeMs))}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              onTap: () => unawaited(
                                widget.appState.queue.startRadio(
                                  tracks[idx],
                                  autoPlay: true,
                                ),
                              ),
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
}

final class _MiniHighlightChip extends StatelessWidget {
  const _MiniHighlightChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text.rich(
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              TextSpan(
                children: [
                  TextSpan(
                    text: value.isEmpty ? label : '$label: ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: value.isEmpty
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: value.isEmpty
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                    ),
                  ),
                  if (value.isNotEmpty)
                    TextSpan(
                      text: value,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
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
}

/// Artist-specific deep statistics dialog (`§6`).
Future<void> showArtistStatsDialog({
  required BuildContext context,
  required AppState appState,
  required AppStrings strings,
  required ArtistAnalyticsDetail detail,
  required Color accentColor,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final firstDate = detail.firstPlayedMs != null
          ? strings.formatFullDate(
              DateTime.fromMillisecondsSinceEpoch(
                detail.firstPlayedMs!,
                isUtc: true,
              ).toLocal(),
            )
          : '—';
      final lastDate = detail.lastPlayedMs != null
          ? strings.formatFullDate(
              DateTime.fromMillisecondsSinceEpoch(
                detail.lastPlayedMs!,
                isUtc: true,
              ).toLocal(),
            )
          : '—';
      final maxTimelineMs = detail.timelineBuckets.isEmpty
          ? 1
          : math.max(
              1,
              detail.timelineBuckets
                  .map((b) => b.totalListenedMs)
                  .reduce(math.max),
            );
      final maxHourlyMs = detail.hourlyBuckets.isEmpty
          ? 1
          : math.max(
              1,
              detail.hourlyBuckets
                  .map((b) => b.totalListenedMs)
                  .reduce(math.max),
            );

      final screenSize = MediaQuery.sizeOf(ctx);
      final maxDialogW = math.min(
        680.0,
        math.max(300.0, screenSize.width - 32),
      );
      final maxDialogH = math.min(720.0, screenSize.height * 0.85);
      final narrowHeader = maxDialogW < 520;

      return Dialog(
        backgroundColor: AppColors.panel,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderHover),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxDialogW,
            maxHeight: maxDialogH,
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipOval(
                        child: TrackArtwork(
                          url: detail.thumbnailUrl,
                          size: 56,
                          borderRadius: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              detail.artistName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${strings.formatDurationDetailed(detail.totalListening)} · '
                              '${strings.playsCount(detail.plays)} · '
                              '${strings.kpiUniqueTracks(detail.uniqueTracks)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!narrowHeader) ...[
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            unawaited(
                              appState.library.openArtist(
                                browseId: detail.artistId,
                                artistName: detail.artistName,
                              ),
                            );
                          },
                          icon: const Icon(SonaIcons.artist, size: 14),
                          label: Text(strings.actionGoToArtist),
                        ),
                        const SizedBox(width: 4),
                      ],
                      IconButton(
                        icon: const Icon(SonaIcons.close, size: 18),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  if (narrowHeader) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        unawaited(
                          appState.library.openArtist(
                            browseId: detail.artistId,
                            artistName: detail.artistName,
                          ),
                        );
                      },
                      icon: const Icon(SonaIcons.artist, size: 14),
                      label: Text(strings.actionGoToArtist),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      Text(
                        strings.statsFirstListened(firstDate),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                      Text(
                        '·',
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                      Text(
                        strings.statsLastListened(lastDate),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  if (detail.timelineBuckets.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      strings.statsTimelineOverTime,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _ArtistTimelineChart(
                      buckets: detail.timelineBuckets,
                      granularity: detail.timelineGranularity,
                      maxTimelineMs: maxTimelineMs,
                      strings: strings,
                      accentColor: accentColor,
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    strings.statsMostActiveHours,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 60,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var h = 0; h < detail.hourlyBuckets.length; h++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 1,
                              ),
                              child: Tooltip(
                                message:
                                    '${h.toString().padLeft(2, '0')}:00\n${strings.formatDurationDetailed(detail.hourlyBuckets[h].activeListening)}',
                                child: FractionallySizedBox(
                                  heightFactor: math.max(
                                    0.06,
                                    detail.hourlyBuckets[h].totalListenedMs /
                                        maxHourlyMs,
                                  ),
                                  alignment: Alignment.bottomCenter,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color:
                                          detail
                                                  .hourlyBuckets[h]
                                                  .totalListenedMs ==
                                              maxHourlyMs
                                          ? accentColor
                                          : const Color(0xFF33333C),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (detail.topTracks.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      strings.topTracks,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (var i = 0; i < detail.topTracks.length; i++)
                      ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                        ),
                        leading: SizedBox(
                          width: 24,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textMuted,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        title: Text(
                          detail.topTracks[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        trailing: Text(
                          strings.trackListeningStats(
                            detail.topTracks[i].activeListening,
                            detail.topTracks[i].plays,
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        onTap: () => unawaited(
                          appState.queue.startRadio(
                            Track(
                              videoId: detail.topTracks[i].videoId,
                              title: detail.topTracks[i].title,
                              artists: [
                                ArtistRef(
                                  id: detail.artistId,
                                  name: detail.artistName,
                                ),
                              ],
                            ),
                            autoPlay: true,
                          ),
                        ),
                      ),
                  ],
                  if (detail.topAlbums.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      strings.statsTopAlbumsTitle,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final al in detail.topAlbums.take(6))
                          Container(
                            width: 196,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  al.albumName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  strings.trackListeningStats(
                                    al.activeListening,
                                    al.plays,
                                  ),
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
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Detailed listening session inspector dialog (`§11`).
Future<void> showSessionDetailDialog({
  required BuildContext context,
  required ListeningSessionRecord session,
  required AppStrings strings,
  required Color accentColor,
}) {
  final startLocal = DateTime.fromMillisecondsSinceEpoch(
    session.startedAtMs,
    isUtc: true,
  ).toLocal();
  final endLocal = session.endedAtMs != null
      ? DateTime.fromMillisecondsSinceEpoch(
          session.endedAtMs!,
          isUtc: true,
        ).toLocal()
      : null;
  final pct = (session.completionFraction * 100).round();
  final modeLabel = session.isLocalFile
      ? strings.sessionOriginLocal
      : (session.offline
            ? strings.sessionOriginOffline
            : strings.sessionOriginOnline);

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.borderHover),
      ),
      title: Row(
        children: [
          TrackArtwork(
            url:
                session.thumbnailUrl ??
                pickBestThumbnailUrl(const [], videoId: session.videoId),
            size: 44,
            borderRadius: 6,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  strings.localizeArtist(
                    session.artistLabel,
                    fallback: strings.unknownArtist,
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
        ],
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (session.albumName != null && session.albumName!.isNotEmpty)
              _DetailRow(label: strings.libColAlbum, value: session.albumName!),
            _DetailRow(
              label: strings.sessionDetailStart,
              value: strings.formatDateTimeShort(startLocal),
            ),
            if (endLocal != null)
              _DetailRow(
                label: strings.sessionDetailEnd,
                value: strings.formatDateTimeShort(endLocal),
              ),
            _DetailRow(
              label: strings.sessionDetailActive,
              value: strings.formatDurationDetailed(
                Duration(milliseconds: session.activeMs),
              ),
            ),
            if (session.trackDurationMs > 0)
              _DetailRow(
                label: strings.sessionDetailTrackDuration,
                value: formatClockDuration(
                  Duration(milliseconds: session.trackDurationMs),
                ),
              ),
            _DetailRow(
              label: strings.sessionDetailCompletion,
              value: strings.completionPercent(pct),
            ),
            _DetailRow(
              label: strings.sessionDetailReason,
              value: strings.outcomeLabel(session.outcome.name),
            ),
            _DetailRow(label: strings.sessionDetailMode, value: modeLabel),
            if (session.playlistTitle != null &&
                session.playlistTitle!.isNotEmpty)
              _DetailRow(
                label: strings.sessionDetailPlaylist,
                value: session.playlistTitle!,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(strings.close),
        ),
      ],
    ),
  );
}

final class _ArtistTimelineChart extends StatelessWidget {
  const _ArtistTimelineChart({
    required this.buckets,
    required this.granularity,
    required this.maxTimelineMs,
    required this.strings,
    required this.accentColor,
  });

  final List<DailyListeningBucket> buckets;
  final ActivityGranularity granularity;
  final int maxTimelineMs;
  final AppStrings strings;
  final Color accentColor;

  String _axisLabel(DailyListeningBucket b) {
    final local = b.dayStartUtc.toLocal();
    final shortYear = (local.year % 100).toString().padLeft(2, '0');
    return switch (granularity) {
      ActivityGranularity.hourly => b.dayKey.substring(0, 2),
      ActivityGranularity.daily => '${local.day}/${local.month}',
      ActivityGranularity.weekly => '${local.day}/${local.month}',
      ActivityGranularity.monthly =>
        strings.monthNames[local.month - 1].substring(0, 3),
      ActivityGranularity.quarterly =>
        '${strings.formatQuarterShort(((local.month - 1) ~/ 3) + 1, local.year).split(' ').first}\'$shortYear',
      ActivityGranularity.semiannual =>
        '${strings.formatHalfYearShort(local.month <= 6 ? 1 : 2, local.year).split(' ').first}\'$shortYear',
      ActivityGranularity.yearly => '${local.year}',
    };
  }

  String _tooltipText(DailyListeningBucket b) {
    final startLocal = b.dayStartUtc.toLocal();
    final endInclusive =
        (b.dayEndUtc?.toLocal() ??
                DateTime(startLocal.year, startLocal.month, startLocal.day + 1))
            .subtract(const Duration(milliseconds: 1));
    final header = switch (granularity) {
      ActivityGranularity.hourly =>
        '${b.dayKey} – ${((startLocal.hour + 1) % 24).toString().padLeft(2, '0')}:00',
      ActivityGranularity.quarterly =>
        '${strings.formatQuarterShort(((startLocal.month - 1) ~/ 3) + 1, startLocal.year)} (${strings.formatDateRange(startLocal, endInclusive)})',
      ActivityGranularity.semiannual =>
        '${strings.formatHalfYearShort(startLocal.month <= 6 ? 1 : 2, startLocal.year)} (${strings.formatDateRange(startLocal, endInclusive)})',
      ActivityGranularity.yearly =>
        '${startLocal.year} (${strings.formatDateRange(startLocal, endInclusive)})',
      _ => strings.formatDateRange(startLocal, endInclusive),
    };
    return '$header\n${strings.formatDurationDetailed(b.activeListening)} · ${strings.playsCount(b.sessions)}';
  }

  @override
  Widget build(BuildContext context) {
    final labelStep = buckets.length <= 8
        ? 1
        : (buckets.length / 7).ceil().clamp(1, 8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 92,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final b in buckets)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Tooltip(
                      message: _tooltipText(b),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 26),
                          child: FractionallySizedBox(
                            heightFactor: b.totalListenedMs <= 0
                                ? 0.04
                                : math.max(
                                    0.10,
                                    b.totalListenedMs / maxTimelineMs,
                                  ),
                            widthFactor: 1.0,
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              decoration: BoxDecoration(
                                color: b.totalListenedMs <= 0
                                    ? Colors.white.withValues(alpha: 0.07)
                                    : (b.totalListenedMs == maxTimelineMs
                                          ? accentColor
                                          : accentColor.withValues(
                                              alpha: 0.72,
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
            for (var i = 0; i < buckets.length; i++)
              Expanded(
                child: Center(
                  child: (i % labelStep == 0 || i == buckets.length - 1)
                      ? Text(
                          _axisLabel(buckets[i]),
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textMuted,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Non-destructive Track Statistics Detail Dialog (`§7`, `§11`).
Future<void> showTrackStatsDialog({
  required BuildContext context,
  required AppState appState,
  required AppStrings strings,
  required TrackAnalyticsDetail detail,
  required Color accentColor,
}) {
  final firstDate = detail.firstPlayedMs != null
      ? strings.formatFullDate(
          DateTime.fromMillisecondsSinceEpoch(
            detail.firstPlayedMs!,
            isUtc: true,
          ).toLocal(),
        )
      : '—';
  final lastDate = detail.lastPlayedMs != null
      ? strings.formatFullDate(
          DateTime.fromMillisecondsSinceEpoch(
            detail.lastPlayedMs!,
            isUtc: true,
          ).toLocal(),
        )
      : '—';
  final thumb =
      detail.thumbnailUrl ??
      pickBestThumbnailUrl(const [], videoId: detail.videoId);

  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final maxH = math.min(580.0, MediaQuery.sizeOf(ctx).height * 0.80);
      return Dialog(
        key: const Key('analytics_track_stats_dialog'),
        backgroundColor: AppColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderHover),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 540, maxHeight: maxH),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TrackArtwork(url: thumb, size: 54, borderRadius: 8),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.statsTrackStatsTitle,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: accentColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            detail.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            strings.localizeArtist(
                              detail.artistLabel,
                              fallback: strings.unknownArtist,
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
                    IconButton(
                      icon: const Icon(SonaIcons.close, size: 18),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _MiniHighlightChip(
                      icon: SonaIcons.clock,
                      label: strings.statsMetricTime,
                      value: strings.formatDurationDetailed(
                        detail.totalListening,
                      ),
                      accent: accentColor,
                    ),
                    _MiniHighlightChip(
                      icon: SonaIcons.headphones,
                      label: strings.statsMetricPlays,
                      value: strings.playsCount(detail.plays),
                      accent: accentColor,
                    ),
                    if (detail.longestConsecutiveRun >= 2)
                      _MiniHighlightChip(
                        icon: SonaIcons.repeat,
                        label: strings.statsLongestConsecutiveRun(
                          detail.longestConsecutiveRun,
                        ),
                        value: '',
                        accent: accentColor,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${strings.statsFirstListened(firstDate)} · ${strings.statsLastListened(lastDate)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: AppColors.bg,
                      ),
                      onPressed: () {
                        unawaited(
                          appState.queue.startRadio(
                            detail.toTrack(),
                            autoPlay: true,
                          ),
                        );
                        Navigator.of(ctx).pop();
                      },
                      icon: const Icon(SonaIcons.play, size: 14),
                      label: Text(strings.actionPlayNow),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        unawaited(
                          appState.queue.addTracksToQueue([
                            detail.toTrack(),
                          ], origin: QueueOrigin.home),
                        );
                        AppToastHost.show(
                          ctx,
                          message: strings.toastAddedQueue,
                        );
                      },
                      icon: const Icon(SonaIcons.queue, size: 14),
                      label: Text(strings.actionAddToQueue),
                    ),
                  ],
                ),
                if (detail.recentSessions.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.border),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: detail.recentSessions.length,
                      itemBuilder: (_, idx) {
                        final s = detail.recentSessions[idx];
                        final dt = DateTime.fromMillisecondsSinceEpoch(
                          s.startedAtMs,
                          isUtc: true,
                        ).toLocal();
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  strings.formatDateTimeShort(dt),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textPrimary,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              Text(
                                '${strings.formatDurationDetailed(Duration(milliseconds: s.activeMs))} · ${strings.outcomeLabel(s.outcome.name)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Non-destructive Insight Detail Dialog for discovery & habit shift insights (`§7`).
Future<void> showInsightDetailDialog({
  required BuildContext context,
  required ListeningInsight insight,
  required AnalyticsSummary summary,
  required AppStrings strings,
  required Color accentColor,
}) {
  final comp = summary.comparison;
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final maxH = math.min(520.0, MediaQuery.sizeOf(ctx).height * 0.76);
      return Dialog(
        key: const Key('analytics_insight_detail_dialog'),
        backgroundColor: AppColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderHover),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 480, maxHeight: maxH),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(SonaIcons.sparkle, size: 18, color: accentColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.statsInsightDetailsTitle,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(SonaIcons.close, size: 18),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (insight.kind == ListeningInsightKind.newDiscoveries) ...[
                  Text(
                    strings.insightNewDiscoveries(
                      insight.countValue ?? 0,
                      insight.secondaryCountValue ?? 0,
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (insight.detailItems.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 8),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final item in insight.detailItems)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.card,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Text(
                                  item,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ] else ...[
                  _DetailRow(
                    label: strings.statsMetricTime,
                    value: strings.formatDurationDetailed(
                      summary.activeListening,
                    ),
                  ),
                  _DetailRow(
                    label: strings.kpiTotalPlays,
                    value: strings.formatInt(summary.plays),
                  ),
                  if (comp != null) ...[
                    const Divider(height: 14, color: AppColors.border),
                    _DetailRow(
                      label: AnalyticsComparison(
                        summary,
                        strings,
                      ).previousRange,
                      value: strings.formatDurationDetailed(
                        comp.previousListening,
                      ),
                    ),
                    _DetailRow(
                      label: strings.kpiUniqueArtists(
                        summary.uniqueArtistsCount,
                      ),
                      value: strings.kpiUniqueArtists(
                        comp.previousUniqueArtists,
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(strings.close),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

final class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
