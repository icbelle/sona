import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/playback/mpv_audio_engine.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/production_app.dart';
import 'package:ytmusic_client/ui/screens/settings_screen.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/widgets/dawn_intro.dart';
import 'package:ytmusic_client/ui/widgets/interactive_seek_bar.dart';
import 'package:ytmusic_client/ui/widgets/startup_gate.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';
import 'package:ytmusic_client/ui/widgets/visual_effects_preferences.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

final Uint8List _kOnePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/PchI7wAAAABJRU5ErkJggg==',
);

final class _FakeGifProvider extends ImageProvider<_FakeGifProvider> {
  const _FakeGifProvider(this.id);
  final String id;

  @override
  Future<_FakeGifProvider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_FakeGifProvider>(this);

  @override
  ImageStreamCompleter loadImage(
    _FakeGifProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(codec: _decode(decode), scale: 1.0);
  }

  Future<ui.Codec> _decode(ImageDecoderCallback decode) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(_kOnePixelPng);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) => other is _FakeGifProvider && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

MockClient _perfMockClient() => MockClient((req) async {
  if (req.url.path.endsWith('/player')) {
    return http.Response(
      jsonEncode({
        'playabilityStatus': {'status': 'OK'},
        'videoDetails': {
          'videoId': 'perf_vid_1',
          'title': 'Perf Track',
          'lengthSeconds': '180',
        },
        'streamingData': {
          'expiresInSeconds': '21600',
          'adaptiveFormats': [
            {
              'itag': 251,
              'url': 'https://example.invalid/audio.webm',
              'mimeType': 'audio/webm; codecs="opus"',
              'bitrate': 128000,
            },
          ],
        },
      }),
      200,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  }
  if (req.url.host == 'example.invalid') {
    return http.Response('', 206);
  }
  return http.Response('{}', 200);
});

Future<({AppState app, AppDatabase db, MockClient client})> _makeApp(
  FakeAudioEngine engine,
) async {
  final db = await AppDatabase.openInMemory();
  final client = _perfMockClient();
  final app = AppState(
    uiMode: UiMode.real,
    database: db,
    audioEngine: engine,
    httpClient: client,
    credentialStore: signedInCredentialStore(),
    settingsStore: InMemorySettingsStore(),
  );
  await app.init(deferBackgroundWarmup: true);
  await app.playback.initEngine();
  return (app: app, db: db, client: client);
}

void main() {
  test('MpvAudioEngine position/buffered throttle drops 60 Hz noise but keeps seeks and resets', () {
    final t0 = DateTime(2026, 12, 27, 9, 0, 0);

    // Initial emit always allowed.
    expect(
      MpvAudioEngine.shouldEmitPositionUpdate(
        next: const Duration(milliseconds: 50),
        lastEmitted: null,
        lastEmittedAt: null,
        now: t0,
      ),
      isTrue,
    );

    // 30ms later (33 Hz micro-tick) is suppressed.
    expect(
      MpvAudioEngine.shouldEmitPositionUpdate(
        next: const Duration(milliseconds: 80),
        lastEmitted: const Duration(milliseconds: 50),
        lastEmittedAt: t0,
        now: t0.add(const Duration(milliseconds: 30)),
      ),
      isFalse,
    );

    // 200ms later passes through.
    expect(
      MpvAudioEngine.shouldEmitPositionUpdate(
        next: const Duration(milliseconds: 250),
        lastEmitted: const Duration(milliseconds: 50),
        lastEmittedAt: t0,
        now: t0.add(const Duration(milliseconds: 200)),
      ),
      isTrue,
    );

    // Explicit seek jump (>= 500ms) passes immediately even after 10ms.
    expect(
      MpvAudioEngine.shouldEmitPositionUpdate(
        next: const Duration(seconds: 42),
        lastEmitted: const Duration(milliseconds: 50),
        lastEmittedAt: t0,
        now: t0.add(const Duration(milliseconds: 10)),
      ),
      isTrue,
    );

    // Reset to zero passes immediately.
    expect(
      MpvAudioEngine.shouldEmitPositionUpdate(
        next: Duration.zero,
        lastEmitted: const Duration(milliseconds: 200),
        lastEmittedAt: t0,
        now: t0.add(const Duration(milliseconds: 10)),
      ),
      isTrue,
    );

    // Buffered micro-ticks (< 500ms) are suppressed, jumps >= 2s pass immediately.
    expect(
      MpvAudioEngine.shouldEmitBufferedUpdate(
        next: const Duration(seconds: 10, milliseconds: 200),
        lastEmitted: const Duration(seconds: 10),
        lastEmittedAt: t0,
        now: t0.add(const Duration(milliseconds: 100)),
      ),
      isFalse,
    );
    expect(
      MpvAudioEngine.shouldEmitBufferedUpdate(
        next: const Duration(seconds: 15),
        lastEmitted: const Duration(seconds: 10),
        lastEmittedAt: t0,
        now: t0.add(const Duration(milliseconds: 100)),
      ),
      isTrue,
    );
  });

  test('PlaybackState diagnostic logs notify diagnostics listenable without waking playback/transport', () async {
    final engine = FakeAudioEngine();
    final harness = await _makeApp(engine);
    final playback = harness.app.playback;

    try {
      var playbackTicks = 0;
      var transportTicks = 0;
      var diagnosticTicks = 0;
      playback.addListener(() => playbackTicks++);
      playback.transport.addListener(() => transportTicks++);
      playback.diagnostics.addListener(() => diagnosticTicks++);

      playback.recordDiagnosticLog('[test] background log line');
      engine.emitLog('[mpv:v/ffmpeg] opening segment');
      await Future<void>.delayed(Duration.zero);

      expect(playback.snapshot.diagnosticLogs.length, greaterThanOrEqualTo(2));
      expect(diagnosticTicks, 2);
      expect(playbackTicks, 0);
      expect(transportTicks, 0);
    } finally {
      await harness.app.dispose();
      await harness.db.close();
      harness.client.close();
    }
  });

  testWidgets(
    'LivePlaybackProgressBuilder throttles to 1 Hz in Performance Mode, 4 Hz in Normal Mode, and 0 FPS when unfocused/hidden',
    (tester) async {
      final engine = FakeAudioEngine();
      final harness = await tester.runAsync(() => _makeApp(engine));
      final playback = harness!.app.playback;
      addTearDown(() async {
        await tester.runAsync(() async {
          await harness.app.dispose();
          await harness.db.close();
          harness.client.close();
        });
      });

      var now = DateTime(2026, 12, 27, 9, 0, 0);
      var builds = 0;
      Duration? lastBuiltPos;

      Widget wrap({
        required bool performanceMode,
        required bool pauseUnfocused,
      }) {
        return MaterialApp(
          home: VisualEffectsPreferences(
            performanceMode: performanceMode,
            pauseAnimationsWhenUnfocused: pauseUnfocused,
            child: LivePlaybackProgressBuilder(
              playback: playback,
              now: () => now,
              enforceThrottleForTest: true,
              builder: (_, snap) {
                builds++;
                lastBuiltPos = snap.position;
                return Text('${snap.position.inMilliseconds}');
              },
            ),
          ),
        );
      }

      await tester.runAsync(
        () => playback.play(
          const Track(
            videoId: 'perf_vid_1',
            title: 'Perf Track',
            duration: Duration(minutes: 3),
          ),
          origin: QueueOrigin.home,
        ),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      Future<void> emitPos(Duration pos) async {
        await tester.runAsync(() async {
          engine.emitPosition(pos);
          await Future<void>.delayed(Duration.zero);
        });
        await tester.pump();
      }

      // 1. Performance Mode (focused): suppresses sub-second updates, ticks once per second.
      await tester.pumpWidget(
        wrap(performanceMode: true, pauseUnfocused: true),
      );
      builds = 0;

      for (final ms in [100, 250, 500, 850]) {
        now = now.add(const Duration(milliseconds: 150));
        await emitPos(Duration(milliseconds: ms));
      }
      expect(builds, 0);

      // Crossing into second 1 triggers 1 clean rebuild.
      now = now.add(const Duration(milliseconds: 200));
      await emitPos(const Duration(milliseconds: 1050));
      expect(builds, 1);
      expect(lastBuiltPos, const Duration(milliseconds: 1050));

      // Explicit seek jump (>= 1.2s) updates immediately even within same frame.
      await emitPos(const Duration(seconds: 45));
      expect(builds, 2);
      expect(lastBuiltPos, const Duration(seconds: 45));

      // 2. Unfocused (inactive) in Performance Mode -> 0 rebuilds even across whole seconds.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      builds = 0;

      for (var s = 46; s <= 50; s++) {
        now = now.add(const Duration(seconds: 1));
        await emitPos(Duration(seconds: s));
      }
      expect(builds, 0);

      // Refocusing snaps immediately to live 50s position.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(builds, 1);
      expect(lastBuiltPos, const Duration(seconds: 50));

      // 3. Normal Mode (focused): throttles <250ms ticks, updates at >=250ms (4 Hz).
      await tester.pumpWidget(
        wrap(performanceMode: false, pauseUnfocused: true),
      );
      builds = 0;

      now = now.add(const Duration(milliseconds: 80));
      await emitPos(const Duration(seconds: 50, milliseconds: 80));
      expect(builds, 0);

      now = now.add(const Duration(milliseconds: 200));
      await emitPos(const Duration(seconds: 50, milliseconds: 280));
      expect(builds, 1);
      expect(lastBuiltPos, const Duration(seconds: 50, milliseconds: 280));

      // 4. Hidden/minimized ALWAYS produces 0 rebuilds even if pauseUnfocused=false.
      await tester.pumpWidget(
        wrap(performanceMode: false, pauseUnfocused: false),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      builds = 0;

      now = now.add(const Duration(seconds: 2));
      await emitPos(const Duration(seconds: 53));
      expect(builds, 0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(lastBuiltPos, const Duration(seconds: 53));
    },
  );

  testWidgets(
    'TrackArtwork keeps animated GIFs playing in Performance Mode while focused, respects pauseWhenUnfocused, and freezes when hidden/offstage',
    (tester) async {
      TrackArtwork.clearResolvedCacheForTest();
      addTearDown(TrackArtwork.clearResolvedCacheForTest);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      Widget buildGif({
        required bool performanceMode,
        bool pauseWhenUnfocused = true,
        bool tickerEnabled = true,
      }) {
        return MaterialApp(
          home: TickerMode(
            enabled: tickerEnabled,
            child: VisualEffectsPreferences(
              performanceMode: performanceMode,
              pauseAnimationsWhenUnfocused: pauseWhenUnfocused,
              child: TrackArtwork(
                url: 'https://example.invalid/animated_cover.gif',
                size: 48,
                imageProviderOverride: (_) => const _FakeGifProvider('gif-1'),
              ),
            ),
          ),
        );
      }

      // Focused Normal Mode: GIF stream stays subscribed.
      await tester.pumpWidget(buildGif(performanceMode: false));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
      expect(find.byType(RawImage), findsOneWidget);
      final dynamic state = tester.state(find.byType(TrackArtwork));
      expect(state.debugHasActiveImageStream, isTrue);

      // Performance Mode while focused: GIF keeps playing smoothly.
      await tester.pumpWidget(buildGif(performanceMode: true));
      await tester.pump();
      expect(find.byType(RawImage), findsOneWidget);
      expect(state.debugHasActiveImageStream, isTrue);

      // Losing window focus with pauseWhenUnfocused=true freezes GIF on current frame.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.byType(RawImage), findsOneWidget);
      expect(state.debugHasActiveImageStream, isFalse);

      // Turning off "Pause animations when unfocused" (in Normal Mode) lets GIF keep playing unfocused.
      await tester.pumpWidget(
        buildGif(performanceMode: false, pauseWhenUnfocused: false),
      );
      await tester.pump();
      expect(state.debugHasActiveImageStream, isTrue);

      // Minimized/hidden ALWAYS freezes GIF even when pauseWhenUnfocused=false.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(state.debugHasActiveImageStream, isFalse);

      // Refocusing Sona resumes GIF stream cleanly.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(state.debugHasActiveImageStream, isTrue);

      // Going offstage (e.g. desktop sidebar behind fullscreen Now Playing) freezes GIF too.
      await tester.pumpWidget(
        buildGif(performanceMode: true, tickerEnabled: false),
      );
      await tester.pump();
      expect(state.debugHasActiveImageStream, isFalse);

      // Returning visible resumes GIF stream.
      await tester.pumpWidget(
        buildGif(performanceMode: true, tickerEnabled: true),
      );
      await tester.pump();
      expect(state.debugHasActiveImageStream, isTrue);
    },
  );

  testWidgets(
    'Startup animation setting is independent of Performance Mode and toggles DawnIntro cleanly',
    (tester) async {
      final engine = FakeAudioEngine();
      final harness = await tester.runAsync(() => _makeApp(engine));
      addTearDown(() async {
        await tester.runAsync(() async {
          await harness!.app.dispose();
          await harness.db.close();
          harness.client.close();
        });
      });

      final settings = harness!.app.settings;
      expect(settings.startupAnimationEnabled, isTrue);

      // Turning Performance Mode on does NOT disable Startup animation.
      await tester.runAsync(() => settings.setPerformanceMode(true));
      expect(settings.performanceMode, isTrue);
      expect(settings.startupAnimationEnabled, isTrue);

      await tester.pumpWidget(
        ProductionApp(appState: harness.app, enableStartupSplash: true),
      );
      final intro = tester.widget<DawnIntro>(find.byType(DawnIntro));
      expect(intro.reducedMotion, isFalse);

      // In SettingsScreen, Startup animation toggle stays interactive while Performance Mode is on.
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsScreen(appState: harness.app, strings: AppStrings.en),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final toggleFinder = find.byKey(
        const Key('settings_startup_animation_toggle'),
      );
      await tester.scrollUntilVisible(
        toggleFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(toggleFinder, findsOneWidget);

      // Startup animation toggle aligns vertically on the left below its title/subtitle,
      // matching the Pause animations when unfocused toggle directly above it.
      final pauseToggleFinder = find.byKey(
        const Key('settings_pause_unfocused_animations_toggle'),
      );
      final startupTitlePos = tester.getTopLeft(
        find.text(AppStrings.en.startupAnimationTitle),
      );
      final startupTogglePos = tester.getTopLeft(toggleFinder);
      final pauseTogglePos = tester.getTopLeft(pauseToggleFinder);
      expect(startupTogglePos.dx, closeTo(pauseTogglePos.dx, 0.5));
      expect(startupTogglePos.dy, greaterThan(startupTitlePos.dy));

      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();
      expect(settings.startupAnimationEnabled, isFalse);
      // Toggling Startup animation off must NOT alter Performance Mode.
      expect(settings.performanceMode, isTrue);

      // With startupAnimationEnabled=false, ProductionApp skips DawnIntro completely.
      await tester.pumpWidget(
        ProductionApp(appState: harness.app, enableStartupSplash: true),
      );
      expect(find.byType(DawnIntro), findsNothing);

      // StartupGate(skipIntro: true) mounts initialRoot directly on Frame 1 with zero DawnIntro.
      var revealCompleted = 0;
      const root = Text('instant-home');
      await tester.pumpWidget(
        StartupGate(
          startup: Future<Widget>.value(root),
          initialRoot: root,
          skipIntro: true,
          onRevealComplete: () => revealCompleted++,
        ),
      );
      expect(find.byType(DawnIntro), findsNothing);
      expect(find.text('instant-home'), findsOneWidget);
      await tester.pump();
      expect(revealCompleted, 1);
    },
  );
}
