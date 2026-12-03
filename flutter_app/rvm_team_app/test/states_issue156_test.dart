// team_app #156, build plan step 10: the rvm-ds@1 state blocks
// (components.html `state` loading, empty and error; README "Motion":
// "Loading is always grey skeleton blocks, never a spinner on a blank
// screen"; the kit's loading caption: "grey blocks pulse while data
// arrives. No spinner."). AppLoading is skeleton blocks under one pulse that
// stands still under reduce motion and out of view; the empty, error and
// blocked states are the kit's centred state; the offline bar is on the
// shell and opens and closes in 200 ms. All of them fit 320 x 568 at text x3
// with the keyboard up, light and dark.

import 'dart:async';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/connectivity_bloc.dart';
import 'package:rvm_team_app/widgets/blocked_state.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockConnectivityBloc
    extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

/// [child] as a screen body: an app bar above it, like the 82 screens that
/// show AppLoading, AppEmpty or AppError as their body.
Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool dark = false,
  bool reduced = false,
  Size size = const Size(320, 568),
  double scale = 1,
  double keyboard = 0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    theme: dark ? RvmTheme.dark() : RvmTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduced,
          viewInsets: EdgeInsets.only(bottom: keyboard),
        ),
        child: Scaffold(
          appBar: AppBar(title: const Text('Screen')),
          body: child,
        ),
      ),
    ),
  ));
  await tester.pump();
}

int _blocks(WidgetTester tester) => find.byType(TeamSkeleton).evaluate().length;

/// The pulse's fade on every skeleton block, in order (none when the blocks
/// stand still).
List<FadeTransition> _fades(WidgetTester tester) => tester
    .widgetList<FadeTransition>(find.descendant(
        of: find.byType(TeamSkeleton), matching: find.byType(FadeTransition)))
    .toList();

/// The blocks' opacity now: every block's, which must all be the same.
double _opacity(WidgetTester tester) {
  final values = {for (final f in _fades(tester)) f.opacity.value};
  expect(values, hasLength(1), reason: 'every block fades together');
  return values.single;
}

void main() {
  group('AppLoading: skeleton blocks, never a spinner', () {
    testWidgets('a screen body: the five blocks of the hand-drawn loading',
        (tester) async {
      await _pump(tester, const AppLoading());
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(_blocks(tester), 5);
      // 20 round the edge, 16 apart (the kit's `.body`), from the top.
      final first = tester.getRect(find.byType(TeamSkeleton).at(0));
      final card = tester.getRect(find.byType(TeamSkeleton).at(1));
      expect(first.left, 20);
      expect(first.top, kToolbarHeight + 20);
      expect(first.height, 16);
      expect(first.width, closeTo((320 - 40) * 0.55, 0.01));
      expect(card.top - first.bottom, 16);
      expect(card.height, 88);
      expect(card.width, 320 - 40);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a short box shows the blocks that fit, from the top',
        (tester) async {
      Future<int> shown(double height) async {
        await _pump(tester,
            Align(child: SizedBox(height: height, child: const AppLoading())));
        expect(tester.takeException(), isNull, reason: '$height');
        return _blocks(tester);
      }

      // 20 + 16 (line) + 16 + 88 (card) + 20 = 160: two fit, not three.
      expect(await shown(160), 2);
      expect(await shown(159), 1);
      // Not even one line and its edges: nothing, and no overflow.
      expect(await shown(30), 0);
    });

    testWidgets('inside a list: the three blocks of components.html',
        (tester) async {
      await _pump(
          tester,
          ListView(children: const [
            Text('Above'),
            AppLoading(),
            Text('Below'),
          ]));
      expect(_blocks(tester), 3);
      final line = tester.getRect(find.byType(TeamSkeleton).at(0));
      final card = tester.getRect(find.byType(TeamSkeleton).at(1));
      expect(card.top - line.bottom, 12);
      expect(find.text('Below'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('its label names the wait for screen readers, unseen',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const AppLoading(label: 'Loading your leads…'));
      expect(find.bySemanticsLabel('Loading your leads…'), findsOneWidget);
      expect(find.text('Loading your leads…'), findsNothing);
      semantics.dispose();
    });

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets(
          '${dark ? 'dark' : 'light'}: surface-2 blocks, no colour '
          'of the pulse\'s own', (tester) async {
        await _pump(tester, const AppLoading(), dark: dark);
        expect(TeamSkeleton.baseOf(p), p.surface2);
        // Every block paints plain surface-2 (no shader, no second colour);
        // the pulse only fades it.
        for (final block in find.byType(TeamSkeleton).evaluate()) {
          expect(
              block.renderObject,
              paints
                ..something((method, args) {
                  if (method != #drawRRect) return false;
                  final paint = args[1] as Paint;
                  expect(paint.shader, isNull);
                  expect(paint.color, isSameColorAs(p.surface2));
                  return true;
                }));
        }
        expect(
            tester.renderObject(find.byType(TeamSkeleton).first),
            paints
              ..rrect(
                  // Painted at its own origin: 55 % of 280, 16 high.
                  rrect:
                      RRect.fromLTRBR(0, 0, 154, 16, const Radius.circular(8)),
                  color: p.surface2));
      });
    }

    testWidgets('the blocks pulse together: down to 0.55 and back, no rest',
        (tester) async {
      await _pump(tester, const AppLoading());
      final fades = _fades(tester);
      expect(fades, hasLength(5));
      // One shared animation: every block in step.
      expect(fades.map((f) => f.opacity).toSet(), hasLength(1));
      expect(_opacity(tester), 1);
      // 800 ms down on a sine ease in and out: half way at 400 ms.
      await tester.pump(const Duration(milliseconds: 400));
      // (Curves.easeInOutSine is Flutter's cubic fit of the sine.)
      expect(_opacity(tester),
          closeTo(1 - (1 - TeamSkeletonPulse.dim) / 2, 0.005));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_opacity(tester), closeTo(TeamSkeletonPulse.dim, 1e-6));
      // ...and 800 ms back up to full grey.
      await tester.pump(const Duration(milliseconds: 800));
      expect(_opacity(tester), closeTo(1, 1e-6));
      // Always moving: no two frames 100 ms apart are the same, the turns
      // included (no rest between breaths).
      var last = _opacity(tester);
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final now = _opacity(tester);
        expect(now, isNot(last), reason: 'frame $i');
        expect(now, inInclusiveRange(TeamSkeletonPulse.dim, 1));
        last = now;
      }
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(TeamSkeletonPulse.period * 3);
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets(
        'a frame of the pulse repaints no block: each fades in its '
        'own layer', (tester) async {
      await _pump(tester, const AppLoading());
      await tester.pump(const Duration(milliseconds: 300));
      for (final fade in find
          .descendant(
              of: find.byType(TeamSkeleton),
              matching: find.byType(FadeTransition))
          .evaluate()) {
        // A repaint boundary whose opacity is a layer property: the block
        // under it is painted once and only re-composited.
        expect(fade.renderObject!.isRepaintBoundary, isTrue);
      }
    });

    testWidgets('reduce motion: plain grey, no frames', (tester) async {
      await _pump(tester, const AppLoading(), reduced: true);
      expect(_fades(tester), isEmpty);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpAndSettle();
    });

    testWidgets('out of view (TickerMode off): no frames', (tester) async {
      await _pump(
          tester, const TickerMode(enabled: false, child: AppLoading()));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('TeamSkeleton variants', () {
    testWidgets('a list: a soft grey card of 56 px rows with icon boxes',
        (tester) async {
      await _pump(
          tester,
          const SingleChildScrollView(
              padding: EdgeInsets.all(16), child: TeamSkeletonList(rows: 3)));
      final card = tester.widget<Material>(find
          .descendant(
              of: find.byType(TeamSkeletonList),
              matching: find.byType(Material))
          .first);
      expect(card.color, RvmPalette.light.surface);
      // The pulse fades the blocks only: one fade per block (an icon box,
      // a title, a muted line per row), none on the card or its borders.
      expect(_fades(tester), hasLength(3 * 3));
      expect(
          find.descendant(
              of: find.byType(TeamSkeletonList),
              matching: find.byType(FadeTransition)),
          findsNWidgets(3 * 3));
      final boxes = find.byWidgetPredicate(
          (w) => w is TeamSkeleton && w.width == 40 && w.height == 40);
      expect(boxes, findsNWidgets(3));
      // Three rows of 56 or more in the tight card (8 above and below).
      expect(tester.getSize(find.byType(TeamSkeletonList)).height,
          greaterThanOrEqualTo(3 * 56 + 16));
      expect(tester.takeException(), isNull);
    });

    testWidgets('cards: big blocks 16 apart', (tester) async {
      await _pump(
          tester,
          const SingleChildScrollView(
              padding: EdgeInsets.all(16), child: TeamSkeletonCards(cards: 3)));
      expect(_blocks(tester), 3);
      final a = tester.getRect(find.byType(TeamSkeleton).at(0));
      final b = tester.getRect(find.byType(TeamSkeleton).at(1));
      expect(a.height, 88);
      expect(b.top - a.bottom, 16);
      expect(a.width, 320 - 32);
      // One pulse for the stack: the cards fade together.
      expect(_fades(tester).map((f) => f.opacity).toSet(), hasLength(1));
    });

    testWidgets('blocks answer intrinsic sizes (dialogs, rows)',
        (tester) async {
      await _pump(
          tester,
          const Center(
            child: IntrinsicWidth(
              child: IntrinsicHeight(
                child: Row(children: [
                  TeamSkeleton.circle(),
                  TeamSkeleton.line(widthFactor: 0.5),
                ]),
              ),
            ),
          ));
      expect(
          tester.getSize(find.byType(TeamSkeleton).first), const Size(48, 48));
      expect(tester.takeException(), isNull);
    });

    testWidgets('pulsing blocks answer intrinsic sizes too', (tester) async {
      await _pump(
          tester,
          const Center(
            child: IntrinsicHeight(
              child: TeamSkeletonPulse(
                child: Row(children: [
                  TeamSkeleton.circle(),
                  Expanded(child: TeamSkeleton.line()),
                ]),
              ),
            ),
          ));
      expect(_fades(tester), hasLength(2));
      expect(tester.takeException(), isNull);
    });
  });

  // AppLoading and the centred states pick their layout from the height they
  // are given (a LayoutBuilder), so a parent that measures them throws
  // "LayoutBuilder does not support returning intrinsic dimensions" (their
  // docs say so). Keep them out of those parents in lib: put TeamSkeleton
  // blocks there, or show the state in a Dialog.
  test('no state widget sits in a parent that measures it', () {
    final measuring = RegExp(
        r'\b(AlertDialog|SimpleDialog|IntrinsicHeight|IntrinsicWidth)\s*\(');
    final state = RegExp(
        r'\b(AppLoading|AppEmpty|AppError|BlockedState|TeamStateFrame)\s*\(');
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final match in measuring.allMatches(source)) {
        // The parent's arguments: from its "(" to the matching ")".
        var depth = 0;
        var end = match.end - 1;
        for (; end < source.length; end++) {
          final c = source[end];
          if (c == '(') depth++;
          if (c == ')' && --depth == 0) break;
        }
        final args = source.substring(match.end, end);
        final inner = state.firstMatch(args);
        if (inner != null) {
          final line = '\n'.allMatches(source.substring(0, match.start)).length;
          offenders.add('${entity.path}:${line + 1} '
              '${match.group(1)} holds ${inner.group(1)}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'a state widget cannot answer intrinsic sizes (states.dart)');
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    final p = dark ? RvmPalette.dark : RvmPalette.light;

    group('$name: the centred state (components.html `.center`)', () {
      testWidgets('AppEmpty: the icon in a 64 px soft grey circle, the h3',
          (tester) async {
        await _pump(tester, const AppEmpty(message: 'No tasks right now.'),
            dark: dark);
        final circle = find.ancestor(
            of: find.byIcon(Icons.inbox_outlined),
            matching: find.byType(Container));
        expect(tester.getSize(circle.first), const Size(64, 64));
        final decoration =
            tester.widget<Container>(circle.first).decoration! as BoxDecoration;
        expect(decoration.color, p.surface);
        expect(decoration.shape, BoxShape.circle);
        expectReads(tester, find.byIcon(Icons.inbox_outlined),
            roles: [p.text], background: p.surface, min: 3);
        final words = tester.widget<Text>(find.text('No tasks right now.'));
        expect(words.textAlign, TextAlign.center);
        expect(
            tester
                .widget<RichText>(find.descendant(
                    of: find.text('No tasks right now.'),
                    matching: find.byType(RichText)))
                .text
                .style
                ?.fontFamily,
            RvmType.displayFamily);
        expectReads(tester, find.text('No tasks right now.'),
            roles: [p.text], background: p.bg, min: 4.5);
      });

      testWidgets('AppError: the real cause and a dark "Retry" pill',
          (tester) async {
        var taps = 0;
        await _pump(tester,
            AppError(message: 'No internet connection', onRetry: () => taps++),
            dark: dark);
        expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
        expect(find.text('No internet connection'), findsOneWidget);
        final retry = find.ancestor(
            of: find.text('Retry'),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));
        final button = tester.widget<ButtonStyleButton>(retry);
        expect(button, isA<FilledButton>());
        // `btn-dark btn-md`: the inverse fill, 44 high, a refresh icon,
        // and no fade (README rule 1 keeps the one fade for a main action).
        expect(button.style!.backgroundColor!.resolve({}), p.inverse);
        expect(tester.getSize(retry).height, greaterThanOrEqualTo(44));
        expect(
            find.descendant(
                of: retry, matching: find.byIcon(Icons.refresh_rounded)),
            findsOneWidget);
        expect(
            find.descendant(
                of: retry,
                matching: find.byWidgetPredicate((w) =>
                    w is DecoratedBox &&
                    w.decoration is BoxDecoration &&
                    (w.decoration as BoxDecoration).gradient != null)),
            findsNothing);
        expectReads(tester, find.text('Retry'),
            roles: [p.onInverse], background: p.inverse, min: 4.5);
        await tester.tap(retry);
        expect(taps, 1);
      });

      testWidgets('AppError without a retry has no button', (tester) async {
        await _pump(tester, const AppError(message: 'Could not load.'),
            dark: dark);
        expect(find.byWidgetPredicate((w) => w is ButtonStyleButton),
            findsNothing);
      });

      testWidgets('BlockedState: the h2, the muted message, the fade',
          (tester) async {
        var taps = 0;
        await _pump(
            tester,
            BlockedState(
              reason: BlockedReason.rateLimited,
              actionLabel: 'Try again',
              onAction: () => taps++,
            ),
            dark: dark);
        final title = tester.widget<RichText>(find.descendant(
            of: find.text(BlockedReason.rateLimited.title),
            matching: find.byType(RichText)));
        expect(title.text.style?.fontSize, RvmType.h2.fontSize);
        expectReads(tester, find.text(BlockedReason.rateLimited.message),
            roles: [p.textMuted], background: p.bg, min: 4.5);
        final fade = find.byType(TeamFadeButton);
        expect(fade, findsOneWidget);
        // `btn btn-block btn-primary`: the full width between the frame's
        // 16 px sides (team.cmp.BlockedState C01).
        final action = tester.getRect(find.descendant(
            of: fade,
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)));
        expect(action.left, 16);
        expect(action.width, 320 - 32);
        expect(
            find.descendant(
                of: fade,
                matching: find.byWidgetPredicate((w) =>
                    w is DecoratedBox &&
                    w.decoration is BoxDecoration &&
                    (w.decoration as BoxDecoration).gradient ==
                        p.primaryGradient)),
            findsOneWidget);
        await tester.tap(find.text('Try again'));
        expect(taps, 1);
      });

      testWidgets('inside a list the state is only as tall as it needs',
          (tester) async {
        await _pump(
            tester,
            ListView(children: const [
              AppEmpty(message: 'No batches this month.'),
              Text('Below'),
            ]),
            dark: dark);
        expect(find.text('Below'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });

    for (final scale in [1.0, 3.0]) {
      testWidgets(
          '$name: 320 x 568, text x$scale, keyboard up: every state fits',
          (tester) async {
        for (final state in <Widget>[
          const AppLoading(),
          const AppEmpty(message: 'There are no requests waiting for you.'),
          AppError(
              message: 'Could not reach the server. Check your internet '
                  'connection and try again.',
              onRetry: () {}),
          BlockedState(
              reason: BlockedReason.updateRequired,
              actionLabel: 'Check again',
              onAction: () {}),
        ]) {
          await _pump(tester, state, dark: dark, scale: scale, keyboard: 300);
          expect(tester.takeException(), isNull, reason: '$state');
          final button = find.byWidgetPredicate((w) => w is ButtonStyleButton);
          if (button.evaluate().isNotEmpty) {
            // Reachable by scrolling, 48 px to tap (README "Minimum tap
            // target in the apps: 48").
            await tester.ensureVisible(button);
            await tester.pump();
            expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
            expect(tester.getSize(button).width, lessThanOrEqualTo(320));
          }
        }
      });
    }
  }

  group('OfflineBanner: on the shell', () {
    late _MockConnectivityBloc connectivity;
    setUp(() => connectivity = _MockConnectivityBloc());

    Future<void> pumpBanner(WidgetTester tester,
        {required bool online, bool dark = false}) async {
      when(() => connectivity.state)
          .thenReturn(ConnectivityState(online: online));
      await _pump(
          tester,
          BlocProvider<ConnectivityBloc>.value(
            value: connectivity,
            child: const Column(children: [OfflineBanner(), Text('Body')]),
          ),
          dark: dark);
      await tester.pumpAndSettle();
    }

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets('${dark ? 'dark' : 'light'}: danger-on-shell on the shell',
          (tester) async {
        await pumpBanner(tester, online: false, dark: dark);
        final bar = tester.widget<Material>(find
            .ancestor(
                of: find.text('No internet connection'),
                matching: find.byType(Material))
            .first);
        expect(bar.color, p.shell);
        expectReads(tester, find.text('No internet connection'),
            roles: [p.dangerOnShell], background: p.shell, min: 4.5);
        expectReads(tester, find.byIcon(Icons.wifi_off_rounded),
            roles: [p.dangerOnShell], background: p.shell, min: 3);
        final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.ancestor(
                of: find.text('No internet connection'),
                matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>)));
        expect(region.value.statusBarIconBrightness, Brightness.light);
      });
    }

    testWidgets('online: nothing', (tester) async {
      await pumpBanner(tester, online: true);
      expect(find.text('No internet connection'), findsNothing);
      expect(tester.getTopLeft(find.text('Body')).dy, kToolbarHeight);
    });

    /// The bar under a connection that changes when the test says.
    Future<StreamController<ConnectivityState>> pumpLive(WidgetTester tester,
        {required bool reduced}) async {
      final changes = StreamController<ConnectivityState>();
      addTearDown(changes.close);
      whenListen(connectivity, changes.stream,
          initialState: const ConnectivityState(online: false));
      await _pump(
          tester,
          BlocProvider<ConnectivityBloc>.value(
            value: connectivity,
            child: const Column(children: [OfflineBanner(), Text('Body')]),
          ),
          reduced: reduced);
      await tester.pumpAndSettle();
      return changes;
    }

    /// The connection changes; the bar takes the new state in the next
    /// frame (the first pump delivers it, the second draws it).
    Future<void> change(
        WidgetTester tester, StreamController<ConnectivityState> changes,
        {required bool online}) async {
      changes.add(ConnectivityState(online: online));
      await tester.pump();
      await tester.pump();
    }

    /// The bar's height: the AnimatedSize, or under reduce motion the bar
    /// itself, under the banner.
    double barHeight(WidgetTester tester) => tester
        .getSize(find
            .descendant(
                of: find.byType(OfflineBanner),
                matching: find.byWidgetPredicate((w) =>
                    w is AnimatedSize ||
                    w is SizedBox ||
                    w is AnnotatedRegion<SystemUiOverlayStyle>))
            .first)
        .height;

    testWidgets('closes and opens in 200 ms on the kit easing', (tester) async {
      final changes = await pumpLive(tester, reduced: false);
      final open = barHeight(tester);
      expect(open, greaterThan(0));

      // Back online: the bar folds away over 200 ms.
      await change(tester, changes, online: true);
      await tester.pump(const Duration(milliseconds: 100));
      final closing = barHeight(tester);
      // Half the time, more than half the way: the kit's ease-out.
      expect(closing, greaterThan(0));
      expect(closing, lessThan(open / 2));
      expect(
          closing, closeTo(open * (1 - RvmMotion.curve.transform(0.5)), 0.5));
      await tester.pump(const Duration(milliseconds: 100));
      expect(barHeight(tester), 0);
      expect(find.text('No internet connection'), findsNothing);

      // Offline again: it opens the same way.
      await change(tester, changes, online: false);
      await tester.pump(const Duration(milliseconds: 100));
      final opening = barHeight(tester);
      expect(opening, greaterThan(open / 2));
      expect(opening, lessThan(open));
      await tester.pump(const Duration(milliseconds: 100));
      expect(barHeight(tester), open);
    });

    testWidgets('reduce motion: the bar comes and goes at once',
        (tester) async {
      final changes = await pumpLive(tester, reduced: true);
      final open = barHeight(tester);
      expect(open, greaterThan(0));
      expect(find.byType(AnimatedSize), findsNothing);
      await change(tester, changes, online: true);
      expect(tester.takeException(), isNull);
      expect(barHeight(tester), 0);
      expect(find.text('No internet connection'), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
      await change(tester, changes, online: false);
      expect(tester.takeException(), isNull);
      expect(barHeight(tester), open);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
