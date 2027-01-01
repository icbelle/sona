import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/analytics/analytics_models.dart';
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/storage/analytics_dao.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/listening_session_dao.dart';
import 'package:ytmusic_client/core/storage/track_dao.dart';

EnrichedPlayEvent _ev({
  required String id,
  required String videoId,
  required String title,
  required String artistLabel,
  List<ArtistRef> artists = const [],
  String? albumId,
  String? albumName,
  String? trackTableTitle,
  String? trackTableAlbumId,
  String? trackTableAlbumName,
  int? trackTableUpdatedAtMs,
  String? contextAlbumId,
  String? contextAlbumName,
  String? playlistId,
  String? playlistTitle,
  AnalyticsSource source = AnalyticsSource.home,
  required DateTime startLocal,
  required int activeMs,
  PlayEventOutcome outcome = PlayEventOutcome.completed,
  String accountId = 'acc_1',
}) {
  final startMs = startLocal.toUtc().millisecondsSinceEpoch;
  final endMs = startMs + activeMs;
  return EnrichedPlayEvent(
    session: ListeningSessionRecord(
      id: id,
      deviceId: 'dev_test',
      accountId: accountId,
      videoId: videoId,
      title: title,
      artistLabel: artistLabel,
      albumId: albumId,
      albumName: albumName,
      playlistId: playlistId,
      playlistTitle: playlistTitle,
      startedAtMs: startMs,
      endedAtMs: endMs,
      activeMs: activeMs,
      trackDurationMs: 163000,
      outcome: outcome,
      offline: false,
      source: source,
      appVersion: '1.5.1',
      createdAtMs: startMs,
      updatedAtMs: endMs,
    ),
    artists: artists,
    albumId: albumId,
    albumName: albumName,
    trackTableTitle: trackTableTitle,
    trackTableAlbumId: trackTableAlbumId,
    trackTableAlbumName: trackTableAlbumName,
    trackTableUpdatedAtMs: trackTableUpdatedAtMs,
    contextAlbumId: contextAlbumId,
    contextAlbumName: contextAlbumName,
  );
}

void main() {
  group(
    'Audit #4 §1 — Unified Track Metadata Consistency (TrackMetadataResolver)',
    () {
      test('79 valid "Sorry" plays + 1 corrupted 2s "Alex G" play (even with corrupted tracks.title) resolves to "Sorry" everywhere preserving 80 plays and exact duration', () {
        final base = DateTime(2026, 12, 31, 10, 0);
        final events = <EnrichedPlayEvent>[
          for (var i = 0; i < 79; i++)
            _ev(
              id: 'sorry_$i',
              videoId: 'HcR5Rvhgygg',
              title: 'Sorry',
              artistLabel: 'Alex G',
              artists: const [ArtistRef(id: null, name: 'Alex G')],
              trackTableTitle: 'Alex G', // corrupted tracks.title!
              trackTableAlbumId: 'MPREb_XDA0m2zzkfr',
              trackTableAlbumName: 'DSU',
              trackTableUpdatedAtMs: DateTime(
                2027,
                1,
                1,
                12,
                0,
              ).toUtc().millisecondsSinceEpoch,
              startLocal: base.add(Duration(minutes: i * 3)),
              activeMs: 160000,
              outcome: PlayEventOutcome.completed,
            ),
          // 1 corrupted 2-second interrupted play on Jan 1 with artist name as title
          // and track title leaked into playlist_title (exact real-world DB pattern).
          _ev(
            id: 'sorry_corrupted_jan1',
            videoId: 'HcR5Rvhgygg',
            title: 'Alex G',
            artistLabel: 'Alex G',
            artists: const [ArtistRef(id: null, name: 'Alex G')],
            playlistTitle: 'Sorry',
            trackTableTitle: 'Alex G',
            trackTableAlbumId: 'MPREb_XDA0m2zzkfr',
            trackTableAlbumName: 'DSU',
            trackTableUpdatedAtMs: DateTime(
              2027,
              1,
              1,
              12,
              0,
            ).toUtc().millisecondsSinceEpoch,
            startLocal: DateTime(2027, 1, 1, 12, 0),
            activeMs: 2052,
            outcome: PlayEventOutcome.interrupted,
          ),
        ];

        final expectedTotalMs = 79 * 160000 + 2052;
        final nowLocal = DateTime(2027, 1, 1, 16, 0);

        // 1. All-Time summary
        final allTime = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.allTime,
          nowLocal: nowLocal,
        );
        expect(allTime.topTracks, hasLength(1));
        expect(allTime.topTracks.first.title, 'Sorry');
        expect(allTime.topTracks.first.plays, 80);
        expect(allTime.topTracks.first.totalListenedMs, expectedTotalMs);
        expect(allTime.topArtists.first.topTrackTitle, 'Sorry');
        expect(allTime.topAlbums.first.albumName, 'DSU');
        expect(allTime.recentSessions.every((s) => s.title == 'Sorry'), isTrue);

        // 2. Last 7 Days summary
        final last7 = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.last7Days,
          nowLocal: nowLocal,
        );
        expect(last7.topTracks.first.title, 'Sorry');
        expect(last7.topTracks.first.plays, 80);

        // 3. Jan 1 daily drill-down (contains ONLY the 1 corrupted 2s session!)
        final jan1Drill = AnalyticsEngine.buildPeriodDrillDown(
          label: '1 Ocak 2027',
          fromLocal: DateTime(2027, 1, 1, 0, 0),
          toLocal: DateTime(2027, 1, 2, 0, 0),
          matchingEvents: events,
        );
        expect(jan1Drill.plays, 1);
        expect(jan1Drill.totalListening.inMilliseconds, 2052);
        expect(jan1Drill.tracks.first.title, 'Sorry');
        expect(jan1Drill.sessionsChronological.first.title, 'Sorry');

        // 4. Dec 31 daily drill-down
        final dec31Drill = AnalyticsEngine.buildPeriodDrillDown(
          label: '31 Aralık 2026',
          fromLocal: DateTime(2026, 12, 31, 0, 0),
          toLocal: DateTime(2027, 1, 1, 0, 0),
          matchingEvents: events,
        );
        expect(dec31Drill.tracks.first.title, 'Sorry');
        expect(dec31Drill.plays, 79);

        // 5. Artist detail & Track detail
        final artistDetail = AnalyticsEngine.buildArtistDetail(
          artistName: 'Alex G',
          allEvents: events,
          timeframe: AnalyticsTimeframe.allTime,
          nowLocal: nowLocal,
        );
        expect(artistDetail.topTracks.first.title, 'Sorry');
        expect(artistDetail.topTracks.first.plays, 80);

        final trackDetail = AnalyticsEngine.buildTrackDetail(
          videoId: 'HcR5Rvhgygg',
          allEvents: events,
          timeframe: AnalyticsTimeframe.allTime,
          nowLocal: nowLocal,
        );
        expect(trackDetail.title, 'Sorry');
        expect(trackDetail.plays, 80);
        expect(trackDetail.totalListening.inMilliseconds, expectedTotalMs);

        // 6. Hour drill-down (hour 12 on Jan 1)
        final hourDrill = AnalyticsEngine.buildHourDrillDown(
          label: '12:00',
          hour: 12,
          fromMs: DateTime(2027, 1, 1, 0, 0).toUtc().millisecondsSinceEpoch,
          toMs: DateTime(2027, 1, 2, 0, 0).toUtc().millisecondsSinceEpoch,
          allEvents: events,
          nowLocal: nowLocal,
        );
        expect(hourDrill.tracks.first.title, 'Sorry');

        // 7. Insights consistency (no insight card should display "Alex G" as a track title)
        for (final ins in allTime.insights) {
          if (ins.id == 'most_played_track' || ins.id == 'obsessed_track') {
            expect(ins.primaryLabel, 'Sorry');
          }
        }
      });

      test('handles newest corrupted, oldest corrupted, and yields bit-for-bit identical results in forward, reversed, and shuffled orders', () {
        final nowLocal = DateTime(2027, 1, 2, 12, 0);
        final newestCorrupted = <EnrichedPlayEvent>[
          for (var i = 0; i < 6; i++)
            _ev(
              id: 'ok_$i',
              videoId: 'vid_order',
              title: 'Blue Hair',
              artistLabel: 'TV Girl',
              startLocal: DateTime(2026, 12, 20 + i, 10, 0),
              activeMs: 180000,
            ),
          _ev(
            id: 'bad_newest',
            videoId: 'vid_order',
            title: 'TV Girl',
            artistLabel: 'TV Girl',
            startLocal: DateTime(2027, 1, 1, 23, 0),
            activeMs: 4000,
            outcome: PlayEventOutcome.skipped,
          ),
        ];

        final oldestCorrupted = <EnrichedPlayEvent>[
          _ev(
            id: 'bad_oldest',
            videoId: 'vid_oldest',
            title: 'Unknown title',
            artistLabel: 'YENA',
            startLocal: DateTime(2026, 12, 1, 10, 0),
            activeMs: 10000,
            outcome: PlayEventOutcome.interrupted,
          ),
          for (var i = 0; i < 5; i++)
            _ev(
              id: 'ok_o_$i',
              videoId: 'vid_oldest',
              title: 'SMILEY',
              artistLabel: 'YENA',
              startLocal: DateTime(2026, 12, 10 + i, 10, 0),
              activeMs: 190000,
            ),
        ];

        final baseNew = AnalyticsEngine.computeSummary(
          allHistoryEvents: newestCorrupted,
          timeframe: AnalyticsTimeframe.allTime,
          nowLocal: nowLocal,
        );
        expect(baseNew.topTracks.first.title, 'Blue Hair');

        final baseOld = AnalyticsEngine.computeSummary(
          allHistoryEvents: oldestCorrupted,
          timeframe: AnalyticsTimeframe.allTime,
          nowLocal: nowLocal,
        );
        expect(baseOld.topTracks.first.title, 'SMILEY');

        // Reversed + 5 deterministic random shuffles must produce identical results
        final reversed = newestCorrupted.reversed.toList();
        final revSum = AnalyticsEngine.computeSummary(
          allHistoryEvents: reversed,
          timeframe: AnalyticsTimeframe.allTime,
          nowLocal: nowLocal,
        );
        expect(revSum.topTracks.first.title, baseNew.topTracks.first.title);
        expect(
          revSum.topTracks.first.totalListenedMs,
          baseNew.topTracks.first.totalListenedMs,
        );
        expect(revSum.topTracks.first.plays, baseNew.topTracks.first.plays);

        for (final seed in const [7, 42, 99, 1337, 2027]) {
          final shuffled = List<EnrichedPlayEvent>.of(newestCorrupted)
            ..shuffle(math.Random(seed));
          final shSum = AnalyticsEngine.computeSummary(
            allHistoryEvents: shuffled,
            timeframe: AnalyticsTimeframe.allTime,
            nowLocal: nowLocal,
          );
          expect(shSum.topTracks.first.title, 'Blue Hair');
          expect(shSum.topTracks.first.plays, 7);
          expect(
            shSum.topTracks.first.totalListenedMs,
            baseNew.topTracks.first.totalListenedMs,
          );
        }
      });

      test('preserves genuine self-titled tracks (song title == artist name) without rejecting them', () {
        final nowLocal = DateTime(2027, 1, 1, 12, 0);
        final events = [
          for (var i = 0; i < 4; i++)
            _ev(
              id: 'bs_$i',
              videoId: 'vid_black_sabbath',
              title: 'Black Sabbath',
              artistLabel: 'Black Sabbath',
              artists: const [
                ArtistRef(id: 'UC_BLACK_SABBATH', name: 'Black Sabbath'),
              ],
              trackTableTitle: 'Black Sabbath',
              trackTableAlbumId: 'MPREb_BS_1970',
              trackTableAlbumName: 'Black Sabbath',
              startLocal: DateTime(2026, 12, 25 + i, 15, 0),
              activeMs: 360000,
            ),
        ];

        final summary = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.allTime,
          nowLocal: nowLocal,
        );
        expect(summary.topTracks, hasLength(1));
        expect(summary.topTracks.first.title, 'Black Sabbath');
        expect(summary.topTracks.first.artistLabel, 'Black Sabbath');
        expect(summary.topAlbums.first.albumName, 'Black Sabbath');
      });

      test('supports genuine official title update backed by verified catalog metadata', () {
        final oldTs = DateTime(2026, 11, 1, 12, 0);
        final newTs = DateTime(2026, 12, 20, 12, 0);
        final events = [
          for (var i = 0; i < 5; i++)
            _ev(
              id: 'upd_$i',
              videoId: 'vid_official_rename',
              title: 'Track Demo (Old Title)',
              artistLabel: 'Official Artist',
              artists: const [
                ArtistRef(id: 'UC_OFFICIAL_ARTIST', name: 'Official Artist'),
              ],
              trackTableTitle: 'Track Official (2026 Edition)',
              trackTableAlbumId: 'MPREb_OFFICIAL_ALBUM',
              trackTableAlbumName: 'Official Album',
              trackTableUpdatedAtMs: newTs.toUtc().millisecondsSinceEpoch,
              startLocal: oldTs.add(Duration(days: i)),
              activeMs: 200000,
            ),
        ];

        final summary = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.allTime,
          nowLocal: DateTime(2027, 1, 1, 12, 0),
        );
        expect(summary.topTracks.first.title, 'Track Official (2026 Edition)');
        expect(summary.topTracks.first.plays, 5);
      });

      test('never merges distinct videoIds even when titles are identical or remaster/live/slowed/remix/cover variants', () {
        final nowLocal = DateTime(2027, 1, 1, 12, 0);
        final variants = const [
          ('v_orig', 'Sorry'),
          ('v_dup_same_title', 'Sorry'),
          ('v_remaster', 'Sorry (Remastered)'),
          ('v_live', 'Sorry (Live)'),
          ('v_slowed', 'Sorry (Slowed + Reverb)'),
          ('v_remix', 'Sorry (Remix)'),
          ('v_cover', 'Sorry (Acoustic Cover)'),
        ];
        final events = [
          for (var i = 0; i < variants.length; i++)
            _ev(
              id: 'var_$i',
              videoId: variants[i].$1,
              title: variants[i].$2,
              artistLabel: 'Alex G',
              startLocal: DateTime(2026, 12, 20, 10 + i, 0),
              activeMs: 120000 + i * 1000,
            ),
        ];

        final summary = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.allTime,
          nowLocal: nowLocal,
        );
        expect(summary.uniqueTracksCount, variants.length);
        expect(summary.topTracks, hasLength(variants.length));
        expect(
          summary.topTracks.map((t) => t.videoId).toSet(),
          variants.map((v) => v.$1).toSet(),
        );
      });

      test('TrackDao.upsertTrack refuses low-confidence title==artist stub overwrites and preserves verified artist/album IDs', () async {
        final db = await AppDatabase.openInMemory();
        addTearDown(db.close);
        final dao = TrackDao(db);

        // Store high-confidence catalog track first
        await dao.upsertTrack(
          const Track(
            videoId: 'HcR5Rvhgygg',
            title: 'Sorry',
            artists: [ArtistRef(id: 'UC_ALEX_G', name: 'Alex G')],
            album: AlbumRef(id: 'MPREb_XDA0m2zzkfr', name: 'DSU', year: 2014),
            duration: Duration(seconds: 163),
            thumbnails: [
              Thumbnail(url: 'https://img/dsu.jpg', width: 544, height: 544),
            ],
          ),
        );

        // Attempt to overwrite with corrupted stub (title == artist, ID-less artist, ID-less playlist album)
        await dao.upsertTrack(
          const Track(
            videoId: 'HcR5Rvhgygg',
            title: 'Alex G',
            artists: [ArtistRef(id: null, name: 'Alex G')],
            album: AlbumRef(id: null, name: 'energetic'),
            duration: Duration(seconds: 163),
          ),
        );

        final savedEntry = await dao.findByVideoId('HcR5Rvhgygg');
        expect(savedEntry, isNotNull);
        final saved = savedEntry!.track;
        expect(saved.title, 'Sorry');
        expect(saved.artists.first.id, 'UC_ALEX_G');
        expect(saved.album?.id, 'MPREb_XDA0m2zzkfr');
        expect(saved.album?.name, 'DSU');
        expect(saved.thumbnails, isNotEmpty);
      });

      test('SQLite AnalyticsDao.filteredSessionsPage resolves corrupted session titles and matches search for "Sorry" even on corrupted Jan 1 row', () async {
        final db = await AppDatabase.openInMemory();
        addTearDown(db.close);
        final sessionDao = ListeningSessionDao(db);
        final analyticsDao = AnalyticsDao(db);

        final dec31 = DateTime(
          2026,
          12,
          31,
          14,
          0,
        ).toUtc().millisecondsSinceEpoch;
        final jan1 = DateTime(2027, 1, 1, 11, 0).toUtc().millisecondsSinceEpoch;

        for (var i = 0; i < 5; i++) {
          await sessionDao.insertCompletedSession(
            ListeningSessionRecord(
              id: 'db_s_$i',
              deviceId: 'dev_1',
              videoId: 'HcR5Rvhgygg',
              title: 'Sorry',
              artistLabel: 'Alex G',
              startedAtMs: dec31 + i * 200000,
              endedAtMs: dec31 + i * 200000 + 160000,
              activeMs: 160000,
              trackDurationMs: 163000,
              outcome: PlayEventOutcome.completed,
              offline: false,
              source: AnalyticsSource.home,
              appVersion: '1.5.1',
              createdAtMs: dec31 + i * 200000,
              updatedAtMs: dec31 + i * 200000 + 160000,
            ),
          );
        }
        // Corrupted Jan 1 session row
        await sessionDao.insertCompletedSession(
          ListeningSessionRecord(
            id: 'db_bad_jan1',
            deviceId: 'dev_1',
            videoId: 'HcR5Rvhgygg',
            title: 'Alex G',
            artistLabel: 'Alex G',
            startedAtMs: jan1,
            endedAtMs: jan1 + 2052,
            activeMs: 2052,
            trackDurationMs: 163000,
            outcome: PlayEventOutcome.interrupted,
            offline: false,
            source: AnalyticsSource.home,
            appVersion: '1.5.1',
            createdAtMs: jan1,
            updatedAtMs: jan1 + 2052,
          ),
        );

        final page = await analyticsDao.filteredSessionsPage(
          limit: 20,
          offset: 0,
          fromMs: DateTime(2027, 1, 1, 0, 0).toUtc().millisecondsSinceEpoch,
          toMs: DateTime(2027, 1, 2, 0, 0).toUtc().millisecondsSinceEpoch,
          searchQuery: 'Sorry',
        );
        expect(page.totalCount, 1);
        expect(page.items.first.id, 'db_bad_jan1');
        expect(page.items.first.title, 'Sorry');
      });
    },
  );

  group('Audit #4 §2 — Album vs Playlist Metadata Separation', () {
    Map<String, dynamic> playlistBrowsePayload({
      required String headerRendererKey,
      required String title,
      required String subtitleText,
      required String shelfRendererKey,
      String? headerThumbUrl,
      String? rowAlbumName,
      String? rowAlbumBrowseId,
      String? trackArtist,
      String? trackThumbUrl,
    }) {
      final flexColumns = <Map<String, dynamic>>[
        {
          'musicResponsiveListItemFlexColumnRenderer': {
            'text': {
              'runs': [
                {
                  'text': 'Catch Catch',
                  'navigationEndpoint': {
                    'watchEndpoint': {'videoId': 'sjtyqmA-pH4'},
                  },
                },
              ],
            },
          },
        },
        if (trackArtist != null)
          {
            'musicResponsiveListItemFlexColumnRenderer': {
              'text': {
                'runs': [
                  {
                    'text': trackArtist,
                    'navigationEndpoint': {
                      'browseEndpoint': {
                        'browseId': 'UC_YENA_ID',
                        'browseEndpointContextSupportedConfigs': {
                          'browseEndpointContextMusicConfig': {
                            'pageType': 'MUSIC_PAGE_TYPE_ARTIST',
                          },
                        },
                      },
                    },
                  },
                ],
              },
            },
          },
        if (rowAlbumName != null)
          {
            'musicResponsiveListItemFlexColumnRenderer': {
              'text': {
                'runs': [
                  {
                    'text': rowAlbumName,
                    if (rowAlbumBrowseId != null)
                      'navigationEndpoint': {
                        'browseEndpoint': {
                          'browseId': rowAlbumBrowseId,
                          'browseEndpointContextSupportedConfigs': {
                            'browseEndpointContextMusicConfig': {
                              'pageType': 'MUSIC_PAGE_TYPE_ALBUM',
                            },
                          },
                        },
                      },
                  },
                ],
              },
            },
          },
      ];

      final row = <String, dynamic>{
        'musicResponsiveListItemRenderer': {
          'playlistItemData': {'videoId': 'sjtyqmA-pH4'},
          if (trackThumbUrl != null)
            'thumbnail': {
              'musicThumbnailRenderer': {
                'thumbnail': {
                  'thumbnails': [
                    {'url': trackThumbUrl, 'width': 120, 'height': 120},
                  ],
                },
              },
            },
          'flexColumns': flexColumns,
          'fixedColumns': [
            {
              'musicResponsiveListItemFixedColumnRenderer': {
                'text': {
                  'runs': [
                    {'text': '3:12'},
                  ],
                },
              },
            },
          ],
        },
      };

      final headerInner = <String, dynamic>{
        'title': {
          'runs': [
            {'text': title},
          ],
        },
        'subtitle': {
          'runs': [
            {'text': subtitleText},
          ],
        },
        if (headerThumbUrl != null)
          'thumbnail': {
            'musicThumbnailRenderer': {
              'thumbnail': {
                'thumbnails': [
                  {'url': headerThumbUrl, 'width': 544, 'height': 544},
                ],
              },
            },
          },
      };

      return {
        'header': {
          headerRendererKey:
              headerRendererKey == 'musicEditablePlaylistDetailHeaderRenderer'
              ? {
                  'header': {'musicDetailHeaderRenderer': headerInner},
                }
              : headerInner,
        },
        'contents': {
          'singleColumnBrowseResultsRenderer': {
            'tabs': [
              {
                'tabRenderer': {
                  'content': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          shelfRendererKey: {
                            'contents': [row],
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
    }

    test('user playlist ("energetic") missing row album NEVER assigns playlist title, owner, or cover onto Catch Catch', () {
      final payload = playlistBrowsePayload(
        headerRendererKey: 'musicEditablePlaylistDetailHeaderRenderer',
        title: 'energetic',
        subtitleText: 'Playlist • Yusuf Keskin • 2026',
        shelfRendererKey: 'musicPlaylistShelfRenderer',
        headerThumbUrl: 'https://img/playlist_cover.jpg',
        trackArtist: 'YENA',
      );

      final detail = BrowseAdapter.parsePlaylistBrowseResponse(
        payload,
        sourceBrowseId: 'VLPL_ENERGETIC_USER',
      );
      expect(detail.tracks, hasLength(1));
      final track = detail.tracks.first;
      expect(track.videoId, 'sjtyqmA-pH4');
      expect(track.title, 'Catch Catch');
      expect(track.artists.map((a) => a.name), ['YENA']);
      expect(track.album, isNull);
      expect(track.thumbnails, isEmpty);
    });

    test('user playlist extracts genuine album from flexColumns[2] when present without leaking playlist name', () {
      final payload = playlistBrowsePayload(
        headerRendererKey: 'musicEditablePlaylistDetailHeaderRenderer',
        title: 'energetic',
        subtitleText: 'Playlist • Yusuf Keskin',
        shelfRendererKey: 'musicPlaylistShelfRenderer',
        rowAlbumName: 'HATE XX',
        rowAlbumBrowseId: 'MPREb_HATE_XX',
        trackArtist: 'YENA',
      );

      final detail = BrowseAdapter.parsePlaylistBrowseResponse(
        payload,
        sourceBrowseId: 'VLPL_ENERGETIC_USER',
      );
      final track = detail.tracks.first;
      expect(track.album, isNotNull);
      expect(track.album!.id, 'MPREb_HATE_XX');
      expect(track.album!.name, 'HATE XX');
    });

    test('verified real album page (MPREb_...) enriches tracks missing row-level album with verified AlbumRef', () {
      final payload = playlistBrowsePayload(
        headerRendererKey: 'musicDetailHeaderRenderer',
        title: 'HATE XX',
        subtitleText: 'EP • YENA • 2023',
        shelfRendererKey: 'musicShelfRenderer',
        headerThumbUrl: 'https://img/hate_xx.jpg',
        trackArtist: 'YENA',
      );

      final detail = BrowseAdapter.parsePlaylistBrowseResponse(
        payload,
        sourceBrowseId: 'MPREb_HATE_XX',
      );
      final track = detail.tracks.first;
      expect(track.album, isNotNull);
      expect(track.album!.id, 'MPREb_HATE_XX');
      expect(track.album!.name, 'HATE XX');
      expect(track.thumbnails.first.url, 'https://img/hate_xx.jpg');
    });

    test('Catch Catch played from "energetic" with legacy polluted tracks.album_json is excluded from YENA Top Albums while HATE XX stays and totals remain 100% intact', () {
      final nowLocal = DateTime(2027, 1, 1, 15, 0);
      final events = [
        // HATE XX: real verified album (4 min, 7 plays)
        for (var i = 0; i < 7; i++)
          _ev(
            id: 'hate_$i',
            videoId: 'vid_hate_rodrigo',
            title: 'Hate Rodrigo (feat. YUQI)',
            artistLabel: 'YENA',
            artists: const [ArtistRef(id: 'UC_YENA', name: 'YENA')],
            trackTableAlbumId: 'MPREb_HATE_XX',
            trackTableAlbumName: 'HATE XX',
            startLocal: DateTime(2026, 12, 28, 10 + i, 0),
            activeMs: 34000,
          ),
        // Catch Catch: legacy polluted ID-less album="energetic" (2 min, 3 plays)
        for (var i = 0; i < 3; i++)
          _ev(
            id: 'catch_$i',
            videoId: 'sjtyqmA-pH4',
            title: 'Catch Catch',
            artistLabel: 'YENA',
            artists: const [ArtistRef(id: 'UC_YENA', name: 'YENA')],
            trackTableAlbumId: null,
            trackTableAlbumName: 'energetic',
            playlistTitle: 'energetic',
            startLocal: DateTime(2026, 12, 29, 10 + i, 0),
            activeMs: 40000,
          ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        knownPlaylistTitles: const {'energetic'},
      );

      // Totals MUST include ALL 10 plays and full duration (7*34s + 3*40s = 358s)
      expect(summary.plays, 10);
      expect(summary.activeListening.inMilliseconds, 7 * 34000 + 3 * 40000);
      expect(summary.topTracks.map((t) => t.title).toSet(), {
        'Hate Rodrigo (feat. YUQI)',
        'Catch Catch',
      });

      // Top Albums MUST contain ONLY HATE XX — never "energetic"!
      expect(summary.topAlbums.map((a) => a.albumName), ['HATE XX']);

      // YENA Artist Detail MUST ALSO exclude "energetic" while keeping Catch Catch in topTracks & totals!
      final yena = AnalyticsEngine.buildArtistDetail(
        artistName: 'YENA',
        artistId: 'UC_YENA',
        allEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        knownPlaylistTitles: const {'energetic'},
      );
      expect(yena.plays, 10);
      expect(yena.totalListening.inMilliseconds, 7 * 34000 + 3 * 40000);
      expect(yena.topAlbums.map((a) => a.albumName), ['HATE XX']);
      expect(yena.topTracks.map((t) => t.title), contains('Catch Catch'));
    });

    test('user playlist with the EXACT same name as a real verified album NEVER deletes or hides the real album', () {
      final nowLocal = DateTime(2027, 1, 1, 15, 0);
      final events = [
        _ev(
          id: 'same_name_1',
          videoId: 'HcR5Rvhgygg',
          title: 'Sorry',
          artistLabel: 'Alex G',
          artists: const [ArtistRef(id: 'UC_ALEX_G', name: 'Alex G')],
          trackTableAlbumId: 'MPREb_XDA0m2zzkfr',
          trackTableAlbumName: 'DSU',
          playlistId: 'VLPL_USER_NAMED_DSU',
          playlistTitle: 'DSU',
          startLocal: DateTime(2026, 12, 30, 14, 0),
          activeMs: 163000,
        ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        knownPlaylistTitles: const {'DSU'},
      );
      expect(summary.topAlbums, hasLength(1));
      expect(summary.topAlbums.first.albumId, 'MPREb_XDA0m2zzkfr');
      expect(summary.topAlbums.first.albumName, 'DSU');
    });

    test('radio, auto-playlists (2026 Recap, Liked Music, Discover Mix), and mixes never create bogus albums', () {
      final nowLocal = DateTime(2027, 1, 1, 15, 0);
      final bogusSources = [
        ('v1', '2026 Recap', AnalyticsSource.home, null),
        ('v2', 'Liked Music', AnalyticsSource.home, 'VLLM'),
        ('v3', 'Discover Mix', AnalyticsSource.radio, 'RDCLAK_123'),
        ('v4', 'Chill Supermix', AnalyticsSource.radio, 'RDAMVM_456'),
        ('v5', 'Fall Asleep', AnalyticsSource.home, 'VLPL_SLEEP'),
      ];
      final events = [
        for (var i = 0; i < bogusSources.length; i++)
          _ev(
            id: 'auto_$i',
            videoId: bogusSources[i].$1,
            title: 'Song $i',
            artistLabel: 'Artist $i',
            trackTableAlbumId: bogusSources[i].$4,
            trackTableAlbumName: bogusSources[i].$2,
            source: bogusSources[i].$3,
            startLocal: DateTime(2026, 12, 29, 10 + i, 0),
            activeMs: 150000,
          ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
      );
      expect(summary.topAlbums, isEmpty);
      expect(summary.plays, bogusSources.length);
      expect(
        summary.activeListening.inMilliseconds,
        bogusSources.length * 150000,
      );
    });

    test('SQLite conflict: bad legacy ctx_album_name ("energetic", null ID) NEVER overrides verified track_album_json ("HATE XX", MPREb_...), and cachedSidebarPlaylists in settings filters legacy playlist pollution offline', () async {
      final db = await AppDatabase.openInMemory();
      addTearDown(db.close);
      final trackDao = TrackDao(db);
      final sessionDao = ListeningSessionDao(db);
      final analyticsDao = AnalyticsDao(db);

      // Seed offline cached sidebar playlist containing "energetic"
      await db.db.insert('settings', {
        'key': 'cachedSidebarPlaylists.acc_test',
        'value_json': jsonEncode([
          {'id': 'VLPL_ENERGETIC', 'title': 'energetic'},
        ]),
        'updated_at_ms': DateTime.now().millisecondsSinceEpoch,
        'deleted': 0,
        'device_id': 'dev_1',
      });

      // 1. Track A has VERIFIED album HATE XX in tracks table, but bad ctx_album_name="energetic"
      await trackDao.upsertTrack(
        const Track(
          videoId: 'vid_conflict_a',
          title: 'Hate Rodrigo',
          artists: [ArtistRef(id: 'UC_YENA', name: 'YENA')],
          album: AlbumRef(id: 'MPREb_HATE_XX', name: 'HATE XX', year: 2023),
          duration: Duration(seconds: 180),
        ),
      );
      // 2. Track B has legacy polluted ID-less album="energetic" in tracks table (no playlist_title on session!)
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await db.db.insert('tracks', {
        'video_id': 'sjtyqmA-pH4',
        'title': 'Catch Catch',
        'artists_json': jsonEncode([
          {'id': 'UC_YENA', 'name': 'YENA'},
        ]),
        'album_json': jsonEncode({
          'id': null,
          'name': 'energetic',
          'year': null,
        }),
        'duration_ms': 192000,
        'thumbnails_json': '[]',
        'first_seen_ms': nowMs,
        'updated_at_ms': nowMs,
        'deleted': 0,
        'device_id': 'dev_1',
      });

      final t1 = DateTime.now()
          .subtract(const Duration(hours: 2))
          .toUtc()
          .millisecondsSinceEpoch;
      final t2 = DateTime.now()
          .subtract(const Duration(hours: 1))
          .toUtc()
          .millisecondsSinceEpoch;

      await sessionDao.insertCompletedSession(
        ListeningSessionRecord(
          id: 'sess_conflict_a',
          deviceId: 'dev_1',
          videoId: 'vid_conflict_a',
          title: 'Hate Rodrigo',
          artistLabel: 'YENA',
          startedAtMs: t1,
          endedAtMs: t1 + 180000,
          activeMs: 180000,
          trackDurationMs: 180000,
          outcome: PlayEventOutcome.completed,
          offline: false,
          source: AnalyticsSource.home,
          appVersion: '1.5.1',
          createdAtMs: t1,
          updatedAtMs: t1 + 180000,
        ),
      );
      // Manually seed polluted legacy play_event_context row (ctx_album_id=null, ctx_album_name='energetic')
      await db.db.insert('play_event_context', {
        'event_id': 'sess_conflict_a',
        'playlist_id': null,
        'playlist_title': null,
        'album_id': null,
        'album_name': 'energetic',
      });

      await sessionDao.insertCompletedSession(
        ListeningSessionRecord(
          id: 'sess_legacy_b',
          deviceId: 'dev_1',
          videoId: 'sjtyqmA-pH4',
          title: 'Catch Catch',
          artistLabel: 'YENA',
          startedAtMs: t2,
          endedAtMs: t2 + 120000,
          activeMs: 120000,
          trackDurationMs: 192000,
          outcome: PlayEventOutcome.completed,
          offline: false,
          source: AnalyticsSource.home,
          appVersion: '1.5.1',
          createdAtMs: t2,
          updatedAtMs: t2 + 120000,
        ),
      );

      final summary = await analyticsDao.loadSummary(
        timeframe: AnalyticsTimeframe.allTime,
      );
      // Total duration & play counts are 100% preserved
      expect(summary.plays, 2);
      expect(summary.activeListening.inMilliseconds, 300000);
      expect(summary.topTracks, hasLength(2));
      // Only verified HATE XX appears in Top Albums; "energetic" is cleanly filtered!
      expect(summary.topAlbums, hasLength(1));
      expect(summary.topAlbums.first.albumId, 'MPREb_HATE_XX');
      expect(summary.topAlbums.first.albumName, 'HATE XX');

      // And Recent Sessions also reflects verified album HATE XX for sess_conflict_a & null for sess_legacy_b
      final sessions = await analyticsDao.recentSessions(limit: 10);
      final sA = sessions.firstWhere((s) => s.id == 'sess_conflict_a');
      final sB = sessions.firstWhere((s) => s.id == 'sess_legacy_b');
      expect(sA.albumName, 'HATE XX');
      expect(sB.albumName, isNull);
    });
  });
}
