// The reduce-motion helper and the 200 ms slide page transition (team_app
// #156, build plan step 3; kit README "Motion").

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RvmMotion.reduced / RvmMotion.of', () {
    Future<BuildContext> contextUnder(
        WidgetTester tester, Widget Function(Widget) wrap) async {
      late BuildContext captured;
      await tester.pumpWidget(wrap(Builder(builder: (context) {
        captured = context;
        return const SizedBox();
      })));
      return captured;
    }

    testWidgets('follows MediaQuery.disableAnimations', (tester) async {
      var context = await contextUnder(
          tester,
          (child) => MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: child));
      expect(RvmMotion.reduced(context), isTrue);
      expect(RvmMotion.of(context, RvmMotion.slow), Duration.zero);

      context = await contextUnder(
          tester,
          (child) => MediaQuery(
              data: const MediaQueryData(disableAnimations: false),
              child: child));
      expect(RvmMotion.reduced(context), isFalse);
      expect(RvmMotion.of(context, RvmMotion.slow), RvmMotion.slow);
    });

    testWidgets('is off by default', (tester) async {
      final context = await contextUnder(tester,
          (child) => MediaQuery(data: const MediaQueryData(), child: child));
      expect(RvmMotion.reduced(context), isFalse);
      expect(RvmMotion.of(context, RvmMotion.base), RvmMotion.base);
    });

    testWidgets('reads the phone setting through MaterialApp', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      late BuildContext captured;
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
        captured = context;
        return const SizedBox();
      })));
      expect(RvmMotion.reduced(captured), isTrue);
    });
  });

  group('RvmSlidePageTransitionsBuilder', () {
    const builder = RvmSlidePageTransitionsBuilder();

    test('takes 200 ms both ways (kit motion.base)', () {
      expect(builder.transitionDuration, const Duration(milliseconds: 200));
      expect(
          builder.reverseTransitionDuration, const Duration(milliseconds: 200));
      expect(builder.transitionDuration, RvmMotion.base);
    });

    final navigator = GlobalKey<NavigatorState>();

    Widget app({TextDirection direction = TextDirection.ltr}) => MaterialApp(
          navigatorKey: navigator,
          theme: ThemeData(
            pageTransitionsTheme: const PageTransitionsTheme(builders: {
              TargetPlatform.android: RvmSlidePageTransitionsBuilder(),
              TargetPlatform.iOS: RvmSlidePageTransitionsBuilder(),
              TargetPlatform.linux: RvmSlidePageTransitionsBuilder(),
              TargetPlatform.macOS: RvmSlidePageTransitionsBuilder(),
              TargetPlatform.windows: RvmSlidePageTransitionsBuilder(),
              TargetPlatform.fuchsia: RvmSlidePageTransitionsBuilder(),
            }),
          ),
          builder: (context, child) =>
              Directionality(textDirection: direction, child: child!),
          home: const _Page('first'),
        );

    void push() => navigator.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => const _Page('second')));

    // skipOffstage: false because MaterialApp's HeroController keeps a newly
    // pushed page offstage for its first frame (to measure heroes); the page
    // is still laid out at its slide position.
    double left(WidgetTester tester, String page) =>
        tester.getTopLeft(find.byKey(ValueKey(page), skipOffstage: false)).dx;

    testWidgets('slides the new screen in and the old one partly out',
        (tester) async {
      await tester.pumpWidget(app());
      final width = tester.getSize(find.byType(MaterialApp)).width;
      push();
      await tester.pump(); // hero-measure frame: laid out at the end, offstage
      await tester.pump(const Duration(milliseconds: 1));
      expect(left(tester, 'second'), greaterThan(width * 0.9),
          reason: 'starts at the trailing edge');
      expect(left(tester, 'first'), lessThanOrEqualTo(0));

      await tester.pump(const Duration(milliseconds: 59)); // 60 ms
      final midNew = left(tester, 'second');
      final midOld = left(tester, 'first');
      expect(find.ancestor(of: _second, matching: _slide), findsOneWidget);
      expect(midNew, inExclusiveRange(0, width));
      expect(midOld, inExclusiveRange(-width * RvmSlideTransition.parallax, 0));
      // The kit easing front-loads the motion: more than half of the way is
      // covered in the first 30% of the time.
      expect(midNew, lessThan(width / 2));

      await tester.pump(const Duration(milliseconds: 90)); // 150 ms
      expect(left(tester, 'second'), greaterThan(0), reason: 'still moving');

      await tester.pump(const Duration(milliseconds: 50)); // 200 ms
      expect(left(tester, 'second'), 0, reason: 'in place at 200 ms');
      expect(left(tester, 'first'), -width * RvmSlideTransition.parallax);
      // AnimationController stops on the first frame after its duration.
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byKey(const ValueKey('first')), findsNothing,
          reason: 'the covered page goes offstage');
    });

    testWidgets('pop plays it back in 200 ms', (tester) async {
      await tester.pumpWidget(app());
      final width = tester.getSize(find.byType(MaterialApp)).width;
      push();
      await tester.pumpAndSettle();

      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(left(tester, 'second'), inExclusiveRange(0, width));
      expect(left(tester, 'first'),
          inExclusiveRange(-width * RvmSlideTransition.parallax, 0));
      await tester.pump(const Duration(milliseconds: 140)); // 200 ms
      expect(left(tester, 'second'), width, reason: 'out at 200 ms');
      expect(left(tester, 'first'), 0);
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byKey(const ValueKey('second'), skipOffstage: false),
          findsNothing);
    });

    testWidgets('mirrors for right-to-left text', (tester) async {
      await tester.pumpWidget(app(direction: TextDirection.rtl));
      final width = tester.getSize(find.byType(MaterialApp)).width;
      push();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(left(tester, 'second'), inExclusiveRange(-width, 0),
          reason: 'comes in from the left');
      expect(left(tester, 'first'), greaterThan(0));
    });

    testWidgets('under reduce motion the screen appears in place',
        (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(app());
      push();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(
          tester.getTopLeft(find.byKey(const ValueKey('second'))), Offset.zero);
      expect(find.ancestor(of: _second, matching: _slide), findsNothing);
      await tester.pump(const Duration(milliseconds: 59));
      expect(
          tester.getTopLeft(find.byKey(const ValueKey('second'))), Offset.zero);
      expect(left(tester, 'first'), 0, reason: 'the page below stays put');
      await tester.pumpAndSettle();
    });
  });
}

final _second = find.byKey(const ValueKey('second'));
final _slide = find.byType(RvmSlideTransition);

class _Page extends StatelessWidget {
  const _Page(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => ColoredBox(
        key: ValueKey(name),
        color: const Color(0xFFFFFFFF),
        child: SizedBox.expand(child: Center(child: Text(name))),
      );
}
