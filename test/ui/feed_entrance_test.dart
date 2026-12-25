import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/widgets/motion/feed_entrance.dart';
import 'package:ytmusic_client/ui/widgets/shore_backdrop.dart';

void main() {
  Widget list({bool ready = true, bool reduced = false}) => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: ContentRevealGate(
        ready: ready,
        child: Center(
          child: SizedBox(
            height: 200,
            width: 240,
            child: FeedEntrance(
              padding: EdgeInsets.zero,
              children: [
                for (var i = 0; i < 12; i++)
                  SizedBox(height: 100, child: Text('item $i')),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('Splash release staggers quartic entrances by 68ms', (
    tester,
  ) async {
    await tester.pumpWidget(list(ready: false));
    final first = find.text('item 0');
    final second = find.text('item 1');
    final y = tester.getTopLeft(first).dy;
    await tester.pump(const Duration(seconds: 2));
    expect(tester.getTopLeft(first).dy, y);
    await tester.pumpWidget(list());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 68));
    expect(tester.getTopLeft(second).dy, y + 100);
    await tester.pump(const Duration(milliseconds: 302));
    expect(
      tester.getTopLeft(first).dy,
      closeTo(y - 76 * Curves.easeOutQuart.transform(.5), .01),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getTopLeft(first).dy, y - 76);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(second).dy, y + 24);
  });

  testWidgets(
    'Scroll triggers at twelve percent only once, including after recycling',
    (tester) async {
      await tester.pumpWidget(list());
      await tester.pumpAndSettle();
      final pos = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final third = find.text('item 2', skipOffstage: false);
      final y = tester.getTopLeft(third).dy;
      pos.jumpTo(11);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(third).dy, y - 11);
      pos.jumpTo(12);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(third).dy, y - 88);
      pos.jumpTo(890);
      await tester.pumpAndSettle();
      pos.jumpTo(12);
      await tester.pump();
      expect(tester.getTopLeft(third).dy, y - 88);
    },
  );

  testWidgets('Reduced motion shows content immediately', (tester) async {
    await tester.pumpWidget(list(reduced: true));
    expect(
      tester.getTopLeft(find.text('item 0')).dy,
      tester.getTopLeft(find.byType(ListView)).dy,
    );
    await tester.pumpAndSettle();
    // Completed/reduced items drop the Opacity wrapper cleanly.
    expect(find.byType(Opacity), findsNothing);
  });

  testWidgets(
    'FeedEntrance trailingSlivers virtualizes large track lists lazily',
    (tester) async {
      final builtIndices = <int>{};
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: ContentRevealGate(
              ready: true,
              child: SizedBox(
                height: 300,
                width: 400,
                child: FeedEntrance(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  trailingSlivers: [
                    SliverList.builder(
                      itemCount: 200,
                      itemBuilder: (context, index) {
                        builtIndices.add(index);
                        return SizedBox(height: 56, child: Text('Row $index'));
                      },
                    ),
                  ],
                  children: const [SizedBox(height: 80, child: Text('Header'))],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Header'), findsOneWidget);
      expect(find.text('Row 0'), findsOneWidget);
      // Must NOT eagerly instantiate all 200 rows; only visible + cache extent.
      expect(builtIndices.length, lessThan(25));
      expect(builtIndices.contains(199), isFalse);
    },
  );

  testWidgets(
    'Tall cards peeking into the bottom of Settings reveal immediately without requiring a scroll',
    (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: ContentRevealGate(
              ready: true,
              child: Center(
                child: SizedBox(
                  height: 600,
                  width: 500,
                  child: FeedEntrance(
                    padding: EdgeInsets.zero,
                    children: const [
                      SizedBox(height: 570, child: Text('Top Cards')),
                      // Tall 720px card (like Settings General) with only 30px
                      // peeking into the bottom of the viewport (< 12% of 720px = 86px).
                      SizedBox(height: 720, child: Text('General Card')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Must animate in immediately on open (settled with zero Opacity wrapper).
      expect(find.text('General Card'), findsOneWidget);
      expect(find.byType(Opacity), findsNothing);
    },
  );

  testWidgets(
    'ContentRevealGate splashActive pauses ShoreBackdrop shader until splash finishes',
    (tester) async {
      Widget buildScene({required bool splashActive}) => Directionality(
        textDirection: TextDirection.ltr,
        child: ContentRevealGate(
          ready: true,
          splashActive: splashActive,
          child: const ShoreBackdrop(
            isPlaying: true,
            hasTrack: true,
            child: SizedBox.expand(),
          ),
        ),
      );

      await tester.pumpWidget(buildScene(splashActive: true));
      await tester.pump();
      final stateWhileSplash =
          tester.state(find.byType(ShoreBackdrop)) as dynamic;
      expect(stateWhileSplash.debugCanTick, isFalse);

      await tester.pumpWidget(buildScene(splashActive: false));
      await tester.pump();
      expect(stateWhileSplash.debugCanTick, isTrue);
    },
  );
}
