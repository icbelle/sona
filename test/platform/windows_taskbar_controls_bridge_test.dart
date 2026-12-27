import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/platform/windows_taskbar_controls_bridge.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

MockClient _taskbarMockClient() => MockClient((req) async {
  if (req.url.path.endsWith('/player')) {
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    final videoId = body['videoId'] as String? ?? 'tb_vid_1';
    return http.Response(
      jsonEncode({
        'playabilityStatus': {'status': 'OK'},
        'videoDetails': {
          'videoId': videoId,
          'title': videoId == 'tb_vid_2' ? 'Second Song' : 'First Song',
          'lengthSeconds': '180',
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('WindowsTaskbarControlsBridge syncs state, localizes tooltips, deduplicates ticks, and dispatches native clicks', () async {
    const channel = MethodChannel('sona/taskbar_controls_test');
    final sentUpdates = <Map<String, Object?>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'updateState') {
            sentUpdates.add(Map<String, Object?>.from(call.arguments as Map));
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final engine = FakeAudioEngine();
    final db = await AppDatabase.openInMemory();
    final client = _taskbarMockClient();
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

    final bridge = WindowsTaskbarControlsBridge(
      appState: app,
      channel: channel,
    );

    try {
      bridge.attach();
      await Future<void>.delayed(Duration.zero);

      // Initial idle signed-in state: Play enabled (resume last), Prev/Next disabled.
      expect(sentUpdates, hasLength(1));
      expect(sentUpdates.last['isPlaying'], isFalse);
      expect(sentUpdates.last['canPlayPause'], isTrue);
      expect(sentUpdates.last['canPrevious'], isFalse);
      expect(sentUpdates.last['canNext'], isFalse);
      expect(sentUpdates.last['thumbnailTooltip'], 'Sona');
      expect(sentUpdates.last['playPauseTooltip'], AppStrings.en.playAction);

      // Load a 2-track queue and start playing Track 1.
      await app.queue.loadTracks(
        const [
          Track(
            videoId: 'tb_vid_1',
            title: 'First Song',
            artists: [ArtistRef(name: 'Artist One')],
            duration: Duration(minutes: 3),
          ),
          Track(
            videoId: 'tb_vid_2',
            title: 'Second Song',
            artists: [ArtistRef(name: 'Artist Two')],
            duration: Duration(minutes: 3),
          ),
        ],
        origin: QueueOrigin.home,
        autoPlay: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(sentUpdates.last['isPlaying'], isTrue);
      expect(sentUpdates.last['canPrevious'], isTrue);
      expect(sentUpdates.last['canPlayPause'], isTrue);
      expect(sentUpdates.last['canNext'], isTrue);
      expect(sentUpdates.last['playPauseTooltip'], AppStrings.en.pause);
      expect(sentUpdates.last['thumbnailTooltip'], 'First Song — Artist One');

      // Position ticks must NOT spam taskbar MethodChannel updates.
      final countBeforeTicks = sentUpdates.length;
      engine.emitPosition(const Duration(seconds: 1));
      engine.emitPosition(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(sentUpdates.length, countBeforeTicks);

      // Switching app language to Turkish updates button tooltips immediately.
      await app.settings.setLocaleCode('tr');
      await Future<void>.delayed(Duration.zero);
      expect(
        sentUpdates.last['prevTooltip'],
        AppStrings.ofCode('tr').globalHotkeysActionLabel('previousTrack'),
      );
      expect(
        sentUpdates.last['playPauseTooltip'],
        AppStrings.ofCode('tr').pause,
      );
      expect(
        sentUpdates.last['nextTooltip'],
        AppStrings.ofCode('tr').globalHotkeysActionLabel('nextTrack'),
      );

      // Simulate native THBN_CLICKED -> onTaskbarAction('next') -> advances to Track 2.
      const codec = StandardMethodCodec();
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            channel.name,
            codec.encodeMethodCall(const MethodCall('onTaskbarAction', 'next')),
            (_) {},
          );
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(app.playback.snapshot.track?.videoId, 'tb_vid_2');
      expect(sentUpdates.last['thumbnailTooltip'], 'Second Song — Artist Two');

      // Simulate native THBN_CLICKED -> onTaskbarAction('playPause') -> pauses playback.
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            channel.name,
            codec.encodeMethodCall(
              const MethodCall('onTaskbarAction', 'playPause'),
            ),
            (_) {},
          );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(app.playback.snapshot.phase, PlaybackPhase.paused);
      expect(sentUpdates.last['isPlaying'], isFalse);

      // Simulate native THBN_CLICKED -> onTaskbarAction('previous') -> returns to Track 1.
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            channel.name,
            codec.encodeMethodCall(
              const MethodCall('onTaskbarAction', 'previous'),
            ),
            (_) {},
          );
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(app.playback.snapshot.track?.videoId, 'tb_vid_1');
    } finally {
      bridge.dispose();
      await app.dispose();
      await db.close();
      client.close();
    }
  });
}
