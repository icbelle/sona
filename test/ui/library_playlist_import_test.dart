import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/screens/library_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';

import '../helpers/fake_audio_engine.dart';

String _spotifyPlaylistEmbedFixture() {
  final payload = jsonEncode({
    'props': {
      'pageProps': {
        'state': {
          'data': {
            'entity': {
              'type': 'playlist',
              'name': 'Road Trip Vibes',
              'subtitle': 'Spotify',
              'visualIdentity': {'image': []},
              'trackList': [
                {
                  'title': 'Midnight City',
                  'subtitle': 'M83',
                  'duration': 243000,
                },
                {
                  'title': 'Unmatched Rare B-Side',
                  'subtitle': 'Unknown',
                  'duration': 180000,
                },
              ],
            },
          },
        },
      },
    },
  });
  return '<html><body>'
      '<script id="__NEXT_DATA__" type="application/json">$payload</script>'
      '</body></html>';
}

http.Response _utf8Json(Object payload) => http.Response.bytes(
  utf8.encode(jsonEncode(payload)),
  200,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

Future<AppState> _buildAuthenticatedAppState({
  List<Map<String, dynamic>> playlistsJson = const [],
}) async {
  final credStore = InMemoryCredentialStore();
  final auth = SapisidHashAuth(store: credStore);
  await auth.importCookieHeader('SAPISID=test_sapisid; SID=test_sid');

  final mockHttp = MockClient((req) async {
    if (req.url.host == 'open.spotify.com') {
      return http.Response(_spotifyPlaylistEmbedFixture(), 200);
    }
    if (req.url.path.endsWith('/browse')) {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      if (body['browseId'] == 'FEmusic_liked_playlists') {
        return _utf8Json({
          'contents': {
            'singleColumnBrowseResultsRenderer': {
              'tabs': [
                {
                  'tabRenderer': {
                    'content': {
                      'sectionListRenderer': {
                        'contents': [
                          {
                            'gridRenderer': {'items': playlistsJson},
                          },
                        ],
                      },
                    },
                  },
                },
              ],
            },
          },
        });
      }
      return http.Response('{}', 200);
    }
    if (req.url.path.endsWith('/search')) {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final q = (body['query'] as String? ?? '').toLowerCase();
      if (q.contains('midnight city')) {
        return _utf8Json({
          'contents': {
            'tabbedSearchResultsRenderer': {
              'tabs': [
                {
                  'tabRenderer': {
                    'content': {
                      'sectionListRenderer': {
                        'contents': [
                          {
                            'musicShelfRenderer': {
                              'title': {
                                'runs': [
                                  {'text': 'Songs'},
                                ],
                              },
                              'contents': [
                                {
                                  'musicResponsiveListItemRenderer': {
                                    'playlistItemData': {
                                      'videoId': 'dX3k_QDnzHE',
                                    },
                                    'flexColumns': [
                                      {
                                        'musicResponsiveListItemFlexColumnRenderer':
                                            {
                                              'text': {
                                                'runs': [
                                                  {
                                                    'text': 'Midnight City',
                                                    'navigationEndpoint': {
                                                      'watchEndpoint': {
                                                        'videoId':
                                                            'dX3k_QDnzHE',
                                                      },
                                                    },
                                                  },
                                                ],
                                              },
                                            },
                                      },
                                      {
                                        'musicResponsiveListItemFlexColumnRenderer':
                                            {
                                              'text': {
                                                'runs': [
                                                  {'text': 'Song'},
                                                  {'text': ' • '},
                                                  {'text': 'M83'},
                                                  {'text': ' • '},
                                                  {'text': '4:03'},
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
              ],
            },
          },
        });
      }
      return http.Response('{}', 200);
    }
    if (req.url.path.endsWith('/playlist/create')) {
      return http.Response(
        jsonEncode({
          'playlistId': 'PL_NEW_IMPORTED',
          'status': 'STATUS_SUCCEEDED',
        }),
        200,
      );
    }
    if (req.url.path.endsWith('/browse/edit_playlist')) {
      return http.Response(jsonEncode({'status': 'STATUS_SUCCEEDED'}), 200);
    }
    return http.Response('{}', 200);
  });

  final db = await AppDatabase.openInMemory();
  final appState = AppState(
    uiMode: UiMode.real,
    credentialStore: credStore,
    settingsStore: InMemorySettingsStore(),
    database: db,
    httpClient: mockHttp,
    audioEngine: FakeAudioEngine(),
  );
  await appState.init();
  await appState.library.refreshPlaylists();
  return appState;
}

Map<String, dynamic> _playlistGridItem(String id, String title) => {
  'musicTwoRowItemRenderer': {
    'title': {
      'runs': [
        {'text': title},
      ],
    },
    'subtitle': {
      'runs': [
        {'text': 'Playlist · 12 songs'},
      ],
    },
    'navigationEndpoint': {
      'browseEndpoint': {'browseId': 'VL$id'},
    },
  },
};

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets(
    'Library always places non-draggable Import Playlist card at the very end (empty & populated)',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // 1. Empty library still shows Import Playlist card
      final emptyApp = await tester.runAsync(
        () => _buildAuthenticatedAppState(),
      );
      addTearDown(() async {
        await tester.runAsync(() => emptyApp!.dispose());
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(emptyApp!.palette.palette),
          home: Scaffold(
            body: LibraryScreen(
              appState: emptyApp,
              strings: AppStrings.ofCode('tr'),
              filterQuery: '',
              onOpenPlaylist: (_) {},
              onCreatePlaylist: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('library_import_playlist_card')),
        findsOneWidget,
      );
      expect(find.text('Çalma listesi aktar'), findsOneWidget);
      expect(find.text('Spotify · Apple Music'), findsOneWidget);

      // 2. Populated library places Import Playlist card strictly AFTER all playlists
      final populatedApp = await tester.runAsync(
        () => _buildAuthenticatedAppState(
          playlistsJson: [
            _playlistGridItem('PL_A', 'Alpha Mix'),
            _playlistGridItem('PL_B', 'Beta Mix'),
          ],
        ),
      );
      addTearDown(() async {
        await tester.runAsync(() => populatedApp!.dispose());
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(populatedApp!.palette.palette),
          home: Scaffold(
            body: LibraryScreen(
              appState: populatedApp,
              strings: AppStrings.ofCode('en'),
              filterQuery: '',
              onOpenPlaylist: (_) {},
              onCreatePlaylist: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final alphaPos = tester.getTopLeft(find.text('Alpha Mix'));
      final betaPos = tester.getTopLeft(find.text('Beta Mix'));
      final importPos = tester.getTopLeft(
        find.byKey(const Key('library_import_playlist_card')),
      );
      expect(betaPos.dx, greaterThan(alphaPos.dx));
      expect(importPos.dx, greaterThan(betaPos.dx));

      // Verify the trailing card is NOT wrapped inside LongPressDraggable
      expect(
        find.ancestor(
          of: find.byKey(const Key('library_import_playlist_card')),
          matching: find.byType(LongPressDraggable<int>),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Import Playlist dialog fetches Spotify playlist, pre-fills original name, allows editing, and opens imported playlist',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final app = await tester.runAsync(() => _buildAuthenticatedAppState());
      addTearDown(() async {
        await tester.runAsync(() => app!.dispose());
      });

      LibraryPlaylist? openedPlaylist;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(app!.palette.palette),
          home: Scaffold(
            body: LibraryScreen(
              appState: app,
              strings: AppStrings.ofCode('tr'),
              filterQuery: '',
              onOpenPlaylist: (pl) => openedPlaylist = pl,
              onCreatePlaylist: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('library_import_playlist_card')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('playlist_import_url_field')),
        'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M',
      );
      await tester.pump();

      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('playlist_import_fetch_button')));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      // Original playlist title is pre-filled and tracks are previewed
      final titleField = tester.widget<TextField>(
        find.byKey(const Key('playlist_import_title_field')),
      );
      expect(titleField.controller?.text, 'Road Trip Vibes');
      expect(find.text('Midnight City'), findsOneWidget);

      // Edit playlist title optionally
      await tester.enterText(
        find.byKey(const Key('playlist_import_title_field')),
        'Gece Yolculuğu',
      );
      await tester.pump();

      // Start import
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('playlist_import_start_button')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      expect(find.text('2 parçadan 1 tanesi aktarıldı'), findsOneWidget);
      expect(find.text('1 parça eşleştirilemedi'), findsOneWidget);

      // Open imported playlist
      await tester.tap(find.byKey(const Key('playlist_import_open_button')));
      await tester.pumpAndSettle();

      expect(openedPlaylist, isNotNull);
      expect(openedPlaylist!.playlistId, 'PL_NEW_IMPORTED');
      expect(openedPlaylist!.title, 'Gece Yolculuğu');
    },
  );

  testWidgets(
    'Library import card renders cleanly without overflow across all 7 locales',
    (tester) async {
      final app = await tester.runAsync(
        () => _buildAuthenticatedAppState(
          playlistsJson: [_playlistGridItem('PL_1', 'Favorites')],
        ),
      );
      addTearDown(() async {
        await tester.runAsync(() => app!.dispose());
      });

      for (final size in const [Size(1440, 900), Size(390, 844)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        for (final locale in AppStrings.supportedLocales) {
          final code = locale.code;
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.buildDarkTheme(app!.palette.palette),
              home: Scaffold(
                body: LibraryScreen(
                  appState: app,
                  strings: AppStrings.ofCode(code),
                  filterQuery: '',
                  onOpenPlaylist: (_) {},
                  onCreatePlaylist: () {},
                  onOpenSettings: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'locale=$code $size');
          expect(
            find.byKey(const Key('library_import_playlist_card')),
            findsOneWidget,
          );
        }
      }
      tester.view.reset();
    },
  );
}
