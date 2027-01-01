/// Dedicated, virtualized full-list dialogs for Top Tracks, Top Artists,
/// and Top Albums (`§4` QA redesign: prevents main AnalyticsScreen bloat while
/// supporting 10,000+ entries with continuous scrolling, global search ranks,
/// sorting, playlist creation, and state preservation across sub-modals).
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
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_dialogs.dart';
import 'package:ytmusic_client/ui/widgets/motion/sliding_tabs.dart';
import 'package:ytmusic_client/ui/widgets/track_actions.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';

double analyticsRankColumnWidth(int maxRank) {
  if (maxRank >= 10000) return 54;
  if (maxRank >= 1000) return 44;
  if (maxRank >= 100) return 34;
  return 24;
}

String analyticsFormatRank(int rank) =>
    rank < 10 ? rank.toString().padLeft(2, '0') : '$rank';

Track analyticsTopTrackToTrack(TopTrack t) => Track(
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

/// Opens the virtualized, searchable, sortable full Top Tracks modal.
Future<void> showTopTracksFullListDialog({
  required BuildContext context,
  required AppState appState,
  required List<TopTrack> tracks,
  required AppStrings strings,
  required Color accentColor,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _TopTracksFullListDialog(
      appState: appState,
      tracks: tracks,
      strings: strings,
      accentColor: accentColor,
    ),
  );
}

/// Opens the virtualized, searchable, sortable full Top Artists modal.
///
/// Opening an artist detail modal from inside this dialog pushes it on top of
/// the navigator stack so closing artist details returns directly to this list
/// with search text, sort selection, and scroll offset completely intact.
Future<void> showTopArtistsFullListDialog({
  required BuildContext context,
  required AppState appState,
  required List<TopArtist> artists,
  required AppStrings strings,
  required Color accentColor,
  required ValueChanged<TopArtist> onInspectArtistStats,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _TopArtistsFullListDialog(
      appState: appState,
      artists: artists,
      strings: strings,
      accentColor: accentColor,
      onInspectArtistStats: onInspectArtistStats,
    ),
  );
}

/// Opens the virtualized, searchable, sortable responsive cover-grid Top Albums modal.
Future<void> showTopAlbumsFullListDialog({
  required BuildContext context,
  required AppState appState,
  required List<TopAlbum> albums,
  required AppStrings strings,
  required Color accentColor,
  required ValueChanged<TopAlbum> onOpenAlbum,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _TopAlbumsFullListDialog(
      appState: appState,
      albums: albums,
      strings: strings,
      accentColor: accentColor,
      onOpenAlbum: onOpenAlbum,
    ),
  );
}

// ── Top Tracks Full-List Modal ──────────────────────────────────────────────

final class _TopTracksFullListDialog extends StatefulWidget {
  const _TopTracksFullListDialog({
    required this.appState,
    required this.tracks,
    required this.strings,
    required this.accentColor,
  });

  final AppState appState;
  final List<TopTrack> tracks;
  final AppStrings strings;
  final Color accentColor;

  @override
  State<_TopTracksFullListDialog> createState() =>
      _TopTracksFullListDialogState();
}

class _TopTracksFullListDialogState extends State<_TopTracksFullListDialog> {
  late final TextEditingController _searchCtrl;
  late final ScrollController _scrollCtrl;
  late AnalyticsSortMetric _sort;
  String _query = '';
  late List<({int globalRank, TopTrack track})> _sortedAll;
  late List<({int globalRank, TopTrack track})> _filtered;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
    _scrollCtrl = ScrollController();
    _sort = widget.appState.analytics.topTracksSort;
    _rebuildSorted();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _rebuildSorted() {
    final copy = List<TopTrack>.of(widget.tracks);
    if (_sort == AnalyticsSortMetric.plays) {
      copy.sort((a, b) {
        final c = b.plays.compareTo(a.plays);
        if (c != 0) return c;
        final t = b.totalListenedMs.compareTo(a.totalListenedMs);
        if (t != 0) return t;
        final n = a.title.toLowerCase().compareTo(b.title.toLowerCase());
        if (n != 0) return n;
        return a.videoId.compareTo(b.videoId);
      });
    } else {
      copy.sort((a, b) {
        final c = b.totalListenedMs.compareTo(a.totalListenedMs);
        if (c != 0) return c;
        final p = b.plays.compareTo(a.plays);
        if (p != 0) return p;
        final n = a.title.toLowerCase().compareTo(b.title.toLowerCase());
        if (n != 0) return n;
        return a.videoId.compareTo(b.videoId);
      });
    }
    _sortedAll = [
      for (var i = 0; i < copy.length; i++) (globalRank: i + 1, track: copy[i]),
    ];
    _applyFilter();
  }

  void _applyFilter() {
    final q = _query.trim();
    if (q.isEmpty) {
      _filtered = _sortedAll;
      return;
    }
    _filtered = _sortedAll
        .where((e) {
          final t = e.track;
          final hay = '${t.title} ${t.artistLabel} ${t.albumName ?? ''}';
          return matchesFoldedSearch(hay, q);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final screenSize = MediaQuery.sizeOf(context);
    final maxW = math.min(820.0, math.max(320.0, screenSize.width - 32));
    final maxH = math.min(760.0, screenSize.height * 0.86);
    final estContentH = 180.0 + _filtered.length * 60.0;
    final targetH = math.min(maxH, math.max(260.0, estContentH));
    final rankW = analyticsRankColumnWidth(
      _filtered.isEmpty ? 1 : _sortedAll.length,
    );
    final maxVal = _sortedAll.isEmpty
        ? 1
        : math.max(
            1,
            _sort == AnalyticsSortMetric.time
                ? _sortedAll.first.track.totalListenedMs
                : _sortedAll.first.track.plays,
          );

    return Dialog(
      key: const Key('analytics_full_tracks_dialog'),
      backgroundColor: AppColors.panel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.borderHover),
      ),
      child: SizedBox(
        width: maxW,
        height: targetH,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Fixed Header
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          strings.topTracks,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            strings.formatInt(widget.tracks.length),
                            key: const Key('analytics_full_tracks_total_count'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('analytics_full_tracks_close'),
                    icon: const Icon(SonaIcons.close, size: 18),
                    tooltip: strings.close,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Fixed Search + Sort + Create Playlist controls
              LayoutBuilder(
                builder: (context, constraints) {
                  final searchW = constraints.maxWidth >= 560
                      ? 280.0
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: searchW,
                        height: 34,
                        child: _ModalSearchField(
                          key: const Key('analytics_full_tracks_search'),
                          controller: _searchCtrl,
                          hintText: strings.statsSearchTracksHint,
                          onChanged: (v) {
                            setState(() {
                              _query = v;
                              _applyFilter();
                            });
                          },
                          onClear: () {
                            _searchCtrl.clear();
                            setState(() {
                              _query = '';
                              _applyFilter();
                            });
                          },
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (_filtered.isNotEmpty)
                            PopupMenuButton<int>(
                              tooltip: strings.statsCreateTopPlaylist,
                              color: AppColors.panel,
                              onSelected: (limit) {
                                final slice = limit <= 0
                                    ? _filtered
                                    : _filtered
                                          .take(limit)
                                          .toList(growable: false);
                                unawaited(
                                  createPlaylistFromAnalyticsTracks(
                                    context: context,
                                    appState: widget.appState,
                                    strings: strings,
                                    suggestedTitle:
                                        '${strings.topTracks} (${limit <= 0 ? strings.statsAllTracks : strings.statsTopN(limit)})',
                                    tracks: slice
                                        .map(
                                          (e) =>
                                              analyticsTopTrackToTrack(e.track),
                                        )
                                        .toList(growable: false),
                                    accentColor: widget.accentColor,
                                  ),
                                );
                              },
                              itemBuilder: (_) => [
                                for (final n in const [10, 25, 50, 100])
                                  if (_filtered.length >= math.min(n, 1) &&
                                      (n == 10 || _filtered.length > n ~/ 2))
                                    PopupMenuItem<int>(
                                      value: n,
                                      child: Text(strings.statsTopN(n)),
                                    ),
                                PopupMenuItem<int>(
                                  value: 0,
                                  child: Text(
                                    '${strings.statsAllTracks} (${strings.formatInt(_filtered.length)})',
                                  ),
                                ),
                              ],
                              child: Container(
                                height: 30,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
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
                            key: const Key('analytics_full_tracks_sort'),
                            selected: _sort,
                            compact: true,
                            equalSlots: false,
                            onSelected: (next) {
                              if (next == _sort) return;
                              widget.appState.analytics.setTopTracksSort(next);
                              setState(() {
                                _sort = next;
                                _rebuildSorted();
                              });
                              if (_scrollCtrl.hasClients) {
                                _scrollCtrl.jumpTo(0);
                              }
                            },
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
                  );
                },
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 6),
              // Virtualized scrollable list
              Expanded(
                child: _filtered.isEmpty
                    ? Center(
                        child: Text(
                          widget.tracks.isEmpty
                              ? strings.noTracksPlayed
                              : strings.statsNoSearchMatches,
                          style: const TextStyle(color: AppColors.textMuted),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, listConstraints) {
                          final narrow = listConstraints.maxWidth < 460;
                          final statsMaxW = narrow ? 108.0 : 168.0;
                          return Scrollbar(
                            controller: _scrollCtrl,
                            thumbVisibility: true,
                            child: ListView.builder(
                              key: const Key('analytics_full_tracks_list'),
                              controller: _scrollCtrl,
                              itemCount: _filtered.length,
                              itemExtent: 58,
                              itemBuilder: (ctx, idx) {
                                final entry = _filtered[idx];
                                final t = entry.track;
                                final asTrack = analyticsTopTrackToTrack(t);
                                final ratio =
                                    (_sort == AnalyticsSortMetric.time
                                        ? t.totalListenedMs
                                        : t.plays) /
                                    maxVal;
                                return _FullTrackListTile(
                                  key: ValueKey(
                                    'full_track_${entry.globalRank}_${t.videoId}',
                                  ),
                                  rank: entry.globalRank,
                                  rankWidth: rankW,
                                  statsMaxWidth: statsMaxW,
                                  appState: widget.appState,
                                  topTrack: t,
                                  asTrack: asTrack,
                                  strings: strings,
                                  accentColor: widget.accentColor,
                                  playsFirst:
                                      _sort == AnalyticsSortMetric.plays,
                                  ratio: ratio,
                                );
                              },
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

final class _FullTrackListTile extends StatefulWidget {
  const _FullTrackListTile({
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
  State<_FullTrackListTile> createState() => _FullTrackListTileState();
}

class _FullTrackListTileState extends State<_FullTrackListTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.topTrack;
    final strings = widget.strings;
    final thumbUrl =
        t.thumbnailUrl ?? pickBestThumbnailUrl(const [], videoId: t.videoId);
    final artistText = strings.localizeArtist(
      t.artistLabel,
      fallback: strings.unknownArtist,
    );
    final subtitle = (t.albumName != null && t.albumName!.isNotEmpty)
        ? '$artistText · ${t.albumName!}'
        : artistText;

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
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
                  analyticsFormatRank(widget.rank),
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
              TrackArtwork(url: thumbUrl, size: 38, borderRadius: 6),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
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
                      message: subtitle,
                      waitDuration: const Duration(milliseconds: 450),
                      child: Text(
                        subtitle,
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
                  mainAxisAlignment: MainAxisAlignment.center,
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

// ── Top Artists Full-List Modal ─────────────────────────────────────────────

final class _TopArtistsFullListDialog extends StatefulWidget {
  const _TopArtistsFullListDialog({
    required this.appState,
    required this.artists,
    required this.strings,
    required this.accentColor,
    required this.onInspectArtistStats,
  });

  final AppState appState;
  final List<TopArtist> artists;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<TopArtist> onInspectArtistStats;

  @override
  State<_TopArtistsFullListDialog> createState() =>
      _TopArtistsFullListDialogState();
}

class _TopArtistsFullListDialogState extends State<_TopArtistsFullListDialog> {
  late final TextEditingController _searchCtrl;
  late final ScrollController _scrollCtrl;
  late AnalyticsSortMetric _sort;
  String _query = '';
  late List<({int globalRank, TopArtist artist})> _sortedAll;
  late List<({int globalRank, TopArtist artist})> _filtered;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
    _scrollCtrl = ScrollController();
    _sort = widget.appState.analytics.topArtistsSort;
    _rebuildSorted();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _rebuildSorted() {
    final copy = List<TopArtist>.of(widget.artists);
    if (_sort == AnalyticsSortMetric.plays) {
      copy.sort((a, b) {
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
      copy.sort((a, b) {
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
    _sortedAll = [
      for (var i = 0; i < copy.length; i++)
        (globalRank: i + 1, artist: copy[i]),
    ];
    _applyFilter();
  }

  void _applyFilter() {
    final q = _query.trim();
    if (q.isEmpty) {
      _filtered = _sortedAll;
      return;
    }
    _filtered = _sortedAll
        .where((e) => matchesFoldedSearch(e.artist.artistName, q))
        .toList(growable: false);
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
    final strings = widget.strings;
    final screenSize = MediaQuery.sizeOf(context);
    final maxW = math.min(780.0, math.max(320.0, screenSize.width - 32));
    final maxH = math.min(760.0, screenSize.height * 0.86);
    final estContentH = 180.0 + _filtered.length * 58.0;
    final targetH = math.min(maxH, math.max(260.0, estContentH));
    final rankW = analyticsRankColumnWidth(
      _filtered.isEmpty ? 1 : _sortedAll.length,
    );
    final maxVal = _sortedAll.isEmpty
        ? 1
        : math.max(
            1,
            _sort == AnalyticsSortMetric.time
                ? _sortedAll.first.artist.totalListenedMs
                : _sortedAll.first.artist.plays,
          );

    return Dialog(
      key: const Key('analytics_full_artists_dialog'),
      backgroundColor: AppColors.panel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.borderHover),
      ),
      child: SizedBox(
        width: maxW,
        height: targetH,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          strings.topArtists,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            strings.formatInt(widget.artists.length),
                            key: const Key(
                              'analytics_full_artists_total_count',
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('analytics_full_artists_close'),
                    icon: const Icon(SonaIcons.close, size: 18),
                    tooltip: strings.close,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final searchW = constraints.maxWidth >= 500
                      ? 280.0
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: searchW,
                        height: 34,
                        child: _ModalSearchField(
                          key: const Key('analytics_full_artists_search'),
                          controller: _searchCtrl,
                          hintText: strings.statsSearchArtistsHint,
                          onChanged: (v) {
                            setState(() {
                              _query = v;
                              _applyFilter();
                            });
                          },
                          onClear: () {
                            _searchCtrl.clear();
                            setState(() {
                              _query = '';
                              _applyFilter();
                            });
                          },
                        ),
                      ),
                      SlidingTabs<AnalyticsSortMetric>(
                        key: const Key('analytics_full_artists_sort'),
                        selected: _sort,
                        compact: true,
                        equalSlots: false,
                        onSelected: (next) {
                          if (next == _sort) return;
                          widget.appState.analytics.setTopArtistsSort(next);
                          setState(() {
                            _sort = next;
                            _rebuildSorted();
                          });
                          if (_scrollCtrl.hasClients) {
                            _scrollCtrl.jumpTo(0);
                          }
                        },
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
                  );
                },
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 6),
              Expanded(
                child: _filtered.isEmpty
                    ? Center(
                        child: Text(
                          widget.artists.isEmpty
                              ? strings.noArtistsRecorded
                              : strings.statsNoSearchMatches,
                          style: const TextStyle(color: AppColors.textMuted),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, listConstraints) {
                          final narrow = listConstraints.maxWidth < 460;
                          final statsMaxW = narrow ? 108.0 : 168.0;
                          return Scrollbar(
                            controller: _scrollCtrl,
                            thumbVisibility: true,
                            child: ListView.builder(
                              key: const Key('analytics_full_artists_list'),
                              controller: _scrollCtrl,
                              itemCount: _filtered.length,
                              itemExtent: 58,
                              itemBuilder: (ctx, idx) {
                                final entry = _filtered[idx];
                                final artist = entry.artist;
                                final ratio =
                                    (_sort == AnalyticsSortMetric.time
                                        ? artist.totalListenedMs
                                        : artist.plays) /
                                    maxVal;
                                final cached = widget.appState.analytics
                                    .artistProfileFor(artist.artistName);
                                final browseId =
                                    artist.artistId ?? cached?.browseId;
                                final localizedName = strings.localizeArtist(
                                  artist.artistName,
                                  fallback: strings.unknownArtist,
                                );
                                return InkWell(
                                  key: ValueKey(
                                    'full_artist_${entry.globalRank}_${artist.artistKey ?? artist.artistName}',
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => unawaited(
                                    widget.appState.library.openArtist(
                                      browseId: browseId,
                                      artistName: artist.artistName,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: rankW,
                                          child: Text(
                                            analyticsFormatRank(
                                              entry.globalRank,
                                            ),
                                            maxLines: 1,
                                            softWrap: false,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textMuted,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                        ClipOval(
                                          child: TrackArtwork(
                                            url: _avatarFor(artist),
                                            size: 38,
                                            borderRadius: 19,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Tooltip(
                                                      message: localizedName,
                                                      waitDuration:
                                                          const Duration(
                                                            milliseconds: 450,
                                                          ),
                                                      child: Text(
                                                        localizedName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 13.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: AppColors
                                                              .textPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  _ArtistBadgeChip(
                                                    artist: artist,
                                                    strings: strings,
                                                    byPlays:
                                                        _sort ==
                                                        AnalyticsSortMetric
                                                            .plays,
                                                  ),
                                                ],
                                              ),
                                              Text(
                                                strings.kpiUniqueTracks(
                                                  artist.uniqueTracks,
                                                ),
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
                                          constraints: BoxConstraints(
                                            maxWidth: statsMaxW,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                strings.trackListeningStats(
                                                  artist.activeListening,
                                                  artist.plays,
                                                  playsFirst:
                                                      _sort ==
                                                      AnalyticsSortMetric.plays,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                softWrap: false,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textPrimary,
                                                  fontFeatures: [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 5),
                                              SizedBox(
                                                width: 64,
                                                height: 4,
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(2),
                                                  child: Stack(
                                                    children: [
                                                      Container(
                                                        color: Colors.white
                                                            .withValues(
                                                              alpha: 0.08,
                                                            ),
                                                      ),
                                                      FractionallySizedBox(
                                                        widthFactor: ratio
                                                            .clamp(0.06, 1.0),
                                                        child: Container(
                                                          color: widget
                                                              .accentColor,
                                                        ),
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
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          constraints: const BoxConstraints(
                                            minWidth: 28,
                                            minHeight: 28,
                                          ),
                                          icon: const Icon(
                                            SonaIcons.chartLine,
                                            size: 14,
                                            color: AppColors.textMuted,
                                          ),
                                          tooltip:
                                              strings.statsArtistStatsAction,
                                          onPressed: () => widget
                                              .onInspectArtistStats(artist),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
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

final class _ArtistBadgeChip extends StatelessWidget {
  const _ArtistBadgeChip({
    required this.artist,
    required this.strings,
    required this.byPlays,
  });

  final TopArtist artist;
  final AppStrings strings;
  final bool byPlays;

  @override
  Widget build(BuildContext context) {
    if (artist.isNewInPeriod) {
      return Container(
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

// ── Top Albums Full-List Responsive Cover Grid Modal ────────────────────────

final class _TopAlbumsFullListDialog extends StatefulWidget {
  const _TopAlbumsFullListDialog({
    required this.appState,
    required this.albums,
    required this.strings,
    required this.accentColor,
    required this.onOpenAlbum,
  });

  final AppState appState;
  final List<TopAlbum> albums;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<TopAlbum> onOpenAlbum;

  @override
  State<_TopAlbumsFullListDialog> createState() =>
      _TopAlbumsFullListDialogState();
}

class _TopAlbumsFullListDialogState extends State<_TopAlbumsFullListDialog> {
  late final TextEditingController _searchCtrl;
  late final ScrollController _scrollCtrl;
  late AnalyticsSortMetric _sort;
  String _query = '';
  late List<({int globalRank, TopAlbum album})> _sortedAll;
  late List<({int globalRank, TopAlbum album})> _filtered;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
    _scrollCtrl = ScrollController();
    _sort = widget.appState.analytics.topAlbumsSort;
    _rebuildSorted();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _rebuildSorted() {
    final copy = List<TopAlbum>.of(widget.albums);
    if (_sort == AnalyticsSortMetric.plays) {
      copy.sort((a, b) {
        final c = b.plays.compareTo(a.plays);
        if (c != 0) return c;
        final t = b.totalListenedMs.compareTo(a.totalListenedMs);
        if (t != 0) return t;
        return a.albumName.toLowerCase().compareTo(b.albumName.toLowerCase());
      });
    } else {
      copy.sort((a, b) {
        final c = b.totalListenedMs.compareTo(a.totalListenedMs);
        if (c != 0) return c;
        final p = b.plays.compareTo(a.plays);
        if (p != 0) return p;
        return a.albumName.toLowerCase().compareTo(b.albumName.toLowerCase());
      });
    }
    _sortedAll = [
      for (var i = 0; i < copy.length; i++) (globalRank: i + 1, album: copy[i]),
    ];
    _applyFilter();
  }

  void _applyFilter() {
    final q = _query.trim();
    if (q.isEmpty) {
      _filtered = _sortedAll;
      return;
    }
    _filtered = _sortedAll
        .where(
          (e) => matchesFoldedSearch(
            '${e.album.albumName} ${e.album.artistName}',
            q,
          ),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final screenSize = MediaQuery.sizeOf(context);
    final maxW = math.min(920.0, math.max(320.0, screenSize.width - 32));
    final maxH = math.min(780.0, screenSize.height * 0.86);
    final cols = maxW >= 780 ? 4 : (maxW >= 540 ? 3 : (maxW >= 360 ? 2 : 1));
    final rows = _filtered.isEmpty ? 1 : ((_filtered.length - 1) ~/ cols) + 1;
    final estContentH = 190.0 + rows * 250.0;
    final targetH = math.min(maxH, math.max(300.0, estContentH));

    return Dialog(
      key: const Key('analytics_full_albums_dialog'),
      backgroundColor: AppColors.panel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.borderHover),
      ),
      child: SizedBox(
        width: maxW,
        height: targetH,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          strings.statsTopAlbumsTitle,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            strings.formatInt(widget.albums.length),
                            key: const Key('analytics_full_albums_total_count'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('analytics_full_albums_close'),
                    icon: const Icon(SonaIcons.close, size: 18),
                    tooltip: strings.close,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final searchW = constraints.maxWidth >= 500
                      ? 280.0
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: searchW,
                        height: 34,
                        child: _ModalSearchField(
                          key: const Key('analytics_full_albums_search'),
                          controller: _searchCtrl,
                          hintText: strings.statsSearchAlbumsHint,
                          onChanged: (v) {
                            setState(() {
                              _query = v;
                              _applyFilter();
                            });
                          },
                          onClear: () {
                            _searchCtrl.clear();
                            setState(() {
                              _query = '';
                              _applyFilter();
                            });
                          },
                        ),
                      ),
                      SlidingTabs<AnalyticsSortMetric>(
                        key: const Key('analytics_full_albums_sort'),
                        selected: _sort,
                        compact: true,
                        equalSlots: false,
                        onSelected: (next) {
                          if (next == _sort) return;
                          widget.appState.analytics.setTopAlbumsSort(next);
                          setState(() {
                            _sort = next;
                            _rebuildSorted();
                          });
                          if (_scrollCtrl.hasClients) {
                            _scrollCtrl.jumpTo(0);
                          }
                        },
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
                  );
                },
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 10),
              Expanded(
                child: _filtered.isEmpty
                    ? Center(
                        child: Text(
                          strings.statsNoSearchMatches,
                          style: const TextStyle(color: AppColors.textMuted),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, gridConstraints) {
                          final gCols = gridConstraints.maxWidth >= 740
                              ? 4
                              : (gridConstraints.maxWidth >= 500
                                    ? 3
                                    : (gridConstraints.maxWidth >= 320
                                          ? 2
                                          : 1));
                          return Scrollbar(
                            controller: _scrollCtrl,
                            thumbVisibility: true,
                            child: GridView.builder(
                              key: const Key('analytics_full_albums_grid'),
                              controller: _scrollCtrl,
                              itemCount: _filtered.length,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: gCols,
                                    mainAxisSpacing: 12,
                                    crossAxisSpacing: 12,
                                    childAspectRatio: 0.72,
                                  ),
                              itemBuilder: (ctx, idx) {
                                final entry = _filtered[idx];
                                final al = entry.album;
                                final thumbUrl =
                                    al.thumbnailUrl ??
                                    (al.sampleVideoIds.isNotEmpty
                                        ? pickBestThumbnailUrl(
                                            const [],
                                            videoId: al.sampleVideoIds.first,
                                          )
                                        : null);
                                return InkWell(
                                  key: ValueKey(
                                    'full_album_${entry.globalRank}_${al.albumKey}',
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => widget.onOpenAlbum(al),
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.card,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Stack(
                                            children: [
                                              Positioned.fill(
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  child: TrackArtwork(
                                                    url: thumbUrl,
                                                    size: 160,
                                                    borderRadius: 8,
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                top: 6,
                                                left: 6,
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black
                                                        .withValues(
                                                          alpha: 0.72,
                                                        ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    '#${entry.globalRank}',
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: Colors.white,
                                                      fontFeatures: [
                                                        FontFeature.tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Tooltip(
                                          message: al.albumName,
                                          waitDuration: const Duration(
                                            milliseconds: 450,
                                          ),
                                          child: Text(
                                            al.albumName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        Tooltip(
                                          message: strings.localizeArtist(
                                            al.artistName,
                                          ),
                                          waitDuration: const Duration(
                                            milliseconds: 450,
                                          ),
                                          child: Text(
                                            strings.localizeArtist(
                                              al.artistName,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          strings.trackListeningStats(
                                            al.activeListening,
                                            al.plays,
                                            playsFirst:
                                                _sort ==
                                                AnalyticsSortMetric.plays,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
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

final class _ModalSearchField extends StatelessWidget {
  const _ModalSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        prefixIcon: const Icon(
          SonaIcons.search,
          size: 14,
          color: AppColors.textMuted,
        ),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(SonaIcons.close, size: 14),
                onPressed: onClear,
              )
            : null,
        hintText: hintText,
        hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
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
      onChanged: onChanged,
    );
  }
}
