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

    // iOS "Reduce Motion" sets only AccessibilityFeatures.reduceMotion
    // (engine FlutterViewController.mm); MediaQueryData.fromView copies only
    // disableAnimations (Android "Remove animations").
    testWidgets('reads iOS Reduce Motion, which MediaQuery does not carry',
        (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      late BuildContext captured;
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
        captured = context;
        return const SizedBox();
      })));
      expect(MediaQuery.disableAnimationsOf(captured), isFalse,
          reason: 'why RvmMotion reads the View as well');
      expect(RvmMotion.reduced(captured), isTrue);
      expect(RvmMotion.of(captured, RvmMotion.base), Duration.zero);
      expect(RvmMotion.of(captured, RvmMotion.fast), Duration.zero);
    });

    testWidgets('iOS Reduce Motion wins over a MediaQuery that allows motion',
        (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final context = await contextUnder(
          tester,
          (child) => MediaQuery(
              data: const MediaQueryData(disableAnimations: false),
              child: child));
      expect(RvmMotion.reduced(context), isTrue);
      expect(RvmMotion.of(context, RvmMotion.slow), Duration.zero);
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
      // Exactly the kit easing at 60 / 200 = 0.3 of the time: the new page
      // has 1 - curve(0.3) of the width left to go, the page below has moved
      // parallax * curve(0.3). Another ease-out would miss (easeOutCubic
      // leaves 0.343 of the width here, the kit curve 0.173).
      final c = RvmMotion.curve.transform(0.3);
      expect(midNew, closeTo(width * (1 - c), 0.5));
      expect(midOld, closeTo(-width * RvmSlideTransition.parallax * c, 0.5));
      // The kit easing front-loads the motion: more than half of the way is
      // covered in the first 30% of the time.
      expect(midNew, lessThan(width / 2));

      await tester.pump(const Duration(milliseconds: 90)); // 150 ms
      final c150 = RvmMotion.curve.transform(0.75);
      expect(left(tester, 'second'), greaterThan(0), reason: 'still moving');
      expect(left(tester, 'second'), closeTo(width * (1 - c150), 0.5));
      expect(left(tester, 'first'),
          closeTo(-width * RvmSlideTransition.parallax * c150, 0.5));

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
      // The route animation runs back from 1 to 0, so at 60 ms it is at 0.7,
      // and the reverse curve is the kit curve flipped: the pop mirrors the
      // push (the forward curve would leave the page at 0.03 of the width).
      final v = RvmMotion.curve.flipped.transform(0.7);
      expect(v, closeTo(1 - RvmMotion.curve.transform(0.3), 1e-9));
      expect(left(tester, 'second'), closeTo(width * (1 - v), 0.5));
      expect(left(tester, 'first'),
          closeTo(-width * RvmSlideTransition.parallax * v, 0.5));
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
      final c = RvmMotion.curve.transform(0.3);
      expect(left(tester, 'second'), inExclusiveRange(-width, 0),
          reason: 'comes in from the left');
      expect(left(tester, 'second'), closeTo(-width * (1 - c), 0.5));
      expect(left(tester, 'first'), greaterThan(0));
      expect(left(tester, 'first'),
          closeTo(width * RvmSlideTransition.parallax * c, 0.5));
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

    testWidgets('under iOS Reduce Motion the screen appears in place',
        (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(app());
      push();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.ancestor(of: _second, matching: _slide), findsNothing);
      expect(
          tester.getTopLeft(find.byKey(const ValueKey('second'))), Offset.zero);
      await tester.pump(const Duration(milliseconds: 59));
      expect(
          tester.getTopLeft(find.byKey(const ValueKey('second'))), Offset.zero);
      expect(left(tester, 'first'), 0, reason: 'the page below stays put');
      await tester.pumpAndSettle();

      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.byType(RvmSlideTransition, skipOffstage: false),
          findsNothing);
      expect(left(tester, 'first'), 0);
      await tester.pumpAndSettle();
    });
  });

  group('RvmMotion.sheet / RvmMotion.dialog', () {
    Future<BuildContext> contextWith(WidgetTester tester, bool reduce) async {
      late BuildContext captured;
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Builder(builder: (context) {
            captured = context;
            return const SizedBox();
          }),
        ),
      ));
      return captured;
    }

    testWidgets('sheets take 320 ms and dialogs 200 ms, on the kit easing',
        (tester) async {
      final context = await contextWith(tester, false);
      final sheet = RvmMotion.sheet(context);
      expect(sheet.duration, const Duration(milliseconds: 320));
      expect(sheet.reverseDuration, const Duration(milliseconds: 320));
      expect(sheet.curve, RvmMotion.curve);
      final dialog = RvmMotion.dialog(context);
      expect(dialog.duration, const Duration(milliseconds: 200));
      expect(dialog.reverseDuration, const Duration(milliseconds: 200));
      expect(dialog.curve, RvmMotion.curve);
    });

    testWidgets('no animation under reduce motion', (tester) async {
      final context = await contextWith(tester, true);
      expect(RvmMotion.sheet(context), AnimationStyle.noAnimation);
      expect(RvmMotion.dialog(context), AnimationStyle.noAnimation);
    });

    testWidgets(
        'a sheet opened with it is still opening at 300 ms and open '
        'after 320', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                sheetAnimationStyle: RvmMotion.sheet(context),
                builder: (_) =>
                    const SizedBox(height: 200, child: Text('sheet')),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      final route = ModalRoute.of(tester.element(find.text('sheet')))!;
      await tester.pump(const Duration(milliseconds: 300));
      expect(route.animation!.status, AnimationStatus.forward);
      await tester.pump(const Duration(milliseconds: 21));
      expect(route.animation!.status, AnimationStatus.completed);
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
