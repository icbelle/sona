import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/update/update_models.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/settings_state.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/production_app.dart';
import 'package:ytmusic_client/ui/screens/analytics_screen.dart';
import 'package:ytmusic_client/ui/screens/now_playing_screen.dart';
import 'package:ytmusic_client/ui/screens/settings_screen.dart';
import 'package:ytmusic_client/ui/screens/sign_in_screen.dart';
import 'package:ytmusic_client/ui/widgets/feedback_dialog.dart';
import 'package:ytmusic_client/ui/widgets/track_actions.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/fake_update_service.dart';
import '../helpers/signed_in_credential_store.dart';

MockClient _richMockHttp() => MockClient((req) async {
  if (req.url.path.endsWith('/player')) {
    return http.Response(
      jsonEncode({
        'playabilityStatus': {'status': 'OK'},
        'videoDetails': {
          'videoId': 'loc_trk_1',
          'title': 'Midnight Resonance',
          'author': 'Sona Ensemble',
          'lengthSeconds': '215',
        },
        'streamingData': {
          'expiresInSeconds': '21600',
          'adaptiveFormats': [
            {
              'itag': 251,
              'url': 'https://rr1.googlevideo.com/videoplayback?id=loc_trk_1',
              'mimeType': 'audio/webm; codecs="opus"',
              'bitrate': 128000,
              'audioSampleRate': '48000',
              'audioChannels': 2,
            },
          ],
        },
      }),
      200,
      headers: const {'content-type': 'application/json'},
    );
  }
  return http.Response(
    '{}',
    200,
    headers: const {'content-type': 'application/json'},
  );
});

void main() {
  test('All 7 locales normalize cleanly and expose complete translations', () {
    expect(
      AppStrings.supportedLocales.map((e) => e.code).toList(),
      equals(SettingsState.supportedLocaleCodes),
    );
    expect(
      SettingsState.supportedLocaleCodes,
      equals(const ['en', 'tr', 'es', 'de', 'pt', 'fr', 'ru']),
    );

    // Regional subtags normalize to their supported base language.
    expect(SettingsState.normalizeLocaleCode('tr-TR'), 'tr');
    expect(SettingsState.normalizeLocaleCode('pt_BR'), 'pt');
    expect(SettingsState.normalizeLocaleCode('es-MX'), 'es');
    expect(SettingsState.normalizeLocaleCode('de-DE'), 'de');
    expect(SettingsState.normalizeLocaleCode('fr_CA'), 'fr');
    expect(SettingsState.normalizeLocaleCode('ru-RU'), 'ru');
    expect(SettingsState.normalizeLocaleCode('ja-JP'), 'en');
    expect(SettingsState.normalizeLocaleCode(''), 'en');

    for (final opt in AppStrings.supportedLocales) {
      final s = AppStrings.ofCode(opt.code);
      expect(s.code, opt.code);
      expect(s.navHome, isNotEmpty);
      expect(s.navExplore, isNotEmpty);
      expect(s.navLibrary, isNotEmpty);
      expect(s.navDownloads, isNotEmpty);
      expect(s.navAnalytics, isNotEmpty);
      expect(s.navSettings, isNotEmpty);
      expect(s.eqSectionTitle, isNotEmpty);
      expect(s.globalHotkeysTitle, isNotEmpty);
      expect(s.discordRpcTitle, isNotEmpty);
      expect(s.scrobblingTitle, isNotEmpty);
      expect(s.feedbackDialogTitle, isNotEmpty);
      expect(s.clearAllDataDialogMessage, isNotEmpty);
      expect(s.streamError('tls handshake'), isNotEmpty);
      expect(s.greetingForHour(9, displayName: 'Alex'), contains('Alex'));
      expect(s.formatDurationLocalized(const Duration(minutes: 4)), isNotEmpty);
      expect(
        s.formatDurationDetailed(const Duration(minutes: 4, seconds: 12)),
        isNotEmpty,
      );
      expect(
        s.formatAccountListeningDuration(const Duration(hours: 2, minutes: 5)),
        isNotEmpty,
      );
      expect(s.eqPresetLabel('Bass Boost'), isNotEmpty);
      expect(s.localizeShelfTitle('Quick picks'), isNotEmpty);
      expect(s.localizeMoodChip('Deep cuts'), isNotEmpty);
      if (opt.code != 'en') {
        expect(s.navSettings, isNot(equals(AppStrings.en.navSettings)));
        expect(s.languageLabel, isNot(equals(AppStrings.en.languageLabel)));
        expect(
          s.clearAllDataTitle,
          isNot(equals(AppStrings.en.clearAllDataTitle)),
        );
        // Curated & dynamic YouTube Music Home/Explore shelves and mixes translate cleanly.
        for (final shelf in const [
          'Song mixes',
          'Trending songs for you',
          'Long listens',
          'From your library',
          'Recommended albums',
          'New albums & singles',
          'Similar to TV Girl',
          'Because you listened to Mac DeMarco',
          'More from Eir Aoi',
          'Indie mixes',
        ]) {
          final localized = s.localizeShelfTitle(shelf);
          expect(localized, isNotEmpty);
          expect(localized, isNot(equals(shelf)));
        }
        for (final mix in const [
          'My Supermix',
          'Discover Mix',
          'New Release Mix',
          'My Mix 1',
        ]) {
          final localized = s.localizeItemTitle(mix);
          expect(localized, isNotEmpty);
          expect(localized, isNot(equals(mix)));
        }
        for (final sub in const [
          'Auto playlist',
          'Playlist · 12 songs',
          'Yusuf Keskin · 26 tracks',
          'Yusuf Keskin · 1 track',
          '3 episodes',
          '2.5M subscribers',
          '12M monthly audience',
        ]) {
          final localized = s.localizeSubtitle(sub);
          expect(localized, isNotEmpty);
          expect(localized, isNot(equals(sub)));
          expect(localized.toLowerCase(), isNot(contains('tracks')));
          expect(localized.toLowerCase(), isNot(contains('songs')));
        }
        expect(s.localizeSubtitle('5 videos'), isNotEmpty);
        // Custom user playlist descriptions stay untouched.
        expect(
          s.localizeSubtitle('Late night driving playlist'),
          'Late night driving playlist',
        );
      }
    }

    // Spot-check Turkish translations requested from Home and Library screenshots.
    final tr = AppStrings.ofCode('tr');
    expect(tr.localizeShelfTitle('Song mixes'), 'Şarkı miksleri');
    expect(
      tr.localizeShelfTitle('Trending songs for you'),
      'Senin için trend şarkılar',
    );
    expect(tr.localizeShelfTitle('Similar to TV Girl'), 'TV Girl benzeri');
    expect(tr.localizeItemTitle('My Supermix'), 'Süper Miksim');
    expect(tr.localizeItemTitle('My Mix 3'), 'Miksim 3');
    expect(tr.localizeSubtitle('Auto playlist'), tr.autoPlaylistSubtitle);
    expect(
      tr.localizeSubtitle('Playlist · 12 songs'),
      'Çalma listesi · 12 şarkı',
    );
    expect(
      tr.localizeSubtitle('Yusuf Keskin · 26 tracks'),
      'Yusuf Keskin · 26 şarkı',
    );
    expect(
      tr.localizeSubtitle('Yusuf Keskin • 1 track'),
      'Yusuf Keskin · 1 şarkı',
    );
    expect(tr.trackCountLabel(26), '26 şarkı');
    expect(tr.localizeSubtitle('2.5M subscribers'), '2.5M abone');

    // Verify Russian 3-form Slavic pluralization across counts and subtitles.
    final ru = AppStrings.ofCode('ru');
    expect(ru.streakValue(1), '1 день');
    expect(ru.streakValue(2), '2 дня');
    expect(ru.streakValue(5), '5 дней');
    expect(ru.streakValue(11), '11 дней');
    expect(ru.streakValue(21), '21 день');
    expect(ru.trackCountLabel(1), '1 трек');
    expect(ru.trackCountLabel(3), '3 трека');
    expect(ru.trackCountLabel(5), '5 треков');
    expect(
      ru.localizeSubtitle('Yusuf Keskin · 1 track'),
      'Yusuf Keskin · 1 трек',
    );
    expect(
      ru.localizeSubtitle('Yusuf Keskin · 2 tracks'),
      'Yusuf Keskin · 2 трека',
    );
    expect(
      ru.localizeSubtitle('Yusuf Keskin · 5 tracks'),
      'Yusuf Keskin · 5 треков',
    );
    expect(
      ru.localizeSubtitle('Yusuf Keskin · 11 tracks'),
      'Yusuf Keskin · 11 треков',
    );
    expect(
      ru.localizeSubtitle('Yusuf Keskin · 21 tracks'),
      'Yusuf Keskin · 21 трек',
    );
    expect(
      ru.localizeSubtitle('Yusuf Keskin · 22 tracks'),
      'Yusuf Keskin · 22 трека',
    );
    expect(
      ru.localizeSubtitle('Yusuf Keskin · 26 tracks'),
      'Yusuf Keskin · 26 треков',
    );
    expect(ru.playsCount(1), '1 прослушивание');
    expect(ru.playsCount(4), '4 прослушивания');
    expect(ru.playsCount(12), '12 прослушиваний');
  });

  testWidgets(
    'User playlists with "tracks" subtitles localize consistently across Library, sidebar, and PlaylistDetail in Turkish and Russian',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final httpClient = MockClient((req) async {
        if (req.url.path.endsWith('/browse')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final browseId = body['browseId'] as String?;
          if (browseId == 'FEmusic_liked_playlists') {
            return http.Response(
              jsonEncode({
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
                                              {'text': 'Night Drive'},
                                            ],
                                          },
                                          'subtitle': {
                                            'runs': [
                                              {
                                                'text':
                                                    'Yusuf Keskin • 26 tracks',
                                              },
                                            ],
                                          },
                                          'navigationEndpoint': {
                                            'browseEndpoint': {
                                              'browseId': 'VLPL_TR_COUNT_1',
                                            },
                                          },
                                        },
                                      },
                                      {
                                        'musicTwoRowItemRenderer': {
                                          'title': {
                                            'runs': [
                                              {'text': 'Short Mix'},
                                            ],
                                          },
                                          'subtitle': {
                                            'runs': [
                                              {
                                                'text':
                                                    'Yusuf Keskin • 22 tracks',
                                              },
                                            ],
                                          },
                                          'navigationEndpoint': {
                                            'browseEndpoint': {
                                              'browseId': 'VLPL_TR_COUNT_2',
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
              }),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
        }
        return http.Response('{}', 200);
      });

      final app = AppState(
        uiMode: UiMode.real,
        credentialStore: signedInCredentialStore(),
        settingsStore: InMemorySettingsStore(),
        httpClient: httpClient,
        audioEngine: FakeAudioEngine(),
      );
      await tester.runAsync(() async {
        await app.init();
        await app.settings.setLocaleCode('tr');
        await app.library.refreshPlaylists();
      });
      addTearDown(() => tester.runAsync(app.dispose));

      await tester.pumpWidget(
        ProductionApp(appState: app, enableStartupSplash: false),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Sidebar renders localized Turkish "şarkı", never "tracks".
      expect(find.text('Yusuf Keskin · 26 şarkı'), findsOneWidget);
      expect(find.textContaining('tracks'), findsNothing);

      // Library cards render localized Turkish "şarkı".
      await tester.tap(find.text(AppStrings.tr.navLibrary).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Yusuf Keskin · 26 şarkı'), findsNWidgets(2));
      expect(find.textContaining('tracks'), findsNothing);

      // Switch to Russian -> renders 3-form plurals ("26 треков" & "22 трека").
      await tester.runAsync(() => app.settings.setLocaleCode('ru'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Yusuf Keskin · 26 треков'), findsNWidgets(2));
      expect(find.text('Yusuf Keskin · 22 трека'), findsNWidgets(2));
      expect(find.textContaining('tracks'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Settings language selector switches UI live across locales and persists in SettingsStore',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = InMemorySettingsStore();
      final app = AppState(
        uiMode: UiMode.real,
        credentialStore: signedInCredentialStore(),
        settingsStore: store,
        httpClient: _richMockHttp(),
        audioEngine: FakeAudioEngine(),
      );
      await tester.runAsync(() => app.init());
      addTearDown(() => tester.runAsync(app.dispose));

      await tester.pumpWidget(
        ProductionApp(appState: app, enableStartupSplash: false),
      );
      await tester.pumpAndSettle();

      // Open Settings tab and scroll down to the General card's language selector.
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      final settingsScroll = find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_language_selector')),
        120,
        scrollable: settingsScroll,
      );
      await tester.ensureVisible(
        find.byKey(const Key('settings_language_selector')),
      );
      // Pull slightly down so the row sits well below the fixed top search bar.
      await tester.drag(settingsScroll, const Offset(0, 120));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('settings_language_selector')),
        findsOneWidget,
      );

      // Open Language dropdown and verify all 7 languages appear cleanly.
      await tester.tap(find.byKey(const Key('settings_language_selector')));
      await tester.pumpAndSettle();
      for (final opt in AppStrings.supportedLocales) {
        expect(
          find.byKey(ValueKey('settings-language-${opt.code}')),
          findsOneWidget,
        );
      }

      // Select Turkish -> UI updates immediately to Turkish.
      await tester.tap(find.byKey(const ValueKey('settings-language-tr')));
      await tester.pumpAndSettle();
      expect(app.settings.localeCode, 'tr');
      expect(find.text('Ayarlar'), findsWidgets);
      expect(find.text('Genel'), findsOneWidget);
      expect(find.text('Ana Sayfa'), findsOneWidget);

      // Switch to Russian -> UI updates immediately to Russian.
      await tester.tap(find.byKey(const Key('settings_language_selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-language-ru')));
      await tester.pumpAndSettle();
      expect(app.settings.localeCode, 'ru');
      expect(find.text('Настройки'), findsWidgets);
      expect(find.text('Основные'), findsOneWidget);
      expect(find.text('Главная'), findsOneWidget);

      // Persists across a fresh SettingsState reload.
      final reloaded = SettingsState(
        auth: SapisidHashAuth(store: signedInCredentialStore()),
        settingsStore: store,
      );
      addTearDown(reloaded.dispose);
      await tester.runAsync(() async {
        await reloaded.restoreAll();
      });
      expect(reloaded.localeCode, 'ru');
      expect(tester.takeException(), isNull);
    },
  );

  for (final code in const ['en', 'tr', 'es', 'de', 'pt', 'fr', 'ru']) {
    testWidgets(
      'Locale "$code" renders all primary screens, Now Playing, Feedback dialog, and SignIn with zero overflow on desktop (1440x900, 1024x768) and mobile (390x844)',
      (tester) async {
        final fakeUpdates = FakeUpdateService()
          ..onCheck = () async => AppReleaseInfo(
            version: '1.2.0',
            tagName: 'v1.2.0',
            releaseNotes: '## Added\n- Multi-language support',
            downloadUrl: Uri.parse('https://example.com/Sona-Setup-1.2.0.exe'),
            assetName: 'Sona-Setup-1.2.0.exe',
            assetSizeBytes: 98 * 1024 * 1024,
            publishedAt: DateTime.utc(2026, 12, 24),
          );

        final app = AppState(
          uiMode: UiMode.real,
          credentialStore: signedInCredentialStore(),
          httpClient: _richMockHttp(),
          audioEngine: FakeAudioEngine(),
          updateService: fakeUpdates,
        );
        await tester.runAsync(() async {
          await app.init();
          await app.settings.setLocaleCode(code);
          await app.updates.checkForUpdates();
          await app.queue.loadTracks(const [
            Track(
              videoId: 'loc_trk_1',
              title: 'Midnight Resonance',
              artists: [ArtistRef(name: 'Sona Ensemble')],
              duration: Duration(minutes: 3, seconds: 35),
            ),
            Track(
              videoId: 'loc_trk_2',
              title: 'Second Track In Queue',
              artists: [ArtistRef(name: 'Studio Artist')],
              duration: Duration(minutes: 4, seconds: 10),
            ),
          ]);
        });
        addTearDown(() => tester.runAsync(app.dispose));

        final s = AppStrings.ofCode(code);

        Future<void> settleFrames() async {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pump(const Duration(milliseconds: 200));
        }

        // 1. Desktop 1440x900: visit every sidebar tab + Settings cards + Now Playing tabs.
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProductionApp(appState: app, enableStartupSplash: false),
        );
        await settleFrames();

        for (final label in [
          s.navExplore,
          s.navLibrary,
          s.navDownloads,
          s.navAnalytics,
          s.navSettings,
        ]) {
          await tester.tap(find.text(label).first);
          await settleFrames();
        }

        // Scroll through ALL SettingsScreen cards (Profile, EQ, General, Hotkeys, Discord RPC, ListenBrainz, Updates).
        final settingsScroll = find
            .descendant(
              of: find.byType(SettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first;
        for (var step = 0; step < 8; step++) {
          await tester.drag(settingsScroll, const Offset(0, -420));
          await settleFrames();
        }

        // Scroll through ALL AnalyticsScreen cards (KPIs, charts, Top Tracks, Clear All Data).
        await tester.tap(find.text(s.navAnalytics).first);
        await settleFrames();
        final analyticsScroll = find
            .descendant(
              of: find.byType(AnalyticsScreen),
              matching: find.byType(Scrollable),
            )
            .first;
        for (var step = 0; step < 5; step++) {
          await tester.drag(analyticsScroll, const Offset(0, -420));
          await settleFrames();
        }

        // Return to Home and open Now Playing overlay to inspect UP NEXT / LYRICS / RELATED + Song/Video toggle.
        await tester.tap(find.text(s.navHome).first);
        await settleFrames();

        final expandBtn = find.byTooltip(s.tooltipExpand);
        if (expandBtn.evaluate().isNotEmpty) {
          await tester.tap(expandBtn.first);
          await settleFrames();
          for (final tabLabel in [
            s.playerTabLyrics,
            s.playerTabRelated,
            s.playerTabUpNext,
          ]) {
            final finder = find.descendant(
              of: find.byType(NowPlayingScreen),
              matching: find.text(tabLabel),
            );
            if (finder.evaluate().isNotEmpty) {
              await tester.tap(finder.first);
              await settleFrames();
            }
          }
        }

        // 2. Compact Desktop 1024x768 on Settings (scrolled) & Analytics.
        tester.view.physicalSize = const Size(1024, 768);
        await tester.pumpWidget(
          ProductionApp(
            key: ValueKey('compact-$code'),
            appState: app,
            enableStartupSplash: false,
          ),
        );
        await settleFrames();
        await tester.tap(find.text(s.navSettings).first);
        await settleFrames();
        final compactSettingsScroll = find
            .descendant(
              of: find.byType(SettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first;
        for (var step = 0; step < 6; step++) {
          await tester.drag(compactSettingsScroll, const Offset(0, -420));
          await settleFrames();
        }

        // 3. Mobile 390x844 on Home, Analytics, Settings (scrolled), and Now Playing.
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpWidget(
          ProductionApp(
            key: ValueKey('mobile-$code'),
            appState: app,
            enableStartupSplash: false,
          ),
        );
        await settleFrames();
        for (final label in [
          s.navExplore,
          s.navLibrary,
          s.navAnalytics,
          s.navSettings,
        ]) {
          final finder = find.text(label);
          if (finder.evaluate().isNotEmpty) {
            await tester.tap(finder.first);
            await settleFrames();
          }
        }

        // 4. SignInScreen, FeedbackDialog, and TrackContextMenu at 1440x900 and 390x844.
        for (final size in const [Size(1440, 900), Size(390, 844)]) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('signin-$code-$size'),
              home: SignInScreen(appState: app, strings: s),
            ),
          );
          await settleFrames();

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('feedback-$code-$size'),
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: FilledButton(
                      key: const ValueKey('open-feedback-test'),
                      onPressed: () =>
                          showFeedbackDialog(ctx, appState: app, strings: s),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await settleFrames();
          await tester.tap(find.byKey(const ValueKey('open-feedback-test')));
          await settleFrames();

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('menu-$code-$size'),
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: FilledButton(
                      key: const ValueKey('open-menu-test'),
                      onPressed: () => showTrackContextMenu(
                        context: ctx,
                        globalPosition: const Offset(120, 120),
                        appState: app,
                        strings: s,
                        track: const Track(
                          videoId: 'loc_trk_1',
                          title: 'Midnight Resonance',
                          artists: [ArtistRef(name: 'Sona Ensemble')],
                          album: AlbumRef(id: 'MPREb_loc', name: 'Test Album'),
                        ),
                        queueIndex: 0,
                      ),
                      child: const Text('Menu'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await settleFrames();
          await tester.tap(find.byKey(const ValueKey('open-menu-test')));
          await settleFrames();
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  }
}
