import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/config/client_identity.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/core/innertube/playback_reporter.dart';
import 'package:ytmusic_client/core/innertube/player_adapter.dart';
import 'package:ytmusic_client/core/playback/diagnostics_formatter.dart';
import 'package:ytmusic_client/core/playback/queue_source.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/playback_state.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';

import '../../helpers/fake_audio_engine.dart';

Map<String, dynamic> _playerResponseJson({
  String url = 'https://rr1---sn-test.googlevideo.com/videoplayback?itag=251&c=VISIONOS&sig=SECRET',
  int contentLength = 1200000,
}) {
  return {
    'playabilityStatus': {'status': 'OK'},
    'streamingData': {
      'expiresInSeconds': '21540',
      'adaptiveFormats': [
        {
          'itag': 251,
          'url': url,
          'mimeType': 'audio/webm; codecs="opus"',
          'bitrate': 142000,
          'audioSampleRate': '48000',
          'audioChannels': 2,
          'contentLength': '$contentLength',
        },
      ],
    },
  };
}

void main() {
  group('Diagnostics sanitizer & report formatter', () {
    test('redacts cookies, tokens, emails, googlevideo signatures, and local user paths', () {
      const raw =
          r'Error at C:\Users\alice\AppData\Local\Sona for alice@example.com '
          'Cookie: SAPISID=supersecret123 Authorization: SAPISIDHASH_abc '
          'https://rr2---sn-abc.googlevideo.com/videoplayback?itag=251&c=VISIONOS&sig=TOPSECRET&ip=1.2.3.4';

      final safe = sanitizeDiagnosticLine(raw);
      expect(safe, isNot(contains('alice')));
      expect(safe, isNot(contains('supersecret123')));
      expect(safe, isNot(contains('SAPISIDHASH_abc')));
      expect(safe, isNot(contains('TOPSECRET')));
      expect(safe, contains('<user-dir>'));
      expect(safe, contains('<redacted-email>'));
      expect(
        safe,
        contains(
          'https://rr2---sn-abc.googlevideo.com/videoplayback?itag=251&c=VISIONOS&...',
        ),
      );
    });

    test('redacts IP addresses and signatures in path-style HLS googlevideo URLs', () {
      const hlsLine =
          '[mpv:error/ffmpeg/demuxer] hls: Error when loading first segment '
          "'https://rr1---sn-u0g3n5u-5qcl.googlevideo.com/videoplayback/id/7d1ca1/itag/233/ip/46.196.173.196/hls_chunk_host/rr1---sn-u0g3n5u-5qcl.googlevideo.com/bui/SECRETBUI/spc/SECRETSPC/sig/SECRETSIG/lsig/SECRETLSIG/file/seg.ts'";
      const manifestLine =
          '[mpv:v/ffmpeg] Opening https://manifest.googlevideo.com/api/manifest/hls_variant/expire/1798079415/ip/46.196.173.196/playback_host/rr1---sn-u0g3n5u-5qcl.googlevideo.com/sig/SECRETSIG/file/index.m3u8';

      final safeHls = sanitizeDiagnosticLine(hlsLine);
      final safeManifest = sanitizeDiagnosticLine(manifestLine);

      for (final s in [safeHls, safeManifest]) {
        expect(s, isNot(contains('46.196.173.196')));
        expect(s, isNot(contains('SECRETSIG')));
        expect(s, isNot(contains('SECRETLSIG')));
        expect(s, isNot(contains('SECRETBUI')));
        expect(s, isNot(contains('SECRETSPC')));
      }
      expect(
        safeHls,
        contains(
          'https://rr1---sn-u0g3n5u-5qcl.googlevideo.com/videoplayback/itag=233&host=rr1---sn-u0g3n5u-5qcl.googlevideo.com&...',
        ),
      );
      expect(
        safeManifest,
        contains(
          'https://manifest.googlevideo.com/api/manifest/hls_variant/host=rr1---sn-u0g3n5u-5qcl.googlevideo.com&...',
        ),
      );
    });

    test('summarizeDownloadFailure classifies common failure causes cleanly', () {
      expect(
        summarizeDownloadFailure('InnerTubeAuthException: AUTH_REQUIRED'),
        'Sign in required',
      );
      expect(
        summarizeDownloadFailure(
          'HandshakeException: Handshake error in client (DECODE_ERROR(tls13_client.cc:129))',
        ),
        'TLS handshake failed (check DPI/antivirus)',
      );
      expect(
        AppStrings.en.streamError(
          'TLS handshake failed ... [TVHTML5: AUTH_REQUIRED (Sign in)]',
        ),
        contains('TLS handshake failed'),
      );
      expect(
        summarizeDownloadFailure('TimeoutException after 0:00:08'),
        'Network timeout',
      );
      expect(
        summarizeDownloadFailure(
          'No direct downloadable audio format available (HLS-only streams)',
        ),
        'HLS-only stream (not downloadable)',
      );
      expect(
        summarizeDownloadFailure(
          'No reachable audio stream across player clients: ALL_CLIENTS_FAILED',
        ),
        'Stream unavailable or blocked',
      );
      expect(
        summarizeDownloadFailure('HTTP 403 forbidden'),
        'Access blocked (HTTP 403)',
      );
    });

    test(
      'buildDiagnosticReport formats sanitized summary and recent events',
      () {
        final report = buildDiagnosticReport(
          timestampUtc: DateTime.utc(2026, 12, 23, 20, 0),
          appVersion: '1.1.0',
          osVersion: 'Windows 11',
          isAuthenticated: true,
          accountCount: 1,
          audioDeviceId: 'auto',
          audioDeviceCount: 2,
          engineInstanceId: 1,
          playbackPhase: 'buffering',
          resolvedByClient: 'VISIONOS',
          activeVideoId: 'vid_diag_01',
          position: Duration.zero,
          duration: const Duration(minutes: 3, seconds: 19),
          bufferedPosition: Duration.zero,
          lastError: 'Stream timed out for bob@example.com',
          failedDownloads: const [
            'vid_diag_01: Network timeout (C:\\Users\\bob\\dl)',
          ],
          recentLogs: const ['[probe] VISIONOS itag=251 -> HTTP 206'],
        );

        expect(report, contains('Sona Diagnostics Report'));
        expect(report, contains('App Version: 1.1.0'));
        expect(
          report,
          contains(
            'Playback: phase=buffering | client=VISIONOS | pos=0:00/3:19 | buffered=0:00',
          ),
        );
        expect(report, contains('Failed Downloads: 1'));
        expect(report, isNot(contains('bob')));
        expect(report, contains('[probe] VISIONOS itag=251 -> HTTP 206'));
      },
    );
  });

  group('PlayerAdapter bounded-range timeout fallback', () {
    test('falls back to bounded bytes=0-65535 when unbounded bytes=0- times out while keeping mid-file check', () async {
      final seenRanges = <String?>[];
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/player')) {
          return http.Response(
            jsonEncode(_playerResponseJson()),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        final range = req.headers['Range'];
        seenRanges.add(range);
        if (range == 'bytes=0-') {
          throw TimeoutException('Proxy/antivirus buffered unbounded range');
        }
        return http.Response('', 206);
      });

      final store = InMemoryCredentialStore();
      final auth = SapisidHashAuth(store: store);
      final client = InnerTubeClient(
        httpClient: mockHttp,
        config: AppConfig(
          playerIdentities: const [ClientIdentities.visionOs],
          verifyStreamReachability: true,
          bootstrapVisitorData: false,
        ),
        auth: auth,
        credentialStore: store,
      );
      final adapter = PlayerAdapter(client);

      final info = await adapter.resolveStream('vid_timeout_fb');
      expect(info.resolvedByClient, 'VISIONOS');
      expect(seenRanges, contains('bytes=0-'));
      expect(seenRanges, contains(PlayerAdapter.boundedStartProbeRange));
      expect(seenRanges, contains(PlayerAdapter.midFileProbeRange));
      expect(
        info.resolutionLogs.any((l) => l.contains('timeout fallback')),
        isTrue,
      );
    });

    test('buildFallbackCdnUris derives secondary googlevideo hosts from mn and fallback_host', () {
      final primary = Uri.parse(
        'https://rr1---sn-u0g3n5u-5qcl.googlevideo.com/videoplayback?itag=251&mn=sn-u0g3n5u-5qcl,sn-nv47lnsk&fallback_host=rr2---sn-alt.googlevideo.com',
      );
      final fallbacks = PlayerAdapter.buildFallbackCdnUris(primary);
      expect(fallbacks.map((u) => u.host).toList(), [
        'rr2---sn-alt.googlevideo.com',
        'rr1---sn-nv47lnsk.googlevideo.com',
      ]);

      // Rejects untrusted non-googlevideo fallback_host values.
      final untrusted = Uri.parse(
        'https://rr1---sn-local.googlevideo.com/videoplayback?fallback_host=evil.example.com',
      );
      expect(PlayerAdapter.buildFallbackCdnUris(untrusted), isEmpty);
    });

    test('fails over to mn secondary CDN host when primary GGC node throws HandshakeException', () async {
      final probedHosts = <String>[];
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/player')) {
          return http.Response(
            jsonEncode(
              _playerResponseJson(
                url: 'https://rr1---sn-u0g3n5u-5qcl.googlevideo.com/videoplayback?itag=251&c=VISIONOS&mn=sn-u0g3n5u-5qcl%2Csn-nv47lnsk',
              ),
            ),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        probedHosts.add(req.url.host);
        if (req.url.host == 'rr1---sn-u0g3n5u-5qcl.googlevideo.com') {
          throw const HandshakeException(
            'Handshake error in client (DECODE_ERROR(tls13_client.cc:129))',
          );
        }
        return http.Response('', 206);
      });

      final store = InMemoryCredentialStore();
      final auth = SapisidHashAuth(store: store);
      final client = InnerTubeClient(
        httpClient: mockHttp,
        config: AppConfig(
          playerIdentities: const [ClientIdentities.visionOs],
          verifyStreamReachability: true,
          bootstrapVisitorData: false,
        ),
        auth: auth,
        credentialStore: store,
      );
      final adapter = PlayerAdapter(client);

      final info = await adapter.resolveStream('vid_tls_failover');
      expect(info.resolvedByClient, 'VISIONOS');
      expect(
        Uri.parse(info.preferredFormat!.url).host,
        'rr1---sn-nv47lnsk.googlevideo.com',
      );
      expect(probedHosts, contains('rr1---sn-u0g3n5u-5qcl.googlevideo.com'));
      expect(probedHosts, contains('rr1---sn-nv47lnsk.googlevideo.com'));
    });

    test('skips broken HLS playback_host after TLS failure and reports actionable TLS error when all hosts fail', () async {
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/player')) {
          final payload = _playerResponseJson(
            url: 'https://rr1---sn-u0g3n5u-5qcl.googlevideo.com/videoplayback?itag=251&c=VISIONOS&mn=sn-u0g3n5u-5qcl%2Csn-nv47lnsk',
          );
          (payload['streamingData'] as Map<String, dynamic>)['hlsManifestUrl'] = 'https://manifest.googlevideo.com/api/manifest/hls_variant/playback_host/rr1---sn-u0g3n5u-5qcl.googlevideo.com/file/index.m3u8';
          return http.Response(
            jsonEncode(payload),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.host == 'manifest.googlevideo.com') {
          return http.Response('#EXTM3U', 200);
        }
        throw const HandshakeException(
          'Handshake error in client (DECODE_ERROR(tls13_client.cc:129))',
        );
      });

      final store = InMemoryCredentialStore();
      final auth = SapisidHashAuth(store: store);
      final client = InnerTubeClient(
        httpClient: mockHttp,
        config: AppConfig(
          playerIdentities: const [ClientIdentities.visionOs],
          verifyStreamReachability: true,
          bootstrapVisitorData: false,
        ),
        auth: auth,
        credentialStore: store,
      );
      final adapter = PlayerAdapter(client);

      await expectLater(
        () => adapter.resolveStream('vid_tls_all_dead'),
        throwsA(
          isA<InnerTubeNetworkException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('TLS handshake failed'),
              contains('GoodbyeDPI'),
              contains('hlsManifestUrl skipped'),
            ),
          ),
        ),
      );
    });
  });

  group('PlaybackState buffering stall watchdog', () {
    PlaybackState createState({
      required FakeAudioEngine engine,
      required MockClient httpClient,
      Duration stallTimeout = const Duration(milliseconds: 90),
    }) {
      final store = InMemoryCredentialStore();
      final auth = SapisidHashAuth(store: store);
      final config = AppConfig(
        playerIdentities: const [ClientIdentities.visionOs],
        verifyStreamReachability: false,
        bootstrapVisitorData: false,
      );
      final client = InnerTubeClient(
        httpClient: httpClient,
        config: config,
        auth: auth,
        credentialStore: store,
      );
      final adapter = PlayerAdapter(client);
      final queueSource = QueueSource(playerAdapter: adapter);
      final reporter = PlaybackReporter(
        httpClient: httpClient,
        auth: auth,
        config: config,
        isEnabled: () => false,
      );
      return PlaybackState(
        engine: engine,
        queueSource: queueSource,
        reporter: reporter,
        config: config,
        bufferingStallTimeout: stallTimeout,
      );
    }

    test('refreshes stream on first 0s-buffered stall and surfaces PlaybackPhase.error on persistent stall', () async {
      var playerCalls = 0;
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/player')) {
          playerCalls++;
          return http.Response(
            jsonEncode(_playerResponseJson()),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('', 206);
      });
      final engine = FakeAudioEngine();
      final state = createState(engine: engine, httpClient: mockHttp);
      addTearDown(state.dispose);

      const track = Track(
        videoId: 'vid_stall_net',
        title: 'Stalled Network Track',
        duration: Duration(minutes: 3),
      );
      await state.play(track, origin: QueueOrigin.search);
      expect(playerCalls, 1);

      // Simulate mpv stuck in buffering with 0s buffered.
      engine.emitBuffering(true);
      await Future<void>.delayed(const Duration(milliseconds: 140));

      // First stall triggers force-refresh stream resolution.
      expect(playerCalls, 2);
      expect(
        state.snapshot.diagnosticLogs.any(
          (l) => l.contains('force-refreshing stream'),
        ),
        isTrue,
      );

      // Simulate the reopened stream also stalling in buffering with 0s buffered
      // -> cleanly transitions to PlaybackPhase.error instead of spinning forever.
      engine.emitBuffering(true);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(state.snapshot.phase, PlaybackPhase.error);
      expect(
        state.snapshot.lastFailure?.userMessage,
        contains('Stream timed out while buffering'),
      );
    });

    test('reloads audio engine when buffering stalls with buffered bytes already present (WASAPI hang)', () async {
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/player')) {
          return http.Response(
            jsonEncode(_playerResponseJson()),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('', 206);
      });
      final engine = FakeAudioEngine();
      final state = createState(engine: engine, httpClient: mockHttp);
      addTearDown(state.dispose);

      const track = Track(
        videoId: 'vid_stall_ao',
        title: 'Stalled WASAPI Track',
        duration: Duration(minutes: 3),
      );
      await state.play(track, origin: QueueOrigin.search);
      final initialInstance = engine.instanceId;

      engine.emitBuffered(const Duration(seconds: 12));
      engine.emitBuffering(true);
      await Future<void>.delayed(const Duration(milliseconds: 140));

      expect(engine.instanceId, greaterThan(initialInstance));
      expect(
        state.snapshot.diagnosticLogs.any(
          (l) => l.contains('reloading audio engine'),
        ),
        isTrue,
      );
    });

    test('cancels watchdog when position advances normally', () async {
      var playerCalls = 0;
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/player')) {
          playerCalls++;
          return http.Response(
            jsonEncode(_playerResponseJson()),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('', 206);
      });
      final engine = FakeAudioEngine();
      final state = createState(
        engine: engine,
        httpClient: mockHttp,
        stallTimeout: const Duration(milliseconds: 120),
      );
      addTearDown(state.dispose);

      const track = Track(
        videoId: 'vid_ok_01',
        title: 'Healthy Track',
        duration: Duration(minutes: 3),
      );
      await state.play(track, origin: QueueOrigin.search);
      engine.emitBuffering(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      engine.emitPosition(const Duration(seconds: 1));
      engine.emitBuffering(false);
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(playerCalls, 1);
      expect(state.snapshot.phase, PlaybackPhase.playing);
    });

    test('selectBestHlsAudioVariant picks single best audio-only sub-playlist instead of master variant', () async {
      const masterM3u8 = '''
#EXTM3U
#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="233",NAME="Default",DEFAULT=YES,AUTOSELECT=YES,CHANNELS="2",URI="https://manifest.googlevideo.com/api/manifest/hls_playlist/itag/233/index.m3u8"
#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="234",NAME="Descriptive",DEFAULT=NO,AUTOSELECT=NO,CHANNELS="2",URI="https://manifest.googlevideo.com/api/manifest/hls_playlist/itag/234/desc.m3u8"
#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="234",NAME="Original",DEFAULT=YES,AUTOSELECT=YES,CHANNELS="2",URI="https://manifest.googlevideo.com/api/manifest/hls_playlist/itag/234/index.m3u8"
#EXT-X-STREAM-INF:BANDWIDTH=1500000,RESOLUTION=1280x720,AUDIO="234"
https://manifest.googlevideo.com/api/manifest/hls_playlist/itag/136/index.m3u8
''';

      expect(
        PlayerAdapter.selectBestHlsAudioVariant(masterM3u8),
        'https://manifest.googlevideo.com/api/manifest/hls_playlist/itag/234/index.m3u8',
      );

      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/player')) {
          final payload = _playerResponseJson(
            url: 'https://rr1---sn-test.googlevideo.com/videoplayback?itag=251',
          );
          (payload['streamingData'] as Map<String, dynamic>)['hlsManifestUrl'] = 'https://manifest.googlevideo.com/api/manifest/hls_variant/master.m3u8';
          return http.Response(
            jsonEncode(payload),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.toString().contains('hls_variant/master.m3u8')) {
          return http.Response(masterM3u8, 200);
        }
        if (req.url.toString().contains('/itag/234/index.m3u8')) {
          return http.Response('#EXTM3U\n#EXTINF:5.0,\nseg0.ts', 200);
        }
        return http.Response('', 403);
      });

      final store = InMemoryCredentialStore();
      final auth = SapisidHashAuth(store: store);
      final client = InnerTubeClient(
        httpClient: mockHttp,
        config: AppConfig(
          playerIdentities: const [ClientIdentities.visionOs],
          verifyStreamReachability: true,
          bootstrapVisitorData: false,
        ),
        auth: auth,
        credentialStore: store,
      );
      final adapter = PlayerAdapter(client);

      final info = await adapter.resolveStream('vid_hls_audio_sub');
      expect(
        info.preferredFormat!.url,
        'https://manifest.googlevideo.com/api/manifest/hls_playlist/itag/234/index.m3u8',
      );
      expect(
        info.resolutionLogs.any((l) => l.contains('audio-only sub-playlist')),
        isTrue,
      );
    });

    test('deprioritizes failing VISIONOS client on avformat_open_input failure and retries on next healthy client', () async {
      final requestedClients = <String>[];
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/player')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final clientName =
              ((body['context'] as Map)['client'] as Map)['clientName']
                  as String;
          requestedClients.add(clientName);
          return http.Response(
            jsonEncode(
              _playerResponseJson(
                url:
                    'https://rr1---sn-test.googlevideo.com/videoplayback?itag=251&c=$clientName',
              ),
            ),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('', 206);
      });

      final engine = FakeAudioEngine();
      final store = InMemoryCredentialStore();
      final auth = SapisidHashAuth(store: store);
      final config = AppConfig(
        playerIdentities: const [
          ClientIdentities.visionOs,
          ClientIdentities.android,
        ],
        verifyStreamReachability: false,
        bootstrapVisitorData: false,
      );
      final client = InnerTubeClient(
        httpClient: mockHttp,
        config: config,
        auth: auth,
        credentialStore: store,
      );
      final queueSource = QueueSource(playerAdapter: PlayerAdapter(client));
      final state = PlaybackState(
        engine: engine,
        queueSource: queueSource,
        reporter: PlaybackReporter(
          httpClient: mockHttp,
          auth: auth,
          config: config,
          isEnabled: () => false,
        ),
        config: config,
      );
      addTearDown(state.dispose);

      const track = Track(
        videoId: 'vid_failover_hls',
        title: 'HLS Failover Track',
        duration: Duration(minutes: 3),
      );
      await state.play(track, origin: QueueOrigin.search);
      expect(state.snapshot.resolvedByClient, 'VISIONOS');

      // Simulate libmpv avformat_open_input failure -> must deprioritize VISIONOS
      // and transparently recover via ANDROID without surfacing an error state.
      engine.emitError(
        'avformat_open_input() failed (Opening failed or was aborted: https://manifest.googlevideo.com/api/manifest/hls_variant/...)',
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(requestedClients, ['VISIONOS', 'ANDROID']);
      expect(state.snapshot.resolvedByClient, 'ANDROID');
      expect(state.snapshot.phase, PlaybackPhase.playing);
    });
  });
}
