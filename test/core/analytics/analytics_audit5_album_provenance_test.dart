import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:ytmusic_client/core/analytics/analytics_engine.dart';
import 'package:ytmusic_client/core/analytics/analytics_models.dart';
import 'package:ytmusic_client/core/analytics/analytics_tracker.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/local_music/audio_tag_reader.dart';
import 'package:ytmusic_client/core/local_music/local_music_dao.dart';
import 'package:ytmusic_client/core/local_music/local_music_models.dart';
import 'package:ytmusic_client/core/storage/analytics_dao.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/listening_session_dao.dart';
import 'package:ytmusic_client/core/storage/track_dao.dart';
import 'package:ytmusic_client/state/analytics_state.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/local_music_state.dart';
import 'package:ytmusic_client/state/models/models.dart' show UiMode;
import 'package:ytmusic_client/state/settings_state.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_charts_and_rankings.dart';

import '../../helpers/fake_audio_engine.dart';
import '../../helpers/signed_in_credential_store.dart';

EnrichedPlayEvent _ev({
  required String id,
  required String videoId,
  required String title,
  String? artistLabel,
  List<ArtistRef> artists = const [],
  String? accountId,
  String? albumId,
  String? albumName,
  AlbumMetadataSource? albumSource,
  String? albumArtist,
  int? albumYear,
  int? discNumber,
  int? trackNumber,
  bool isCompilation = false,
  String? musicBrainzAlbumId,
  String? trackTableTitle,
  String? trackTableAlbumId,
  String? trackTableAlbumName,
  AlbumMetadataSource? trackTableAlbumSource,
  String? trackTableAlbumArtist,
  int? trackTableAlbumYear,
  bool trackTableIsCompilation = false,
  String? trackTableMusicBrainzAlbumId,
  String? contextAlbumId,
  String? contextAlbumName,
  String? localAlbumTag,
  String? localFolderPath,
  String? localWatchedRootPath,
  String? localCoverPath,
  String? playlistId,
  String? playlistTitle,
  String? thumbnailUrl,
  required DateTime startLocal,
  int activeMs = 180000,
  PlayEventOutcome outcome = PlayEventOutcome.completed,
  AnalyticsSource source = AnalyticsSource.home,
}) {
  final startMs = startLocal.toUtc().millisecondsSinceEpoch;
  return EnrichedPlayEvent(
    session: ListeningSessionRecord(
      id: id,
      accountId: accountId,
      provider: accountId != null ? 'youtubeMusic' : null,
      deviceId: 'dev_audit5',
      videoId: videoId,
      title: title,
      artistLabel:
          artistLabel ?? (artists.isNotEmpty ? artists.first.name : null),
      albumId: albumId,
      albumName: albumName,
      playlistId: playlistId,
      playlistTitle: playlistTitle,
      thumbnailUrl: thumbnailUrl,
      startedAtMs: startMs,
      endedAtMs: startMs + activeMs,
      activeMs: activeMs,
      trackDurationMs: math.max(activeMs, 180000),
      outcome: outcome,
      offline: videoId.startsWith('local_'),
      source: source,
      appVersion: '1.5.2',
      createdAtMs: startMs,
      updatedAtMs: startMs + activeMs,
    ),
    artists: artists,
    albumId: albumId,
    albumName: albumName,
    albumSource: albumSource,
    albumArtist: albumArtist,
    albumYear: albumYear,
    discNumber: discNumber,
    trackNumber: trackNumber,
    isCompilation: isCompilation,
    musicBrainzAlbumId: musicBrainzAlbumId,
    thumbnailUrl: thumbnailUrl,
    trackTableTitle: trackTableTitle,
    trackTableAlbumId: trackTableAlbumId,
    trackTableAlbumName: trackTableAlbumName,
    trackTableAlbumSource: trackTableAlbumSource,
    trackTableAlbumArtist: trackTableAlbumArtist,
    trackTableAlbumYear: trackTableAlbumYear,
    trackTableIsCompilation: trackTableIsCompilation,
    trackTableMusicBrainzAlbumId: trackTableMusicBrainzAlbumId,
    contextAlbumId: contextAlbumId,
    contextAlbumName: contextAlbumName,
    localAlbumTag: localAlbumTag,
    localFolderPath: localFolderPath,
    localWatchedRootPath: localWatchedRootPath,
    localCoverPath: localCoverPath,
  );
}

/// Builds a valid minimal ID3v2.3 MP3 byte stream for deterministic tag tests.
Uint8List _buildId3v23Mp3({
  Map<String, String> textFrames = const {},
  Map<String, String> txxxFrames = const {},
}) {
  final body = BytesBuilder();

  void addFrame(String id, List<int> payload) {
    body.add(ascii.encode(id));
    final len = payload.length;
    body.add([
      (len >> 24) & 0xFF,
      (len >> 16) & 0xFF,
      (len >> 8) & 0xFF,
      len & 0xFF,
    ]);
    body.add([0, 0]); // flags
    body.add(payload);
  }

  for (final e in textFrames.entries) {
    addFrame(e.key, [3, ...utf8.encode(e.value)]); // UTF-8
  }
  for (final e in txxxFrames.entries) {
    addFrame('TXXX', [3, ...utf8.encode(e.key), 0, ...utf8.encode(e.value)]);
  }

  final frameBytes = body.toBytes();
  final size = frameBytes.length;
  final out = BytesBuilder();
  out.add(ascii.encode('ID3'));
  out.add([3, 0, 0]); // v2.3.0, flags=0
  out.add([
    (size >> 21) & 0x7F,
    (size >> 14) & 0x7F,
    (size >> 7) & 0x7F,
    size & 0x7F,
  ]);
  out.add(frameBytes);
  // Minimal MPEG-1 Layer III frame header (128kbps) + padding
  out.add([0xFF, 0xFB, 0x90, 0x00, ...List<int>.filled(256, 0)]);
  return out.toBytes();
}

/// Builds a valid minimal FLAC byte stream with STREAMINFO + VORBIS_COMMENT.
Uint8List _buildFlacWithVorbisComments(Map<String, String> tags) {
  final out = BytesBuilder();
  out.add(ascii.encode('fLaC'));

  // STREAMINFO block (type 0, not last, length 34)
  final streamInfo = Uint8List(34);
  // sampleRate=44100 (0x0AC44), totalSamples=44100*180
  const sr = 44100;
  const totalSamples = 44100 * 180;
  streamInfo[10] = (sr >> 12) & 0xFF;
  streamInfo[11] = (sr >> 4) & 0xFF;
  streamInfo[12] = ((sr & 0x0F) << 4);
  streamInfo[13] = (totalSamples >> 32) & 0x0F;
  streamInfo[14] = (totalSamples >> 24) & 0xFF;
  streamInfo[15] = (totalSamples >> 16) & 0xFF;
  streamInfo[16] = (totalSamples >> 8) & 0xFF;
  streamInfo[17] = totalSamples & 0xFF;
  out.add([0x00, 0x00, 0x00, 34]);
  out.add(streamInfo);

  // VORBIS_COMMENT block (type 4, last = 0x84)
  final vc = BytesBuilder();
  void addLe32(int v) {
    vc.add([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);
  }

  final vendor = utf8.encode('sona-test');
  addLe32(vendor.length);
  vc.add(vendor);
  addLe32(tags.length);
  for (final e in tags.entries) {
    final kv = utf8.encode('${e.key}=${e.value}');
    addLe32(kv.length);
    vc.add(kv);
  }
  final vcBytes = vc.toBytes();
  final len = vcBytes.length;
  out.add([0x84, (len >> 16) & 0xFF, (len >> 8) & 0xFF, len & 0xFF]);
  out.add(vcBytes);
  return out.toBytes();
}

void main() {
  final nowLocal = DateTime(2027, 1, 1, 16, 0);

  group('Audit #5 §1 — Album vs Same-Named Playlist & Account Isolation', () {
    test('Previously failing QA #1: local "Winter Selection" album (no YT album ID) remains 1 album with AND without a same-named playlist', () {
      final events = [
        _ev(
          id: 'loc_1',
          videoId: 'local_winter_01',
          title: 'Snowfall',
          artistLabel: 'Hana',
          artists: const [ArtistRef(name: 'Hana')],
          albumId: null,
          albumName: 'Winter Selection',
          localAlbumTag: 'Winter Selection',
          localFolderPath: r'C:\Music\Winter Selection',
          localWatchedRootPath: r'C:\Music',
          startLocal: DateTime(2026, 12, 30, 10, 0),
          activeMs: 210000,
          source: AnalyticsSource.download,
        ),
        _ev(
          id: 'loc_2',
          videoId: 'local_winter_02',
          title: 'Frostbite',
          artistLabel: 'Hana',
          artists: const [ArtistRef(name: 'Hana')],
          albumId: null,
          albumName: 'Winter Selection',
          // Even when session recorded playlistTitle == album name
          playlistTitle: 'Winter Selection',
          startLocal: DateTime(2026, 12, 30, 10, 5),
          activeMs: 190000,
          source: AnalyticsSource.download,
        ),
      ];

      final withoutPlaylist = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
      );
      expect(withoutPlaylist.topAlbums, hasLength(1));
      expect(withoutPlaylist.topAlbums.first.albumName, 'Winter Selection');
      expect(withoutPlaylist.topAlbums.first.plays, 2);
      expect(
        withoutPlaylist.topAlbums.first.activeListening.inMilliseconds,
        400000,
      );

      final withSameNamedPlaylist = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        knownPlaylistTitles: const {'Winter Selection'},
        knownPlaylistTitlesByAccount: const {
          '': {'Winter Selection'},
        },
      );
      expect(withSameNamedPlaylist.topAlbums, hasLength(1));
      expect(
        withSameNamedPlaylist.topAlbums.first.albumName,
        'Winter Selection',
      );
      expect(withSameNamedPlaylist.topAlbums.first.plays, 2);
      expect(
        withSameNamedPlaylist.topAlbums.first.activeListening.inMilliseconds,
        400000,
      );
    });

    test('Creating, renaming, and deleting a same-named playlist ("DSU") NEVER alters trusted real album statistics (with or without YT album ID)', () {
      final events = [
        // Verified YT album with ID
        _ev(
          id: 'yt_dsu',
          videoId: 'HcR5Rvhgygg',
          title: 'Sorry',
          artistLabel: 'Alex G',
          artists: const [ArtistRef(id: 'UC_ALEX_G', name: 'Alex G')],
          trackTableAlbumId: 'MPREb_DSU',
          trackTableAlbumName: 'DSU',
          trackTableAlbumSource: AlbumMetadataSource.verifiedYoutubeId,
          startLocal: DateTime(2026, 12, 30, 12, 0),
          activeMs: 163000,
        ),
        // ID-less trusted local album named DSU
        _ev(
          id: 'loc_dsu',
          videoId: 'local_dsu_demo',
          title: 'DSU Acoustic Demo',
          artistLabel: 'Alex G',
          artists: const [ArtistRef(id: 'UC_ALEX_G', name: 'Alex G')],
          albumId: null,
          albumName: 'DSU (Demos)',
          albumSource: AlbumMetadataSource.localAudioTag,
          startLocal: DateTime(2026, 12, 30, 12, 5),
          activeMs: 140000,
        ),
        // ID-less verified Album page / structured track metadata
        _ev(
          id: 'page_alb',
          videoId: 'vid_page_1',
          title: 'Track On Album Page',
          artistLabel: 'Indie Band',
          artists: const [ArtistRef(name: 'Indie Band')],
          trackTableAlbumName: 'Night Tapes',
          trackTableAlbumSource: AlbumMetadataSource.verifiedAlbumPage,
          startLocal: DateTime(2026, 12, 30, 12, 10),
          activeMs: 200000,
        ),
      ];

      final beforeCreate = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
      );
      final afterCreate = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        knownPlaylistTitles: const {'DSU', 'DSU (Demos)', 'Night Tapes'},
      );
      final afterRename = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        knownPlaylistTitles: const {'My Favorite Mix'},
      );
      final afterDelete = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        knownPlaylistTitles: const {},
      );

      for (final s in [beforeCreate, afterCreate, afterRename, afterDelete]) {
        expect(s.topAlbums.map((a) => a.albumName).toSet(), {
          'DSU',
          'DSU (Demos)',
          'Night Tapes',
        });
        expect(s.plays, 3);
        expect(s.activeListening.inMilliseconds, 503000);
      }
    });

    test('Another account\'s playlist with the same name NEVER affects a different account\'s album statistics (even for Tier-7 legacy records)', () {
      final events = [
        // Account A has a legacy ID-less album named "Winter Selection"
        _ev(
          id: 'acc_a_1',
          accountId: 'acc_a',
          videoId: 'vid_a_1',
          title: 'January Wind',
          artistLabel: 'Artist A',
          artists: const [ArtistRef(id: 'UC_A', name: 'Artist A')],
          trackTableAlbumName: 'Winter Selection',
          startLocal: DateTime(2026, 12, 30, 14, 0),
          activeMs: 180000,
        ),
        // Account B has a polluted Tier-7 legacy play from its OWN playlist "Winter Selection"
        _ev(
          id: 'acc_b_1',
          accountId: 'acc_b',
          videoId: 'vid_b_1',
          title: 'Random Track',
          artistLabel: 'Artist B',
          artists: const [ArtistRef(id: 'UC_B', name: 'Artist B')],
          trackTableAlbumName: 'Winter Selection',
          playlistId: 'VLPL_B_WINTER',
          playlistTitle: 'Winter Selection',
          startLocal: DateTime(2026, 12, 30, 14, 10),
          activeMs: 120000,
        ),
      ];

      final playlistsByAccount = <String, Set<String>>{
        'acc_a': <String>{},
        'acc_b': <String>{'Winter Selection'},
      };

      // Account A view: Account B's playlist MUST NOT hide Account A's album!
      final accASummary = AnalyticsEngine.computeSummary(
        allHistoryEvents: [events.first],
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        knownPlaylistTitlesByAccount: playlistsByAccount,
      );
      expect(accASummary.topAlbums, hasLength(1));
      expect(accASummary.topAlbums.first.albumName, 'Winter Selection');
      expect(accASummary.topAlbums.first.artistName, 'Artist A');

      // All-accounts view: Account A's album survives, Account B's polluted row is filtered!
      final allSummary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        knownPlaylistTitlesByAccount: playlistsByAccount,
      );
      expect(allSummary.topAlbums, hasLength(1));
      expect(allSummary.topAlbums.first.artistName, 'Artist A');
      expect(allSummary.topAlbums.first.plays, 1);
      expect(allSummary.plays, 2);
    });

    test('Audit #4 regression guard: playlist-only "energetic", auto-playlists, playlistContext, and corrupted "Sorry" -> "Alex G" remain fixed', () {
      final events = [
        // 79 valid Sorry plays + 1 corrupted 2s Alex G play
        for (var i = 0; i < 79; i++)
          _ev(
            id: 'sorry_$i',
            accountId: 'acc_1',
            videoId: 'HcR5Rvhgygg',
            title: 'Sorry',
            artistLabel: 'Alex G',
            artists: const [ArtistRef(id: 'UC_ALEX_G', name: 'Alex G')],
            trackTableAlbumId: 'MPREb_DSU',
            trackTableAlbumName: 'DSU',
            startLocal: DateTime(
              2026,
              12,
              30,
              8,
              0,
            ).add(Duration(minutes: i * 3)),
            activeMs: 160000,
          ),
        _ev(
          id: 'sorry_corrupt',
          accountId: 'acc_1',
          videoId: 'HcR5Rvhgygg',
          title: 'Alex G',
          artistLabel: 'Alex G',
          artists: const [ArtistRef(id: 'UC_ALEX_G', name: 'Alex G')],
          trackTableTitle: 'Alex G',
          startLocal: DateTime(2027, 1, 1, 10, 0),
          activeMs: 2000,
          outcome: PlayEventOutcome.skipped,
        ),
        // Catch Catch polluted by playlist "energetic"
        _ev(
          id: 'catch_1',
          accountId: 'acc_1',
          videoId: 'sjtyqmA-pH4',
          title: 'Catch Catch',
          artistLabel: 'YENA',
          artists: const [ArtistRef(id: 'UC_YENA', name: 'YENA')],
          trackTableAlbumName: 'energetic',
          playlistTitle: 'energetic',
          startLocal: DateTime(2026, 12, 30, 18, 0),
          activeMs: 120000,
        ),
        // Explicit playlistContext + auto-playlist
        _ev(
          id: 'ctx_only',
          accountId: 'acc_1',
          videoId: 'vid_ctx_pl',
          title: 'Mix Track',
          artistLabel: 'Some Artist',
          albumName: 'My Playlist',
          albumSource: AlbumMetadataSource.playlistContext,
          startLocal: DateTime(2026, 12, 30, 19, 0),
          activeMs: 100000,
        ),
        _ev(
          id: 'recap_pl',
          accountId: 'acc_1',
          videoId: 'vid_recap',
          title: 'Recap Track',
          artistLabel: 'Some Artist',
          trackTableAlbumName: '2026 Recap',
          startLocal: DateTime(2026, 12, 30, 19, 10),
          activeMs: 100000,
        ),
      ];

      final summary = AnalyticsEngine.computeSummary(
        allHistoryEvents: events,
        timeframe: AnalyticsTimeframe.last7Days,
        nowLocal: nowLocal,
        knownPlaylistTitlesByAccount: const {
          'acc_1': {'energetic'},
        },
      );

      final sorry = summary.topTracks.firstWhere(
        (t) => t.videoId == 'HcR5Rvhgygg',
      );
      expect(sorry.title, 'Sorry');
      expect(sorry.plays, 80);
      expect(summary.topAlbums.map((a) => a.albumName), ['DSU']);
    });
  });

  group(
    'Audit #5 §2 — Multi-Artist Real Albums & Same-Named Album Separation',
    () {
      test('Same-named compilations keep separate editions in both statistics and the local library', () {
        const name = 'Winter Selection';
        const root = 'C:/Music';
        const editions = [
          (folder: 'Edition2001', year: 2001),
          (folder: 'Edition2002', year: 2002),
          (folder: 'Edition2002B', year: 2002),
        ];
        final events = <EnrichedPlayEvent>[];
        final tracks = <LocalMusicTrack>[];
        for (final edition in editions) {
          for (final disc in [1, 2]) {
            final id = 'local_${edition.folder}_$disc';
            final dir = '$root/${edition.folder}/$name/Disc $disc';
            final artist = 'Performer $disc';
            // Keep the second disc with its edition even when the year is missing.
            final year = disc == 1 ? edition.year : null;
            events.add(
              _ev(
                id: id,
                videoId: id,
                title: id,
                artistLabel: artist,
                albumName: name,
                albumArtist: 'Various Artists',
                isCompilation: true,
                albumYear: year,
                localAlbumTag: name,
                localFolderPath: dir,
                localWatchedRootPath: root,
                localCoverPath: 'shared.jpg',
                startLocal: DateTime(2026, 12, 30, 10, disc),
                activeMs: 150000,
              ),
            );
            tracks.add(
              LocalMusicTrack(
                videoId: id,
                filePath: '$dir/01.mp3',
                folderPath: root,
                title: id,
                artist: artist,
                album: name,
                albumArtist: 'Various Artists',
                isCompilation: true,
                year: year,
                discNumber: disc,
                coverPath: 'shared.jpg',
                addedAtMs: 0,
              ),
            );
          }
        }
        final groups = TrackMetadataResolver.groupLocalMusicAlbums(tracks);
        expect(groups, hasLength(editions.length));
        final libraryKeys = groups.map((g) => g.albumKey).toSet();
        for (final g in groups) {
          expect(g.tracks, hasLength(2));
          expect(
            g.tracks.map((t) => t.videoId.split('_')[1]).toSet(),
            hasLength(1),
          );
          expect(g.albumName, name);
        }
        for (final order in [events, events.reversed.toList()]) {
          final summary = AnalyticsEngine.computeSummary(
            allHistoryEvents: order,
            timeframe: AnalyticsTimeframe.allTime,
            nowLocal: nowLocal,
            knownPlaylistTitles: const {name},
          );
          expect(summary.topAlbums.map((a) => a.albumKey).toSet(), libraryKeys);
          expect(summary.topArtists, hasLength(2));
          expect(summary.plays, 6);
          expect(summary.totalListenedMs, 900000);
          for (final album in summary.topAlbums) {
            expect(album.plays, 2);
            expect(album.activeListening.inMilliseconds, 300000);
          }
        }
      });

      test('Compilation years separate editions without folders unless a shared ID verifies the album', () {
        for (final verified in [false, true]) {
          final events = [
            for (final year in [2001, 2002])
              for (final i in [1, 2])
                _ev(
                  id: '$year-$i',
                  videoId: 'local_${year}_$i',
                  title: 'Track $i',
                  artistLabel: 'Artist $i',
                  albumName: 'Winter Selection',
                  isCompilation: true,
                  albumYear: year,
                  musicBrainzAlbumId: verified
                      ? '12345678-aaaa-bbbb-cccc-1234567890ab'
                      : null,
                  startLocal: DateTime(2026, 12, 31, 10, i),
                ),
          ];
          final summary = AnalyticsEngine.computeSummary(
            allHistoryEvents: events,
            timeframe: AnalyticsTimeframe.allTime,
            nowLocal: nowLocal,
          );
          expect(summary.topAlbums, hasLength(verified ? 1 : 2));
          expect(
            summary.topAlbums.map((a) => a.plays),
            everyElement(verified ? 4 : 2),
          );
        }
      });

      test(
        'Partial year and folder tags do not split an unambiguous compilation',
        () {
          final events = [
            for (var i = 0; i < 3; i++)
              _ev(
                id: 'event-$i',
                videoId: 'local_partial_$i',
                title: 'Track $i',
                artistLabel: 'Artist $i',
                albumName: 'Winter Selection',
                albumArtist: 'Various Artists',
                albumYear: i == 0 ? 2001 : null,
                localFolderPath: i == 0 ? 'C:/Music/Winter Selection' : null,
                localWatchedRootPath: 'C:/Music',
                startLocal: DateTime(2026, 12, 31, 10, i),
              ),
          ];
          final summary = AnalyticsEngine.computeSummary(
            allHistoryEvents: events,
            timeframe: AnalyticsTimeframe.allTime,
            nowLocal: nowLocal,
          );
          expect(summary.topAlbums.single.plays, 3);
          expect(summary.topAlbums.single.uniqueTracksPlayed, 3);
        },
      );

      test('Previously failing QA #2: 1, 2, and 3 distinct artists on a real album ALL yield 1 canonical album (NEVER 2 or 0!)', () {
        List<EnrichedPlayEvent> buildAlbumEvents(int artistCount) => [
          for (var i = 1; i <= artistCount; i++)
            _ev(
              id: 'ost_${artistCount}_$i',
              videoId: 'local_ost_${artistCount}_$i',
              title: 'Track $i',
              artistLabel: 'Artist $i',
              artists: [ArtistRef(name: 'Artist $i')],
              albumName: 'Arcane Soundtrack',
              albumSource: AlbumMetadataSource.localAudioTag,
              localAlbumTag: 'Arcane Soundtrack',
              localFolderPath: r'C:\Music\Arcane Soundtrack',
              localWatchedRootPath: r'C:\Music',
              startLocal: DateTime(2026, 12, 30, 10, i),
              activeMs: 180000,
            ),
        ];

        for (final count in [1, 2, 3]) {
          final summary = AnalyticsEngine.computeSummary(
            allHistoryEvents: buildAlbumEvents(count),
            timeframe: AnalyticsTimeframe.last7Days,
            nowLocal: nowLocal,
          );
          expect(
            summary.topAlbums,
            hasLength(1),
            reason: '$count-artist real album must resolve to exactly 1 album',
          );
          final alb = summary.topAlbums.first;
          expect(alb.albumName, 'Arcane Soundtrack');
          expect(alb.uniqueTracksPlayed, count);
          expect(alb.plays, count);
          expect(alb.activeListening.inMilliseconds, count * 180000);
          expect(alb.artistName, count == 1 ? 'Artist 1' : 'Various Artists');
          // Every individual track artist is still counted independently!
          expect(summary.uniqueArtistsCount, count);
          expect(summary.topArtists, hasLength(count));
        }
      });

      test('Large multi-artist albums (10, 50, and 100 artists) group cleanly into 1 album via albumArtist, isCompilation, MBID, YT albumId, or shared artwork', () {
        // 10 artists with explicit Album Artist (Anime/Game OST)
        final tenArtistEvents = [
          for (var i = 1; i <= 10; i++)
            _ev(
              id: 'a10_$i',
              videoId: 'local_a10_$i',
              title: 'OST Track $i',
              artists: [ArtistRef(name: 'Vocalist $i')],
              albumName: 'Persona Reload OST',
              albumSource: AlbumMetadataSource.localAudioTag,
              albumArtist: 'Atlus Sound Team',
              trackNumber: i,
              startLocal: DateTime(2026, 12, 29, 10, i),
              activeMs: 150000,
            ),
        ];
        final s10 = AnalyticsEngine.computeSummary(
          allHistoryEvents: tenArtistEvents,
          timeframe: AnalyticsTimeframe.last7Days,
          nowLocal: nowLocal,
        );
        expect(s10.topAlbums, hasLength(1));
        expect(s10.topAlbums.first.albumName, 'Persona Reload OST');
        expect(s10.topAlbums.first.artistName, 'Atlus Sound Team');
        expect(s10.topAlbums.first.uniqueTracksPlayed, 10);
        expect(s10.topAlbums.first.activeListening.inMilliseconds, 1500000);
        expect(s10.topArtists, hasLength(10));

        // 50 artists compilation (`isCompilation: true`, ID-less)
        final fiftyArtistEvents = [
          for (var i = 1; i <= 50; i++)
            _ev(
              id: 'a50_$i',
              videoId: 'vid_comp_$i',
              title: 'Festival Song $i',
              artists: [ArtistRef(id: 'UC_FEST_$i', name: 'Band $i')],
              trackTableAlbumName: 'Summer Festival 2026',
              trackTableAlbumSource: AlbumMetadataSource.structuredTrackMeta,
              trackTableIsCompilation: true,
              startLocal: DateTime(
                2026,
                12,
                28,
                12,
                0,
              ).add(Duration(minutes: i)),
              activeMs: 120000,
            ),
        ];
        final s50 = AnalyticsEngine.computeSummary(
          allHistoryEvents: fiftyArtistEvents,
          timeframe: AnalyticsTimeframe.last7Days,
          nowLocal: nowLocal,
        );
        expect(s50.topAlbums, hasLength(1));
        expect(s50.topAlbums.first.albumName, 'Summer Festival 2026');
        expect(s50.topAlbums.first.artistName, 'Various Artists');
        expect(s50.topAlbums.first.uniqueTracksPlayed, 50);
        expect(s50.topAlbums.first.plays, 50);
        expect(s50.topAlbums.first.activeListening.inMilliseconds, 6000000);
        expect(s50.topArtists, hasLength(50));

        // 100 artists sharing MusicBrainz Album ID + multi-artist collab tracks (zero double-counting!)
        final hundredArtistEvents = [
          for (var i = 1; i <= 100; i++)
            _ev(
              id: 'a100_$i',
              videoId: 'local_mb_$i',
              title: 'Symphony Part $i',
              artists: [
                ArtistRef(name: 'Soloist $i'),
                ArtistRef(name: 'Orchestra $i'),
              ],
              albumName: 'Grand Anthology',
              albumSource: AlbumMetadataSource.localAudioTag,
              musicBrainzAlbumId: '12345678-aaaa-bbbb-cccc-1234567890ab',
              startLocal: DateTime(
                2026,
                12,
                27,
                8,
                0,
              ).add(Duration(minutes: i)),
              activeMs: 60000,
            ),
        ];
        final s100 = AnalyticsEngine.computeSummary(
          allHistoryEvents: hundredArtistEvents,
          timeframe: AnalyticsTimeframe.last7Days,
          nowLocal: nowLocal,
        );
        expect(s100.topAlbums, hasLength(1));
        expect(s100.topAlbums.first.albumName, 'Grand Anthology');
        expect(s100.topAlbums.first.artistName, 'Various Artists');
        expect(s100.topAlbums.first.uniqueTracksPlayed, 100);
        expect(s100.topAlbums.first.plays, 100);
        // Strictly 100 * 60_000 (NEVER 200 * 60_000 from 2 artists per track!)
        expect(s100.topAlbums.first.activeListening.inMilliseconds, 6000000);
        expect(s100.uniqueArtistsCount, 200);
      });

      test('Collab albums (overlapping artists or shared cover art) unify to 1 album, while independent same-named "Greatest Hits" stay strictly separate', () {
        final events = [
          // Collab album: Track 1 by A & B, Track 2 by B & A -> 1 album!
          _ev(
            id: 'col_1',
            videoId: 'vid_col_1',
            title: 'Duet 1',
            artists: const [
              ArtistRef(id: 'UC_A', name: 'Artist A'),
              ArtistRef(id: 'UC_B', name: 'Artist B'),
            ],
            trackTableAlbumName: 'Joint Tape',
            trackTableAlbumSource: AlbumMetadataSource.structuredTrackMeta,
            startLocal: DateTime(2026, 12, 30, 9, 0),
            activeMs: 180000,
          ),
          _ev(
            id: 'col_2',
            videoId: 'vid_col_2',
            title: 'Duet 2',
            artists: const [
              ArtistRef(id: 'UC_B', name: 'Artist B'),
              ArtistRef(id: 'UC_A', name: 'Artist A'),
            ],
            trackTableAlbumName: 'Joint Tape',
            trackTableAlbumSource: AlbumMetadataSource.structuredTrackMeta,
            startLocal: DateTime(2026, 12, 30, 9, 5),
            activeMs: 180000,
          ),
          // Shared Google artwork URL across 2 different artists -> 1 album!
          _ev(
            id: 'art_1',
            videoId: 'vid_art_1',
            title: 'OST Opening',
            artists: const [ArtistRef(id: 'UC_O1', name: 'Singer One')],
            trackTableAlbumName: 'Movie Score',
            trackTableAlbumSource: AlbumMetadataSource.structuredTrackMeta,
            thumbnailUrl: 'https://lh3.googleusercontent.com/SHARED_OST_HASH=w544-h544-l90-rj',
            startLocal: DateTime(2026, 12, 30, 9, 10),
            activeMs: 120000,
          ),
          _ev(
            id: 'art_2',
            videoId: 'vid_art_2',
            title: 'OST Ending',
            artists: const [ArtistRef(id: 'UC_O2', name: 'Singer Two')],
            trackTableAlbumName: 'Movie Score',
            trackTableAlbumSource: AlbumMetadataSource.structuredTrackMeta,
            thumbnailUrl: 'https://lh3.googleusercontent.com/SHARED_OST_HASH=w120-h120-l90-rj',
            startLocal: DateTime(2026, 12, 30, 9, 15),
            activeMs: 120000,
          ),
          // Independent "Greatest Hits" by 3 completely unrelated artists in flat folder -> 3 separate albums!
          for (var i = 1; i <= 3; i++)
            _ev(
              id: 'gh_$i',
              videoId: 'local_gh_$i',
              title: 'Hit $i',
              artists: [ArtistRef(name: 'Solo Star $i')],
              albumName: 'Greatest Hits',
              albumSource: AlbumMetadataSource.localAudioTag,
              localFolderPath: r'C:\Music\Downloads',
              localWatchedRootPath: r'C:\Music\Downloads',
              startLocal: DateTime(2026, 12, 30, 10, i),
              activeMs: 100000,
            ),
        ];

        final summary = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.last7Days,
          nowLocal: nowLocal,
        );

        final joint = summary.topAlbums.where(
          (a) => a.albumName == 'Joint Tape',
        );
        expect(joint, hasLength(1));
        expect(joint.first.activeListening.inMilliseconds, 360000);

        final movie = summary.topAlbums.where(
          (a) => a.albumName == 'Movie Score',
        );
        expect(movie, hasLength(1));
        expect(movie.first.artistName, 'Various Artists');
        expect(movie.first.activeListening.inMilliseconds, 240000);

        final greatestHits = summary.topAlbums
            .where((a) => a.albumName == 'Greatest Hits')
            .toList();
        expect(
          greatestHits,
          hasLength(3),
          reason: 'Independent Greatest Hits albums must stay strictly separate and never disappear or merge',
        );
        expect(greatestHits.map((a) => a.artistName).toSet(), {
          'Solo Star 1',
          'Solo Star 2',
          'Solo Star 3',
        });
      });

      test('Multi-disc folders (Disc 1 & Disc 2) merge into 1 album, while Standard vs Deluxe editions stay strictly separate', () {
        final events = [
          // Disc 1 & Disc 2 subfolders of the same multi-artist album
          _ev(
            id: 'd1',
            videoId: 'local_disc1_t1',
            title: 'Part I',
            artists: const [ArtistRef(name: 'Composer Alpha')],
            albumName: 'Chronicle Complete',
            albumSource: AlbumMetadataSource.localAudioTag,
            discNumber: 1,
            trackNumber: 1,
            localFolderPath: r'C:\Music\Chronicle Complete\Disc 1',
            localWatchedRootPath: r'C:\Music',
            startLocal: DateTime(2026, 12, 30, 11, 0),
            activeMs: 200000,
          ),
          _ev(
            id: 'd2',
            videoId: 'local_disc2_t1',
            title: 'Part II',
            artists: const [ArtistRef(name: 'Composer Beta')],
            albumName: 'Chronicle Complete',
            albumSource: AlbumMetadataSource.localAudioTag,
            discNumber: 2,
            trackNumber: 1,
            localFolderPath: r'C:\Music\Chronicle Complete\Disc 2',
            localWatchedRootPath: r'C:\Music',
            startLocal: DateTime(2026, 12, 30, 11, 5),
            activeMs: 220000,
          ),
          // Standard vs Deluxe editions of the same artist
          _ev(
            id: 'std',
            videoId: 'vid_std',
            title: 'Opening',
            artists: const [ArtistRef(id: 'UC_STAR', name: 'Star')],
            trackTableAlbumId: 'MPREb_MIDNIGHT_STD',
            trackTableAlbumName: 'Midnight',
            startLocal: DateTime(2026, 12, 30, 12, 0),
            activeMs: 180000,
          ),
          _ev(
            id: 'dlx',
            videoId: 'vid_dlx',
            title: 'Bonus Track',
            artists: const [ArtistRef(id: 'UC_STAR', name: 'Star')],
            trackTableAlbumId: 'MPREb_MIDNIGHT_DLX',
            trackTableAlbumName: 'Midnight (Deluxe)',
            startLocal: DateTime(2026, 12, 30, 12, 5),
            activeMs: 180000,
          ),
        ];

        final summary = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.last7Days,
          nowLocal: nowLocal,
        );

        final multiDisc = summary.topAlbums.where(
          (a) => a.albumName == 'Chronicle Complete',
        );
        expect(multiDisc, hasLength(1));
        expect(multiDisc.first.artistName, 'Various Artists');
        expect(multiDisc.first.activeListening.inMilliseconds, 420000);
        expect(multiDisc.first.uniqueTracksPlayed, 2);

        final editions = summary.topAlbums
            .where((a) => a.albumName.startsWith('Midnight'))
            .toList();
        expect(editions, hasLength(2));
        expect(editions.map((a) => a.albumName).toSet(), {
          'Midnight',
          'Midnight (Deluxe)',
        });
      });
    },
  );

  group('Audit #5 §3–§6 — Audio Tags, SQLite Zero-Disk-IO Join, Shared Library Grouping & Order-Independence', () {
    test('AudioTagReader extracts full MP3/FLAC album provenance tags and NEVER turns folder names into album titles when album tag is absent', () {
      final tempDir = Directory.systemTemp.createTempSync('sona_audit5_tags_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      // 1. Richly tagged MP3 (TPE1 != TPE2, TDRC, TPOS, TRCK, TCMP, MusicBrainz Album Id)
      final mp3Dir = Directory(p.join(tempDir.path, 'Cyberpunk OST', 'Disc 2'))
        ..createSync(recursive: true);
      final mp3File = File(p.join(mp3Dir.path, '04 - Neon Rain.mp3'))
        ..writeAsBytesSync(
          _buildId3v23Mp3(
            textFrames: const {
              'TIT2': 'Neon Rain',
              'TPE1': 'Track Singer',
              'TPE2': 'Various Artists',
              'TALB': 'Cyberpunk OST',
              'TDRC': '2024-11-01',
              'TPOS': '2/2',
              'TRCK': '4/12',
              'TCMP': '1',
            },
            txxxFrames: const {'MusicBrainz Album Id': 'mbid-cyberpunk-2024'},
          ),
        );

      final mp3Meta = readLocalAudioMetadata(mp3File.path);
      expect(mp3Meta.title, 'Neon Rain');
      expect(mp3Meta.artist, 'Track Singer');
      expect(mp3Meta.albumArtist, 'Various Artists');
      expect(mp3Meta.album, 'Cyberpunk OST');
      expect(mp3Meta.year, 2024);
      expect(mp3Meta.discNumber, 2);
      expect(mp3Meta.trackNumber, 4);
      expect(mp3Meta.isCompilation, isTrue);
      expect(mp3Meta.musicBrainzAlbumId, 'mbid-cyberpunk-2024');

      // 2. Untagged MP3 inside a named folder: album MUST be null (NEVER folder name!)
      final untaggedDir = Directory(
        p.join(tempDir.path, 'RandomDownloadsFolder'),
      )..createSync(recursive: true);
      final untaggedFile =
          File(p.join(untaggedDir.path, '01 - Singer - Loose Single.mp3'))
            ..writeAsBytesSync(
              _buildId3v23Mp3(textFrames: const {'TIT2': 'Loose Single'}),
            );
      final untaggedMeta = readLocalAudioMetadata(untaggedFile.path);
      expect(untaggedMeta.title, 'Loose Single');
      expect(untaggedMeta.album, isNull);

      // 3. Richly tagged FLAC (Vorbis comments)
      final flacFile = File(p.join(mp3Dir.path, '05 - Lossless.flac'))
        ..writeAsBytesSync(
          _buildFlacWithVorbisComments(const {
            'TITLE': 'Lossless Dream',
            'ARTIST': 'Flac Soloist',
            'ALBUMARTIST': 'Composer Collective',
            'ALBUM': 'Winter Selection',
            'DATE': '2025',
            'DISCNUMBER': '1/2',
            'TRACKNUMBER': '5/10',
            'COMPILATION': '0',
            'MUSICBRAINZ_ALBUMID': 'mbid-winter-2025',
          }),
        );
      final flacMeta = readLocalAudioMetadata(flacFile.path);
      expect(flacMeta.title, 'Lossless Dream');
      expect(flacMeta.artist, 'Flac Soloist');
      expect(flacMeta.albumArtist, 'Composer Collective');
      expect(flacMeta.album, 'Winter Selection');
      expect(flacMeta.year, 2025);
      expect(flacMeta.discNumber, 1);
      expect(flacMeta.trackNumber, 5);
      expect(flacMeta.isCompilation, isFalse);
      expect(flacMeta.musicBrainzAlbumId, 'mbid-winter-2025');
    });

    test('SQLite AnalyticsDao joins local_music_tracks without disk I/O, respects per-account cachedSidebarPlaylists, and matches LocalMusicState.groupTracksByAlbum', () async {
      final db = await AppDatabase.openInMemory();
      addTearDown(db.close);

      final localDao = LocalMusicDao(db);
      final sessionDao = ListeningSessionDao(db);
      final trackDao = TrackDao(db);
      final nowMs = nowLocal.toUtc().millisecondsSinceEpoch;

      // Seed local_music_tracks (pointing to non-existent paths -> proves ZERO disk I/O!)
      final localTracks = [
        LocalMusicTrack(
          videoId: 'local_ws_1',
          filePath: r'C:\NonExistent\Winter Selection\Disc 1\01.mp3',
          folderPath: r'C:\NonExistent',
          title: 'Snowfall',
          artist: 'Artist One',
          album: 'Winter Selection',
          albumArtist: 'Various Artists',
          year: 2025,
          discNumber: 1,
          trackNumber: 1,
          isCompilation: true,
          musicBrainzAlbumId: 'mbid-ws-2025',
          durationMs: 180000,
          addedAtMs: nowMs,
        ),
        LocalMusicTrack(
          videoId: 'local_ws_2',
          filePath: r'C:\NonExistent\Winter Selection\Disc 2\01.mp3',
          folderPath: r'C:\NonExistent',
          title: 'Blizzard',
          artist: 'Artist Two',
          album: 'Winter Selection',
          albumArtist: 'Various Artists',
          year: 2025,
          discNumber: 2,
          trackNumber: 1,
          isCompilation: true,
          musicBrainzAlbumId: 'mbid-ws-2025',
          durationMs: 200000,
          addedAtMs: nowMs,
        ),
        LocalMusicTrack(
          videoId: 'local_ws_3',
          filePath: r'C:\NonExistent\Winter Selection\Disc 2\02.mp3',
          folderPath: r'C:\NonExistent',
          title: 'Thaw',
          artist: 'Artist Three',
          album: 'Winter Selection',
          albumArtist: 'Various Artists',
          year: 2025,
          discNumber: 2,
          trackNumber: 2,
          isCompilation: true,
          musicBrainzAlbumId: 'mbid-ws-2025',
          durationMs: 210000,
          addedAtMs: nowMs,
        ),
      ];
      await localDao.upsertTracks(localTracks);

      // Seed a same-named playlist "Winter Selection" on acc_a AND acc_b!
      for (final acc in ['acc_a', 'acc_b']) {
        await db.db.insert('settings', {
          'key': 'cachedSidebarPlaylists.$acc',
          'value_json': jsonEncode([
            {'id': 'VLPL_$acc', 'title': 'Winter Selection'},
          ]),
          'updated_at_ms': nowMs,
          'deleted': 0,
          'device_id': 'dev_1',
        });
      }

      // Record historical plays via AnalyticsTracker even when playlistTitle == "Winter Selection"
      final tracker = AnalyticsTracker(
        sessionDao: sessionDao,
        trackDao: trackDao,
        deviceId: 'dev_1',
        appVersion: '1.5.2',
        activeAccountId: () => 'acc_a',
        activePlaylistContext: () =>
            (playlistId: null, playlistTitle: 'Winter Selection'),
        now: () => nowLocal,
      );
      for (var i = 0; i < localTracks.length; i++) {
        final lt = localTracks[i];
        final tStart = nowMs - (3 - i) * 600000;
        await trackDao.upsertTrack(lt.toTrack());
        await sessionDao.insertCompletedSession(
          ListeningSessionRecord(
            id: 'sess_ws_$i',
            accountId: 'acc_a',
            provider: 'youtubeMusic',
            deviceId: 'dev_1',
            videoId: lt.videoId,
            title: lt.title,
            artistLabel: lt.artist,
            // Simulate historical play_event that had NO album_id & same-named playlistTitle!
            albumName: 'Winter Selection',
            playlistTitle: 'Winter Selection',
            startedAtMs: tStart,
            endedAtMs: tStart + lt.durationMs,
            activeMs: lt.durationMs,
            trackDurationMs: lt.durationMs,
            outcome: PlayEventOutcome.completed,
            offline: true,
            source: AnalyticsSource.download,
            appVersion: '1.5.2',
            createdAtMs: tStart,
            updatedAtMs: tStart + lt.durationMs,
          ),
        );
      }
      // Ensure tracker itself doesn't crash on dispose
      await tracker.dispose();

      final analyticsDao = AnalyticsDao(
        db,
        now: () => nowLocal,
        knownAccountPlaylists: () =>
            (accountId: 'acc_a', titles: {'Winter Selection'}),
      );

      final summary = await analyticsDao
          .forAccount('acc_a')
          .loadSummary(timeframe: AnalyticsTimeframe.allTime);

      expect(summary.topAlbums, hasLength(1));
      expect(summary.topAlbums.first.albumName, 'Winter Selection');
      expect(summary.topAlbums.first.artistName, 'Various Artists');
      expect(summary.topAlbums.first.uniqueTracksPlayed, 3);
      expect(summary.topAlbums.first.plays, 3);
      expect(summary.topAlbums.first.activeListening.inMilliseconds, 590000);
      expect(summary.uniqueArtistsCount, 3);

      // Shared Library grouping MUST produce the EXACT same single album!
      final libraryGroups = TrackMetadataResolver.groupLocalMusicAlbums(
        localTracks,
      );
      expect(libraryGroups, hasLength(1));
      expect(libraryGroups.first.albumName, 'Winter Selection');
      expect(libraryGroups.first.artistName, 'Various Artists');
      expect(libraryGroups.first.tracks.map((t) => t.videoId).toList(), [
        'local_ws_1',
        'local_ws_2',
        'local_ws_3',
      ]);
      expect(libraryGroups.first.albumKey, summary.topAlbums.first.albumKey);
    });

    test('LocalMusicState rescan triggers AnalyticsState.invalidateMetadataCache when local tags change', () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'sona_audit5_rescan_',
      );
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final mp3Path = p.join(tempDir.path, '01 - Test.mp3');
      File(mp3Path).writeAsBytesSync(
        _buildId3v23Mp3(
          textFrames: const {
            'TIT2': 'Snowfall',
            'TPE1': 'Hana',
            'TALB': 'Winter Selection',
          },
        ),
      );

      final db = await AppDatabase.openInMemory();
      addTearDown(db.close);
      final localDao = LocalMusicDao(db);
      final settings = SettingsState(
        auth: SapisidHashAuth(store: InMemoryCredentialStore()),
        settingsStore: InMemorySettingsStore(),
      );
      addTearDown(settings.dispose);

      final analytics = AnalyticsState(now: () => nowLocal);
      addTearDown(analytics.dispose);
      analytics.attachDatabase(
        database: db,
        analyticsDao: AnalyticsDao(db, now: () => nowLocal),
        trackDao: TrackDao(db),
      );
      await analytics.refresh();
      final revBefore = analytics.statsRevision;

      final localMusic = LocalMusicState(
        settings: settings,
        useIsolate: false,
        onMetadataChanged: () =>
            analytics.invalidateMetadataCache(triggerRefresh: false),
      );
      addTearDown(localMusic.dispose);
      localMusic.attachDao(localDao);

      await localMusic.addFolder(tempDir.path);
      expect(localMusic.tracks, hasLength(1));
      expect(localMusic.tracks.first.album, 'Winter Selection');
      expect(analytics.statsRevision, greaterThan(revBefore));
    });

    test('Strict order-independence: forward, reversed, and shuffled event orders produce identical album & track statistics', () {
      final baseEvents = [
        // 1. Local Winter Selection + same-named playlist
        _ev(
          id: 'ord_ws_1',
          accountId: 'acc_1',
          videoId: 'local_ord_ws_1',
          title: 'Snowfall',
          artists: const [ArtistRef(name: 'Hana')],
          albumName: 'Winter Selection',
          albumSource: AlbumMetadataSource.localAudioTag,
          localFolderPath: r'C:\Music\Winter Selection',
          localWatchedRootPath: r'C:\Music',
          startLocal: DateTime(2026, 12, 30, 10, 0),
          activeMs: 180000,
        ),
        // 2. 4-artist OST compilation
        for (var i = 1; i <= 4; i++)
          _ev(
            id: 'ord_ost_$i',
            accountId: 'acc_1',
            videoId: 'local_ord_ost_$i',
            title: 'OST $i',
            artists: [ArtistRef(name: 'OST Artist $i')],
            albumName: 'Grand OST',
            albumSource: AlbumMetadataSource.localAudioTag,
            isCompilation: true,
            startLocal: DateTime(2026, 12, 30, 11, i),
            activeMs: 150000,
          ),
        // 3. Two independent Greatest Hits
        _ev(
          id: 'ord_gh_1',
          accountId: 'acc_1',
          videoId: 'vid_gh_1',
          title: 'Hit A',
          artists: const [ArtistRef(id: 'UC_GH_A', name: 'Star A')],
          trackTableAlbumName: 'Greatest Hits',
          trackTableAlbumSource: AlbumMetadataSource.structuredTrackMeta,
          startLocal: DateTime(2026, 12, 30, 12, 0),
          activeMs: 140000,
        ),
        _ev(
          id: 'ord_gh_2',
          accountId: 'acc_1',
          videoId: 'vid_gh_2',
          title: 'Hit B',
          artists: const [ArtistRef(id: 'UC_GH_B', name: 'Star B')],
          trackTableAlbumName: 'Greatest Hits',
          trackTableAlbumSource: AlbumMetadataSource.structuredTrackMeta,
          startLocal: DateTime(2026, 12, 30, 12, 5),
          activeMs: 140000,
        ),
        // 4. Polluted legacy Catch Catch -> energetic
        _ev(
          id: 'ord_catch',
          accountId: 'acc_1',
          videoId: 'sjtyqmA-pH4',
          title: 'Catch Catch',
          artists: const [ArtistRef(id: 'UC_YENA', name: 'YENA')],
          trackTableAlbumName: 'energetic',
          playlistTitle: 'energetic',
          startLocal: DateTime(2026, 12, 30, 13, 0),
          activeMs: 120000,
        ),
      ];

      final playlists = const {
        'acc_1': {'Winter Selection', 'energetic'},
      };

      String fingerprint(AnalyticsSummary s) {
        final albums = s.topAlbums
            .map(
              (a) =>
                  '${a.albumKey}|${a.albumName}|${a.artistName}|${a.plays}|${a.activeListening.inMilliseconds}|${a.uniqueTracksPlayed}',
            )
            .join(';');
        final tracks = s.topTracks
            .map(
              (t) =>
                  '${t.videoId}|${t.title}|${t.plays}|${t.activeListening.inMilliseconds}',
            )
            .join(';');
        return '${s.plays}|${s.activeListening.inMilliseconds}|${s.uniqueArtistsCount}|$albums|$tracks';
      }

      final baseline = fingerprint(
        AnalyticsEngine.computeSummary(
          allHistoryEvents: baseEvents,
          timeframe: AnalyticsTimeframe.last7Days,
          nowLocal: nowLocal,
          knownPlaylistTitlesByAccount: playlists,
        ),
      );

      final reversed = fingerprint(
        AnalyticsEngine.computeSummary(
          allHistoryEvents: baseEvents.reversed.toList(),
          timeframe: AnalyticsTimeframe.last7Days,
          nowLocal: nowLocal,
          knownPlaylistTitlesByAccount: playlists,
        ),
      );
      expect(reversed, baseline);

      for (var seed = 1; seed <= 5; seed++) {
        final shuffled = List<EnrichedPlayEvent>.of(baseEvents)
          ..shuffle(math.Random(seed * 997));
        final got = fingerprint(
          AnalyticsEngine.computeSummary(
            allHistoryEvents: shuffled,
            timeframe: AnalyticsTimeframe.last7Days,
            nowLocal: nowLocal,
            knownPlaylistTitlesByAccount: playlists,
          ),
        );
        expect(got, baseline, reason: 'Failed determinism for seed $seed');
      }
    });

    test('Embedded local cover hash merges multi-artist local tracks even inside a flat folder, and SQLite multi-account isolation prevents cross-account playlist interference', () async {
      final db = await AppDatabase.openInMemory();
      addTearDown(db.close);
      final sessionDao = ListeningSessionDao(db);
      final localDao = LocalMusicDao(db);
      final nowMs = nowLocal.toUtc().millisecondsSinceEpoch;

      await localDao.upsertTracks([
        LocalMusicTrack(
          videoId: 'local_cov_1',
          filePath: r'C:\Music\Downloads\track1.mp3',
          folderPath: r'C:\Music\Downloads',
          title: 'Dawn',
          artist: 'Composer One',
          album: 'Shared Cover OST',
          coverPath: r'C:\Cache\local_covers\cover_abcdef0123456789.jpg',
          durationMs: 150000,
          addedAtMs: nowMs,
        ),
        LocalMusicTrack(
          videoId: 'local_cov_2',
          filePath: r'C:\Music\Downloads\track2.mp3',
          folderPath: r'C:\Music\Downloads',
          title: 'Dusk',
          artist: 'Composer Two',
          album: 'Shared Cover OST',
          coverPath: r'C:\Cache\local_covers\cover_abcdef0123456789.jpg',
          durationMs: 160000,
          addedAtMs: nowMs,
        ),
      ]);

      await db.db.insert('settings', {
        'key': 'cachedSidebarPlaylists.acc_b',
        'value_json': jsonEncode([
          {'id': 'VLPL_B_1', 'title': 'Legacy Album'},
        ]),
        'updated_at_ms': nowMs,
        'deleted': 0,
        'device_id': 'dev_1',
      });
      await db.db.insert('tracks', {
        'video_id': 'vid_legacy_a',
        'title': 'Old Song',
        'artists_json': jsonEncode([
          {'id': 'UC_OLD_A', 'name': 'Old Artist'},
        ]),
        'album_json': jsonEncode({'id': null, 'name': 'Legacy Album'}),
        'duration_ms': 180000,
        'thumbnails_json': '[]',
        'first_seen_ms': nowMs,
        'updated_at_ms': nowMs,
        'deleted': 0,
        'device_id': 'dev_1',
      });

      for (final rec in [
        ListeningSessionRecord(
          id: 's_cov_1',
          accountId: 'acc_a',
          provider: 'youtubeMusic',
          deviceId: 'dev_1',
          videoId: 'local_cov_1',
          title: 'Dawn',
          artistLabel: 'Composer One',
          albumName: 'Shared Cover OST',
          startedAtMs: nowMs - 600000,
          endedAtMs: nowMs - 450000,
          activeMs: 150000,
          trackDurationMs: 150000,
          outcome: PlayEventOutcome.completed,
          offline: true,
          source: AnalyticsSource.download,
          appVersion: '1.5.2',
          createdAtMs: nowMs - 600000,
          updatedAtMs: nowMs - 450000,
        ),
        ListeningSessionRecord(
          id: 's_cov_2',
          accountId: 'acc_a',
          provider: 'youtubeMusic',
          deviceId: 'dev_1',
          videoId: 'local_cov_2',
          title: 'Dusk',
          artistLabel: 'Composer Two',
          albumName: 'Shared Cover OST',
          startedAtMs: nowMs - 400000,
          endedAtMs: nowMs - 240000,
          activeMs: 160000,
          trackDurationMs: 160000,
          outcome: PlayEventOutcome.completed,
          offline: true,
          source: AnalyticsSource.download,
          appVersion: '1.5.2',
          createdAtMs: nowMs - 400000,
          updatedAtMs: nowMs - 240000,
        ),
        ListeningSessionRecord(
          id: 's_leg_a',
          accountId: 'acc_a',
          provider: 'youtubeMusic',
          deviceId: 'dev_1',
          videoId: 'vid_legacy_a',
          title: 'Old Song',
          artistLabel: 'Old Artist',
          startedAtMs: nowMs - 200000,
          endedAtMs: nowMs - 20000,
          activeMs: 180000,
          trackDurationMs: 180000,
          outcome: PlayEventOutcome.completed,
          offline: false,
          source: AnalyticsSource.home,
          appVersion: '1.5.2',
          createdAtMs: nowMs - 200000,
          updatedAtMs: nowMs - 20000,
        ),
      ]) {
        await sessionDao.insertCompletedSession(rec);
      }

      final dao = AnalyticsDao(
        db,
        now: () => nowLocal,
        knownAccountPlaylists: () =>
            (accountId: 'acc_b', titles: {'Legacy Album'}),
      );
      final summaryA = await dao
          .forAccount('acc_a')
          .loadSummary(timeframe: AnalyticsTimeframe.allTime);

      expect(summaryA.topAlbums.map((a) => a.albumName).toSet(), {
        'Shared Cover OST',
        'Legacy Album',
      });
      final sharedCov = summaryA.topAlbums.firstWhere(
        (a) => a.albumName == 'Shared Cover OST',
      );
      expect(sharedCov.artistName, 'Various Artists');
      expect(sharedCov.uniqueTracksPlayed, 2);
      expect(sharedCov.activeListening.inMilliseconds, 310000);
    });

    testWidgets(
      'Widget test: Top Albums section renders both "Winter Selection" (with same-named playlist) and 3-artist "Arcane Soundtrack" as 1 card each',
      (tester) async {
        final events = [
          _ev(
            id: 'ui_ws_1',
            videoId: 'local_ui_ws_1',
            title: 'Snowfall',
            artists: const [ArtistRef(name: 'Hana')],
            albumName: 'Winter Selection',
            localAlbumTag: 'Winter Selection',
            startLocal: DateTime(2026, 12, 30, 10, 0),
            activeMs: 240000,
          ),
          for (var i = 1; i <= 3; i++)
            _ev(
              id: 'ui_ost_$i',
              videoId: 'local_ui_ost_$i',
              title: 'OST Track $i',
              artists: [ArtistRef(name: 'OST Artist $i')],
              albumName: 'Arcane Soundtrack',
              localAlbumTag: 'Arcane Soundtrack',
              isCompilation: true,
              startLocal: DateTime(2026, 12, 30, 11, i),
              activeMs: 180000,
            ),
        ];

        final summary = AnalyticsEngine.computeSummary(
          allHistoryEvents: events,
          timeframe: AnalyticsTimeframe.last7Days,
          nowLocal: nowLocal,
          knownPlaylistTitles: const {'Winter Selection'},
        );

        final db = await tester.runAsync(() => AppDatabase.openInMemory());
        expect(db, isNotNull);
        final client = MockClient((_) async => http.Response('{}', 200));
        final app = AppState(
          uiMode: UiMode.real,
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          httpClient: client,
          audioEngine: FakeAudioEngine(),
          database: db,
        );
        await tester.runAsync(() => app.init());
        addTearDown(() async {
          app.dispose();
          client.close();
          await db!.close();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: SingleChildScrollView(
                child: TopAlbumsShelfCard(
                  appState: app,
                  albums: summary.topAlbums,
                  strings: AppStrings.en,
                  accentColor: const Color(0xFFFF4D6D),
                  onOpenAlbum: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Winter Selection'), findsOneWidget);
        expect(find.text('Arcane Soundtrack'), findsOneWidget);
        expect(find.text('Various Artists'), findsOneWidget);
      },
    );
  });
}
