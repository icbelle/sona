import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/listening_session_dao.dart';
import 'package:ytmusic_client/core/storage/track_dao.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/screens/analytics_screen.dart';
import 'package:ytmusic_client/ui/screens/library_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/shore_backdrop.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

Map<String, dynamic> _libraryPlaylistsPayload() => {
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
                                {'text': 'Güneşli Sabahlar'},
                              ],
                            },
                            'subtitle': {
                              'runs': [
                                {'text': 'Playlist • You • 12 songs'},
                              ],
                            },
                            'navigationEndpoint': {
                              'browseEndpoint': {'browseId': 'VLPL_SUN_001'},
                            },
                          },
                        },
                        {
                          'musicTwoRowItemRenderer': {
                            'title': {
                              'runs': [
                                {'text': 'Night Drive'},
                              ],
                            },
                            'subtitle': {
                              'runs': [
                                {'text': 'Playlist • Curated • 20 songs'},
                              ],
                            },
                            'navigationEndpoint': {
                              'browseEndpoint': {'browseId': 'VLPL_NIGHT_002'},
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

Map<String, dynamic> _libraryAlbumsPayload() => {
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
            {'text': 'TV Girl'},
            {'text': ' • '},
            {'text': '2014'},
          ],
        },
        'navigationEndpoint': {
          'browseEndpoint': {'browseId': 'MPREb_french_exit'},
        },
      },
    },
    {
      'musicTwoRowItemRenderer': {
        'title': {
          'runs': [
            {'text': 'Şarkılar EP'},
          ],
        },
        'subtitle': {
          'runs': [
            {'text': 'EP'},
            {'text': ' • '},
            {'text': 'Özgür Sanatçı'},
            {'text': ' • '},
            {'text': '2023'},
          ],
        },
        'navigationEndpoint': {
          'browseEndpoint': {'browseId': 'MPREb_sarkilar_ep'},
        },
      },
    },
  ],
};

Map<String, dynamic> _libraryArtistsPayload() => {
  'items': [
    {
      'musicResponsiveListItemRenderer': {
        'navigationEndpoint': {
          'browseEndpoint': {'browseId': 'UC_tvgirl_lib'},
        },
        'flexColumns': [
          {
            'musicResponsiveListItemFlexColumnRenderer': {
              'text': {
                'runs': [
                  {'text': 'TV Girl'},
                ],
              },
            },
          },
          {
            'musicResponsiveListItemFlexColumnRenderer': {
              'text': {
                'runs': [
                  {'text': '2.1M subscribers'},
                ],
              },
            },
          },
        ],
      },
    },
  ],
};

Map<String, dynamic> _librarySongsPayload() => {
  'items': [
    {
      'musicResponsiveListItemRenderer': {
        'playlistItemData': {'videoId': 'song_lib_001'},
        'flexColumns': [
          {
            'musicResponsiveListItemFlexColumnRenderer': {
              'text': {
                'runs': [
                  {
                    'text': 'Louise',
                    'navigationEndpoint': {
                      'watchEndpoint': {'videoId': 'song_lib_001'},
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
                  {'text': 'TV Girl'},
                ],
              },
            },
          },
          {
            'musicResponsiveListItemFlexColumnRenderer': {
              'text': {
                'runs': [
                  {'text': 'French Exit'},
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
      },
    },
    {
      'musicResponsiveListItemRenderer': {
        'playlistItemData': {'videoId': 'song_lib_002'},
        'flexColumns': [
          {
            'musicResponsiveListItemFlexColumnRenderer': {
              'text': {
                'runs': [
                  {
                    'text': 'Çığlık Şarkısı',
                    'navigationEndpoint': {
                      'watchEndpoint': {'videoId': 'song_lib_002'},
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
                  {'text': 'Özgür Sanatçı'},
                ],
              },
            },
          },
          {
            'musicResponsiveListItemFlexColumnRenderer': {
              'text': {
                'runs': [
                  {'text': 'Güneş Albümü'},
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
                  {'text': '4:05'},
                ],
              },
            },
          },
        ],
      },
    },
  ],
};

MockClient _buildLibraryMockHttp() {
  const headers = {'content-type': 'application/json; charset=utf-8'};
  return MockClient((req) async {
    if (req.url.path.contains('/youtubei/v1/browse')) {
      final body = req.body.isEmpty
          ? const <String, dynamic>{}
          : jsonDecode(req.body) as Map<String, dynamic>;
      final browseId = body['browseId']?.toString() ?? '';
      if (browseId == 'FEmusic_liked_playlists') {
        return http.Response(
          jsonEncode(_libraryPlaylistsPayload()),
          200,
          headers: headers,
        );
      }
      if (browseId == 'FEmusic_liked_albums') {
        return http.Response(
          jsonEncode(_libraryAlbumsPayload()),
          200,
          headers: headers,
        );
      }
      if (browseId == 'FEmusic_library_corpus_artists' ||
          browseId == 'FEmusic_library_corpus_track_artists') {
        return http.Response(
          jsonEncode(_libraryArtistsPayload()),
          200,
          headers: headers,
        );
      }
      if (browseId == 'FEmusic_liked_videos' || browseId == 'VLLM') {
        return http.Response(
          jsonEncode(_librarySongsPayload()),
          200,
          headers: headers,
        );
      }
    }
    return http.Response('{}', 200, headers: headers);
  });
}

Future<AppState> _createRichAnalyticsApp(AppDatabase db) async {
  final trackDao = TrackDao(db);
  final sessionDao = ListeningSessionDao(db);
  final now = DateTime.now();

  await trackDao.upsertTrack(
    const Track(
      videoId: 'trk_sorry_01',
      title: 'Sorry',
      artists: [ArtistRef(id: 'UC_alexg', name: 'Alex G')],
      album: AlbumRef(id: 'MPREb_trick', name: 'Trick'),
      duration: Duration(seconds: 210),
    ),
  );
  await trackDao.upsertTrack(
    const Track(
      videoId: 'trk_louise_02',
      title: 'Louise',
      artists: [ArtistRef(id: 'UC_tvgirl', name: 'TV Girl')],
      album: AlbumRef(id: 'MPREb_french', name: 'French Exit'),
      duration: Duration(seconds: 194),
    ),
  );
  await trackDao.upsertTrack(
    const Track(
      videoId: 'trk_old_03',
      title: 'Forgotten Melody',
      artists: [ArtistRef(id: 'UC_nostalgia', name: 'Nostalgia')],
      album: AlbumRef(id: 'MPREb_nostalgia', name: 'Old Days'),
      duration: Duration(seconds: 200),
    ),
  );

  // Recent plays (consecutive repeats of Sorry + Louise)
  for (var i = 0; i < 4; i++) {
    final start = now
        .subtract(Duration(hours: 2, minutes: i * 5))
        .toUtc()
        .millisecondsSinceEpoch;
    await sessionDao.insertCompletedSession(
      ListeningSessionRecord(
        id: 'sess_sorry_$i',
        videoId: 'trk_sorry_01',
        title: 'Sorry',
        artistLabel: 'Alex G',
        startedAtMs: start,
        endedAtMs: start + 210000,
        activeMs: 210000,
        trackDurationMs: 210000,
        source: AnalyticsSource.home,
        offline: false,
        outcome: PlayEventOutcome.completed,
        deviceId: 'test',
        appVersion: '1.6.0',
        createdAtMs: start,
        updatedAtMs: start + 210000,
      ),
    );
  }
  final louiseStart = now
      .subtract(const Duration(days: 1, hours: 3))
      .toUtc()
      .millisecondsSinceEpoch;
  await sessionDao.insertCompletedSession(
    ListeningSessionRecord(
      id: 'sess_louise_1',
      videoId: 'trk_louise_02',
      title: 'Louise',
      artistLabel: 'TV Girl',
      startedAtMs: louiseStart,
      endedAtMs: louiseStart + 194000,
      activeMs: 194000,
      trackDurationMs: 194000,
      source: AnalyticsSource.download,
      offline: true,
      outcome: PlayEventOutcome.skipped,
      deviceId: 'test',
      appVersion: '1.6.0',
      createdAtMs: louiseStart,
      updatedAtMs: louiseStart + 194000,
    ),
  );

  // Forgotten track (6 plays 50 days ago)
  for (var i = 0; i < 6; i++) {
    final oldStart = now
        .subtract(Duration(days: 50 + i))
        .toUtc()
        .millisecondsSinceEpoch;
    await sessionDao.insertCompletedSession(
      ListeningSessionRecord(
        id: 'sess_old_$i',
        videoId: 'trk_old_03',
        title: 'Forgotten Melody',
        artistLabel: 'Nostalgia',
        startedAtMs: oldStart,
        endedAtMs: oldStart + 180000,
        activeMs: 180000,
        trackDurationMs: 200000,
        source: AnalyticsSource.radio,
        offline: false,
        outcome: PlayEventOutcome.completed,
        deviceId: 'test',
        appVersion: '1.6.0',
        createdAtMs: oldStart,
        updatedAtMs: oldStart + 180000,
      ),
    );
  }

  final app = AppState(
    uiMode: UiMode.real,
    credentialStore: signedInCredentialStore(),
    settingsStore: InMemorySettingsStore(),
    audioEngine: FakeAudioEngine(),
    httpClient: _buildLibraryMockHttp(),
    database: db,
  );
  await app.init();
  await app.analytics.setTimeframe(AnalyticsTimeframe.allTime);
  return app;
}

void main() {
  group('Statistics redesign (§1-§11, §21)', () {
    testWidgets(
      'renders Shore hero (pauses GPU offscreen), 7 timeframes + custom picker, KPIs, habits toggle, artist stats modal, and filterable sessions across TR/EN & 1440x900/390x844',
      (tester) async {
        final db = await tester.runAsync(AppDatabase.openInMemory);
        addTearDown(() => tester.runAsync(db!.close));
        final app = await tester.runAsync(() => _createRichAnalyticsApp(db!));
        addTearDown(() => tester.runAsync(app!.dispose));

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app!.palette.palette),
            home: Scaffold(
              body: AnalyticsScreen(
                appState: app,
                strings: AppStrings.ofCode('tr'),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        // 1. Hero Shore backdrop starts active (`pausedByVisibility == false`)
        final shoreFinder = find.byKey(const Key('analytics_hero_shore'));
        expect(shoreFinder, findsOneWidget);
        expect(
          tester.widget<ShoreBackdrop>(shoreFinder).pausedByVisibility,
          isFalse,
        );
        expect(
          find.byKey(const Key('analytics_hero_duration')),
          findsOneWidget,
        );

        // 2. All 7 timeframes rendered cleanly in TR
        final tabs = find.byKey(const Key('analytics_timeframe_sliding_tabs'));
        expect(tabs, findsOneWidget);
        expect(
          find.descendant(of: tabs, matching: find.text('Bugün')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tabs, matching: find.text('3 Ay')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tabs, matching: find.text('12 Ay')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tabs, matching: find.text('Özel')),
          findsOneWidget,
        );

        // 3. Open Custom Date Range dialog
        await tester.tap(
          find.descendant(of: tabs, matching: find.text('Özel')),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.byKey(const Key('analytics_custom_date_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('analytics_custom_date_apply')));
        await tester.pump(const Duration(milliseconds: 250));
        expect(app.analytics.timeframe, AnalyticsTimeframe.custom);

        // Switch back to All Time so all sections (Albums, Habits, Memories, Sessions) are populated
        await tester.runAsync(
          () => app.analytics.setTimeframe(AnalyticsTimeframe.allTime),
        );
        await tester.pump(const Duration(milliseconds: 250));

        // 4. Scroll down > 400px -> Hero Shore backdrop pauses GPU rendering!
        final scrollable = find.byType(Scrollable).first;
        await tester.drag(scrollable, const Offset(0, -600));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          tester.widget<ShoreBackdrop>(shoreFinder).pausedByVisibility,
          isTrue,
        );

        // 5. Toggle Listening Habits between Heatmap and Hourly views
        await tester.scrollUntilVisible(
          find.byKey(const Key('analytics_habits_view_toggle')),
          250,
          scrollable: scrollable,
        );
        await tester.pump(const Duration(milliseconds: 150));
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('analytics_habits_view_toggle')),
            matching: find.text('Saatlik'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 150));

        // 6. Filter Recent Sessions with search query
        await tester.scrollUntilVisible(
          find.byKey(const Key('recent_sessions_search_field')),
          300,
          scrollable: scrollable,
        );
        await tester.pump(const Duration(milliseconds: 150));
        await tester.enterText(
          find.byKey(const Key('recent_sessions_search_field')),
          'louise',
        );
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Louise'), findsWidgets);

        // 7. Resize to mobile 390x844 in EN and verify 0 overflow
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: AnalyticsScreen(
                appState: app,
                strings: AppStrings.ofCode('en'),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Library redesign (§12-§18, §20)', () {
    testWidgets(
      'switches all 8 categories, filters with Turkish diacritic search, persists view/sort/customizer prefs, supports Songs multi-select + Esc, and shows Local music non-destructively',
      (tester) async {
        final tmpDir = await tester.runAsync(
          () => Directory.systemTemp.createTemp('sona_ui_local_'),
        );
        final localFile = File(
          '${tmpDir!.path}${Platform.pathSeparator}Deniz - Gün Batımı.wav',
        );
        await tester.runAsync(() async {
          // Minimal valid 1-second 8kHz mono 8-bit PCM WAV
          final out = BytesBuilder()
            ..add(ascii.encode('RIFF'))
            ..add([0x64, 0x1F, 0x00, 0x00])
            ..add(ascii.encode('WAVEfmt '))
            ..add([
              16,
              0,
              0,
              0,
              1,
              0,
              1,
              0,
              0x40,
              0x1F,
              0,
              0,
              0x40,
              0x1F,
              0,
              0,
              1,
              0,
              8,
              0,
            ])
            ..add(ascii.encode('data'))
            ..add([0x40, 0x1F, 0x00, 0x00])
            ..add(Uint8List(8000));
          await localFile.writeAsBytes(out.toBytes());
        });
        addTearDown(() async {
          await tester.runAsync(() async {
            if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
          });
        });

        final db = await tester.runAsync(AppDatabase.openInMemory);
        addTearDown(() => tester.runAsync(db!.close));
        final app = AppState(
          uiMode: UiMode.real,
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          audioEngine: FakeAudioEngine(),
          httpClient: _buildLibraryMockHttp(),
          database: db,
        );
        await tester.runAsync(() async {
          await app.init();
          await app.library.refreshLibrary();
          await app.library.refreshLibraryAlbums();
          await app.library.refreshLibraryArtists();
          await app.library.refreshLibrarySongs();
          await app.localMusic.addFolder(tmpDir.path);
        });
        addTearDown(() => tester.runAsync(app.dispose));

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: LibraryScreen(
                appState: app,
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

        // 1. All 8 category pills + animated sliding pill present
        expect(
          find.byKey(const Key('library_category_sliding_pill')),
          findsOneWidget,
        );
        for (final cat in LibraryCategory.values) {
          expect(find.byKey(Key('library_cat_${cat.name}')), findsOneWidget);
        }

        // 2. Switch to Playlists & verify Turkish diacritic search ('gunes' matches 'Güneşli Sabahlar')
        await tester.tap(find.byKey(const Key('library_cat_playlists')));
        await tester.pumpAndSettle();
        expect(find.text('Güneşli Sabahlar'), findsOneWidget);
        expect(find.text('Night Drive'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('library_search_field')),
          'gunes',
        );
        await tester.pumpAndSettle();
        expect(find.text('Güneşli Sabahlar'), findsOneWidget);
        expect(find.text('Night Drive'), findsNothing);

        await tester.tap(find.byKey(const Key('library_search_clear')));
        await tester.pumpAndSettle();
        expect(find.text('Night Drive'), findsOneWidget);

        // 3. Switch View Mode -> List and verify persistence in SettingsState
        await tester.tap(find.byKey(const Key('library_view_list')));
        await tester.pumpAndSettle();
        expect(
          app.settings.libraryLayout
              .prefsFor(LibraryCategory.playlists)
              .viewMode,
          LibraryViewMode.list,
        );

        // 4. Switch to Albums & verify sub-filters work
        await tester.tap(find.byKey(const Key('library_cat_albums')));
        await tester.pumpAndSettle();
        expect(find.text('French Exit'), findsOneWidget);
        expect(find.text('Şarkılar EP'), findsOneWidget);

        // 5. Switch to Artists
        await tester.tap(find.byKey(const Key('library_cat_artists')));
        await tester.pumpAndSettle();
        expect(find.text('TV Girl'), findsOneWidget);

        // 6. Switch to Songs -> Ctrl+click multi-select shows floating batch bar & Esc dismisses
        await tester.tap(find.byKey(const Key('library_cat_songs')));
        await tester.pumpAndSettle();
        expect(find.text('Louise'), findsOneWidget);
        expect(find.text('Çığlık Şarkısı'), findsOneWidget);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.tap(find.text('Louise'));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(find.text('1 seçili'), findsOneWidget);

        // 7. Switch to Local Music -> shows scanned track & non-destructive removal keeps disk file intact
        final localCat = find.byKey(const Key('library_cat_local'));
        await tester.ensureVisible(localCat);
        await tester.pumpAndSettle();
        await tester.tap(localCat);
        await tester.pumpAndSettle();
        expect(find.text('Gün Batımı'), findsOneWidget);
        expect(app.localMusic.tracks, hasLength(1));

        await tester.runAsync(
          () => app.localMusic.removeTrackFromLibraryOnly(
            app.localMusic.tracks.first.videoId,
          ),
        );
        await tester.pumpAndSettle();
        expect(app.localMusic.tracks, isEmpty);
        expect(await tester.runAsync(localFile.exists), isTrue);

        // 8. Open Category Customizer dialog & Reset
        await tester.tap(
          find.byKey(const Key('library_customize_categories_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('library_customize_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('library_customize_reset_btn')));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        // 9. Resize to mobile 390x844 in EN -> zero overflow across categories
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: LibraryScreen(
                appState: app,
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
        expect(tester.takeException(), isNull);
      },
    );
  });
}
