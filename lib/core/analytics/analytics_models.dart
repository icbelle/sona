/// Pure immutable domain models for listening analytics (`CONTRACTS.md` §4, `SCHEMA.sql`).
///
/// Ownership: `lib/core/analytics/`. Pure Dart; never imports Flutter UI libraries.
library;

import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/palette/analytics_color_palette.dart';

enum AnalyticsLoadStatus { initial, loading, success, empty, error, retrying }

enum AnalyticsErrorScope { account, timeframe }

enum AnalyticsTimeframe {
  today('Today'),
  last7Days('7 Days'),
  last30Days('30 Days'),
  last3Months('3 Months'),
  last12Months('12 Months'),
  allTime('All Time'),
  custom('Custom');

  const AnalyticsTimeframe(this.label);

  final String label;

  String get storageKey => name;

  static AnalyticsTimeframe fromStorageKey(Object? raw) {
    final key = raw?.toString().trim() ?? '';
    for (final value in AnalyticsTimeframe.values) {
      if (value.name == key) return value;
    }
    return AnalyticsTimeframe.allTime;
  }
}

enum ActivityGranularity {
  hourly,
  daily,
  weekly,
  monthly,
  quarterly,
  semiannual,
  yearly,
}

enum ArtistPeriodStatus {
  /// No special period badge (All Time, insufficient baseline, or in both periods).
  none,

  /// First time ever recorded in the user's entire listening history.
  newArtist,

  /// Active in the current period, absent in the previous equivalent period,
  /// and present in older recorded history before the previous period.
  returning,
}

enum TimeOfDayBlock { morning, afternoon, evening, night }

enum ListenerType {
  morning,
  afternoon,
  evening,
  night,
  allDay,
  weekend,
  balanced,
}

enum ListeningInsightKind {
  trackFixation,
  favoriteHour,
  newDiscoveries,
  consecutiveRepeats,
  longestDay,
  topArtistShare,
  rediscoveredTrack,
  habitShiftListening,
  habitShiftNight,
  habitShiftVariety,
  habitShiftOffline,
}

enum SessionOutcomeFilter {
  all,
  completed,
  skipped,
  abandoned,
  replaced,
  interrupted,
  error,
}

enum SessionPlaybackOriginFilter { all, online, offline, local }

enum AnalyticsSource {
  home,
  radio,
  link,
  search,
  resume,
  download,
  unknown;

  static AnalyticsSource fromQueueOrigin(QueueOrigin origin) {
    return switch (origin) {
      QueueOrigin.home => AnalyticsSource.home,
      QueueOrigin.radio => AnalyticsSource.radio,
      QueueOrigin.link => AnalyticsSource.link,
      QueueOrigin.search => AnalyticsSource.search,
      QueueOrigin.resume => AnalyticsSource.resume,
      QueueOrigin.download => AnalyticsSource.download,
      QueueOrigin.unknown => AnalyticsSource.unknown,
    };
  }

  static AnalyticsSource fromDbValue(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'home' => AnalyticsSource.home,
      'radio' => AnalyticsSource.radio,
      'link' => AnalyticsSource.link,
      'search' => AnalyticsSource.search,
      'resume' => AnalyticsSource.resume,
      'download' => AnalyticsSource.download,
      _ => AnalyticsSource.unknown,
    };
  }
}

enum PlayEventOutcome {
  open,
  completed,
  skipped,
  error,
  replaced,
  interrupted;

  static PlayEventOutcome fromDbValue(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'open' => PlayEventOutcome.open,
      'completed' => PlayEventOutcome.completed,
      'skipped' => PlayEventOutcome.skipped,
      'error' => PlayEventOutcome.error,
      'replaced' => PlayEventOutcome.replaced,
      'interrupted' => PlayEventOutcome.interrupted,
      _ => PlayEventOutcome.interrupted,
    };
  }
}

enum SegmentEndReason {
  pause('pause'),
  seek('seek'),
  trackEnd('track_end'),
  trackSwitch('track_switch'),
  appBackgroundStop('app_background_stop'),
  error('error'),
  shutdown('shutdown');

  const SegmentEndReason(this.dbValue);

  final String dbValue;
}

final class ListeningSessionRecord {
  const ListeningSessionRecord({
    this.accountId,
    this.provider,
    required this.id,
    required this.videoId,
    required this.title,
    this.artistLabel,
    this.albumId,
    this.albumName,
    this.playlistId,
    this.playlistTitle,
    this.thumbnailUrl,
    required this.startedAtMs,
    this.endedAtMs,
    required this.activeMs,
    this.trackDurationMs = 0,
    required this.source,
    required this.offline,
    required this.outcome,
    required this.deviceId,
    required this.appVersion,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String? accountId;
  final String? provider;
  final String id;
  final String videoId;
  final String title;
  final String? artistLabel;
  final String? albumId;
  final String? albumName;
  final String? playlistId;
  final String? playlistTitle;
  final String? thumbnailUrl;
  final int startedAtMs;
  final int? endedAtMs;
  final int activeMs;
  final int trackDurationMs;
  final AnalyticsSource source;
  final bool offline;
  final PlayEventOutcome outcome;
  final String deviceId;
  final String appVersion;
  final int createdAtMs;
  final int updatedAtMs;

  int get listenedMs => activeMs;
  bool get completed => outcome == PlayEventOutcome.completed;
  bool get skipped => outcome == PlayEventOutcome.skipped;
  bool get isLocalFile => videoId.startsWith('local_');
  double get completionFraction {
    if (outcome == PlayEventOutcome.completed) return 1.0;
    if (trackDurationMs <= 0) return 0.0;
    return (activeMs / trackDurationMs).clamp(0.0, 1.0);
  }

  ListeningSessionRecord copyWith({
    String? title,
    String? artistLabel,
    String? albumId,
    bool clearAlbumId = false,
    String? albumName,
    bool clearAlbumName = false,
    String? thumbnailUrl,
  }) {
    return ListeningSessionRecord(
      accountId: accountId,
      provider: provider,
      id: id,
      videoId: videoId,
      title: title ?? this.title,
      artistLabel: artistLabel ?? this.artistLabel,
      albumId: clearAlbumId ? null : (albumId ?? this.albumId),
      albumName: clearAlbumName ? null : (albumName ?? this.albumName),
      playlistId: playlistId,
      playlistTitle: playlistTitle,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      startedAtMs: startedAtMs,
      endedAtMs: endedAtMs,
      activeMs: activeMs,
      trackDurationMs: trackDurationMs,
      source: source,
      offline: offline,
      outcome: outcome,
      deviceId: deviceId,
      appVersion: appVersion,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ListeningSessionRecord &&
      other.id == id &&
      other.videoId == videoId &&
      other.title == title &&
      other.artistLabel == artistLabel &&
      other.albumId == albumId &&
      other.albumName == albumName &&
      other.playlistId == playlistId &&
      other.playlistTitle == playlistTitle &&
      other.thumbnailUrl == thumbnailUrl &&
      other.startedAtMs == startedAtMs &&
      other.endedAtMs == endedAtMs &&
      other.activeMs == activeMs &&
      other.trackDurationMs == trackDurationMs &&
      other.source == source &&
      other.offline == offline &&
      other.outcome == outcome &&
      other.deviceId == deviceId &&
      other.appVersion == appVersion &&
      other.createdAtMs == createdAtMs &&
      other.updatedAtMs == updatedAtMs;

  @override
  int get hashCode => Object.hash(
    id,
    videoId,
    title,
    artistLabel,
    albumId,
    albumName,
    playlistId,
    playlistTitle,
    thumbnailUrl,
    startedAtMs,
    endedAtMs,
    activeMs,
    trackDurationMs,
    source,
    offline,
    outcome,
    deviceId,
    appVersion,
    createdAtMs,
    updatedAtMs,
  );
}

final class PlaySegmentRecord {
  const PlaySegmentRecord({
    required this.id,
    required this.eventId,
    required this.wallStartMs,
    required this.wallEndMs,
    required this.positionStartMs,
    required this.positionEndMs,
    required this.activeMs,
    required this.endReason,
  });

  final String id;
  final String eventId;
  final int wallStartMs;
  final int wallEndMs;
  final int positionStartMs;
  final int positionEndMs;
  final int activeMs;
  final SegmentEndReason endReason;

  @override
  bool operator ==(Object other) =>
      other is PlaySegmentRecord &&
      other.id == id &&
      other.eventId == eventId &&
      other.wallStartMs == wallStartMs &&
      other.wallEndMs == wallEndMs &&
      other.positionStartMs == positionStartMs &&
      other.positionEndMs == positionEndMs &&
      other.activeMs == activeMs &&
      other.endReason == endReason;

  @override
  int get hashCode => Object.hash(
    id,
    eventId,
    wallStartMs,
    wallEndMs,
    positionStartMs,
    positionEndMs,
    activeMs,
    endReason,
  );
}

final class TopTrack {
  const TopTrack({
    required this.videoId,
    required this.title,
    required this.artistLabel,
    required this.activeListening,
    required this.plays,
    this.artistId,
    this.albumId,
    this.albumName,
    this.thumbnailUrl,
    this.firstPlayedMs,
    this.lastPlayedMs,
    this.shareRatio = 0.0,
    this.trackDurationMs = 0,
  });

  final String videoId;
  final String title;
  final String artistLabel;
  final Duration activeListening;
  final int plays;
  final String? artistId;
  final String? albumId;
  final String? albumName;
  final String? thumbnailUrl;
  final int? firstPlayedMs;
  final int? lastPlayedMs;
  final double shareRatio;
  final int trackDurationMs;

  int get totalListenedMs => activeListening.inMilliseconds;

  @override
  bool operator ==(Object other) =>
      other is TopTrack &&
      other.videoId == videoId &&
      other.title == title &&
      other.artistLabel == artistLabel &&
      other.activeListening == activeListening &&
      other.plays == plays &&
      other.albumId == albumId &&
      other.albumName == albumName &&
      other.firstPlayedMs == firstPlayedMs &&
      other.lastPlayedMs == lastPlayedMs;

  @override
  int get hashCode => Object.hash(
    videoId,
    title,
    artistLabel,
    activeListening,
    plays,
    albumId,
    albumName,
    firstPlayedMs,
    lastPlayedMs,
  );
}

final class TopArtist {
  const TopArtist({
    required this.artistName,
    required this.activeListening,
    required this.plays,
    required this.uniqueTracks,
    this.artistKey,
    this.artistId,
    this.topTrackVideoId,
    this.topTrackTitle,
    this.shareRatio = 0.0,
    this.rankDelta,
    this.rankDeltaPlays,
    bool isNewInPeriod = false,
    ArtistPeriodStatus? periodStatus,
    this.firstPlayedMs,
    this.lastPlayedMs,
    this.thumbnailUrl,
  }) : periodStatus =
           periodStatus ??
           (isNewInPeriod
               ? ArtistPeriodStatus.newArtist
               : ArtistPeriodStatus.none);

  final String artistName;
  final Duration activeListening;
  final int plays;
  final int uniqueTracks;
  final String? artistKey;
  final String? artistId;
  final String? topTrackVideoId;
  final String? topTrackTitle;
  final double shareRatio;

  /// Positive means moved UP in Time rank vs previous period, negative means down,
  /// `null` means no previous comparison or newly entered / returning.
  final int? rankDelta;

  /// Positive means moved UP in Plays rank vs previous period, negative means down,
  /// `null` means no previous comparison or newly entered / returning.
  final int? rankDeltaPlays;
  final ArtistPeriodStatus periodStatus;
  bool get isNewInPeriod => periodStatus == ArtistPeriodStatus.newArtist;
  bool get isReturningInPeriod => periodStatus == ArtistPeriodStatus.returning;
  final int? firstPlayedMs;
  final int? lastPlayedMs;
  final String? thumbnailUrl;

  int get totalListenedMs => activeListening.inMilliseconds;

  @override
  bool operator ==(Object other) =>
      other is TopArtist &&
      other.artistName == artistName &&
      other.activeListening == activeListening &&
      other.plays == plays &&
      other.uniqueTracks == uniqueTracks &&
      other.artistId == artistId &&
      other.topTrackVideoId == topTrackVideoId;

  @override
  int get hashCode => Object.hash(
    artistName,
    activeListening,
    plays,
    uniqueTracks,
    artistId,
    topTrackVideoId,
  );
}

final class TopAlbum {
  const TopAlbum({
    required this.albumKey,
    this.albumId,
    required this.albumName,
    required this.artistName,
    this.artistId,
    this.thumbnailUrl,
    required this.activeListening,
    required this.plays,
    required this.uniqueTracksPlayed,
    this.knownTrackCount,
    this.sampleVideoIds = const [],
    this.firstPlayedMs,
    this.lastPlayedMs,
  });

  final String albumKey;
  final String? albumId;
  final String albumName;
  final String artistName;
  final String? artistId;
  final String? thumbnailUrl;
  final Duration activeListening;
  final int plays;
  final int uniqueTracksPlayed;
  final int? knownTrackCount;
  final List<String> sampleVideoIds;
  final int? firstPlayedMs;
  final int? lastPlayedMs;

  int get totalListenedMs => activeListening.inMilliseconds;

  double? get discoveryProgress {
    final total = knownTrackCount;
    if (total == null || total <= 0) return null;
    return (uniqueTracksPlayed / total).clamp(0.0, 1.0);
  }
}

final class SourceBreakdown {
  const SourceBreakdown({
    required this.source,
    required this.activeListening,
    required this.plays,
  });

  final AnalyticsSource source;
  final Duration activeListening;
  final int plays;

  @override
  bool operator ==(Object other) =>
      other is SourceBreakdown &&
      other.source == source &&
      other.activeListening == activeListening &&
      other.plays == plays;

  @override
  int get hashCode => Object.hash(source, activeListening, plays);
}

final class DailyListeningBucket {
  const DailyListeningBucket({
    required this.dayKey,
    required this.dayStartUtc,
    required this.activeListening,
    required this.sessions,
    this.dayEndUtc,
    this.uniqueTracks = 0,
    this.uniqueArtists = 0,
    this.topArtistName,
    this.topAlbumName,
  });

  final String dayKey;
  final DateTime dayStartUtc;
  final DateTime? dayEndUtc;
  final Duration activeListening;
  final int sessions;
  final int uniqueTracks;
  final int uniqueArtists;
  final String? topArtistName;
  final String? topAlbumName;

  int get totalListenedMs => activeListening.inMilliseconds;

  @override
  bool operator ==(Object other) =>
      other is DailyListeningBucket &&
      other.dayKey == dayKey &&
      other.dayStartUtc == dayStartUtc &&
      other.activeListening == activeListening &&
      other.sessions == sessions &&
      other.uniqueTracks == uniqueTracks &&
      other.uniqueArtists == uniqueArtists;

  @override
  int get hashCode => Object.hash(
    dayKey,
    dayStartUtc,
    activeListening,
    sessions,
    uniqueTracks,
    uniqueArtists,
  );
}

final class HeatmapCell {
  const HeatmapCell({
    required this.weekday, // 1 = Monday .. 7 = Sunday
    required this.hour, // 0 .. 23
    required this.activeListening,
    required this.plays,
    required this.uniqueTracks,
    this.topArtistName,
    this.intensity = 0.0,
  });

  final int weekday;
  final int hour;
  final Duration activeListening;
  final int plays;
  final int uniqueTracks;
  final String? topArtistName;
  final double intensity;

  int get totalListenedMs => activeListening.inMilliseconds;
}

final class TimeOfDaySlice {
  const TimeOfDaySlice({
    required this.block,
    required this.activeListening,
    required this.ratio,
    required this.plays,
    this.displayPercent = 0,
  });

  final TimeOfDayBlock block;
  final Duration activeListening;
  final double ratio;
  final int plays;

  /// Largest-remainder integer percentage (`0..100`) guaranteed to sum to 100
  /// across non-empty slices (`0` for all slices when total duration is 0).
  final int displayPercent;
}

final class PeriodComparison {
  const PeriodComparison({
    required this.previousFrom,
    required this.previousTo,
    required this.previousListening,
    required this.previousPlays,
    required this.previousUniqueArtists,
    required this.previousUniqueTracks,
    required this.previousDailyAverage,
    this.listeningDeltaPercent,
    this.playsDeltaPercent,
    this.uniqueArtistsDelta,
    this.uniqueArtistsDeltaPercent,
    this.uniqueTracksDelta,
    this.uniqueTracksDeltaPercent,
    this.dailyAverageDeltaPercent,
    this.previousNightRatio = 0.0,
    this.previousOfflineMs = 0,
  });

  final DateTime previousFrom;
  final DateTime previousTo;
  final Duration previousListening;
  final int previousPlays;
  final int previousUniqueArtists;
  final int previousUniqueTracks;
  final Duration previousDailyAverage;
  final double? listeningDeltaPercent;
  final double? playsDeltaPercent;
  final int? uniqueArtistsDelta;
  final double? uniqueArtistsDeltaPercent;
  final int? uniqueTracksDelta;
  final double? uniqueTracksDeltaPercent;
  final double? dailyAverageDeltaPercent;
  final double previousNightRatio;
  final int previousOfflineMs;
}

final class ListeningInsight {
  const ListeningInsight({
    required this.id,
    required this.kind,
    this.primaryLabel,
    this.secondaryLabel,
    this.percentValue,
    this.countValue,
    this.secondaryCountValue,
    this.durationValue,
    this.hourValue,
    this.dateValue,
    this.targetVideoId,
    this.targetArtistKey,
    this.targetArtistName,
    this.targetArtistId,
    this.targetAlbumId,
    this.thumbnailUrl,
    this.detailItems = const [],
  });

  final String id;
  final ListeningInsightKind kind;
  final String? primaryLabel;
  final String? secondaryLabel;
  final int? percentValue;
  final int? countValue;
  final int? secondaryCountValue;
  final Duration? durationValue;
  final int? hourValue;
  final DateTime? dateValue;
  final String? targetVideoId;
  final String? targetArtistKey;
  final String? targetArtistName;
  final String? targetArtistId;
  final String? targetAlbumId;
  final String? thumbnailUrl;
  final List<String> detailItems;
}

enum MemoryOffsetKind { oneWeek, oneMonth, threeMonths, sixMonths, oneYear }

final class MemoryOnThisDay {
  const MemoryOnThisDay({
    required this.offsetKind,
    required this.dateLocal,
    required this.totalListening,
    required this.plays,
    required this.topArtistName,
    required this.topTrack,
    required this.dayTracksChronological,
  });

  final MemoryOffsetKind offsetKind;
  final DateTime dateLocal;
  final Duration totalListening;
  final int plays;
  final String topArtistName;
  final TopTrack topTrack;
  final List<Track> dayTracksChronological;
}

final class ForgottenTrack {
  const ForgottenTrack({
    required this.videoId,
    required this.title,
    required this.artistLabel,
    this.albumName,
    this.thumbnailUrl,
    required this.historicalPlays,
    required this.daysSinceLastPlayed,
    required this.lastPlayedMs,
    required this.totalListening,
    this.trackDurationMs = 0,
  });

  final String videoId;
  final String title;
  final String artistLabel;
  final String? albumName;
  final String? thumbnailUrl;
  final int historicalPlays;
  final int daysSinceLastPlayed;
  final int lastPlayedMs;
  final Duration totalListening;
  final int trackDurationMs;

  Track toTrack() => Track(
    videoId: videoId,
    title: title,
    artists: artistLabel.isNotEmpty && artistLabel != 'Unknown artist'
        ? [ArtistRef(name: artistLabel)]
        : const [],
    album: (albumName != null && albumName!.isNotEmpty)
        ? AlbumRef(name: albumName!)
        : null,
    duration: Duration(milliseconds: trackDurationMs),
    thumbnails: (thumbnailUrl != null && thumbnailUrl!.isNotEmpty)
        ? [Thumbnail(url: thumbnailUrl!, width: 300, height: 300)]
        : const [],
  );
}

final class CalendarDayActivity {
  const CalendarDayActivity({
    required this.dayKey,
    required this.dateLocal,
    required this.activeListening,
    required this.plays,
    required this.intensity,
  });

  final String dayKey;
  final DateTime dateLocal;
  final Duration activeListening;
  final int plays;
  final double intensity;
}

final class PeriodDrillDown {
  const PeriodDrillDown({
    required this.label,
    required this.fromLocal,
    required this.toLocal,
    required this.totalListening,
    required this.plays,
    required this.uniqueTracks,
    required this.uniqueArtists,
    this.topArtistName,
    this.topAlbumName,
    required this.tracks,
    required this.sessionsChronological,
  });

  final String label;
  final DateTime fromLocal;
  final DateTime toLocal;
  final Duration totalListening;
  final int plays;
  final int uniqueTracks;
  final int uniqueArtists;
  final String? topArtistName;
  final String? topAlbumName;
  final List<TopTrack> tracks;
  final List<ListeningSessionRecord> sessionsChronological;
}

enum AnalyticsSortMetric { time, plays }

enum AnalyticsHabitsViewMode { hourly, heatmap }

final class ArtistAnalyticsDetail {
  const ArtistAnalyticsDetail({
    required this.artistName,
    this.artistKey,
    this.artistId,
    this.thumbnailUrl,
    required this.firstPlayedMs,
    required this.lastPlayedMs,
    required this.totalListening,
    required this.plays,
    required this.uniqueTracks,
    required this.topTracks,
    required this.topAlbums,
    required this.timelineBuckets,
    this.timelineGranularity = ActivityGranularity.monthly,
    required this.hourlyBuckets,
  });

  final String artistName;
  final String? artistKey;
  final String? artistId;
  final String? thumbnailUrl;
  final int? firstPlayedMs;
  final int? lastPlayedMs;
  final Duration totalListening;
  final int plays;
  final int uniqueTracks;
  final List<TopTrack> topTracks;
  final List<TopAlbum> topAlbums;
  final List<DailyListeningBucket> timelineBuckets;
  final ActivityGranularity timelineGranularity;
  final List<DailyListeningBucket> hourlyBuckets;
}

final class TrackAnalyticsDetail {
  const TrackAnalyticsDetail({
    required this.videoId,
    required this.title,
    required this.artistLabel,
    this.artistId,
    this.artistKey,
    this.albumName,
    this.thumbnailUrl,
    required this.firstPlayedMs,
    required this.lastPlayedMs,
    required this.totalListening,
    required this.plays,
    required this.completedPlays,
    required this.skippedPlays,
    required this.longestConsecutiveRun,
    required this.trackDurationMs,
    required this.recentSessions,
  });

  final String videoId;
  final String title;
  final String artistLabel;
  final String? artistId;
  final String? artistKey;
  final String? albumName;
  final String? thumbnailUrl;
  final int? firstPlayedMs;
  final int? lastPlayedMs;
  final Duration totalListening;
  final int plays;
  final int completedPlays;
  final int skippedPlays;
  final int longestConsecutiveRun;
  final int trackDurationMs;
  final List<ListeningSessionRecord> recentSessions;

  Track toTrack() => Track(
    videoId: videoId,
    title: title,
    artists: artistLabel.isNotEmpty && artistLabel != 'Unknown artist'
        ? [ArtistRef(id: artistId, name: artistLabel)]
        : const [],
    album: (albumName != null && albumName!.isNotEmpty)
        ? AlbumRef(name: albumName!)
        : null,
    duration: Duration(milliseconds: trackDurationMs),
    thumbnails: (thumbnailUrl != null && thumbnailUrl!.isNotEmpty)
        ? [Thumbnail(url: thumbnailUrl!, width: 300, height: 300)]
        : const [],
  );
}

final class PeriodMonth {
  const PeriodMonth({required this.year, required this.month})
    : assert(month >= 1 && month <= 12);

  final int year;
  final int month;

  @override
  bool operator ==(Object other) =>
      other is PeriodMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);
}

final class PeriodBucket {
  const PeriodBucket({
    required this.key,
    required this.from,
    required this.to,
    required this.activeListening,
    required this.plays,
    required this.skips,
  });

  final String key;
  final DateTime from;
  final DateTime to;
  final Duration activeListening;
  final int plays;
  final int skips;
}

final class AnalyticsSummary {
  const AnalyticsSummary({
    required this.from,
    required this.to,
    this.timeframe = AnalyticsTimeframe.allTime,
    required this.activeListening,
    required this.plays,
    this.completedCount = 0,
    required this.skips,
    this.abandonedCount = 0,
    this.replacedCount = 0,
    this.interruptedCount = 0,
    this.errorCount = 0,
    this.inProgressCount = 0,
    this.completionRate = 0.0,
    this.uniqueTracksCount = 0,
    this.uniqueArtistsCount = 0,
    this.currentStreakDays = 0,
    this.currentStreakStartDate,
    this.longestStreakDays = 0,
    this.periodLongestStreakDays = 0,
    this.isNewStreakRecord = false,
    this.dailyAverageListening = Duration.zero,
    this.dailyAveragePlays = 0.0,
    this.activeDaysCount = 0,
    this.totalSpanDays = 0,
    this.peakDayDate,
    this.peakDayListening = Duration.zero,
    this.offlinePlays = 0,
    this.localPlays = 0,
    this.playsBySource = const {},
    this.topTracks = const [],
    this.topArtists = const [],
    this.topAlbums = const [],
    this.sources = const [],
    this.dailyBuckets = const [],
    this.activityBuckets = const [],
    this.activityGranularity = ActivityGranularity.daily,
    this.hourlyBuckets = const [],
    this.heatmapCells = const [],
    this.busiestWeekday,
    this.busiestHour,
    this.timeOfDaySlices = const [],
    this.listenerType = ListenerType.balanced,
    this.comparison,
    this.insights = const [],
    this.memoriesOnThisDay = const [],
    this.forgottenTracks = const [],
    this.calendarActivity = const {},
    this.colorSwatches = const [],
    this.monthlyColorPalettes = const [],
    this.accountDurations = const {},
    this.recentSessions = const [],
  });

  static AnalyticsSummary empty({
    AnalyticsTimeframe timeframe = AnalyticsTimeframe.allTime,
    DateTime? from,
    DateTime? to,
  }) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return AnalyticsSummary(
      from: from ?? epoch,
      to: to ?? epoch,
      timeframe: timeframe,
      activeListening: Duration.zero,
      plays: 0,
      completedCount: 0,
      skips: 0,
      completionRate: 0.0,
      uniqueTracksCount: 0,
      uniqueArtistsCount: 0,
      currentStreakDays: 0,
      offlinePlays: 0,
    );
  }

  final DateTime from;
  final DateTime to;
  final AnalyticsTimeframe timeframe;
  final Duration activeListening;
  final int plays;
  final int completedCount;
  final int skips;
  final int abandonedCount;
  final int replacedCount;
  final int interruptedCount;
  final int errorCount;
  final int inProgressCount;
  final double completionRate;
  final int uniqueTracksCount;
  final int uniqueArtistsCount;
  final int currentStreakDays;
  final DateTime? currentStreakStartDate;
  final int longestStreakDays;
  final int periodLongestStreakDays;
  final bool isNewStreakRecord;
  final Duration dailyAverageListening;
  final double dailyAveragePlays;
  final int activeDaysCount;
  final int totalSpanDays;
  final DateTime? peakDayDate;
  final Duration peakDayListening;
  final int offlinePlays;
  final int localPlays;
  final Map<AnalyticsSource, int> playsBySource;
  final List<TopTrack> topTracks;
  final List<TopArtist> topArtists;
  final List<TopAlbum> topAlbums;
  final List<SourceBreakdown> sources;
  final List<DailyListeningBucket> dailyBuckets;
  final List<DailyListeningBucket> activityBuckets;
  final ActivityGranularity activityGranularity;
  final List<DailyListeningBucket> hourlyBuckets;
  final List<HeatmapCell> heatmapCells;
  final int? busiestWeekday;
  final int? busiestHour;
  final List<TimeOfDaySlice> timeOfDaySlices;
  final ListenerType listenerType;
  final PeriodComparison? comparison;
  final List<ListeningInsight> insights;
  final List<MemoryOnThisDay> memoriesOnThisDay;
  final List<ForgottenTrack> forgottenTracks;
  final Map<String, CalendarDayActivity> calendarActivity;
  final List<ListeningColorSwatch> colorSwatches;
  final List<MonthlyColorPalette> monthlyColorPalettes;
  final Map<(String, String), Duration> accountDurations;
  final List<ListeningSessionRecord> recentSessions;

  int get totalListenedMs => activeListening.inMilliseconds;
  int get sessionCount => plays;
  int get skippedCount => skips;

  AnalyticsSummary copyWith({
    List<ListeningColorSwatch>? colorSwatches,
    List<MonthlyColorPalette>? monthlyColorPalettes,
  }) {
    return AnalyticsSummary(
      from: from,
      to: to,
      timeframe: timeframe,
      activeListening: activeListening,
      plays: plays,
      completedCount: completedCount,
      skips: skips,
      abandonedCount: abandonedCount,
      replacedCount: replacedCount,
      interruptedCount: interruptedCount,
      errorCount: errorCount,
      inProgressCount: inProgressCount,
      completionRate: completionRate,
      uniqueTracksCount: uniqueTracksCount,
      uniqueArtistsCount: uniqueArtistsCount,
      currentStreakDays: currentStreakDays,
      currentStreakStartDate: currentStreakStartDate,
      longestStreakDays: longestStreakDays,
      periodLongestStreakDays: periodLongestStreakDays,
      isNewStreakRecord: isNewStreakRecord,
      dailyAverageListening: dailyAverageListening,
      dailyAveragePlays: dailyAveragePlays,
      activeDaysCount: activeDaysCount,
      totalSpanDays: totalSpanDays,
      peakDayDate: peakDayDate,
      peakDayListening: peakDayListening,
      offlinePlays: offlinePlays,
      localPlays: localPlays,
      playsBySource: playsBySource,
      topTracks: topTracks,
      topArtists: topArtists,
      topAlbums: topAlbums,
      sources: sources,
      dailyBuckets: dailyBuckets,
      activityBuckets: activityBuckets,
      activityGranularity: activityGranularity,
      hourlyBuckets: hourlyBuckets,
      heatmapCells: heatmapCells,
      busiestWeekday: busiestWeekday,
      busiestHour: busiestHour,
      timeOfDaySlices: timeOfDaySlices,
      listenerType: listenerType,
      comparison: comparison,
      insights: insights,
      memoriesOnThisDay: memoriesOnThisDay,
      forgottenTracks: forgottenTracks,
      calendarActivity: calendarActivity,
      colorSwatches: colorSwatches ?? this.colorSwatches,
      monthlyColorPalettes: monthlyColorPalettes ?? this.monthlyColorPalettes,
      accountDurations: accountDurations,
      recentSessions: recentSessions,
    );
  }
}

/// UI-ready per-account listening time summary (rendered only when 2+ accounts exist).
final class AccountListeningBreakdown {
  const AccountListeningBreakdown({
    required this.accountId,
    required this.displayName,
    required this.listenedDuration,
    required this.shareRatio,
    required this.isActive,
    this.handleOrEmail,
    this.avatarUrl,
  });

  final String accountId;
  final String displayName;
  final String? handleOrEmail;
  final String? avatarUrl;
  final Duration listenedDuration;
  final double shareRatio;
  final bool isActive;

  int get listenedSeconds =>
      listenedDuration.inSeconds < 0 ? 0 : listenedDuration.inSeconds;
}
