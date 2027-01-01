import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/analytics/analytics_models.dart';
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/local_music/audio_tag_reader.dart';
import 'package:ytmusic_client/core/local_music/local_music_dao.dart';
import 'package:ytmusic_client/core/local_music/local_music_models.dart';
import 'package:ytmusic_client/core/local_music/local_music_scanner.dart';
import 'package:ytmusic_client/core/palette/analytics_color_palette.dart';
import 'package:ytmusic_client/core/palette/palette_models.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/util/text_normalize.dart';

EnrichedPlayEvent _event({
  required String id,
  required String videoId,
  required String title,
  required String artistLabel,
  required DateTime startLocal,
  required int activeMs,
  int? endOffsetMs,
  int trackDurationMs = 200000,
  PlayEventOutcome outcome = PlayEventOutcome.completed,
  AnalyticsSource source = AnalyticsSource.home,
  bool offline = false,
  List<ArtistRef> artists = const [],
  String? albumId,
  String? albumName,
  String? thumbnailUrl,
  List<PlaySegmentRecord> segments = const [],
}) {
  final startMs = startLocal.toUtc().millisecondsSinceEpoch;
  final endMs = startMs + (endOffsetMs ?? activeMs);
  return EnrichedPlayEvent(
    session: ListeningSessionRecord(
      id: id,
      videoId: videoId,
      title: title,
      artistLabel: artistLabel,
      startedAtMs: startMs,
      endedAtMs: outcome == PlayEventOutcome.open ? null : endMs,
      activeMs: activeMs,
      trackDurationMs: trackDurationMs,
      source: source,
      offline: offline,
      outcome: outcome,
      deviceId: 'test-device',
      appVersion: '1.6.0',
      createdAtMs: startMs,
      updatedAtMs: endMs,
    ),
    artists: artists,
    albumId: albumId,
    albumName: albumName,
    thumbnailUrl: thumbnailUrl,
    segments: segments,
  );
}

Uint8List _buildMinimalWavBytes({int durationSeconds = 2}) {
  const sampleRate = 8000;
  const channels = 1;
  const bitsPerSample = 8;
  final dataSize =
      sampleRate * channels * (bitsPerSample ~/ 8) * durationSeconds;
  final byteRate = sampleRate * channels * (bitsPerSample ~/ 8);
  final blockAlign = channels * (bitsPerSample ~/ 8);
  final out = BytesBuilder();
  final header = ByteData(44);
  // RIFF
  out.add(ascii.encode('RIFF'));
  header.setUint32(4, 36 + dataSize, Endian.little);
  out.add(header.buffer.asUint8List(4, 4));
  out.add(ascii.encode('WAVE'));
  out.add(ascii.encode('fmt '));
  header.setUint32(16, 16, Endian.little); // PCM fmt chunk size
  header.setUint16(20, 1, Endian.little); // PCM
  header.setUint16(22, channels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, byteRate, Endian.little);
  header.setUint16(32, blockAlign, Endian.little);
  header.setUint16(34, bitsPerSample, Endian.little);
  out.add(header.buffer.asUint8List(16, 20));
  out.add(ascii.encode('data'));
  header.setUint32(40, dataSize, Endian.little);
  out.add(header.buffer.asUint8List(40, 4));
  out.add(Uint8List(dataSize));
  return out.toBytes();
}

Uint8List _buildId3v23Mp3Bytes({
  required String title,
  required String artist,
  required String album,
}) {
  Uint8List makeFrame(String id, String text) {
    final payload = <int>[0x03, ...utf8.encode(text)]; // UTF-8 encoding
    final b = BytesBuilder();
    b.add(ascii.encode(id));
    final sz = ByteData(4)..setUint32(0, payload.length, Endian.big);
    b.add(sz.buffer.asUint8List());
    b.add([0, 0]); // flags
    b.add(payload);
    return b.toBytes();
  }

  final frames = BytesBuilder()
    ..add(makeFrame('TIT2', title))
    ..add(makeFrame('TPE1', artist))
    ..add(makeFrame('TALB', album));
  final frameBytes = frames.toBytes();
  final size = frameBytes.length;
  final synchsafe = <int>[
    (size >> 21) & 0x7F,
    (size >> 14) & 0x7F,
    (size >> 7) & 0x7F,
    size & 0x7F,
  ];
  final out = BytesBuilder()
    ..add(ascii.encode('ID3'))
    ..add([3, 0, 0]) // v2.3.0
    ..add(synchsafe)
    ..add(frameBytes)
    // Minimal MPEG1 Layer III 128kbps 44.1kHz frame sync header + padding
    ..add([0xFF, 0xFB, 0x90, 0x00])
    ..add(Uint8List(413));
  return out.toBytes();
}

void main() {
  group('AnalyticsEngine accuracy & features (§1-§10, §19)', () {
    test(
      'splits midnight-crossing sessions accurately across days and hours',
      () {
        final start = DateTime(2026, 12, 10, 23, 30);
        // 90 minutes continuous play: 30m in 23:00 (Dec 10), 60m in 00:00 (Dec 11)
        const ninetyMinMs = 90 * 60 * 1000;
        final ev = _event(
          id: 'ev-midnight',
          videoId: 'vid_midnight',
          title: 'Midnight Drift',
          artistLabel: 'Late Artist',
          startLocal: start,
          activeMs: ninetyMinMs,
          endOffsetMs: ninetyMinMs,
        );

        final buckets = AnalyticsEngine.distributeAcrossLocalHours(ev);
        expect(buckets[DateTime(2026, 12, 10, 23)], 30 * 60 * 1000);
        expect(buckets[DateTime(2026, 12, 11, 0)], 60 * 60 * 1000);
        final sum = buckets.values.fold<int>(0, (a, b) => a + b);
        expect(sum, ninetyMinMs);
      },
    );

    test('splits collaboration artists without fake combined artist or double-counting total time (§6)', () {
      final now = DateTime(2026, 12, 15, 18, 0);
      final events = [
        _event(
          id: 'c1',
          videoId: 'vid_collab',
          title: 'Better in the Dark',
          artistLabel: 'Jordana, TV Girl',
          artists: const [
            ArtistRef(id: 'UC_jordana', name: 'Jordana'),
            ArtistRef(id: 'UC_tvgirl', name: 'TV Girl'),
          ],
          startLocal: DateTime(2026, 12, 15, 12, 0),
          activeMs: 180000,
        ),
        _event(
          id: 'c2',
          videoId: 'vid_solo',
          title: 'Louise',
          artistLabel: 'TV Girl',
          artists: const [ArtistRef(id: 'UC_tvgirl', name: 'TV Girl')],
          startLocal: DateTime(2026, 12, 15, 13, 0),
          activeMs: 120000,
        ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: now,
      );

      // Total active listening is strictly 300s (never 480s!)
      expect(summary.totalListenedMs, 300000);
      expect(
        summary.topArtists.any((a) => a.artistName == 'Jordana, TV Girl'),
        isFalse,
      );
      final tvGirl = summary.topArtists.firstWhere(
        (a) => a.artistName == 'TV Girl',
      );
      final jordana = summary.topArtists.firstWhere(
        (a) => a.artistName == 'Jordana',
      );
      expect(tvGirl.totalListenedMs, 300000);
      expect(jordana.totalListenedMs, 180000);
    });

    test('keeps same-named albums by different artists separate (§7)', () {
      final now = DateTime(2026, 12, 15, 18, 0);
      final events = [
        _event(
          id: 'a1',
          videoId: 'vid_al1',
          title: 'Song One',
          artistLabel: 'Artist A',
          albumName: 'Greatest Hits',
          startLocal: DateTime(2026, 12, 15, 11, 0),
          activeMs: 120000,
        ),
        _event(
          id: 'a2',
          videoId: 'vid_al2',
          title: 'Song Two',
          artistLabel: 'Artist B',
          albumName: 'Greatest Hits',
          startLocal: DateTime(2026, 12, 15, 12, 0),
          activeMs: 90000,
        ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: now,
      );

      expect(summary.topAlbums, hasLength(2));
      expect(summary.topAlbums.map((a) => a.artistName).toSet(), {
        'Artist A',
        'Artist B',
      });
    });

    test('computes all 7 timeframes, period comparisons, inclusive custom ranges, and omits All Time comparison (§1.3, §1.4)', () {
      final now = DateTime(2026, 12, 15, 14, 0);
      final events = [
        // Today (Dec 15) 10:00 -> 200s
        _event(
          id: 't1',
          videoId: 'v1',
          title: 'Today Track',
          artistLabel: 'Art A',
          startLocal: DateTime(2026, 12, 15, 10, 0),
          activeMs: 200000,
        ),
        // Yesterday (Dec 14) 10:00 (before 14:00 cutoff) -> 100s
        _event(
          id: 'y1',
          videoId: 'v1',
          title: 'Today Track',
          artistLabel: 'Art A',
          startLocal: DateTime(2026, 12, 14, 10, 0),
          activeMs: 100000,
        ),
        // 10 days ago (Dec 5, inside previous 7d window relative to Dec 9-15) -> 150s
        _event(
          id: 'p7',
          videoId: 'v2',
          title: 'Last Week Track',
          artistLabel: 'Art B',
          startLocal: DateTime(2026, 12, 5, 10, 0),
          activeMs: 150000,
        ),
      ];

      // Today vs Yesterday up to same time: 200s vs 100s => +100%
      final todaySummary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.today,
        nowLocal: now,
      );
      expect(todaySummary.totalListenedMs, 200000);
      expect(todaySummary.activityGranularity, ActivityGranularity.hourly);
      expect(todaySummary.comparison, isNotNull);
      expect(
        todaySummary.comparison!.listeningDeltaPercent,
        closeTo(100.0, 0.5),
      );

      // Last 7 days: Dec 9..15 has 300s vs previous 7 days (Dec 2..8) 150s => +100%
      final weekSummary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: now,
      );
      expect(weekSummary.totalListenedMs, 300000);
      expect(weekSummary.activityBuckets, hasLength(7));
      expect(
        weekSummary.comparison!.listeningDeltaPercent,
        closeTo(100.0, 0.5),
      );

      // Custom inclusive date range: Dec 14..Dec 15 includes BOTH endpoints
      final customSummary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.custom,
        nowLocal: now,
        customFromMs: DateTime(2026, 12, 14).toUtc().millisecondsSinceEpoch,
        customToMs: DateTime(
          2026,
          12,
          15,
          23,
          59,
          59,
        ).toUtc().millisecondsSinceEpoch,
      );
      expect(customSummary.totalListenedMs, 300000);

      // All Time has NO comparison
      final allTimeSummary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.allTime,
        nowLocal: now,
      );
      expect(allTimeSummary.comparison, isNull);
    });

    test('preserves streak with midnight grace period and excludes open sessions from completionRate (§2.3, §2.4)', () {
      final now = DateTime(2026, 12, 15, 8, 0); // No plays yet today!
      final events = [
        // Yesterday Dec 14 + Dec 13 => active streak of 2 days (grace period!)
        _event(
          id: 's1',
          videoId: 'v1',
          title: 'Song 1',
          artistLabel: 'A',
          startLocal: DateTime(2026, 12, 14, 21, 0),
          activeMs: 180000,
        ),
        _event(
          id: 's2',
          videoId: 'v2',
          title: 'Song 2',
          artistLabel: 'A',
          startLocal: DateTime(2026, 12, 13, 21, 0),
          activeMs: 180000,
        ),
        // Open session must NOT reduce completionRate below 100%
        _event(
          id: 's3_open',
          videoId: 'v3',
          title: 'Currently Playing',
          artistLabel: 'A',
          startLocal: DateTime(2026, 12, 14, 22, 0),
          activeMs: 45000,
          outcome: PlayEventOutcome.open,
        ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: now,
      );

      expect(summary.currentStreakDays, 2);
      expect(summary.longestStreakDays, 2);
      expect(summary.completionRate, closeTo(1.0, 1e-6));
    });

    test('builds 168-cell weekly heatmap, time-of-day donut, listener type, memories, forgotten tracks, and local insights (§3, §8, §9)', () {
      final now = DateTime(2026, 12, 15, 22, 0);
      final events = <EnrichedPlayEvent>[];

      // 1. Track fixation & consecutive repeats (5 back-to-back plays of Sorry by Alex G at 21:00)
      for (var i = 0; i < 5; i++) {
        events.add(
          _event(
            id: 'fix_$i',
            videoId: 'vid_sorry',
            title: 'Sorry',
            artistLabel: 'Alex G',
            albumName: 'Trick',
            startLocal: DateTime(2026, 12, 14, 21, i * 4),
            activeMs: 210000,
          ),
        );
      }
      // Secondary track by Alex G (small share so fixation triggers)
      events.add(
        _event(
          id: 'fix_other',
          videoId: 'vid_other_alex',
          title: 'Sarah',
          artistLabel: 'Alex G',
          albumName: 'Trick',
          startLocal: DateTime(2026, 12, 14, 21, 30),
          activeMs: 60000,
        ),
      );

      // 2. Forgotten track: 6 meaningful plays 80+ days ago, 0 in last 30 days
      for (var i = 0; i < 6; i++) {
        events.add(
          _event(
            id: 'forg_$i',
            videoId: 'vid_forgotten',
            title: 'Old Favorite',
            artistLabel: 'Nostalgia Band',
            startLocal: DateTime(2026, 9, 10 + i, 20, 0),
            activeMs: 180000,
          ),
        );
      }

      // 3. On This Day: exactly 1 month ago (Nov 15)
      events.add(
        _event(
          id: 'mem_1m',
          videoId: 'vid_louise',
          title: 'Louise',
          artistLabel: 'TV Girl',
          startLocal: DateTime(2026, 11, 15, 19, 0),
          activeMs: 240000,
        ),
      );

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last30Days,
        nowLocal: now,
      );

      // 7x24 = 168 heatmap cells
      expect(summary.heatmapCells, hasLength(168));
      expect(summary.busiestHour, 21);

      // 4 time-of-day slices summing to ~1.0, evening dominant
      expect(summary.timeOfDaySlices, hasLength(4));
      final ratioSum = summary.timeOfDaySlices.fold<double>(
        0,
        (sum, s) => sum + s.ratio,
      );
      expect(ratioSum, closeTo(1.0, 1e-4));
      expect(summary.listenerType, ListenerType.evening);

      // Memories: On This Day (1 month ago) + Forgotten track detected
      expect(
        summary.memoriesOnThisDay.any(
          (m) => m.offsetKind == MemoryOffsetKind.oneMonth,
        ),
        isTrue,
      );
      expect(
        summary.forgottenTracks.any((f) => f.videoId == 'vid_forgotten'),
        isTrue,
      );

      // Insights generated & deduplicated
      expect(summary.insights, isNotEmpty);
      final kinds = summary.insights.map((i) => i.kind).toList();
      expect(kinds.toSet().length, kinds.length);
      expect(
        kinds,
        containsAll([
          ListeningInsightKind.trackFixation,
          ListeningInsightKind.consecutiveRepeats,
        ]),
      );

      // Artist deep analytics detail
      final detail = AnalyticsEngine.buildArtistDetail(
        artistName: 'Alex G',
        allEvents: events,
      );
      expect(detail.plays, 6);
      expect(detail.topTracks.first.title, 'Sorry');
    });
  });

  group('Your Colors weighted clustering (§10)', () {
    test('produces 5-8 distinct weighted swatches and merges close shades', () {
      TrackPalette makePal(int rgb) => TrackPalette(
        dominantArgb: 0xFF000000 | rgb,
        vibrantArgb: 0xFF000000 | rgb,
        mutedArgb: 0xFF000000 | rgb,
        darkSurfaceArgb: 0xFF101014,
        lightAccentArgb: 0xFF000000 | rgb,
        onDarkSurfaceArgb: 0xFFF4F4F6,
        onDarkContrastRatio: 7.0,
      );

      final samples = [
        WeightedPaletteSample(
          palette: makePal(0xE11D48),
          sourceLabel: 'Crimson Album',
          weightMs: 500000,
        ),
        WeightedPaletteSample(
          palette: makePal(0xE3224C), // very close to Crimson -> should merge
          sourceLabel: 'Crimson Deluxe',
          weightMs: 250000,
        ),
        WeightedPaletteSample(
          palette: makePal(0x2563EB),
          sourceLabel: 'Blue Horizon',
          weightMs: 420000,
        ),
        WeightedPaletteSample(
          palette: makePal(0x10B981),
          sourceLabel: 'Emerald Forest',
          weightMs: 360000,
        ),
        WeightedPaletteSample(
          palette: makePal(0xF59E0B),
          sourceLabel: 'Golden Hour',
          weightMs: 300000,
        ),
        WeightedPaletteSample(
          palette: makePal(0x8B5CF6),
          sourceLabel: 'Violet Sky',
          weightMs: 240000,
        ),
        WeightedPaletteSample(
          palette: makePal(0xEC4899),
          sourceLabel: 'Neon Pink',
          weightMs: 200000,
        ),
      ];

      final swatches = clusterListeningColors(samples);
      expect(swatches.length, inInclusiveRange(5, 8));
      // Heaviest merged cluster (Crimson 750s) should lead and track both albums
      expect(swatches.first.sourceAlbums, contains('Crimson Album'));
      final weightSum = swatches.fold<double>(0, (s, c) => s + c.weightRatio);
      expect(weightSum, closeTo(1.0, 0.02));
    });
  });

  group('Turkish & Latin diacritic search folding (§16)', () {
    test('matches Turkish and accented Latin characters accurately', () {
      expect(foldSearchText('İSTANBUL Şarkıları'), 'istanbul sarkilari');
      expect(matchesFoldedSearch('Güneş Doğarken', 'gunes'), isTrue);
      expect(
        matchesFoldedSearch('Özgürlük Çığlığı', 'ozgurluk cigligi'),
        isTrue,
      );
      expect(matchesFoldedSearch('Café del Mar — Björk', 'cafe bjork'), isTrue);
      expect(matchesFoldedSearch('Türkçe Pop', 'turkce'), isTrue);
      expect(matchesFoldedSearch('Türkçe Pop', 'jazz'), isFalse);
    });
  });

  group('Local Music scanner, tag reader, and non-destructive hide (§13.8)', () {
    test('parses WAV duration & MP3 ID3v2 tags, indexes in SQLite, and hideTrack never deletes files on disk', () async {
      final tmpDir = await Directory.systemTemp.createTemp('sona_local_test_');
      final coverDir = await Directory.systemTemp.createTemp('sona_cover_');
      final db = await AppDatabase.openInMemory();
      addTearDown(() async {
        await db.close();
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
        if (await coverDir.exists()) await coverDir.delete(recursive: true);
      });

      final wavFile = File(
        '${tmpDir.path}${Platform.pathSeparator}Calm Artist - Ocean Breeze.wav',
      );
      await wavFile.writeAsBytes(_buildMinimalWavBytes(durationSeconds: 3));

      final mp3File = File(
        '${tmpDir.path}${Platform.pathSeparator}01_tagged.mp3',
      );
      await mp3File.writeAsBytes(
        _buildId3v23Mp3Bytes(
          title: 'Gece Yarısı',
          artist: 'Şebnem Test',
          album: 'Yıldızlar',
        ),
      );

      final wavMeta = readLocalAudioMetadata(wavFile.path);
      expect(wavMeta.title, 'Ocean Breeze');
      expect(wavMeta.artist, 'Calm Artist');
      expect(wavMeta.durationMs, inInclusiveRange(2900, 3100));

      final mp3Meta = readLocalAudioMetadata(mp3File.path);
      expect(mp3Meta.title, 'Gece Yarısı');
      expect(mp3Meta.artist, 'Şebnem Test');
      expect(mp3Meta.album, 'Yıldızlar');

      final scan = await scanLocalMusicFolders(
        folders: [tmpDir.path],
        existingTracks: const [],
        coverCacheDir: coverDir.path,
        useIsolate: false,
      );
      expect(scan.addedOrUpdated, hasLength(2));
      expect(
        scan.addedOrUpdated.every(
          (t) => t.videoId.startsWith(kLocalTrackVideoIdPrefix),
        ),
        isTrue,
      );

      final dao = LocalMusicDao(db);
      await dao.upsertTracks(scan.addedOrUpdated);
      expect(await dao.listAll(), hasLength(2));

      // Hide MP3 track from Library -> hidden in DB, physical file untouched!
      final mp3Track = scan.addedOrUpdated.firstWhere(
        (t) => t.filePath == mp3File.path,
      );
      await dao.hideTrack(mp3Track.videoId);
      final visibleAfterHide = await dao.listAll();
      expect(visibleAfterHide, hasLength(1));
      expect(await mp3File.exists(), isTrue);
    });
  });

  group('InnerTube Library section parsers (§13.3-§13.5)', () {
    test('parses saved albums with type/year, artists, and library songs with feedback tokens', () {
      final albumsJson = {
        'contents': {
          'singleColumnBrowseResultsRenderer': {
            'tabs': [
              {
                'tabRenderer': {
                  'content': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          'gridRenderer': {
                            'items': [
                              {
                                'musicTwoRowItemRenderer': {
                                  'title': {
                                    'runs': [
                                      {'text': 'French Exit'},
                                    ],
                                  },
                                  'subtitle': {
                                    'runs': [
                                      {'text': 'Album'},
                                      {'text': ' • '},
                                      {
                                        'text': 'TV Girl',
                                        'navigationEndpoint': {
                                          'browseEndpoint': {
                                            'browseId': 'UC_tvgirl',
                                          },
                                        },
                                      },
                                      {'text': ' • '},
                                      {'text': '2014'},
                                    ],
                                  },
                                  'navigationEndpoint': {
                                    'browseEndpoint': {
                                      'browseId': 'MPREb_french_exit',
                                    },
                                  },
                                  'thumbnailRenderer': {
                                    'musicThumbnailRenderer': {
                                      'thumbnail': {
                                        'thumbnails': [
                                          {
                                            'url': 'https://img.example/fe.jpg',
                                            'width': 544,
                                            'height': 544,
                                          },
                                        ],
                                      },
                                    },
                                  },
                                },
                              },
                              {
                                'musicTwoRowItemRenderer': {
                                  'title': {
                                    'runs': [
                                      {'text': 'Blue Hair'},
                                    ],
                                  },
                                  'subtitle': {
                                    'runs': [
                                      {'text': 'Single'},
                                      {'text': ' • '},
                                      {'text': 'TV Girl'},
                                      {'text': ' • '},
                                      {'text': '2018'},
                                    ],
                                  },
                                  'navigationEndpoint': {
                                    'browseEndpoint': {
                                      'browseId': 'MPREb_blue_hair',
                                    },
                                  },
                                },
                              },
                            ],
                          },
                        },
                      ],
                    },
                  },
                },
              },
            ],
          },
        },
      };

      final parsedAlbums = BrowseAdapter.parseLibraryAlbumsResponse(albumsJson);
      expect(parsedAlbums.items, hasLength(2));
      expect(parsedAlbums.items[0].title, 'French Exit');
      expect(parsedAlbums.items[0].artistName, 'TV Girl');
      expect(parsedAlbums.items[0].albumType, LibraryAlbumType.album);
      expect(parsedAlbums.items[0].year, 2014);
      expect(parsedAlbums.items[1].albumType, LibraryAlbumType.single);

      final artistsJson = {
        'items': [
          {
            'musicResponsiveListItemRenderer': {
              'navigationEndpoint': {
                'browseEndpoint': {'browseId': 'UC_alexg'},
              },
              'flexColumns': [
                {
                  'musicResponsiveListItemFlexColumnRenderer': {
                    'text': {
                      'runs': [
                        {'text': 'Alex G'},
                      ],
                    },
                  },
                },
                {
                  'musicResponsiveListItemFlexColumnRenderer': {
                    'text': {
                      'runs': [
                        {'text': '1.2M subscribers'},
                      ],
                    },
                  },
                },
              ],
            },
          },
        ],
      };

      final parsedArtists = BrowseAdapter.parseLibraryArtistsResponse(
        artistsJson,
        defaultFollowed: true,
      );
      expect(parsedArtists.items, hasLength(1));
      expect(parsedArtists.items.first.name, 'Alex G');
      expect(parsedArtists.items.first.isFollowed, isTrue);

      final songsJson = {
        'items': [
          {
            'musicResponsiveListItemRenderer': {
              'playlistItemData': {'videoId': 'dQw4w9WgXcQ'},
              'flexColumns': [
                {
                  'musicResponsiveListItemFlexColumnRenderer': {
                    'text': {
                      'runs': [
                        {
                          'text': 'Louise',
                          'navigationEndpoint': {
                            'watchEndpoint': {'videoId': 'dQw4w9WgXcQ'},
                          },
                        },
                      ],
                    },
                  },
                },
                {
                  'musicResponsiveListItemFlexColumnRenderer': {
                    'text': {
                      'runs': [
                        {
                          'text': 'TV Girl',
                          'navigationEndpoint': {
                            'browseEndpoint': {'browseId': 'UC_tvgirl'},
                          },
                        },
                      ],
                    },
                  },
                },
                {
                  'musicResponsiveListItemFlexColumnRenderer': {
                    'text': {
                      'runs': [
                        {
                          'text': 'French Exit',
                          'navigationEndpoint': {
                            'browseEndpoint': {'browseId': 'MPREb_french_exit'},
                          },
                        },
                      ],
                    },
                  },
                },
              ],
              'fixedColumns': [
                {
                  'musicResponsiveListItemFixedColumnRenderer': {
                    'text': {
                      'runs': [
                        {'text': '3:14'},
                      ],
                    },
                  },
                },
              ],
              'menu': {
                'menuRenderer': {
                  'items': [
                    {
                      'toggleMenuServiceItemRenderer': {
                        'defaultIcon': {'iconType': 'LIBRARY_SAVED'},
                        'defaultServiceEndpoint': {
                          'feedbackEndpoint': {
                            'feedbackToken': 'REMOVE_TOKEN_XYZ',
                          },
                        },
                      },
                    },
                  ],
                },
              },
            },
          },
        ],
      };

      final parsedSongs = BrowseAdapter.parseLibrarySongsResponse(songsJson);
      expect(parsedSongs.items, hasLength(1));
      expect(parsedSongs.items.first.track.title, 'Louise');
      expect(
        parsedSongs.items.first.track.duration,
        const Duration(minutes: 3, seconds: 14),
      );
      expect(parsedSongs.items.first.track.album?.name, 'French Exit');
      expect(parsedSongs.items.first.removeFeedbackToken, 'REMOVE_TOKEN_XYZ');
    });
  });
}
