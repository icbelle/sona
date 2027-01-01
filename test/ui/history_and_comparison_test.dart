import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/innertube/home_adapter.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/screens/library_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/analytics/analytics_comparison.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

Map<String, dynamic> _track(int index) => {
  'musicResponsiveListItemRenderer': {
    'playlistItemData': {'videoId': 'history_$index'},
    'flexColumns': [
      for (final text in ['Song $index', 'Artist'])
        {
          'musicResponsiveListItemFlexColumnRenderer': {
            'text': {
              'runs': [
                {'text': text},
              ],
            },
          },
        },
    ],
  },
};
Map<String, dynamic> _token(String value) => {
  'continuationItemRenderer': {
    'continuationEndpoint': {
      'continuationCommand': {'token': value},
    },
  },
};

AnalyticsComparison _comparison(AnalyticsTimeframe tf, double delta) {
  final today = tf == AnalyticsTimeframe.today;
  final summary = AnalyticsSummary(
    timeframe: tf,
    from: DateTime(2026, 12, 23),
    to: DateTime(2026, 12, 24),
    activeListening: const Duration(hours: 3, minutes: 51, seconds: 28),
    dailyAverageListening: const Duration(hours: 3, minutes: 51, seconds: 28),
    plays: 90,
    skips: 0,
    comparison: PeriodComparison(
      previousFrom: DateTime(2026, 12, 22),
      previousTo: today
          ? DateTime(2026, 12, 22, 16, 20)
          : DateTime(2026, 12, 23),
      previousListening: const Duration(minutes: 4, seconds: 26),
      previousPlays: 3,
      previousUniqueArtists: 1,
      previousUniqueTracks: 1,
      previousDailyAverage: const Duration(minutes: 4, seconds: 26),
      listeningDeltaPercent: delta,
      playsDeltaPercent: 2900,
      dailyAverageDeltaPercent: delta,
    ),
  );
  return AnalyticsComparison(summary, AppStrings.tr);
}

void main() {
  test('Single day shows both actual dates, and large changes use absolute amounts', () {
    final c = _comparison(AnalyticsTimeframe.custom, 5121);
    expect(
      AppStrings.tr.statsSingleDayCaption(c.summary.from),
      "23 Aralık'ta dinlediğin toplam süre.",
    );
    expect(
      c.listeningMessage,
      '22 Aralık gününe göre 3 sa 47 dk daha fazla müzik dinledin.',
    );
    expect(c.badge(ComparisonMetric.plays)?.text, '↑ 87 çalma');
    expect(c.badge(ComparisonMetric.dailyAverage)?.text, '↑ 3 sa 47 dk');
    final tip = c.tooltip(ComparisonMetric.listening);
    expect(tip, contains('23 Aralık 2026 · 3 sa 51 dk'));
    expect(tip, contains('22 Aralık 2026 · 4 dk 26 sn'));
  });

  test('Comparison labels use exact window, same time yesterday, and a strict 500% cutoff', () {
    for (final entry in {
      AnalyticsTimeframe.last7Days: 7,
      AnalyticsTimeframe.last30Days: 30,
      AnalyticsTimeframe.last3Months: 90,
      AnalyticsTimeframe.last12Months: 365,
    }.entries) {
      expect(
        _comparison(entry.key, 500).listeningMessage,
        contains('Önceki ${entry.value} güne göre %500'),
      );
    }
    final today = _comparison(AnalyticsTimeframe.today, -12);
    expect(
      today.listeningMessage,
      contains('Düne göre bu saate kadar %12 daha az'),
    );
    expect(
      today.tooltip(ComparisonMetric.plays),
      contains('22 Aralık 2026 · 00:00 – 16:20 · 3 çalma'),
    );
    expect(
      _comparison(AnalyticsTimeframe.allTime, 12).listeningMessage,
      isNull,
    );
  });

  test('History accepts shelf and append continuation variants and retains repeats', () {
    final page = HomeAdapter.parseHistoryResponse({
      'continuationContents': {
        'musicShelfContinuation': {
          'contents': [_track(1), _track(1), _token('next')],
        },
      },
    });
    expect(page.continuation, 'next');
    expect(page.rows.expand((r) => r.items), hasLength(2));
    final append = HomeAdapter.parseHistoryResponse({
      'onResponseReceivedActions': [
        {
          'appendContinuationItemsAction': {
            'continuationItems': [_track(2), _token('last')],
          },
        },
      ],
    });
    expect(append.continuation, 'last');
    expect((append.rows.first.items.first as FeedTrack).track.title, 'Song 2');
  });

  testWidgets(
    'Library loads history near the bottom once and stops on a repeated token',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 720);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var nextCalls = 0;
      final pending = Completer<http.Response>();
      final client = MockClient((req) async {
        if (req.body.contains('FEmusic_history')) {
          return http.Response(
            jsonEncode({
              'contents': {
                'sectionListRenderer': {
                  'contents': [
                    {
                      'musicShelfRenderer': {
                        'contents': [for (var i = 0; i < 38; i++) _track(i)],
                      },
                    },
                    _token('older-history'),
                  ],
                },
              },
            }),
            200,
          );
        }
        if (req.body.contains('older-history')) {
          nextCalls++;
          return pending.future;
        }
        return http.Response('{}', 200);
      });
      addTearDown(client.close);
      final db = (await tester.runAsync(AppDatabase.openInMemory))!;
      final app = AppState(
        uiMode: UiMode.real,
        credentialStore: signedInCredentialStore(),
        settingsStore: InMemorySettingsStore(),
        audioEngine: FakeAudioEngine(),
        httpClient: client,
        database: db,
      );
      addTearDown(
        () => tester.runAsync(() async {
          await app.dispose();
          await db.close();
        }),
      );
      await tester.runAsync(() async {
        await app.init();
        await app.library.refreshListeningHistory();
      });
      expect(app.library.hasMoreHistory, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(app.palette.palette),
          home: Scaffold(
            body: LibraryScreen(
              appState: app,
              strings: AppStrings.tr,
              filterQuery: '',
              onOpenPlaylist: (_) {},
              onCreatePlaylist: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(nextCalls, 0);
      final scroll = tester
          .widget<CustomScrollView>(
            find.byKey(const ValueKey('library_scroll_all')),
          )
          .controller!;
      for (var i = 0; i < 5 && nextCalls == 0; i++) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
      }
      expect(nextCalls, 1);
      await app.library.loadMoreHistory();
      expect(nextCalls, 1);
      pending.complete(
        http.Response(
          jsonEncode({
            'continuationContents': {
              'sectionListContinuation': {
                'contents': [
                  {
                    'musicShelfRenderer': {
                      'contents': [_track(38)],
                    },
                  },
                  _token('older-history'),
                ],
              },
            },
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('Song 38'), findsOneWidget);
      expect(
        app.library.listeningHistory!.rows.expand((r) => r.items),
        hasLength(39),
      );
      expect(app.library.hasMoreHistory, isFalse);
      expect(nextCalls, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
