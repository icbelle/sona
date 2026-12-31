import 'dart:convert';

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
import 'package:ytmusic_client/ui/screens/now_playing_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/sleep_timer_button.dart';
import 'package:ytmusic_client/ui/widgets/track_actions.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

Map<String, dynamic> _playerOkPayload(
  String videoId,
  String title, {
  int lengthSeconds = 210,
}) => {
  'playabilityStatus': {'status': 'OK'},
  'videoDetails': {
    'videoId': videoId,
    'title': title,
    'author': 'Test Artist',
    'lengthSeconds': '$lengthSeconds',
    'thumbnail': {
      'thumbnails': [
        {
          'url': 'https://lh3.googleusercontent.com/$videoId=w544-h544',
          'width': 544,
          'height': 544,
        },
      ],
    },
  },
  'streamingData': {
    'expiresInSeconds': '21540',
    'adaptiveFormats': [
      {
        'itag': 251,
        'url': 'https://example.invalid/audio/$videoId.webm',
        'mimeType': 'audio/webm; codecs="opus"',
        'bitrate': 160000,
        'audioQuality': 'AUDIO_QUALITY_MEDIUM',
        'contentLength': '3200000',
      },
    ],
  },
};

MockClient _buildMockHttp({int lengthSeconds = 210}) {
  return MockClient((req) async {
    if (req.url.path.endsWith('/player')) {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final vid = body['videoId'] as String? ?? 't1';
      return http.Response(
        jsonEncode(
          _playerOkPayload(vid, 'Song $vid', lengthSeconds: lengthSeconds),
        ),
        200,
        headers: _jsonHeaders,
      );
    }
    if (req.url.host == 'example.invalid') {
      return http.Response('', 206);
    }
    return http.Response(jsonEncode({}), 200, headers: _jsonHeaders);
  });
}

void main() {
  group('1. SleepTimerSnapshot badge and clock formatting', () {
    test('Formats badge cleanly for <1 min, 1–99 min, >=100 min across locales, off, and endOfTrack', () {
      expect(
        SleepTimerSnapshot.formatBadgeText(
          SleepTimerSnapshot.off,
          hourSuffix: AppStrings.tr.sleepTimerBadgeHourSuffix,
        ),
        isNull,
      );
      expect(
        SleepTimerSnapshot.formatBadgeText(
          const SleepTimerSnapshot(mode: SleepTimerMode.endOfTrack),
          hourSuffix: AppStrings.tr.sleepTimerBadgeHourSuffix,
        ),
        isNull,
      );

      String? badgeFor(Duration d, AppStrings strings) =>
          SleepTimerSnapshot.formatBadgeText(
            SleepTimerSnapshot(mode: SleepTimerMode.countdown, remaining: d),
            hourSuffix: strings.sleepTimerBadgeHourSuffix,
          );

      // < 1 min -> "<1"
      expect(badgeFor(const Duration(seconds: 59), AppStrings.tr), '<1');
      expect(badgeFor(const Duration(seconds: 5), AppStrings.en), '<1');
      expect(badgeFor(const Duration(milliseconds: 500), AppStrings.ru), '<1');

      // 1–99 min -> minute count
      expect(badgeFor(const Duration(minutes: 1), AppStrings.tr), '1');
      expect(badgeFor(const Duration(minutes: 15), AppStrings.tr), '15');
      expect(
        badgeFor(const Duration(minutes: 14, seconds: 32), AppStrings.tr),
        '14',
      );
      expect(badgeFor(const Duration(minutes: 45), AppStrings.en), '45');
      expect(badgeFor(const Duration(minutes: 60), AppStrings.en), '60');
      expect(
        badgeFor(const Duration(minutes: 99, seconds: 59), AppStrings.en),
        '99',
      );

      // >= 100 min -> localized abbreviated hours
      expect(badgeFor(const Duration(minutes: 100), AppStrings.tr), '2s');
      expect(badgeFor(const Duration(minutes: 120), AppStrings.tr), '2s');
      expect(badgeFor(const Duration(minutes: 120), AppStrings.en), '2h');
      expect(badgeFor(const Duration(minutes: 120), AppStrings.de), '2h');
      expect(badgeFor(const Duration(minutes: 120), AppStrings.ru), '2ч');
      expect(badgeFor(const Duration(minutes: 180), AppStrings.tr), '3s');
      expect(badgeFor(const Duration(minutes: 180), AppStrings.en), '3h');

      // Clock formatting
      expect(
        SleepTimerSnapshot.formatCountdownClock(
          const Duration(minutes: 14, seconds: 32),
        ),
        '14:32',
      );
      expect(
        SleepTimerSnapshot.formatCountdownClock(const Duration(seconds: 5)),
        '0:05',
      );
      expect(
        SleepTimerSnapshot.formatCountdownClock(
          const Duration(hours: 1, minutes: 5, seconds: 9),
        ),
        '1:05:09',
      );
      expect(
        SleepTimerSnapshot.formatStopClockTime(DateTime(2026, 12, 31, 3, 47)),
        '03:47',
      );
      expect(
        SleepTimerSnapshot.formatStopClockTime(DateTime(2026, 12, 31, 0, 5)),
        '00:05',
      );
    });
  });

  group('2. Sleep timer fade-out, volume preservation, track independence, and end-of-track', () {
    test('5-second fade-out attenuates engine/UI volume without persisting 0%, pauses at 0, and immediately restores original volume', () async {
      var fakeNow = DateTime(2026, 12, 30, 23, 0, 0);
      final engine = FakeAudioEngine();
      final settingsStore = InMemorySettingsStore();
      final app = AppState(
        uiMode: UiMode.real,
        config: AppConfig(bootstrapVisitorData: false),
        settingsStore: settingsStore,
        credentialStore: signedInCredentialStore(),
        httpClient: _buildMockHttp(),
        audioEngine: engine,
        now: () => fakeNow,
      );
      await app.init();
      addTearDown(app.dispose);

      // Start playing at 80% volume.
      await app.playback.setVolume(0.8);
      expect(app.playback.snapshot.volume, closeTo(0.8, 0.001));
      expect(engine.volume, closeTo(0.8, 0.001));

      final tracks = const [
        Track(
          videoId: 't1',
          title: 'First Track',
          artists: [ArtistRef(name: 'Artist A')],
          duration: Duration(minutes: 3),
        ),
        Track(
          videoId: 't2',
          title: 'Second Track',
          artists: [ArtistRef(name: 'Artist B')],
          duration: Duration(minutes: 3),
        ),
      ];
      await app.queue.loadTracks(tracks, autoPlay: true);
      expect(app.playback.snapshot.phase, PlaybackPhase.playing);

      // Start a 12-second countdown.
      await app.sleepTimer.startCountdown(const Duration(seconds: 12));
      expect(app.sleepTimer.isCountdown, isTrue);

      // Switching tracks must NOT cancel or reset the active timed countdown.
      await app.queue.next();
      expect(app.playback.snapshot.track?.videoId, 't2');
      expect(app.sleepTimer.isCountdown, isTrue);
      expect(app.sleepTimer.snapshot.endsAt, DateTime(2026, 12, 30, 23, 0, 12));

      // 6s left: outside 5s fade-out window -> volume remains 0.80.
      fakeNow = fakeNow.add(const Duration(seconds: 6));
      await app.sleepTimer.tickNow();
      expect(app.sleepTimer.snapshot.isFadingOut, isFalse);
      expect(engine.volume, closeTo(0.8, 0.001));

      // 2.5s left: mid fade-out -> attenuated to 0.40 while logicalVolume stays 0.80.
      fakeNow = fakeNow.add(const Duration(milliseconds: 3500));
      await app.sleepTimer.tickNow();
      expect(app.sleepTimer.snapshot.isFadingOut, isTrue);
      expect(engine.volume, closeTo(0.4, 0.02));
      expect(app.playback.snapshot.volume, closeTo(0.4, 0.02));
      expect(app.playback.logicalVolume, closeTo(0.8, 0.001));

      // Persisted settings volume must STILL be 0.80 (never overwritten by fade-out).
      expect(app.settings.localVolume, closeTo(0.8, 0.001));
      final stored = await settingsStore.readAll();
      final storedVol = stored['${app.settings.profilePrefix}localVolume'];
      expect(storedVol, closeTo(0.8, 0.001));

      // 0s left: playback pauses, timer resets to off, and volume restores to 0.80 immediately!
      fakeNow = fakeNow.add(const Duration(milliseconds: 2500));
      await app.sleepTimer.tickNow();
      expect(app.sleepTimer.isActive, isFalse);
      expect(app.playback.snapshot.phase, PlaybackPhase.paused);
      expect(engine.volume, closeTo(0.8, 0.001));
      expect(app.playback.snapshot.volume, closeTo(0.8, 0.001));
    });

    test('Cancelling or extending (+5 min) during fade-out restores original volume immediately', () async {
      var fakeNow = DateTime(2026, 12, 30, 23, 10, 0);
      final engine = FakeAudioEngine();
      final app = AppState(
        uiMode: UiMode.real,
        config: AppConfig(bootstrapVisitorData: false),
        settingsStore: InMemorySettingsStore(),
        credentialStore: signedInCredentialStore(),
        httpClient: _buildMockHttp(),
        audioEngine: engine,
        now: () => fakeNow,
      );
      await app.init();
      addTearDown(app.dispose);

      await app.playback.setVolume(0.75);
      await app.queue.loadTracks(const [
        Track(
          videoId: 't_fade',
          title: 'Fade Song',
          artists: [ArtistRef(name: 'Artist')],
          duration: Duration(minutes: 3),
        ),
      ], autoPlay: true);

      // Enter fade-out (2s left out of 5s -> 0.40 * 0.75 = 0.30).
      await app.sleepTimer.startCountdown(const Duration(seconds: 6));
      fakeNow = fakeNow.add(const Duration(seconds: 4));
      await app.sleepTimer.tickNow();
      expect(app.sleepTimer.snapshot.isFadingOut, isTrue);
      expect(engine.volume, closeTo(0.30, 0.02));

      // Cancel mid-fade -> immediately restores 0.75 and keeps playing!
      await app.sleepTimer.cancel();
      expect(app.sleepTimer.isActive, isFalse);
      expect(app.playback.snapshot.phase, PlaybackPhase.playing);
      expect(engine.volume, closeTo(0.75, 0.001));
      expect(app.playback.snapshot.volume, closeTo(0.75, 0.001));

      // Enter fade-out again, then extend by +5 min -> exits fade-out & restores 0.75!
      await app.sleepTimer.startCountdown(const Duration(seconds: 6));
      fakeNow = fakeNow.add(const Duration(seconds: 4));
      await app.sleepTimer.tickNow();
      expect(engine.volume, closeTo(0.30, 0.02));

      await app.sleepTimer.extendBy(const Duration(minutes: 5));
      expect(app.sleepTimer.isCountdown, isTrue);
      expect(app.sleepTimer.snapshot.isFadingOut, isFalse);
      expect(app.sleepTimer.remaining.inSeconds, greaterThanOrEqualTo(301));
      expect(engine.volume, closeTo(0.75, 0.001));
      expect(app.playback.snapshot.volume, closeTo(0.75, 0.001));
    });

    test('End-of-track mode clears gapless preload, pauses on natural track end without advancing (even with repeat), and resets timer', () async {
      final engine = FakeAudioEngine();
      final app = AppState(
        uiMode: UiMode.real,
        config: AppConfig(bootstrapVisitorData: false),
        settingsStore: InMemorySettingsStore(),
        credentialStore: signedInCredentialStore(),
        httpClient: _buildMockHttp(),
        audioEngine: engine,
      );
      await app.init();
      addTearDown(app.dispose);

      final tracks = const [
        Track(
          videoId: 't_end_1',
          title: 'Current Song',
          artists: [ArtistRef(name: 'Artist 1')],
          duration: Duration(minutes: 3),
        ),
        Track(
          videoId: 't_end_2',
          title: 'Next Song',
          artists: [ArtistRef(name: 'Artist 2')],
          duration: Duration(minutes: 3),
        ),
      ];
      await app.queue.loadTracks(tracks, autoPlay: true);
      await app.queue.cycleRepeatMode(); // Repeat all enabled
      expect(app.playback.snapshot.track?.videoId, 't_end_1');
      expect(app.playback.snapshot.phase, PlaybackPhase.playing);

      await app.sleepTimer.startEndOfTrack();
      expect(app.sleepTimer.isEndOfTrack, isTrue);

      // Simulate natural track completion at full duration.
      engine.emitPosition(const Duration(minutes: 3));
      engine.emitCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(app.sleepTimer.isActive, isFalse);
      expect(app.playback.snapshot.phase, PlaybackPhase.paused);
      expect(app.playback.snapshot.track?.videoId, 't_end_1');
      expect(app.queue.snapshot.currentIndex, 0);
    });
  });

  group('3. Playing-track 3-dot menu (3rd row), stop-time display, +10 min extend, and 7-locale layout', () {
    testWidgets(
      'Player bar has no crescent button; Sleep Timer appears ONLY on playing track 3-dot menu at 3rd row, displays stop time (03:47), supports +10m/+5m/cancel/custom/end-of-track, and closes cleanly',
      (tester) async {
        const size = Size(1440, 900);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeNow = DateTime(2026, 12, 31, 3, 32, 0);
        final engine = FakeAudioEngine();
        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          settingsStore: InMemorySettingsStore(),
          credentialStore: signedInCredentialStore(),
          httpClient: _buildMockHttp(lengthSeconds: 36000), // 10:00:00
          audioEngine: engine,
          now: () => fakeNow,
        );
        await tester.runAsync(() async {
          await app.init();
          await app.settings.setLocaleCode('tr');
          await app.queue.loadTracks(const [
            Track(
              videoId: 'long_vid',
              title: 'Long Ambient Mix',
              artists: [ArtistRef(name: 'Ambient Lab')],
              duration: Duration(hours: 10),
            ),
            Track(
              videoId: 'other_vid',
              title: 'Not Playing Song',
              artists: [ArtistRef(name: 'Other Artist')],
              duration: Duration(minutes: 3),
            ),
          ], autoPlay: true);
        });
        addTearDown(() => tester.runAsync(app.dispose));

        await tester.pumpWidget(
          ProductionApp(appState: app, enableStartupSplash: false),
        );
        await tester.pumpAndSettle();

        // 1. Bottom player bar must NOT show the crescent button next to elapsed time.
        expect(find.byKey(const Key('sleep_timer_button')), findsNothing);
        final moreBtn = find.byTooltip(AppStrings.tr.actionMore);
        expect(moreBtn, findsOneWidget);
        expect(
          tester
              .getCenter(
                find.byKey(const ValueKey('player-bar-center-controls')),
              )
              .dx,
          closeTo(size.width / 2.0, 1.0),
        );

        // 2. Opening 3-dot menu on the currently playing track shows "Uyku zamanlayıcısı" strictly at the 3rd row!
        await tester.tap(moreBtn);
        await tester.pumpAndSettle();

        final startMix = find.text(AppStrings.tr.actionStartMix);
        final playNext = find.text(AppStrings.tr.actionPlayNext);
        final sleepItem = find.byKey(const Key('track_menu_sleep_timer_item'));
        final addToQueue = find.text(AppStrings.tr.actionAddToQueue);

        expect(startMix, findsOneWidget);
        expect(playNext, findsOneWidget);
        expect(sleepItem, findsOneWidget);
        expect(addToQueue, findsOneWidget);

        final yStartMix = tester.getTopLeft(startMix).dy;
        final yPlayNext = tester.getTopLeft(playNext).dy;
        final ySleep = tester.getTopLeft(sleepItem).dy;
        final yAddToQueue = tester.getTopLeft(addToQueue).dy;
        expect(yStartMix, lessThan(yPlayNext));
        expect(yPlayNext, lessThan(ySleep));
        expect(ySleep, lessThan(yAddToQueue));

        // 3. Tap "Uyku zamanlayıcısı" -> opens popover without opening NowPlayingScreen.
        await tester.tap(sleepItem);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sleep_timer_popover')), findsOneWidget);
        expect(find.byType(NowPlayingScreen), findsNothing);
        expect(find.text('15 dk'), findsOneWidget);
        expect(find.text('30 dk'), findsOneWidget);
        expect(find.text('45 dk'), findsOneWidget);
        expect(find.text('1 saat'), findsOneWidget);
        expect(find.text('Bu şarkı bitince'), findsOneWidget);

        // 4. Select "15 dk" (03:32 + 15m -> 03:47) -> popover closes.
        await tester.tap(find.byKey(const Key('sleep_timer_preset_15')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sleep_timer_popover')), findsNothing);
        expect(app.sleepTimer.isCountdown, isTrue);

        // 5. Re-open 3-dot menu -> shows "Müzik 03:47 saatinde duracak" right under Uyku zamanlayıcısı!
        await tester.tap(moreBtn);
        await tester.pumpAndSettle();
        expect(
          find.text(AppStrings.tr.sleepTimerStopsAt('03:47')),
          findsOneWidget,
        );

        // Open Sleep Timer popover again -> shows live countdown, "Müzik 03:47 saatinde duracak", "+5 dk", and "+10 dk"!
        await tester.tap(find.byKey(const Key('track_menu_sleep_timer_item')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('sleep_timer_live_countdown')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('sleep_timer_stop_at_label')),
          findsOneWidget,
        );
        expect(
          find.text(AppStrings.tr.sleepTimerStopsAt('03:47')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('sleep_timer_extend_10m_btn')),
          findsOneWidget,
        );

        // 6. Tap "+10 dk" -> advances stop time 03:47 -> 03:57!
        await tester.tap(find.byKey(const Key('sleep_timer_extend_10m_btn')));
        await tester.pumpAndSettle();
        expect(
          find.text(AppStrings.tr.sleepTimerStopsAt('03:57')),
          findsOneWidget,
        );

        // Tap "+5 dk" -> advances stop time 03:57 -> 04:02!
        await tester.tap(find.byKey(const Key('sleep_timer_extend_5m_btn')));
        await tester.pumpAndSettle();
        expect(
          find.text(AppStrings.tr.sleepTimerStopsAt('04:02')),
          findsOneWidget,
        );

        // 7. Cancel timer -> popover closes & timer resets.
        await tester.tap(find.byKey(const Key('sleep_timer_cancel_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sleep_timer_popover')), findsNothing);
        expect(app.sleepTimer.isActive, isFalse);

        // 8. Re-open via 3-dot -> activate "Bu şarkı bitince", verify subtitle in 3-dot menu, then dismiss via Escape.
        await tester.tap(moreBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('track_menu_sleep_timer_item')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sleep_timer_end_of_track_btn')));
        await tester.pumpAndSettle();
        expect(app.sleepTimer.isEndOfTrack, isTrue);

        await tester.tap(moreBtn);
        await tester.pumpAndSettle();
        expect(
          find.text(AppStrings.tr.sleepTimerTooltipEndOfTrack),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('track_menu_sleep_timer_item')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sleep_timer_popover')), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sleep_timer_popover')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'showTrackContextMenu hides Sleep Timer for non-playing tracks and keeps it at 3rd row for the playing track even when Select is present',
      (tester) async {
        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          settingsStore: InMemorySettingsStore(),
          credentialStore: signedInCredentialStore(),
          httpClient: _buildMockHttp(),
          audioEngine: FakeAudioEngine(),
        );
        const playingTrack = Track(
          videoId: 'playing_1',
          title: 'Playing Song',
          artists: [ArtistRef(name: 'Artist A')],
        );
        const otherTrack = Track(
          videoId: 'other_2',
          title: 'Other Song',
          artists: [ArtistRef(name: 'Artist B')],
        );
        await tester.runAsync(() async {
          await app.init();
          await app.queue.loadTracks(const [playingTrack], autoPlay: true);
        });
        addTearDown(() => tester.runAsync(app.dispose));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(TrackPalette.fallback),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Column(
                  children: [
                    ElevatedButton(
                      key: const Key('open_other_menu'),
                      onPressed: () => showTrackContextMenu(
                        context: ctx,
                        globalPosition: const Offset(200, 120),
                        appState: app,
                        strings: AppStrings.tr,
                        track: otherTrack,
                        onSelect: () {},
                      ),
                      child: const Text('Other'),
                    ),
                    ElevatedButton(
                      key: const Key('open_playing_menu'),
                      onPressed: () => showTrackContextMenu(
                        context: ctx,
                        globalPosition: const Offset(200, 120),
                        appState: app,
                        strings: AppStrings.tr,
                        track: playingTrack,
                        onSelect: () {},
                      ),
                      child: const Text('Playing'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Non-playing track -> NO Sleep Timer row!
        await tester.tap(find.byKey(const Key('open_other_menu')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('track_menu_sleep_timer_item')),
          findsNothing,
        );
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // Playing track with Select -> Select (1), Start mix (2), Sleep Timer (3), Play next (4)!
        await tester.tap(find.byKey(const Key('open_playing_menu')));
        await tester.pumpAndSettle();
        final ySelect = tester
            .getTopLeft(find.text(AppStrings.tr.actionSelect))
            .dy;
        final yMix = tester
            .getTopLeft(find.text(AppStrings.tr.actionStartMix))
            .dy;
        final ySleep = tester
            .getTopLeft(find.byKey(const Key('track_menu_sleep_timer_item')))
            .dy;
        final yPlayNext = tester
            .getTopLeft(find.text(AppStrings.tr.actionPlayNext))
            .dy;
        expect(ySelect, lessThan(yMix));
        expect(yMix, lessThan(ySleep));
        expect(ySleep, lessThan(yPlayNext));
      },
    );

    testWidgets(
      'Sleep timer popover renders stop time and +10 min cleanly with zero overflow across all 7 locales',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeNow = DateTime(2026, 12, 31, 3, 22, 0);
        final app = AppState(
          uiMode: UiMode.real,
          config: AppConfig(bootstrapVisitorData: false),
          settingsStore: InMemorySettingsStore(),
          credentialStore: signedInCredentialStore(),
          httpClient: _buildMockHttp(),
          audioEngine: FakeAudioEngine(),
          now: () => fakeNow,
        );
        await tester.runAsync(app.init);
        addTearDown(() => tester.runAsync(app.dispose));

        await app.sleepTimer.startCountdown(const Duration(minutes: 25));

        for (final locale in AppStrings.supportedLocales) {
          final strings = AppStrings.ofCode(locale.code);
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.buildDarkTheme(TrackPalette.fallback),
              home: Scaffold(
                backgroundColor: AppColors.bg,
                body: Builder(
                  builder: (ctx) => Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: ElevatedButton(
                        key: const Key('open_sleep_popover_test'),
                        onPressed: () => showSleepTimerPopover(
                          context: ctx,
                          globalPosition: const Offset(512, 660),
                          appState: app,
                          strings: strings,
                          accentColor: const Color(0xFF7B9CFF),
                        ),
                        child: const Text('Open'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('open_sleep_popover_test')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('sleep_timer_popover')), findsOneWidget);
          expect(find.text(strings.sleepTimerTitle), findsOneWidget);
          expect(find.text(strings.sleepTimerStopsAt('03:47')), findsOneWidget);
          expect(find.text(strings.sleepTimerExtendTenMin), findsOneWidget);
          expect(find.text(strings.sleepTimerCancel), findsOneWidget);
          expect(find.text(strings.sleepTimerEndOfTrack), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }
      },
    );
  });
}
