import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ytmusic_client/core/config/app_config.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/auth.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/core/innertube/lyrics_adapter.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/innertube/playback_reporter.dart';
import 'package:ytmusic_client/core/innertube/player_adapter.dart';
import 'package:ytmusic_client/core/innertube/radio_adapter.dart';
import 'package:ytmusic_client/core/lyrics/lrclib_client.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_language_detector.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_models.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_service.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_translation_models.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_translation_service.dart';
import 'package:ytmusic_client/core/playback/queue_source.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/lyrics_cache_dao.dart';
import 'package:ytmusic_client/core/storage/lyrics_translation_dao.dart';
import 'package:ytmusic_client/state/lyrics_state.dart';
import 'package:ytmusic_client/state/lyrics_translation_state.dart';
import 'package:ytmusic_client/state/playback_state.dart';
import 'package:ytmusic_client/state/queue_state.dart';
import 'package:ytmusic_client/state/settings_state.dart';

import '../../helpers/fake_audio_engine.dart';

void main() {
  group('LyricsLanguageDetector', () {
    test(
      'detects non-Latin scripts including mixed English/Japanese anime lyrics',
      () {
        expect(
          LyricsLanguageDetector.detect(const [
            'Break down',
            'Break down',
            'Ah 冷たく暗い 光を湛えた眼',
            '嘘つきのヴェールは 剥ぎ取れない',
          ]),
          'ja',
        );
        expect(
          LyricsLanguageDetector.detect(const ['너의 목소리가 들려', '오늘 밤도 별이 빛나']),
          'ko',
        );
        expect(
          LyricsLanguageDetector.detect(const ['夜空中最亮的星', '能否听清那仰望的人']),
          'zh',
        );
        expect(
          LyricsLanguageDetector.detect(const [
            'Ночь укроет этот город',
            'И мы снова будем рядом',
          ]),
          'ru',
        );
      },
    );

    test(
      'distinguishes Latin languages cleanly and evaluates mismatch accurately',
      () {
        final english = LyricsLanguageDetector.detect(const [
          'Hello darkness, my old friend',
          "I've come to talk with you again",
          'Because a vision softly creeping',
        ]);
        final turkish = LyricsLanguageDetector.detect(const [
          'Bu gece gözlerin yine uzaklarda',
          'Kalbimde bir sızı, sensiz yapamıyorum',
          'Bana dön artık, seni çok özledim',
        ]);
        final spanish = LyricsLanguageDetector.detect(const [
          'Cuando la noche cae sobre mi corazón',
          'Siempre quiero estar contigo mi amor',
        ]);
        final german = LyricsLanguageDetector.detect(const [
          'Ich weiß nicht wo die Zeit geblieben ist',
          'Du bist immer noch in meinem Herz',
        ]);
        final french = LyricsLanguageDetector.detect(const [
          'Je ne sais pas où tu es cette nuit',
          "C'est toujours dans mon cœur pour la vie",
        ]);
        final portuguese = LyricsLanguageDetector.detect(const [
          'Não sei por que você foi embora',
          'Meu coração ainda sente saudade de você',
        ]);

        expect(english, 'en');
        expect(turkish, 'tr');
        expect(spanish, 'es');
        expect(german, 'de');
        expect(french, 'fr');
        expect(portuguese, 'pt');

        // English lyrics in Turkish UI -> show translate; Turkish lyrics in Turkish UI -> hide.
        expect(
          LyricsLanguageDetector.isDifferentLanguage(
            detectedLang: english,
            targetLocale: 'tr',
          ),
          isTrue,
        );
        expect(
          LyricsLanguageDetector.isDifferentLanguage(
            detectedLang: turkish,
            targetLocale: 'tr-TR',
          ),
          isFalse,
        );
        expect(
          LyricsLanguageDetector.isDifferentLanguage(
            detectedLang: english,
            targetLocale: 'en-US',
          ),
          isFalse,
        );

        // Instrumental / punctuation-only lyrics produce no language.
        expect(
          LyricsLanguageDetector.detect(const ['', '• • •', '♪ ♪']),
          isNull,
        );
      },
    );
  });

  group('LyricsTranslationService & SQLite cache', () {
    test('batches synced lyrics in 1 UTF-8 POST request, preserves 1-to-1 alignment with instrumental gaps, and serves 0ms SQLite cache offline', () async {
      final db = await AppDatabase.openInMemory();
      addTearDown(db.close);
      final dao = LyricsTranslationDao(db);

      final doc = LyricsDocument(
        videoId: 'jp_synced_01',
        source: LyricsSource.lrclib,
        synced: true,
        lines: const [
          LyricLine(timestampMs: 0, text: '冷たく暗い 光を湛えた眼'),
          LyricLine(timestampMs: 4000, text: ''),
          LyricLine(timestampMs: 8000, text: '• • •'),
          LyricLine(timestampMs: 12000, text: '嘘つきのヴェールは 剥ぎ取れない'),
        ],
        rawLrc:
            '[00:00.00]冷たく暗い 光を湛えた眼\n'
            '[00:04.00]\n'
            '[00:08.00]• • •\n'
            '[00:12.00]嘘つきのヴェールは 剥ぎ取れない',
      );

      var httpCalls = 0;
      final onlineClient = MockClient((req) async {
        httpCalls++;
        expect(req.method, 'POST');
        expect(req.url.host, 'translate.googleapis.com');
        expect(req.url.path, '/translate_a/single');
        expect(req.url.queryParameters['client'], 'gtx');
        expect(req.url.queryParameters['tl'], 'tr');
        final bodyMap = Uri.splitQueryString(req.body);
        expect(bodyMap['q'], '冷たく暗い 光を湛えた眼\n嘘つきのヴェールは 剥ぎ取れない');
        final payload = [
          [
            ['Soğuk ve karanlık, ışıkla dolu gözler\n', '冷たく暗い 光を湛えた眼\n'],
            ['Yalancının peçesi sökülüp atılamaz', '嘘つきのヴェールは 剥ぎ取れない'],
          ],
          null,
          'ja',
        ];
        return http.Response.bytes(
          utf8.encode(jsonEncode(payload)),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = LyricsTranslationService(
        cacheDao: dao,
        httpClient: onlineClient,
      );

      final translated = await service.translateDocument(
        document: doc,
        targetLocale: 'tr',
      );
      expect(httpCalls, 1);
      expect(translated.fromCache, isFalse);
      expect(translated.detectedSourceLang, 'ja');
      expect(translated.lines, hasLength(4));
      expect(translated.lines[0], 'Soğuk ve karanlık, ışıkla dolu gözler');
      expect(translated.lines[1], isNull);
      expect(translated.lines[2], isNull);
      expect(translated.lines[3], 'Yalancının peçesi sökülüp atılamaz');

      // Recreate service with an offline failing HTTP client -> hits SQLite cache!
      final offlineService = LyricsTranslationService(
        cacheDao: dao,
        httpClient: MockClient((_) async => throw Exception('Offline')),
      );
      final cached = await offlineService.translateDocument(
        document: doc,
        targetLocale: 'tr',
      );
      expect(cached.fromCache, isTrue);
      expect(cached.lines, translated.lines);
      expect(cached.detectedSourceLang, 'ja');

      // Different target locale or updated source hash is a cache miss.
      expect(
        await offlineService.findCached(document: doc, targetLocale: 'de'),
        isNull,
      );
      final editedDoc = LyricsDocument(
        videoId: 'jp_synced_01',
        source: LyricsSource.lrclib,
        synced: true,
        lines: const [LyricLine(timestampMs: 0, text: '別の歌詞行です')],
      );
      expect(
        await offlineService.findCached(
          document: editedDoc,
          targetLocale: 'tr',
        ),
        isNull,
      );
    });

    test('segment-based fallback alignment prevents timestamp drift when newlines merge', () {
      // Suppose Google merges line 1 & 2 into one output segment without a newline,
      // while line 3 stays separate — line 3 must STILL land at index 2!
      final decoded = [
        [
          ['Merged first and second', 'First line\nSecond line\n'],
          ['Third translated line', 'Third line'],
        ],
        null,
        'en',
      ];
      final parsed = LyricsTranslationService.parseGoogleTranslateResponse(
        decoded,
        const ['First line', 'Second line', 'Third line'],
      );
      expect(parsed.detectedSourceLang, 'en');
      expect(parsed.lines, hasLength(3));
      expect(parsed.lines[0], 'Merged first and second');
      expect(parsed.lines[2], 'Third translated line');
    });

    test(
      'translates plain (unsynced) lyrics preserving blank stanza lines',
      () async {
        final db = await AppDatabase.openInMemory();
        addTearDown(db.close);
        final dao = LyricsTranslationDao(db);

        final doc = LyricsDocument(
          videoId: 'plain_es_01',
          source: LyricsSource.innertube,
          synced: false,
          plainLyrics: 'Hola mundo\n\nBuenas noches',
        );
        final client = MockClient((_) async {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                [
                  ['Hello world\n', 'Hola mundo\n'],
                  ['Good night', 'Buenas noches'],
                ],
                null,
                'es',
              ]),
            ),
            200,
          );
        });

        final service = LyricsTranslationService(
          cacheDao: dao,
          httpClient: client,
        );
        final res = await service.translateDocument(
          document: doc,
          targetLocale: 'en',
        );
        expect(res.lines, ['Hello world', null, 'Good night']);
      },
    );
  });

  group('LyricsTranslationState isolation & track-change lifecycle', () {
    test('ignores playback active-line ticks, preserves preferred mode across foreign/native track switches, and reverts cleanly on failure', () async {
      final db = await AppDatabase.openInMemory();
      addTearDown(db.close);
      final lyricsCacheDao = LyricsCacheDao(db);
      final translationDao = LyricsTranslationDao(db);

      // Track 1: Japanese lyrics (foreign to Turkish)
      await lyricsCacheDao.upsert(
        LyricsDocument(
          videoId: 'trk_ja',
          source: LyricsSource.lrclib,
          synced: true,
          lines: const [
            LyricLine(timestampMs: 0, text: '冷たく暗い 光を湛えた眼'),
            LyricLine(timestampMs: 5000, text: '嘘つきのヴェールは 剥ぎ取れない'),
          ],
          rawLrc: '[00:00.00]冷たく暗い 光を湛えた眼\n[00:05.00]嘘つきのヴェールは 剥ぎ取れない',
        ),
      );
      // Track 2: Turkish lyrics (same as Turkish app locale)
      await lyricsCacheDao.upsert(
        LyricsDocument(
          videoId: 'trk_tr',
          source: LyricsSource.lrclib,
          synced: true,
          lines: const [
            LyricLine(timestampMs: 0, text: 'Bu gece gözlerin yine uzaklarda'),
            LyricLine(
              timestampMs: 5000,
              text: 'Kalbimde bir sızı sensiz yapamıyorum',
            ),
          ],
          rawLrc: '[00:00.00]Bu gece gözlerin yine uzaklarda\n[00:05.00]Kalbimde bir sızı sensiz yapamıyorum',
        ),
      );
      // Track 3: English lyrics (foreign to Turkish)
      await lyricsCacheDao.upsert(
        LyricsDocument(
          videoId: 'trk_en',
          source: LyricsSource.lrclib,
          synced: true,
          lines: const [
            LyricLine(timestampMs: 0, text: 'Hello darkness my old friend'),
            LyricLine(
              timestampMs: 5000,
              text: "I've come to talk with you again",
            ),
          ],
          rawLrc: '[00:00.00]Hello darkness my old friend\n[00:05.00]I\'ve come to talk with you again',
        ),
      );

      var failNetwork = false;
      final httpClient = MockClient((req) async {
        if (req.url.host == 'translate.googleapis.com') {
          if (failNetwork) {
            return http.Response('Rate limited', 429);
          }
          final q = Uri.splitQueryString(req.body)['q'] ?? '';
          if (q.contains('冷たく')) {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode([
                  [
                    ['Soğuk gözler\n', '冷たく暗い 光を湛えた眼\n'],
                    ['Peçe sökülmez', '嘘つきのヴェールは 剥ぎ取れない'],
                  ],
                  null,
                  'ja',
                ]),
              ),
              200,
            );
          }
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                [
                  [
                    'Merhaba karanlık eski dostum\n',
                    'Hello darkness my old friend\n',
                  ],
                  [
                    'Seninle tekrar konuşmaya geldim',
                    "I've come to talk with you again",
                  ],
                ],
                null,
                'en',
              ]),
            ),
            200,
          );
        }
        if (req.url.path.endsWith('/player')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final vid = body['videoId'] as String;
          return http.Response(
            jsonEncode({
              'playabilityStatus': {'status': 'OK'},
              'videoDetails': {
                'videoId': vid,
                'title': 'Track $vid',
                'lengthSeconds': '180',
              },
              'streamingData': {
                'expiresInSeconds': '3600',
                'adaptiveFormats': [
                  {
                    'itag': 251,
                    'url': 'https://example.invalid/$vid.webm',
                    'mimeType': 'audio/webm; codecs="opus"',
                    'bitrate': 128000,
                  },
                ],
              },
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      });

      final auth = SapisidHashAuth(store: InMemoryCredentialStore());
      final innerTube = InnerTubeClient(
        httpClient: httpClient,
        config: AppConfig(),
        auth: auth,
        credentialStore: InMemoryCredentialStore(),
      );
      final engine = FakeAudioEngine();
      final playback = PlaybackState(
        engine: engine,
        queueSource: QueueSource(playerAdapter: PlayerAdapter(innerTube)),
        reporter: PlaybackReporter(
          httpClient: httpClient,
          auth: auth,
          config: AppConfig(),
          isEnabled: () => false,
        ),
        config: AppConfig(),
      );
      final queue = QueueState(radioAdapter: RadioAdapter(innerTube));
      final settings = SettingsState(
        auth: auth,
        settingsStore: InMemorySettingsStore(),
      );
      await settings.setLocaleCode('tr');

      final lyricsState = LyricsState()
        ..attach(
          service: LyricsService(
            cacheDao: lyricsCacheDao,
            lrclibClient: LrclibClient(httpClient: httpClient),
            innerTubeLyricsAdapter: LyricsAdapter(innerTube),
          ),
          playback: playback,
          queue: queue,
        );
      final translationState = LyricsTranslationState()
        ..attach(
          service: LyricsTranslationService(
            cacheDao: translationDao,
            httpClient: httpClient,
          ),
          lyrics: lyricsState,
          settings: settings,
        );
      addTearDown(() {
        translationState.dispose();
        lyricsState.dispose();
        settings.dispose();
        queue.dispose();
        playback.dispose();
      });

      // 1. Load Japanese track -> detected 'ja', canTranslate true for 'tr'.
      await lyricsState.loadFor(
        const Track(videoId: 'trk_ja', title: 'JP Track'),
      );
      expect(translationState.snapshot.detectedSourceLang, 'ja');
      expect(translationState.snapshot.canTranslate, isTrue);
      expect(translationState.snapshot.mode, LyricsTranslationMode.original);

      // 2. Playback ticks changing activeLineIndex must NOT notify LyricsTranslationState!
      var notifications = 0;
      translationState.addListener(() => notifications++);
      lyricsState.setOffset(const Duration(seconds: 6));
      lyricsState.setOffset(const Duration(seconds: 1));
      expect(notifications, 0);

      // 3. Switch to Both -> translates & caches.
      await translationState.setMode(LyricsTranslationMode.both);
      expect(translationState.snapshot.mode, LyricsTranslationMode.both);
      expect(translationState.snapshot.translation?.lineAt(0), 'Soğuk gözler');

      // 4. Switch to Turkish track -> hides translate button & resets effective mode
      //    to Original while remembering preferredMode == Both.
      await lyricsState.loadFor(
        const Track(videoId: 'trk_tr', title: 'TR Track'),
      );
      expect(translationState.snapshot.detectedSourceLang, 'tr');
      expect(translationState.snapshot.canTranslate, isFalse);
      expect(translationState.snapshot.mode, LyricsTranslationMode.original);
      expect(
        translationState.snapshot.preferredMode,
        LyricsTranslationMode.both,
      );

      // 5. Switch to English track -> auto-restores preferredMode == Both & translates!
      await lyricsState.loadFor(
        const Track(videoId: 'trk_en', title: 'EN Track'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(translationState.snapshot.canTranslate, isTrue);
      expect(translationState.snapshot.mode, LyricsTranslationMode.both);
      expect(
        translationState.snapshot.translation?.lineAt(0),
        'Merhaba karanlık eski dostum',
      );

      // 6. Rate-limit error on an uncached locale reverts cleanly to Original.
      failNetwork = true;
      await settings.setLocaleCode('de');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(translationState.snapshot.mode, LyricsTranslationMode.original);
      expect(translationState.snapshot.status, LyricsTranslationStatus.error);
    });
  });
}
