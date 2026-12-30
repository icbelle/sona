import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/config/client_identity.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/core/innertube/player_adapter.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/widgets/synced_video_viewport.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

String _hlsMasterPlaylist(String vid) =>
    '#EXTM3U\n'
    '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="251",NAME="Default",DEFAULT=YES,AUTOSELECT=YES,CHANNELS="2",URI="https://manifest.googlevideo.com/hls/$vid/audio_251.m3u8"\n'
    '#EXT-X-STREAM-INF:BANDWIDTH=2200000,CODECS="avc1.4D4020,mp4a.40.2",RESOLUTION=1280x720\n'
    'https://manifest.googlevideo.com/hls/$vid/video_720p_avc1.m3u8\n';

Map<String, dynamic> _visionOsPayloadWith403DirectAndHls(String vid) => {
  'playabilityStatus': {'status': 'OK'},
  'videoDetails': {
    'videoId': vid,
    'title': 'Song $vid',
    'author': 'Artist $vid',
    'lengthSeconds': '200',
  },
  'streamingData': {
    'expiresInSeconds': '21600',
    'hlsManifestUrl': 'https://manifest.googlevideo.com/hls/$vid/master.m3u8',
    'adaptiveFormats': [
      {
        'itag': 251,
        'url': 'https://rr1.googlevideo.com/videoplayback?id=$vid&itag=251',
        'mimeType': 'audio/webm; codecs="opus"',
        'bitrate': 160000,
        'contentLength': '3200000',
      },
      {
        'itag': 250,
        'url': 'https://rr1.googlevideo.com/videoplayback?id=$vid&itag=250',
        'mimeType': 'audio/webm; codecs="opus"',
        'bitrate': 70000,
        'contentLength': '1600000',
      },
      {
        'itag': 249,
        'url': 'https://rr1.googlevideo.com/videoplayback?id=$vid&itag=249',
        'mimeType': 'audio/webm; codecs="opus"',
        'bitrate': 50000,
        'contentLength': '1200000',
      },
    ],
  },
};

void main() {
  test('PlayerAdapter skips redundant 403 adaptive itags, remembers HLS preference per session, skips audio sub-playlist re-probe, and extracts 720p video from the same master manifest in 0 extra requests', () async {
    final probedDirectItags = <String>[];
    var masterFetchCount = 0;
    var audioSubProbeCount = 0;

    final mockHttp = MockClient((req) async {
      if (req.url.path == '/sw.js_data') {
        return http.Response(
          ')]}\'\n[[["Cg9WaXNpb3NPc1Zpc2l0b3JEYXRhVGVzdA%3D%3D"]]]',
          200,
        );
      }
      if (req.url.path.endsWith('/player')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final vid = body['videoId'] as String;
        return http.Response(
          jsonEncode(_visionOsPayloadWith403DirectAndHls(vid)),
          200,
          headers: _jsonHeaders,
        );
      }
      if (req.url.host == 'rr1.googlevideo.com') {
        probedDirectItags.add(
          '${req.url.queryParameters['id']}:${req.url.queryParameters['itag']}',
        );
        return http.Response('Forbidden', 403);
      }
      if (req.url.host == 'manifest.googlevideo.com') {
        if (req.url.path.endsWith('/master.m3u8')) {
          masterFetchCount++;
          final segs = req.url.pathSegments;
          final vid = segs[segs.length - 2];
          return http.Response(_hlsMasterPlaylist(vid), 200);
        }
        if (req.url.path.endsWith('/audio_251.m3u8')) {
          audioSubProbeCount++;
          return http.Response('#EXTM3U\n', 200);
        }
      }
      return http.Response('{}', 200, headers: _jsonHeaders);
    });

    final store = InMemoryCredentialStore();
    final client = InnerTubeClient(
      httpClient: mockHttp,
      config: AppConfig(playerIdentities: const [ClientIdentities.visionOs]),
      auth: SapisidHashAuth(store: store),
      credentialStore: store,
    );
    final adapter = PlayerAdapter(client);

    // Track 1: itag=251 returns 403 -> skips 250 & 249 immediately -> jumps to HLS!
    // Extracts BOTH audio sub-playlist AND 720p video variant from the single master fetch.
    final s1 = await adapter.resolveStream('vid_1');
    expect(
      s1.preferredFormat?.url,
      'https://manifest.googlevideo.com/hls/vid_1/audio_251.m3u8',
    );
    expect(s1.hasVideo, isTrue);
    expect(
      s1.videoStreamUrl,
      'https://manifest.googlevideo.com/hls/vid_1/video_720p_avc1.m3u8',
    );
    expect(s1.videoProbePending, isFalse);
    expect(probedDirectItags.where((e) => e.contains(':250')), isEmpty);
    expect(probedDirectItags.where((e) => e.contains(':249')), isEmpty);
    expect(masterFetchCount, 1);
    expect(audioSubProbeCount, 0);

    // Track 2: remembers VISIONOS prefers HLS -> ZERO direct 403 probes fired!
    probedDirectItags.clear();
    final s2 = await adapter.resolveStream('vid_2');
    expect(probedDirectItags, isEmpty);
    expect(
      s2.preferredFormat?.url,
      'https://manifest.googlevideo.com/hls/vid_2/audio_251.m3u8',
    );
    expect(
      s2.videoStreamUrl,
      'https://manifest.googlevideo.com/hls/vid_2/video_720p_avc1.m3u8',
    );
    expect(masterFetchCount, 2);
    expect(audioSubProbeCount, 0);
  });

  test('QueueState.startRadio starts playback immediately in parallel without waiting for slow /next radio response and enriches pairedVideoId once /next arrives', () async {
    final nextCompleter = Completer<void>();
    final engine = FakeAudioEngine();

    final mockHttp = MockClient((req) async {
      if (req.url.path.endsWith('/next')) {
        await nextCompleter.future;
        return http.Response(
          jsonEncode({
            'contents': {
              'singleColumnMusicWatchNextResultsRenderer': {
                'tabbedRenderer': {
                  'watchNextTabbedResultsRenderer': {
                    'tabs': [
                      {
                        'tabRenderer': {
                          'content': {
                            'musicQueueRenderer': {
                              'content': {
                                'playlistPanelRenderer': {
                                  'contents': [
                                    {
                                      'playlistPanelVideoWrapperRenderer': {
                                        'primaryRenderer': {
                                          'playlistPanelVideoRenderer': {
                                            'videoId': 'seed_atv',
                                            'title': {
                                              'runs': [
                                                {'text': 'Seed Song'},
                                              ],
                                            },
                                            'longBylineText': {
                                              'runs': [
                                                {'text': 'Seed Artist'},
                                              ],
                                            },
                                            'lengthText': {
                                              'runs': [
                                                {'text': '3:20'},
                                              ],
                                            },
                                          },
                                        },
                                        'counterpart': [
                                          {
                                            'counterpartRenderer': {
                                              'playlistPanelVideoRenderer': {
                                                'videoId': 'seed_omv_vid',
                                              },
                                            },
                                          },
                                        ],
                                      },
                                    },
                                    {
                                      'playlistPanelVideoRenderer': {
                                        'videoId': 'radio_next_1',
                                        'title': {
                                          'runs': [
                                            {'text': 'Up Next 1'},
                                          ],
                                        },
                                        'longBylineText': {
                                          'runs': [
                                            {'text': 'Next Artist'},
                                          ],
                                        },
                                      },
                                    },
                                  ],
                                },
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
          }),
          200,
          headers: _jsonHeaders,
        );
      }
      if (req.url.path.endsWith('/player')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final vid = body['videoId'] as String;
        if (vid == 'seed_omv_vid') {
          return http.Response(
            jsonEncode({
              'playabilityStatus': {'status': 'OK'},
              'videoDetails': {
                'videoId': vid,
                'title': 'Official Video',
                'musicVideoType': 'MUSIC_VIDEO_TYPE_OMV',
              },
              'streamingData': {
                'expiresInSeconds': '21600',
                'hlsManifestUrl':
                    'https://manifest.googlevideo.com/hls/$vid/master.m3u8',
              },
            }),
            200,
            headers: _jsonHeaders,
          );
        }
        return http.Response(
          jsonEncode({
            'playabilityStatus': {'status': 'OK'},
            'videoDetails': {
              'videoId': vid,
              'title': 'Seed Song',
              'author': 'Seed Artist',
              'lengthSeconds': '200',
              'musicVideoType': 'MUSIC_VIDEO_TYPE_ATV',
            },
            'streamingData': {
              'expiresInSeconds': '21600',
              'adaptiveFormats': [
                {
                  'itag': 251,
                  'url': 'https://rr1.googlevideo.com/videoplayback?id=$vid',
                  'mimeType': 'audio/webm; codecs="opus"',
                  'bitrate': 160000,
                },
              ],
            },
          }),
          200,
          headers: _jsonHeaders,
        );
      }
      if (req.url.host == 'manifest.googlevideo.com') {
        return http.Response(_hlsMasterPlaylist('seed_omv_vid'), 200);
      }
      if (req.url.host.endsWith('googlevideo.com')) {
        return http.Response('', 206);
      }
      return http.Response('{}', 200, headers: _jsonHeaders);
    });

    final app = AppState(
      uiMode: UiMode.real,
      config: AppConfig(
        bootstrapVisitorData: false,
        playerIdentities: const [ClientIdentities.visionOs],
      ),
      settingsStore: InMemorySettingsStore(),
      credentialStore: signedInCredentialStore(),
      httpClient: mockHttp,
      audioEngine: engine,
    );
    await app.init();
    addTearDown(app.dispose);

    // Start radio while /next is STILL hung behind nextCompleter!
    final radioFuture = app.queue.startRadio(
      const Track(
        videoId: 'seed_atv',
        title: 'Seed Song',
        artists: [ArtistRef(name: 'Seed Artist')],
        videoType: 'MUSIC_VIDEO_TYPE_ATV',
      ),
      autoPlay: true,
    );

    // Playback MUST already have opened & started BEFORE /next completes!
    for (var i = 0; i < 20 && engine.openedUris.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(engine.openedUris, hasLength(1));
    expect(app.playback.snapshot.phase, PlaybackPhase.playing);
    expect(app.playback.snapshot.track?.videoId, 'seed_atv');

    // Now let /next arrive -> enriches track with pairedVideoId and resolves official MV!
    nextCompleter.complete();
    await radioFuture;
    for (
      var i = 0;
      i < 20 && app.playback.snapshot.videoStreamUrl == null;
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(app.queue.snapshot.items, hasLength(2));
    expect(app.playback.snapshot.track?.pairedVideoId, 'seed_omv_vid');
    expect(
      app.playback.snapshot.videoStreamUrl,
      'https://manifest.googlevideo.com/hls/seed_omv_vid/video_720p_avc1.m3u8',
    );
  });

  test('SyncedVideoViewport uses HLS-aware lead offset and reveals video immediately within soft rate catch-up window instead of extra hr-seek loops', () {
    expect(
      computeVideoOpenStart(
        liveAudioPosition: const Duration(seconds: 30),
        isPlaying: true,
        trackDuration: const Duration(minutes: 3),
        isHls: true,
      ),
      const Duration(milliseconds: 31250),
    );
    expect(
      computeVideoOpenStart(
        liveAudioPosition: const Duration(seconds: 30),
        isPlaying: true,
        trackDuration: const Duration(minutes: 3),
        isHls: false,
      ),
      const Duration(milliseconds: 30850),
    );

    // Within soft catch-up behind window (-0.80s with softCatchupBehindSec=1.35) -> playNow immediately!
    final softPlay = computeVideoSyncLockDecision(
      liveAudioPosition: const Duration(seconds: 45),
      videoPosition: const Duration(milliseconds: 44200),
      isPlaying: true,
      preLockSeekAttempts: 0,
      trackDuration: const Duration(seconds: 210),
      softCatchupBehindSec: 1.35,
    );
    expect(softPlay.action, VideoSyncLockAction.playNow);

    // Far behind (-2.0s) still performs a single exact seek-ahead retry.
    final farBehind = computeVideoSyncLockDecision(
      liveAudioPosition: const Duration(seconds: 45),
      videoPosition: const Duration(seconds: 43),
      isPlaying: true,
      preLockSeekAttempts: 0,
      maxPreLockSeekAttempts: 1,
      trackDuration: const Duration(seconds: 210),
      softCatchupBehindSec: 1.35,
    );
    expect(farBehind.action, VideoSyncLockAction.seekAheadAndRetry);
  });
}
