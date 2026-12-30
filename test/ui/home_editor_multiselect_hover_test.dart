import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/production_app.dart';
import 'package:ytmusic_client/ui/screens/home_screen.dart';
import 'package:ytmusic_client/ui/screens/playlist_detail_screen.dart';
import 'package:ytmusic_client/ui/shell/queue_drawer.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/track_actions.dart';
import 'package:ytmusic_client/ui/widgets/track_multi_select.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

Map<String, dynamic> _homeBrowsePayload() => {
  'contents': {
    'singleColumnBrowseResultsRenderer': {
      'tabs': [
        {
          'tabRenderer': {
            'content': {
              'sectionListRenderer': {
                'contents': [
                  _carouselShelf('Listen again', 't_listen_1', 'Listen Track'),
                  _carouselShelf('Song mixes', 't_mix_1', 'Mix Track'),
                  _carouselShelf('New releases', 't_new_1', 'New Track'),
                ],
              },
            },
          },
        },
      ],
    },
  },
};

Map<String, dynamic> _carouselShelf(
  String title,
  String videoId,
  String trackTitle,
) => {
  'musicCarouselShelfRenderer': {
    'header': {
      'musicCarouselShelfBasicHeaderRenderer': {
        'title': {
          'runs': [
            {'text': title},
          ],
        },
      },
    },
    'contents': [
      {
        'musicTwoRowItemRenderer': {
          'title': {
            'runs': [
              {'text': trackTitle},
            ],
          },
          'subtitle': {
            'runs': [
              {'text': 'Shelf Artist'},
            ],
          },
          'navigationEndpoint': {
            'watchEndpoint': {'videoId': videoId},
          },
          'thumbnailRenderer': {
            'musicThumbnailRenderer': {
              'thumbnail': {
                'thumbnails': [
                  {
                    'url': 'https://lh3.googleusercontent.com/$videoId=w226',
                    'width': 226,
                    'height': 226,
                  },
                ],
              },
            },
          },
        },
      },
    ],
  },
};

Map<String, dynamic> _playlistBrowsePayload(
  String playlistTitle,
  List<({String videoId, String setVideoId, String title, String artist})>
  items,
) => {
  'contents': {
    'twoColumnBrowseResultsRenderer': {
      'tabs': [
        {
          'tabRenderer': {
            'content': {
              'sectionListRenderer': {
                'contents': [
                  {
                    'musicEditablePlaylistDetailHeaderRenderer': {
                      'header': {
                        'musicResponsiveHeaderRenderer': {
                          'title': {
                            'runs': [
                              {'text': playlistTitle},
                            ],
                          },
                          'secondSubtitle': {
                            'runs': [
                              {'text': '${items.length} songs'},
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
              'musicPlaylistShelfRenderer': {
                'contents': [
                  for (final item in items)
                    {
                      'musicResponsiveListItemRenderer': {
                        'playlistItemData': {
                          'videoId': item.videoId,
                          'playlistSetVideoId': item.setVideoId,
                        },
                        'flexColumns': [
                          {
                            'musicResponsiveListItemFlexColumnRenderer': {
                              'text': {
                                'runs': [
                                  {'text': item.title},
                                ],
                              },
                            },
                          },
                          {
                            'musicResponsiveListItemFlexColumnRenderer': {
                              'text': {
                                'runs': [
                                  {'text': item.artist},
                                  {'text': ' • '},
                                  {'text': '3:20'},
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
};

Map<String, dynamic> _playerOkPayload(String videoId, String title) => {
  'playabilityStatus': {'status': 'OK'},
  'videoDetails': {
    'videoId': videoId,
    'title': title,
    'author': 'Test Artist',
    'lengthSeconds': '200',
  },
  'streamingData': {
    'expiresInSeconds': '21600',
    'adaptiveFormats': [
      {
        'itag': 251,
        'url': 'https://example.invalid/$videoId.webm',
        'mimeType': 'audio/webm; codecs="opus"',
        'bitrate': 128000,
      },
    ],
  },
};

void main() {
  group('1. Home layout model & Settings hover drawer + Edit Home editor', () {
    test('HomeShelfKey maps localized shelf names to identical stable keys & HomeLayoutPreferences preserves hidden shelf positions', () {
      expect(
        HomeShelfKey.canonicalKeyForTitle('Listen again'),
        HomeShelfKey.canonicalKeyForTitle('Tekrar dinle'),
      );
      expect(
        HomeShelfKey.canonicalKeyForTitle('Listen again'),
        HomeShelfKey.canonicalKeyForTitle('Nochmal anhören'),
      );
      expect(
        HomeShelfKey.canonicalKeyForTitle('Song mixes'),
        HomeShelfKey.canonicalKeyForTitle('Şarkı miksleri'),
      );
      expect(
        HomeShelfKey.canonicalKeyForTitle('Similar to Daft Punk'),
        'pattern:similar_to:daft punk',
      );

      final initialKeys = [
        HomeShelfKey.quickAccess,
        'shelf:listen_again',
        'shelf:song_mixes',
        'shelf:new_releases',
      ];
      // Reorder: move Song mixes to index 1 -> [quick, song_mixes, listen_again, new_releases].
      var prefs = HomeLayoutPreferences.defaults.withReorder(initialKeys, 2, 1);
      final afterReorder = prefs.applyOrder(initialKeys, (k) => k);
      expect(afterReorder, [
        HomeShelfKey.quickAccess,
        'shelf:song_mixes',
        'shelf:listen_again',
        'shelf:new_releases',
      ]);

      // Hide Song mixes -> order keeps it at index 1!
      prefs = prefs.withVisibility(
        'shelf:song_mixes',
        visible: false,
        displayedOrder: afterReorder,
      );
      expect(prefs.isHidden('shelf:song_mixes'), isTrue);
      expect(
        prefs
            .applyOrder(initialKeys, (k) => k)
            .where((k) => !prefs.isHidden(k))
            .toList(),
        [HomeShelfKey.quickAccess, 'shelf:listen_again', 'shelf:new_releases'],
      );

      // Round-trip through JSON and re-enable Song mixes -> returns to index 1!
      final restored = HomeLayoutPreferences.fromJson(prefs.toJson());
      final reEnabled = restored.withVisibility(
        'shelf:song_mixes',
        visible: true,
        displayedOrder: restored.applyOrder(initialKeys, (k) => k),
      );
      expect(reEnabled.isHidden('shelf:song_mixes'), isFalse);
      expect(reEnabled.applyOrder(initialKeys, (k) => k), [
        HomeShelfKey.quickAccess,
        'shelf:song_mixes',
        'shelf:listen_again',
        'shelf:new_releases',
      ]);
    });

    testWidgets(
      'Settings hover drawer respects 220ms open delay, stays open across sub-item, closes cleanly on exit, supports keyboard focus, and persists Home edits across restarts & locale changes',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemorySettingsStore();
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/browse')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            if (body['browseId'] == 'FEmusic_home') {
              return http.Response(
                jsonEncode(_homeBrowsePayload()),
                200,
                headers: _jsonHeaders,
              );
            }
          }
          return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
        });

        AppState buildApp() => AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          settingsStore: store,
          credentialStore: signedInCredentialStore(),
          httpClient: mockHttp,
          audioEngine: FakeAudioEngine(),
        );

        final app1 = buildApp();
        await tester.runAsync(() async {
          await app1.init();
          await app1.settings.setPerformanceMode(true);
          await app1.settings.setLocaleCode('tr');
          await app1.home.refresh();
        });
        addTearDown(() => tester.runAsync(app1.dispose));

        await tester.pumpWidget(
          ProductionApp(appState: app1, enableStartupSplash: false),
        );
        await tester.pumpAndSettle();

        final settingsItem = find.byKey(const Key('sidebar_nav_settings'));
        final newPlaylistBtn = find.byKey(
          const Key('sidebar_new_playlist_btn'),
        );
        final editHomeItem = find.byKey(const Key('sidebar_edit_home_item'));
        expect(settingsItem, findsOneWidget);
        expect(editHomeItem, findsNothing);

        final newPlaylistTopBefore = tester.getTopLeft(newPlaylistBtn).dy;

        // 1. Fast pass-through (<220ms) does NOT open the drawer or shift playlists!
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        await mouse.moveTo(tester.getCenter(settingsItem));
        await tester.pump(const Duration(milliseconds: 120));
        expect(editHomeItem, findsNothing);
        expect(tester.getTopLeft(newPlaylistBtn).dy, newPlaylistTopBefore);

        await mouse.moveTo(const Offset(500, 500));
        await tester.pump(const Duration(milliseconds: 300));
        expect(editHomeItem, findsNothing);

        // 2. Dwelling >= 220ms opens "Ana sayfayı düzenle" and pushes "+ Yeni çalma listesi" smoothly down.
        await mouse.moveTo(tester.getCenter(settingsItem));
        await tester.pump(const Duration(milliseconds: 260));
        await tester.pumpAndSettle();
        expect(editHomeItem, findsOneWidget);
        expect(find.text(AppStrings.tr.editHome), findsOneWidget);
        expect(
          tester.getTopLeft(newPlaylistBtn).dy,
          greaterThan(newPlaylistTopBefore),
        );

        // 3. Moving onto the revealed "Ana sayfayı düzenle" row keeps it open.
        await mouse.moveTo(tester.getCenter(editHomeItem));
        await tester.pump(const Duration(milliseconds: 260));
        expect(editHomeItem, findsOneWidget);

        // 4. Leaving both rows closes after the exit delay.
        await mouse.moveTo(const Offset(600, 400));
        await tester.pump(const Duration(milliseconds: 80));
        expect(editHomeItem, findsOneWidget);
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pumpAndSettle();
        expect(editHomeItem, findsNothing);
        expect(tester.getTopLeft(newPlaylistBtn).dy, newPlaylistTopBefore);

        // 5. Keyboard focus on Settings also opens the drawer cleanly.
        final settingsFocusNode = Focus.of(
          tester.element(
            find.descendant(
              of: settingsItem,
              matching: find.byType(AnimatedContainer),
            ),
          ),
        );
        settingsFocusNode.requestFocus();
        await tester.pumpAndSettle();
        expect(editHomeItem, findsOneWidget);

        // 6. Clicking "Ana sayfayı düzenle" opens the temporary Home layout editor dialog.
        await tester.tap(editHomeItem);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('home_layout_editor_dialog')),
          findsOneWidget,
        );

        final editorScroll = find.descendant(
          of: find.byKey(const Key('home_editor_reorder_list')),
          matching: find.byType(Scrollable),
        );

        // Hide "Tekrar dinle" (`shelf:listen_again`) and verify it disappears from Home.
        await tester.scrollUntilVisible(
          find.byKey(const Key('home_editor_toggle_shelf:listen_again')),
          200,
          scrollable: editorScroll,
        );
        await tester.tap(
          find.byKey(const Key('home_editor_toggle_shelf:listen_again')),
        );
        await tester.pumpAndSettle();
        expect(app1.settings.homeLayout.isHidden('shelf:listen_again'), isTrue);

        // Move "Yeni çıkanlar" (`shelf:new_releases`) up before "Şarkı miksleri".
        await tester.runAsync(
          () => app1.settings.reorderHomeShelves(
            [
              HomeShelfKey.quickAccess,
              ...HomeShelfKey.allLocalShelfKeys,
              'shelf:listen_again',
              'shelf:song_mixes',
              'shelf:new_releases',
            ],
            HomeShelfKey.allLocalShelfKeys.length + 3,
            HomeShelfKey.allLocalShelfKeys.length + 2,
          ),
        );
        await tester.pumpAndSettle();

        // Re-enable "Tekrar dinle" -> preserves its exact slot before New releases & Song mixes!
        await tester.tap(
          find.byKey(const Key('home_editor_toggle_shelf:listen_again')),
        );
        await tester.pumpAndSettle();
        expect(
          app1.settings.homeLayout.isHidden('shelf:listen_again'),
          isFalse,
        );
        final savedOrder = app1.settings.homeLayout.order;
        expect(
          savedOrder.indexOf('shelf:listen_again'),
          lessThan(savedOrder.indexOf('shelf:new_releases')),
        );
        expect(
          savedOrder.indexOf('shelf:new_releases'),
          lessThan(savedOrder.indexOf('shelf:song_mixes')),
        );

        // Hide "Şarkı miksleri" before closing with Esc.
        await tester.scrollUntilVisible(
          find.byKey(const Key('home_editor_toggle_shelf:song_mixes')),
          200,
          scrollable: editorScroll,
        );
        await tester.tap(
          find.byKey(const Key('home_editor_toggle_shelf:song_mixes')),
        );
        await tester.pumpAndSettle();

        // Close with Esc -> dialog gone, ZERO drag handles or switches on Home!
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('home_layout_editor_dialog')),
          findsNothing,
        );
        expect(find.byIcon(SonaIcons.dragHandle), findsNothing);
        expect(find.text('Şarkı miksleri'), findsNothing);
        final homeScroll1 = find
            .descendant(
              of: find.byType(HomeScreen),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('Yeni çıkanlar'),
          300,
          scrollable: homeScroll1,
        );
        expect(find.text('Tekrar dinle'), findsOneWidget);
        expect(find.text('Yeni çıkanlar'), findsOneWidget);

        // Verify persistence across app restart AND switching locale TR -> EN!
        await tester.runAsync(app1.settings.flushPendingPersistence);
        final app2 = buildApp();
        await tester.runAsync(() async {
          await app2.init();
          await app2.settings.setPerformanceMode(true);
          await app2.settings.setLocaleCode('en');
          await app2.home.refresh();
        });
        addTearDown(() => tester.runAsync(app2.dispose));

        await tester.pumpWidget(
          ProductionApp(appState: app2, enableStartupSplash: false),
        );
        await tester.pumpAndSettle();

        expect(app2.settings.homeLayout.isHidden('shelf:song_mixes'), isTrue);
        expect(find.text('Song mixes'), findsNothing);
        final homeScroll2 = find
            .descendant(
              of: find.byType(HomeScreen),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('New releases'),
          300,
          scrollable: homeScroll2,
        );
        expect(find.text('Listen again'), findsOneWidget);
        expect(find.text('New releases'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Listen again')).dy,
          lessThan(tester.getTopLeft(find.text('New releases')).dy),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('2. Track menu top Like/Dislike bar, Select, and multi-select', () {
    testWidgets(
      'showTrackContextMenu shows top Like/Dislike bar with dividers & tooltips, puts Select directly above Start mix only when onSelect is passed',
      (tester) async {
        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          httpClient: MockClient((_) async => http.Response('{}', 200)),
          audioEngine: FakeAudioEngine(),
        );
        await tester.runAsync(app.init);
        addTearDown(() => tester.runAsync(app.dispose));

        const track = Track(
          videoId: 'menu_sel_1',
          title: 'Track One',
          artists: [ArtistRef(name: 'Artist One')],
        );
        var selectCalled = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(TrackPalette.fallback),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    ElevatedButton(
                      key: const Key('menu_without_select'),
                      onPressed: () => showTrackContextMenu(
                        context: context,
                        globalPosition: const Offset(200, 120),
                        appState: app,
                        strings: AppStrings.tr,
                        track: track,
                      ),
                      child: const Text('NoSelect'),
                    ),
                    ElevatedButton(
                      key: const Key('menu_with_select'),
                      onPressed: () => showTrackContextMenu(
                        context: context,
                        globalPosition: const Offset(200, 120),
                        appState: app,
                        strings: AppStrings.tr,
                        track: track,
                        onSelect: () => selectCalled = true,
                      ),
                      child: const Text('WithSelect'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Without onSelect (e.g. Home card) -> top Like/Dislike bar present, NO "Seç".
        await tester.tap(find.byKey(const Key('menu_without_select')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('track_menu_rating_bar')), findsOneWidget);
        expect(
          find.byKey(const Key('track_menu_rating_divider_v')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('track_menu_rating_divider_h')),
          findsOneWidget,
        );
        expect(find.text(AppStrings.tr.actionLike), findsNothing);
        expect(find.text(AppStrings.tr.actionDislike), findsNothing);
        expect(find.byTooltip(AppStrings.tr.actionLike), findsOneWidget);
        expect(find.byTooltip(AppStrings.tr.actionDislike), findsOneWidget);
        expect(find.text(AppStrings.tr.actionSelect), findsNothing);

        // Dismiss menu.
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // With onSelect -> "Seç" sits directly above "Mikse başla" and triggers callback!
        await tester.tap(find.byKey(const Key('menu_with_select')));
        await tester.pumpAndSettle();
        final selectFinder = find.text(AppStrings.tr.actionSelect);
        final startMixFinder = find.text(AppStrings.tr.actionStartMix);
        expect(selectFinder, findsOneWidget);
        expect(startMixFinder, findsOneWidget);
        expect(
          tester.getTopLeft(selectFinder).dy,
          lessThan(tester.getTopLeft(startMixFinder).dy),
        );
        expect(
          tester.getTopLeft(find.byKey(const Key('track_menu_rating_bar'))).dy,
          lessThan(tester.getTopLeft(selectFinder).dy),
        );

        await tester.tap(selectFinder);
        await tester.pumpAndSettle();
        expect(selectCalled, isTrue);
      },
    );

    testWidgets(
      'PlaylistDetailScreen supports Select menu, Ctrl+click, Shift+click range, Queue add, confirmed Remove, Esc dismiss, and normal single-click playback when inactive',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 820);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final removedSetIds = <String>[];
        final mockHttp = MockClient((req) async {
          if (req.url.host == 'example.invalid') {
            return http.Response('', 206);
          }
          if (req.url.path.endsWith('/browse')) {
            return http.Response(
              jsonEncode(
                _playlistBrowsePayload('My Owned List', const [
                  (
                    videoId: 'pl_v1',
                    setVideoId: 'set_1',
                    title: 'Alpha Song',
                    artist: 'Artist A',
                  ),
                  (
                    videoId: 'pl_v2',
                    setVideoId: 'set_2',
                    title: 'Beta Song',
                    artist: 'Artist B',
                  ),
                  (
                    videoId: 'pl_v3',
                    setVideoId: 'set_3',
                    title: 'Gamma Song',
                    artist: 'Artist C',
                  ),
                  (
                    videoId: 'pl_v4',
                    setVideoId: 'set_4',
                    title: 'Delta Song',
                    artist: 'Artist D',
                  ),
                ]),
              ),
              200,
              headers: _jsonHeaders,
            );
          }
          if (req.url.path.endsWith('/edit_playlist')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final actions = (body['actions'] as List?) ?? const [];
            for (final a in actions) {
              if (a is Map && a['action'] == 'ACTION_REMOVE_VIDEO') {
                removedSetIds.add(a['setVideoId'] as String);
              }
            }
            return http.Response(
              jsonEncode({'status': 'STATUS_SUCCEEDED'}),
              200,
              headers: _jsonHeaders,
            );
          }
          if (req.url.path.endsWith('/player')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final vid = body['videoId'] as String? ?? 'pl_v1';
            return http.Response(
              jsonEncode(_playerOkPayload(vid, 'Song $vid')),
              200,
              headers: _jsonHeaders,
            );
          }
          return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
        });

        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          httpClient: mockHttp,
          audioEngine: FakeAudioEngine(),
        );
        const ownedPlaylist = LibraryPlaylist(
          browseId: 'VLPL_owned_1',
          title: 'My Owned List',
          isEditable: true,
        );
        await tester.runAsync(() async {
          await app.init();
          await app.settings.setPerformanceMode(true);
          await app.settings.setLocaleCode('tr');
          await app.library.openPlaylist(ownedPlaylist);
        });
        addTearDown(() => tester.runAsync(app.dispose));

        final toastController = AppToastController();
        addTearDown(toastController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(TrackPalette.fallback),
            home: AppToastHost(
              controller: toastController,
              child: Scaffold(
                body: PlaylistDetailScreen(
                  appState: app,
                  strings: AppStrings.tr,
                  filterQuery: '',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Initially NO action bar and NO checkboxes; normal tap plays Track 1.
        expect(find.byKey(const Key('multi_select_action_bar')), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        await tester.runAsync(() async {
          await tester.tap(find.text('Alpha Song'));
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(app.playback.snapshot.track?.videoId, 'pl_v1');

        // 2. Right-click Beta Song -> click "Seç" -> enters selection mode (1 seçili).
        await tester.tap(find.text('Beta Song'), buttons: kSecondaryButton);
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppStrings.tr.actionSelect));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('multi_select_action_bar')),
          findsOneWidget,
        );
        expect(find.text('1 seçili'), findsOneWidget);

        // 3. Shift + click Delta Song -> range selects Beta, Gamma, Delta (3 seçili)!
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.tap(find.text('Delta Song'));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(find.text('3 seçili'), findsOneWidget);

        // 4. Ctrl + click Gamma Song -> deselects Gamma individually (2 seçili)!
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.tap(find.text('Gamma Song'));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(find.text('2 seçili'), findsOneWidget);

        // 5. Add to queue appends Beta & Delta without interrupting Alpha and exits selection.
        await tester.tap(find.byKey(const Key('multi_select_add_queue_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('multi_select_action_bar')), findsNothing);
        expect(app.playback.snapshot.track?.videoId, 'pl_v1');

        // 6. Ctrl + click from idle enters selection mode without changing playback!
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.tap(find.text('Gamma Song'));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(find.text('1 seçili'), findsOneWidget);
        expect(app.playback.snapshot.track?.videoId, 'pl_v1');

        // 7. Escape registry dismisses selection immediately.
        expect(
          TrackMultiSelectionEscapeRegistry.dismissActiveOnEscape(),
          isTrue,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('multi_select_action_bar')), findsNothing);

        // 8. Select Beta + Gamma -> Remove from list -> confirmation dialog -> removes both!
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.tap(find.text('Beta Song'));
        await tester.tap(find.text('Gamma Song'));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(find.text('2 seçili'), findsOneWidget);

        await tester.tap(find.byKey(const Key('multi_select_remove_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('multi_select_confirm_remove_btn')),
          findsOneWidget,
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const Key('multi_select_confirm_remove_btn')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 40));
        });
        await tester.pumpAndSettle();
        expect(removedSetIds, containsAll(['set_2', 'set_3']));
        expect(find.byKey(const Key('multi_select_action_bar')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'QueueDrawerContent supports Select multi-select & Undo-protected Remove at 340px width with zero overflow',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          httpClient: MockClient((req) async {
            if (req.url.host == 'example.invalid') {
              return http.Response('', 206);
            }
            if (req.url.path.endsWith('/player')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              final vid = body['videoId'] as String? ?? 'q0';
              return http.Response(
                jsonEncode(_playerOkPayload(vid, 'Q $vid')),
                200,
                headers: _jsonHeaders,
              );
            }
            return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
          }),
          audioEngine: FakeAudioEngine(),
        );
        await tester.runAsync(() async {
          await app.init();
          await app.settings.setPerformanceMode(true);
          await app.queue.loadTracks(const [
            Track(videoId: 'q0', title: 'Now Playing Track'),
            Track(videoId: 'q1', title: 'Next Track 1'),
            Track(videoId: 'q2', title: 'Next Track 2'),
            Track(videoId: 'q3', title: 'Next Track 3'),
          ]);
        });
        addTearDown(() => tester.runAsync(app.dispose));

        final toastController = AppToastController();
        addTearDown(toastController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(TrackPalette.fallback),
            home: AppToastHost(
              controller: toastController,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: 340,
                    child: QueueDrawerContent(
                      appState: app,
                      strings: AppStrings.tr,
                      accentColor: AppColors.defaultAccent,
                      onClose: () {},
                      onOpenNowPlaying: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Select Next Track 1 via right-click -> Seç, then Shift+click Next Track 2.
        await tester.tap(find.text('Next Track 1'), buttons: kSecondaryButton);
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppStrings.tr.actionSelect));
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.tap(find.text('Next Track 2'));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(find.text('2 seçili'), findsOneWidget);

        // Remove from queue -> shows Undo toast and removes both!
        await tester.tap(find.byKey(const Key('multi_select_remove_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        expect(app.queue.snapshot.items.map((i) => i.track.videoId), [
          'q0',
          'q3',
        ]);
        expect(find.text(AppStrings.tr.actionUndo), findsOneWidget);

        // Tap Undo -> restores both tracks in exact original positions!
        await tester.tap(find.text(AppStrings.tr.actionUndo));
        await tester.pumpAndSettle();
        expect(app.queue.snapshot.items.map((i) => i.track.videoId), [
          'q0',
          'q1',
          'q2',
          'q3',
        ]);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('3. "+ New playlist" sidebar button hover & focus styling', () {
    testWidgets(
      'Resting state stays AppColors.card and softly brightens on mouse hover and keyboard focus',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          httpClient: MockClient((_) async => http.Response('{}', 200)),
          audioEngine: FakeAudioEngine(),
        );
        await tester.runAsync(() async {
          await app.init();
          await app.settings.setPerformanceMode(true);
        });
        addTearDown(() => tester.runAsync(app.dispose));

        await tester.pumpWidget(
          ProductionApp(appState: app, enableStartupSplash: false),
        );
        await tester.pumpAndSettle();

        final surfaceFinder = find.byKey(
          const Key('sidebar_new_playlist_surface'),
        );
        final btnFinder = find.byKey(const Key('sidebar_new_playlist_btn'));
        expect(surfaceFinder, findsOneWidget);

        Color surfaceColor() {
          final container = tester.widget<AnimatedContainer>(surfaceFinder);
          return (container.decoration! as BoxDecoration).color!;
        }

        // Resting state preserves AppColors.card.
        expect(surfaceColor(), AppColors.card);

        // Mouse hover lifts background to lighter dark grey.
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        await mouse.moveTo(tester.getCenter(btnFinder));
        await tester.pumpAndSettle();
        final hoveredColor = surfaceColor();
        expect(hoveredColor, isNot(AppColors.card));
        expect(
          hoveredColor.computeLuminance(),
          greaterThan(AppColors.card.computeLuminance()),
        );

        // Mouse exit returns cleanly to AppColors.card.
        await mouse.moveTo(const Offset(700, 500));
        await tester.pumpAndSettle();
        expect(surfaceColor(), AppColors.card);

        // Keyboard focus applies the same lifted surface color.
        Focus.of(tester.element(surfaceFinder)).requestFocus();
        await tester.pumpAndSettle();
        expect(surfaceColor(), hoveredColor);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
