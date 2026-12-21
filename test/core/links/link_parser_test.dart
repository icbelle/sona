import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/core/links/link_parser.dart';
import 'package:ytmusic_client/core/links/link_resolver.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/track_dao.dart';
import 'package:ytmusic_client/core/util/util.dart';

void main() {
  group('LinkParser & LinkResolver', () {
    test(
      'parses music.youtube.com, youtube.com, youtu.be, shorts, and timestamps',
      () {
        final ytmWatch = LinkParser.parse(
          'https://music.youtube.com/watch?v=RAut3N1uZul&list=RDAMVMRAut3N1uZul&t=90',
        );
        expect(ytmWatch.kind, ParsedLinkKind.track);
        expect(ytmWatch.videoId, 'RAut3N1uZul');
        expect(ytmWatch.playlistId, 'RDAMVMRAut3N1uZul');
        expect(ytmWatch.startPosition, const Duration(seconds: 90));

        final compoundTs = LinkParser.parse(
          'https://www.youtube.com/watch?v=RAut3N1uZul&t=1m30s',
        );
        expect(compoundTs.kind, ParsedLinkKind.track);
        expect(compoundTs.startPosition, const Duration(seconds: 90));

        final shortUrl = LinkParser.parse('https://youtu.be/YcxhmHEykPg?t=45');
        expect(shortUrl.kind, ParsedLinkKind.track);
        expect(shortUrl.videoId, 'YcxhmHEykPg');
        expect(shortUrl.startPosition, const Duration(seconds: 45));

        final shorts = LinkParser.parse(
          'https://youtube.com/shorts/abcdefghijk',
        );
        expect(shorts.kind, ParsedLinkKind.track);
        expect(shorts.videoId, 'abcdefghijk');

        final rawId = LinkParser.parse('RAut3N1uZul');
        expect(rawId.kind, ParsedLinkKind.track);
        expect(rawId.videoId, 'RAut3N1uZul');
        expect(
          rawId.normalizedUrl,
          'https://music.youtube.com/watch?v=RAut3N1uZul',
        );
      },
    );

    test(
      'parses playlist, channel, browse, and rejects invalid/non-YT URLs',
      () {
        final playlist = LinkParser.parse(
          'https://music.youtube.com/playlist?list=PL4fGSI1pDJn5kI81J1fYWK5eZRl1zJ5kM',
        );
        expect(playlist.kind, ParsedLinkKind.playlist);
        expect(playlist.playlistId, 'PL4fGSI1pDJn5kI81J1fYWK5eZRl1zJ5kM');

        final channel = LinkParser.parse(
          'https://music.youtube.com/channel/UC_9-kyTW8ZkZNDHQJ6FgpwQ',
        );
        expect(channel.kind, ParsedLinkKind.channel);
        expect(channel.browseId, 'UC_9-kyTW8ZkZNDHQJ6FgpwQ');

        final browse = LinkParser.parse(
          'https://music.youtube.com/browse/MPREb_12345',
        );
        expect(browse.kind, ParsedLinkKind.browse);
        expect(browse.browseId, 'MPREb_12345');

        final empty = LinkParser.parse('   ');
        expect(empty.kind, ParsedLinkKind.unsupported);

        final foreign = LinkParser.parse(
          'https://example.com/watch?v=RAut3N1uZul',
        );
        expect(foreign.kind, ParsedLinkKind.unsupported);
      },
    );

    test('LinkResolver resolves playlist tracks via InnerTube next fallback to VL browse', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/next')) {
          return http.Response('{}', 200);
        }
        if (request.url.path.endsWith('/browse')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['browseId'], 'VLPL_TEST_123');
          return http.Response(
            jsonEncode({
              'contents': {
                'twoColumnBrowseResultsRenderer': {
                  'secondaryContents': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          'musicPlaylistShelfRenderer': {
                            'contents': [
                              {
                                'musicResponsiveListItemRenderer': {
                                  'playlistItemData': {
                                    'videoId': 'v_pl_track1',
                                  },
                                  'flexColumns': [
                                    {
                                      'musicResponsiveListItemFlexColumnRenderer':
                                          {
                                            'text': {
                                              'runs': [
                                                {'text': 'Playlist Track One'},
                                              ],
                                            },
                                          },
                                    },
                                    {
                                      'musicResponsiveListItemFlexColumnRenderer':
                                          {
                                            'text': {
                                              'runs': [
                                                {'text': 'Artist P'},
                                              ],
                                            },
                                          },
                                    },
                                  ],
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
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final resolver = LinkResolver(
        browseAdapter: BrowseAdapter(
          InnerTubeClient(
            httpClient: mockClient,
            config: AppConfig(),
            auth: SapisidHashAuth(store: InMemoryCredentialStore()),
            credentialStore: InMemoryCredentialStore(),
          ),
        ),
      );

      final parsed = LinkParser.parse(
        'https://music.youtube.com/playlist?list=PL_TEST_123',
      );
      final target = await resolver.resolve(parsed);
      expect(target.isPlaylist, isTrue);
      expect(target.playlistTracks, hasLength(1));
      expect(target.playlistTracks.single.videoId, 'v_pl_track1');
      expect(target.playlistTracks.single.title, 'Playlist Track One');
    });

    test('LinkResolver resolves MPREb album browse links and enriches header artwork/artist', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/browse')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['browseId'], 'MPREb_album_test');
          return http.Response(
            jsonEncode({
              'contents': {
                'twoColumnBrowseResultsRenderer': {
                  'tabs': [
                    {
                      'tabRenderer': {
                        'content': {
                          'sectionListRenderer': {
                            'contents': [
                              {
                                'musicResponsiveHeaderRenderer': {
                                  'title': {
                                    'runs': [
                                      {'text': 'Across the Bay'},
                                    ],
                                  },
                                  'straplineTextOne': {
                                    'runs': [
                                      {'text': 'Skyline'},
                                    ],
                                  },
                                  'thumbnail': {
                                    'musicThumbnailRenderer': {
                                      'thumbnail': {
                                        'thumbnails': [
                                          {
                                            'url':
                                                'https://img.example/alb.jpg',
                                            'width': 544,
                                            'height': 544,
                                          },
                                        ],
                                      },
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
                  'secondaryContents': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          'musicShelfRenderer': {
                            'contents': [
                              {
                                'musicResponsiveListItemRenderer': {
                                  'playlistItemData': {
                                    'videoId': 'T_xFn0YWJ34',
                                  },
                                  'flexColumns': [
                                    {
                                      'musicResponsiveListItemFlexColumnRenderer':
                                          {
                                            'text': {
                                              'runs': [
                                                {'text': 'Across the Bay'},
                                              ],
                                            },
                                          },
                                    },
                                  ],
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
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final resolver = LinkResolver(
        browseAdapter: BrowseAdapter(
          InnerTubeClient(
            httpClient: mockClient,
            config: AppConfig(),
            auth: SapisidHashAuth(store: InMemoryCredentialStore()),
            credentialStore: InMemoryCredentialStore(),
          ),
        ),
      );

      final parsed = LinkParser.parse(
        'https://music.youtube.com/browse/MPREb_album_test',
      );
      final target = await resolver.resolve(parsed);
      expect(target.isPlaylist, isTrue);
      expect(target.playlistTracks, hasLength(1));
      final track = target.playlistTracks.single;
      expect(track.videoId, 'T_xFn0YWJ34');
      expect(track.artistLabel, 'Skyline');
      expect(track.thumbnails.single.url, 'https://img.example/alb.jpg');
    });

    test('lossless v3 -> v4 SQLite migration adds lyrics_cache.instrumental and palette_cache', () async {
      final tempDir = await Directory.systemTemp.createTemp('ytm_v3_v4_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
      final dbPath = p.join(tempDir.path, 'phase5_v3.db');
      AppDatabase.ensureFfiInitialized();

      const devId = '019000000000700080000000000000v3';
      final rawV3 = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 3,
          singleInstance: false,
          onCreate: (db, version) async {
            await db.execute(
              'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);',
            );
            await db.execute('''
              CREATE TABLE tracks (
                video_id TEXT PRIMARY KEY,
                title TEXT NOT NULL,
                artists_json TEXT NOT NULL,
                album_json TEXT,
                duration_ms INTEGER NOT NULL,
                thumbnails_json TEXT,
                explicit INTEGER NOT NULL DEFAULT 0,
                video_type TEXT,
                loudness_db REAL,
                loudness_per_format INTEGER NOT NULL DEFAULT 0,
                first_seen_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL,
                deleted INTEGER NOT NULL DEFAULT 0,
                device_id TEXT NOT NULL
              );
            ''');
            await db.execute('''
              CREATE TABLE play_events (
                id TEXT PRIMARY KEY,
                video_id TEXT NOT NULL,
                title_snapshot TEXT NOT NULL,
                artist_snapshot TEXT,
                started_at_ms INTEGER NOT NULL,
                ended_at_ms INTEGER,
                active_ms INTEGER NOT NULL DEFAULT 0,
                track_duration_ms INTEGER NOT NULL DEFAULT 0,
                source TEXT NOT NULL,
                offline INTEGER NOT NULL DEFAULT 0,
                outcome TEXT,
                device_id TEXT NOT NULL,
                app_version TEXT NOT NULL,
                created_at_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL,
                synced_at_ms INTEGER
              );
            ''');
            await db.execute('''
              CREATE TABLE lyrics_cache (
                video_id TEXT PRIMARY KEY,
                provider TEXT NOT NULL,
                synced INTEGER NOT NULL,
                lrc TEXT,
                plain TEXT,
                fetched_at_ms INTEGER NOT NULL
              );
            ''');
            await db.insert('meta', {'key': 'device_id', 'value': devId});
            await db.insert('play_events', {
              'id': generateUuidV7Hex32(),
              'video_id': 'v_v3_keep',
              'title_snapshot': 'Preserved V3 Play',
              'artist_snapshot': 'Artist',
              'started_at_ms': 1000,
              'ended_at_ms': 31000,
              'active_ms': 30000,
              'track_duration_ms': 180000,
              'source': 'home',
              'offline': 0,
              'outcome': 'completed',
              'device_id': devId,
              'app_version': '1.0.0',
              'created_at_ms': 1000,
              'updated_at_ms': 31000,
              'synced_at_ms': 32000,
            });
            await db.insert('lyrics_cache', {
              'video_id': 'v_v3_keep',
              'provider': 'lrclib',
              'synced': 0,
              'lrc': null,
              'plain': 'Old cached plain lyrics',
              'fetched_at_ms': 5000,
            });
          },
        ),
      );
      await rawV3.close();

      final upgraded = await AppDatabase.openFile(dbPath);
      addTearDown(upgraded.close);

      expect(upgraded.version, AppDatabase.schemaVersion);
      expect(upgraded.deviceId, devId);

      final playRows = await upgraded.db.query('play_events');
      expect(playRows, hasLength(1));
      expect(playRows.first['synced_at_ms'], 32000);

      final lyricsRows = await upgraded.db.query('lyrics_cache');
      expect(lyricsRows, hasLength(1));
      expect(lyricsRows.first['instrumental'], 0);
      expect(lyricsRows.first['plain'], 'Old cached plain lyrics');

      final tables = await upgraded.db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'palette_cache'",
      );
      expect(tables, hasLength(1));
      expect(await TrackDao(upgraded).countTracks(), 0);
    });
  });
}
