// team_app #157, build plan M1: the metric components' behaviour. They
// animate on first view and on a change of value, never on a rebuild, and
// show the end state at once under reduce motion. The pictures are in
// goldens/metrics_golden_test.dart (and the app's metric goldens, which
// draw the digits in the bundled JetBrains Mono).

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

// One theme object each: a new ThemeData on every pump would start
// MaterialApp's theme animation and keep a ticker running.
final _light = RvmTheme.light();
final _dark = RvmTheme.dark();

/// A frame to let a move that was asked for in a build begin ticking.
Future<void> _start(WidgetTester tester) => tester.pump();

Widget _app(Widget child, {bool reduced = false, bool dark = false}) =>
    MaterialApp(
      theme: dark ? _dark : _light,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );

/// The count's text this frame (the one Text under it).
String _shown(WidgetTester tester) => tester
    .widget<Text>(find.descendant(
        of: find.byType(RvmCountUpText, skipOffstage: false),
        matching: find.byType(Text, skipOffstage: false)))
    .data!;

/// The bar's filled share this frame.
double _fill(WidgetTester tester) => tester
    .widget<FractionallySizedBox>(find.descendant(
        of: find.byType(RvmProgressBar),
        matching: find.byType(FractionallySizedBox)))
    .widthFactor!;

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('RvmCountUpText', () {
    testWidgets('counts up from zero over 600 ms on its first mount',
        (tester) async {
      await tester.pumpWidget(_app(const RvmCountUpText(120)));
      expect(_shown(tester), '0');
      await _start(tester);
      expect(_shown(tester), '0');
      await tester.pump(const Duration(milliseconds: 150));
      final early = int.parse(_shown(tester));
      expect(early, inExclusiveRange(0, 120));
      await tester.pump(const Duration(milliseconds: 150));
      final later = int.parse(_shown(tester));
      expect(later, inExclusiveRange(early, 121));
      await tester.pump(const Duration(milliseconds: 350));
      expect(_shown(tester), '120');
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a rebuild with the same value does not play again',
        (tester) async {
      await tester.pumpWidget(_app(const RvmCountUpText(42)));
      await tester.pump(const Duration(milliseconds: 700));
      expect(_shown(tester), '42');
      await tester.pumpWidget(_app(const RvmCountUpText(42)));
      expect(_shown(tester), '42');
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pump(const Duration(milliseconds: 16));
      expect(_shown(tester), '42');
    });

    testWidgets('a new value counts from the number shown to the new one',
        (tester) async {
      await tester.pumpWidget(_app(const RvmCountUpText(100)));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpWidget(_app(const RvmCountUpText(200)));
      expect(_shown(tester), '100', reason: 'it starts where it stands');
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(int.parse(_shown(tester)), inExclusiveRange(100, 200));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_shown(tester), '200');
    });

    testWidgets('a change mid-move carries on from the number on screen',
        (tester) async {
      await tester.pumpWidget(_app(const RvmCountUpText(100)));
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 200));
      final mid = int.parse(_shown(tester));
      expect(mid, inExclusiveRange(0, 100));
      await tester.pumpWidget(_app(const RvmCountUpText(10)));
      expect(int.parse(_shown(tester)), mid);
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 600));
      expect(_shown(tester), '10');
    });

    testWidgets('reduce motion shows the end value at once', (tester) async {
      await tester.pumpWidget(_app(const RvmCountUpText(77), reduced: true));
      expect(_shown(tester), '77');
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(_app(const RvmCountUpText(78), reduced: true));
      expect(_shown(tester), '78');
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('turning reduce motion on mid-move jumps to the end',
        (tester) async {
      await tester.pumpWidget(_app(const RvmCountUpText(90)));
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_shown(tester), isNot('90'));
      await tester.pumpWidget(_app(const RvmCountUpText(90), reduced: true));
      expect(_shown(tester), '90');
    });

    testWidgets('the box keeps one width through the move', (tester) async {
      await tester.pumpWidget(_app(const RvmCountUpText(1000)));
      final start = tester.getSize(find.byType(RvmCountUpText));
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_shown(tester), isNot('1000'));
      expect(tester.getSize(find.byType(RvmCountUpText)), start);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.getSize(find.byType(RvmCountUpText)), start);
    });

    testWidgets('JetBrains Mono with tabular figures', (tester) async {
      await tester.pumpWidget(_app(const RvmCountUpText(5)));
      final style = tester
          .widget<Text>(find.descendant(
              of: find.byType(RvmCountUpText), matching: find.byType(Text)))
          .style!;
      expect(style.fontFamily, RvmType.monoFamily);
      expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
      await tester.pump(const Duration(milliseconds: 700));
    });

    testWidgets('screen readers hear the end value, never a frame',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(const RvmCountUpText(18,
          semanticsLabel: 'Present', key: ValueKey('count'))));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
          tester.getSemantics(find.byKey(const ValueKey('count'))),
          matchesSemantics(label: 'Present, 18'));
      await tester.pump(const Duration(milliseconds: 600));
      handle.dispose();
    });

    testWidgets('waits while its TickerMode is off, then plays',
        (tester) async {
      Widget at(bool on) =>
          _app(TickerMode(enabled: on, child: const RvmCountUpText(50)));
      await tester.pumpWidget(at(false));
      await tester.pump(const Duration(seconds: 2));
      expect(_shown(tester), '0');
      await tester.pumpWidget(at(true));
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(int.parse(_shown(tester)), inExclusiveRange(0, 50));
      await tester.pump(const Duration(milliseconds: 600));
      expect(_shown(tester), '50');
    });

    testWidgets('scales down instead of overflowing in a narrow box',
        (tester) async {
      await tester.pumpWidget(_app(const SizedBox(
          width: 40, child: RvmCountUpText(1234567, key: ValueKey('n')))));
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const ValueKey('n'))).width,
          lessThanOrEqualTo(40));
    });
  });

  group('RvmCountFormat', () {
    test('integer rounds', () {
      const f = RvmCountFormat.integer();
      expect(f.format(41.6, 50), '42');
      expect(f.format(50, 50), '50');
    });
    test('percent is 0 to 100 with its decimals', () {
      expect(const RvmCountFormat.percent().format(82.4, 82.4), '82%');
      expect(const RvmCountFormat.percent(decimals: 1).format(82.45, 90),
          '82.5%');
    });
    test('decimal', () {
      expect(const RvmCountFormat.decimal(1).format(4.25, 5), '4.3');
    });
    test('paise as RvmMoney writes it; whole rupees while moving to one', () {
      const f = RvmCountFormat.paise();
      expect(f.format(123456789, 123456789), '₹12,34,567.89');
      expect(f.format(100000, 100000), '₹1,000');
      // Moving to ₹1,500: no paise flicker on the way.
      expect(f.format(73456.4, 150000), '₹735');
      // Moving to an amount with paise: the paise show all the way.
      expect(f.format(73456.4, 150050), '₹734.56');
    });
    test('custom', () {
      final f = RvmCountFormat.custom(_days);
      expect(f.format(2.6, 3), '3 days');
    });
  });

  group('RvmProgressBar', () {
    testWidgets('fills from empty on its first mount', (tester) async {
      await tester.pumpWidget(
          _app(const SizedBox(width: 200, child: RvmProgressBar(value: 0.8))));
      expect(_fill(tester), 0);
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_fill(tester), inExclusiveRange(0, 0.8));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_fill(tester), 0.8);
    });

    testWidgets('moves from where it stands on a change, not on a rebuild',
        (tester) async {
      Widget bar(double v) =>
          _app(SizedBox(width: 200, child: RvmProgressBar(value: v)));
      await tester.pumpWidget(bar(0.8));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpWidget(bar(0.8));
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(bar(0.2));
      expect(_fill(tester), 0.8);
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_fill(tester), inExclusiveRange(0.2, 0.8));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_fill(tester), closeTo(0.2, 1e-9));
    });

    testWidgets('reduce motion: full value at once', (tester) async {
      await tester.pumpWidget(_app(
          const SizedBox(width: 200, child: RvmProgressBar(value: 0.6)),
          reduced: true));
      expect(_fill(tester), 0.6);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('clamps and names itself with a percentage', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(
          const SizedBox(
              width: 200,
              child: RvmProgressBar(
                  value: 1.4, semanticsLabel: 'CL used', key: ValueKey('b'))),
          reduced: true));
      expect(_fill(tester), 1);
      expect(tester.getSemantics(find.byKey(const ValueKey('b'))),
          matchesSemantics(label: 'CL used', value: '100%'));
      handle.dispose();
    });
  });

  group('RvmProgressRing', () {
    testWidgets('sweeps over 700 ms, then rests; no move on a rebuild',
        (tester) async {
      await tester.pumpWidget(_app(const RvmProgressRing(value: 0.5)));
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 650));
      expect(tester.hasRunningAnimations, isTrue,
          reason: 'the ring takes 700 ms');
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(_app(const RvmProgressRing(value: 0.5)));
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(_app(const RvmProgressRing(value: 0.7)));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 750));
    });

    testWidgets('reduce motion: no sweep', (tester) async {
      await tester.pumpWidget(
          _app(const RvmProgressRing(value: 0.5), reduced: true));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('its child fits inside at text x3', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(_app(const RvmProgressRing(
          value: 0.825,
          child: RvmCountUpText(82.5,
              format: RvmCountFormat.percent(decimals: 1),
              key: ValueKey('n')))));
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.takeException(), isNull);
      final ring = tester.getRect(find.byType(RvmProgressRing));
      final number = tester.getRect(find.byKey(const ValueKey('n')));
      expect(ring.contains(number.topLeft) && ring.contains(number.bottomRight),
          isTrue);
    });

    testWidgets('names itself with a percentage', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(
          const RvmProgressRing(
              value: 0.34, semanticsLabel: 'One-on-one coverage'),
          reduced: true));
      expect(
          tester.semantics.find(find.byType(RvmProgressRing)).getSemanticsData(),
          isA<SemanticsData>()
              .having((d) => d.label, 'label', 'One-on-one coverage')
              .having((d) => d.value, 'value', '34%'));
      handle.dispose();
    });
  });

  group('RvmMetricColors (the kit colour meanings)', () {
    for (final (name, p) in [
      ('light', RvmPalette.light),
      ('dark', RvmPalette.dark)
    ]) {
      test('$name: each mark is at least 3:1 on its track', () {
        for (final state in RvmMetricState.values) {
          final c = RvmMetricColors.of(state, p);
          expect(_contrast(c.fill, c.track), greaterThanOrEqualTo(3),
              reason: '$state');
        }
      });
      test('$name: good is the yellow on the shell dark, bad crimson, '
          'warning dark in a yellow outline, info grey', () {
        expect(RvmMetricColors.of(RvmMetricState.good, p).fill, p.accent);
        expect(
            RvmMetricColors.of(RvmMetricState.good, p).track, p.shellSurface2);
        expect(RvmMetricColors.of(RvmMetricState.bad, p).fill, p.danger);
        expect(RvmMetricColors.of(RvmMetricState.bad, p).track, p.dangerTint);
        final warning = RvmMetricColors.of(RvmMetricState.warning, p);
        expect(warning.fill, p.text);
        expect(warning.outline, p.accent);
        expect(RvmMetricColors.of(RvmMetricState.info, p).fill, p.info);
        for (final state in RvmMetricState.values) {
          final c = RvmMetricColors.of(state, p);
          expect([c.fill, c.track, c.outline], isNot(contains(p.primary)),
              reason: 'no orange: ${state.name}');
        }
      });
    }
  });

  group('RvmFirstView', () {
    Widget page({Key? key}) => _app(ListView(
          key: key,
          // Everything is built (mounted) from the start, so only the view
          // check holds the count back, not lazy building.
          cacheExtent: 5000,
          children: [
            const SizedBox(height: 2000),
            const RvmFirstView(
                child: SizedBox(height: 100, child: RvmCountUpText(64))),
          ],
        ));

    testWidgets('holds a metric below the fold until it scrolls into view',
        (tester) async {
      await tester.pumpWidget(page());
      await tester.pump(const Duration(seconds: 1));
      expect(_shown(tester), '0', reason: 'mounted but not seen');
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pump();
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(int.parse(_shown(tester)), inExclusiveRange(0, 64));
      await tester.pump(const Duration(milliseconds: 600));
      expect(_shown(tester), '64');
    });

    testWidgets('plays when the content above it shrinks it into view',
        (tester) async {
      final tall = ValueNotifier<double>(2000);
      addTearDown(tall.dispose);
      await tester.pumpWidget(_app(SingleChildScrollView(
        child: Column(children: [
          ValueListenableBuilder<double>(
            valueListenable: tall,
            builder: (context, h, _) => SizedBox(height: h),
          ),
          const RvmFirstView(
              child: SizedBox(height: 100, child: RvmCountUpText(30))),
        ]),
      )));
      await tester.pump(const Duration(seconds: 1));
      expect(_shown(tester), '0');
      tall.value = 0; // a skeleton above it gave way to shorter content
      await tester.pump();
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 700));
      expect(_shown(tester), '30');
    });

    testWidgets('a sideways list inside a page: both must show it',
        (tester) async {
      await tester.pumpWidget(_app(ListView(cacheExtent: 5000, children: [
        SizedBox(
          height: 120,
          child: ListView(
            scrollDirection: Axis.horizontal,
            cacheExtent: 5000,
            children: const [
              SizedBox(width: 2000),
              RvmFirstView(
                  child: SizedBox(width: 100, child: RvmCountUpText(12))),
            ],
          ),
        ),
      ])));
      await tester.pump(const Duration(seconds: 1));
      expect(_shown(tester), '0');
      await tester.drag(find.byType(ListView).last, const Offset(-2000, 0));
      await tester.pump();
      await _start(tester);
      await tester.pump(const Duration(milliseconds: 700));
      expect(_shown(tester), '12');
    });

    testWidgets('on screen from the start: plays at once', (tester) async {
      await tester.pumpWidget(_app(const RvmFirstView(child: RvmCountUpText(9))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(_shown(tester), '9');
    });

    testWidgets('reduce motion: the end value even before it is seen',
        (tester) async {
      await tester.pumpWidget(_app(
          ListView(cacheExtent: 5000, children: const [
            SizedBox(height: 2000),
            RvmFirstView(child: RvmCountUpText(64)),
          ]),
          reduced: true));
      expect(_shown(tester), '64');
    });

    testWidgets('without one, a metric plays on its first mount',
        (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(_app(Builder(builder: (context) {
        captured = context;
        return const SizedBox();
      })));
      expect(RvmFirstView.seenOf(captured), isTrue);
    });
  });

  group('RvmCountdown', () {
    testWidgets('counts down to zero, rounding up, and calls onDone once',
        (tester) async {
      var now = DateTime(2026, 11, 25, 10);
      var done = 0;
      final until = now.add(const Duration(seconds: 2, milliseconds: 400));
      await tester.pumpWidget(_app(RvmCountdown(
        until: until,
        now: () => now,
        onDone: () => done++,
        builder: (context, left) => Text(RvmCountdown.clock(left)),
      )));
      expect(find.text('0:03'), findsOneWidget);
      Future<void> tick(int ms) async {
        now = now.add(Duration(milliseconds: ms));
        await tester.pump(Duration(milliseconds: ms));
      }

      await tick(399);
      expect(find.text('0:03'), findsOneWidget);
      await tick(1);
      expect(find.text('0:02'), findsOneWidget);
      await tick(1000);
      expect(find.text('0:01'), findsOneWidget);
      await tick(1000);
      expect(find.text('0:00'), findsOneWidget);
      await tester.pump();
      expect(done, 1);
      await tick(5000);
      expect(find.text('0:00'), findsOneWidget);
      expect(done, 1);
    });

    testWidgets('elapsed counts up in whole seconds', (tester) async {
      var now = DateTime(2026, 11, 25, 10);
      final since = now.subtract(const Duration(minutes: 9, seconds: 59));
      await tester.pumpWidget(_app(RvmCountdown.elapsed(
        since: since,
        now: () => now,
        builder: (context, gone) => Text(RvmCountdown.clock(gone)),
      )));
      expect(find.text('9:59'), findsOneWidget);
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('10:00'), findsOneWidget);
    });

    testWidgets('stops while its TickerMode is off, catches up when on',
        (tester) async {
      var now = DateTime(2026, 11, 25, 10);
      var builds = 0;
      final until = now.add(const Duration(minutes: 3));
      Widget at(bool on) => _app(TickerMode(
            enabled: on,
            child: RvmCountdown(
              until: until,
              now: () => now,
              builder: (context, left) {
                builds++;
                return Text(RvmCountdown.clock(left));
              },
            ),
          ));
      await tester.pumpWidget(at(false));
      final before = builds;
      now = now.add(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 30));
      expect(builds, before, reason: 'no ticks while hidden');
      await tester.pumpWidget(at(true));
      expect(find.text('2:30'), findsOneWidget);
    });

    test('clock', () {
      expect(RvmCountdown.clock(const Duration(seconds: 1710)), '28:30');
      expect(RvmCountdown.clock(const Duration(seconds: 9)), '0:09');
      expect(RvmCountdown.clock(const Duration(seconds: 3723)), '1:02:03');
      expect(RvmCountdown.clock(const Duration(seconds: -4)), '0:00');
    });
  });
}

String _days(num value, num target) => '${value.round()} days';
