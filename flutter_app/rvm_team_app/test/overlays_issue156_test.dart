// team_app #156, build plan step 11: the rvm-ds@1 overlays. Sheets open in
// 320 ms (README "Bottom sheets: 320 ms") and keep closing by button only
// where they did; the toast slides and fades in 200 ms and still sits above
// sheets; dialogs fade in 200 ms with their actions in kit buttons; the
// sheet header, the Feedback tab (still draggable) and the Appearance sheet
// in the kit look. Reduce motion turns the motion off. Step 12: every sheet
// in the app opens through showTeamSheet. The #156 review: every dialog in
// the app opens through showTeamDialog.

import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/app_feedback.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/features/feedback/feedback_overlay.dart';
import 'package:rvm_team_app/features/feedback/feedback_visibility.dart';
import 'package:rvm_team_app/features/me/appearance_sheet.dart';
import 'package:rvm_team_app/theme/theme_cubit.dart';
import 'package:rvm_team_app/theme/theme_local_store.dart';
import 'package:rvm_team_app/theme/theme_preference.dart';
import 'package:rvm_team_app/theme/theme_preferences_repository.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockThemeRepo extends Mock implements ThemePreferencesRepository {}

class _MockThemeStore extends Mock implements ThemeLocalStore {}

/// An app on the root navigator key (so the toast finds its overlay) with a
/// button that runs [open] from a screen's context.
Future<void> _pumpApp(
  WidgetTester tester, {
  required void Function(BuildContext context) open,
  bool dark = false,
  bool reduced = false,
  Size size = const Size(360, 640),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    navigatorKey: rootNavigatorKey,
    theme: dark ? RvmTheme.dark() : RvmTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => open(context),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  ));
}

/// Whether [node] is [ancestor] or below it in the render tree.
bool _isUnder(RenderObject node, RenderObject ancestor) {
  RenderObject? at = node;
  while (at != null) {
    if (identical(at, ancestor)) return true;
    at = at.parent;
  }
  return false;
}

/// The route the widget showing [text] is on.
ModalRoute<dynamic> _routeOf(WidgetTester tester, String text) =>
    ModalRoute.of(tester.element(find.text(text)))!;

int _toastCount = 0;

/// A message no earlier test showed (identical messages within two seconds
/// of real time are collapsed).
String _message() => 'Saved, number ${++_toastCount}.';

/// Lets a toast run its 4 s and play out (one long pump fires the timer
/// but draws only one frame of the way out).
Future<void> _letGo(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pump(const Duration(milliseconds: 300));
}

double _toastOpacity(WidgetTester tester, String text) => tester
    .widget<FadeTransition>(find
        .ancestor(of: find.text(text), matching: find.byType(FadeTransition))
        .first)
    .opacity
    .value;

Offset _toastSlide(WidgetTester tester, String text) => tester
    .widget<SlideTransition>(find
        .ancestor(of: find.text(text), matching: find.byType(SlideTransition))
        .first)
    .position
    .value;

void main() {
  group('showTeamSheet', () {
    // Build plan step 12: the app's 37 sheets moved to showTeamSheet with
    // the same arguments. A sheet opened with showModalBottomSheet directly
    // would open in Flutter's 250 ms and ignore reduce motion.
    test('every sheet in the app opens through it', () {
      final direct = RegExp(r'\bshowModalBottomSheet\s*[<(]');
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File ||
            !entity.path.endsWith('.dart') ||
            entity.path.endsWith('team_overlays.dart')) {
          continue;
        }
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].trimLeft().startsWith('//')) continue;
          if (direct.hasMatch(lines[i])) {
            offenders.add('${entity.path}:${i + 1}');
          }
        }
      }
      expect(offenders, isEmpty,
          reason:
              'open sheets with showTeamSheet (widgets/team_overlays.dart)');
    });

    testWidgets('opens and closes in 320 ms', (tester) async {
      await _pumpApp(tester,
          open: (context) => showTeamSheet<void>(
              context: context,
              builder: (_) =>
                  const SizedBox(height: 200, child: Text('Body'))));
      await tester.tap(find.text('Open'));
      await tester.pump();
      final route = _routeOf(tester, 'Body');
      expect(route.transitionDuration, RvmMotion.slow);
      expect(route.reverseTransitionDuration, RvmMotion.slow);
      // Flutter's own sheet is 250 ms: at 300 ms this one is still opening.
      await tester.pump(const Duration(milliseconds: 300));
      expect(route.animation!.value, lessThan(1));
      await tester.pump(const Duration(milliseconds: 30));
      expect(route.animation!.status, AnimationStatus.completed);
      Navigator.of(tester.element(find.text('Body'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Body'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pump();
      expect(find.text('Body'), findsNothing);
    });

    testWidgets('reduce motion: opens at once', (tester) async {
      await _pumpApp(tester,
          reduced: true,
          open: (context) => showTeamSheet<void>(
              context: context, builder: (_) => const Text('Body')));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump();
      expect(_routeOf(tester, 'Body').animation!.status,
          AnimationStatus.completed);
    });

    testWidgets('a button-only sheet ignores the scrim and drags, no handle',
        (tester) async {
      await _pumpApp(tester,
          open: (context) => showTeamSheet<void>(
              context: context,
              isDismissible: false,
              enableDrag: false,
              builder: (sheet) => SizedBox(
                    height: 240,
                    child: Center(
                      child: TextButton(
                        onPressed: () => Navigator.of(sheet).pop(),
                        child: const Text('Close it'),
                      ),
                    ),
                  )));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
      expect(sheet.enableDrag, isFalse);
      expect(sheet.showDragHandle, isFalse);
      expect(_routeOf(tester, 'Close it').barrierDismissible, isFalse);

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Close it'), findsOneWidget);
      await tester.drag(find.text('Close it'), const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(find.text('Close it'), findsOneWidget);

      await tester.tap(find.text('Close it'));
      await tester.pumpAndSettle();
      expect(find.text('Close it'), findsNothing);
    });

    testWidgets('a default sheet keeps its scrim, drag and the theme handle',
        (tester) async {
      String? result;
      await _pumpApp(tester, open: (context) async {
        result = await showTeamSheet<String>(
            context: context,
            builder: (sheet) => SizedBox(
                  height: 240,
                  child: TextButton(
                    onPressed: () => Navigator.of(sheet).pop('picked'),
                    child: const Text('Pick'),
                  ),
                ));
      });
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
      expect(sheet.enableDrag, isTrue);
      // The theme's handle (bottomSheetTheme.showDragHandle), as before.
      expect(sheet.showDragHandle, isTrue);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Pick'), findsNothing);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      expect(result, 'picked');
    });
  });

  group('TeamSheetHeader', () {
    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets(
          '${dark ? 'dark' : 'light'}: h3 title, icon box, 48 tonal close',
          (tester) async {
        var closed = 0;
        await _pumpApp(tester,
            dark: dark,
            open: (context) => showTeamSheet<void>(
                context: context,
                builder: (_) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: TeamSheetHeader(
                        title: 'Send feedback',
                        icon: Icons.feedback_outlined,
                        onClose: () => closed++,
                      ),
                    )));
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(
            tester
                .widget<RichText>(find.descendant(
                    of: find.text('Send feedback'),
                    matching: find.byType(RichText)))
                .text
                .style
                ?.fontSize,
            RvmType.h3.fontSize);
        final close = find.byTooltip('Close');
        expect(close, findsOneWidget);
        final button = find.widgetWithIcon(IconButton, Icons.close_rounded);
        expect(tester.getSize(button), const Size(48, 48));
        final style = tester.widget<IconButton>(button).style!;
        expect(style.backgroundColor!.resolve({}), p.surface);
        expectReads(tester, find.byIcon(Icons.close_rounded),
            roles: [p.text], background: p.surface, min: 3);
        expect(tester.getSize(find.byType(TeamIconBadge)), const Size(40, 40));
        await tester.tap(close);
        expect(closed, 1);
      });
    }

    testWidgets('320 px, text x3: the title wraps, nothing overflows',
        (tester) async {
      await _pumpApp(tester,
          size: const Size(320, 568),
          scale: 3,
          open: (context) => showTeamSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: TeamSheetHeader(
                      title: 'Who else is off on these dates',
                      icon: Icons.event_busy_outlined,
                      onClose: () {},
                    ),
                  )));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(IconButton)).height,
          greaterThanOrEqualTo(48));
    });
  });

  group('the toast', () {
    testWidgets('sits above an open sheet', (tester) async {
      final text = _message();
      await _pumpApp(tester,
          open: (context) => showTeamSheet<void>(
              context: context,
              builder: (_) =>
                  const SizedBox(height: 300, child: Text('Form'))));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      showAppMessage(text);
      await tester.pump();
      // Later in the root overlay is painted on top: the sheet's route
      // entries come first, then the toast.
      final order = find
          .byWidgetPredicate(
              (w) => w is BottomSheet || (w is Text && w.data == text))
          .evaluate()
          .map((e) => e.widget is BottomSheet ? 'sheet' : 'toast')
          .toList();
      expect(order, ['sheet', 'toast']);
      await _letGo(tester);
    });

    testWidgets('slides up and fades in over 200 ms, leaves after 4 s',
        (tester) async {
      final text = _message();
      await _pumpApp(tester, open: (_) => showAppMessage(text));
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(_toastOpacity(tester, text), 0);
      expect(_toastSlide(tester, text), const Offset(0, 0.5));
      await tester.pump(const Duration(milliseconds: 100));
      final mid = _toastOpacity(tester, text);
      expect(mid, greaterThan(0));
      expect(mid, lessThan(1));
      // The kit easing (cubic-bezier(.2,.8,.2,1)) is past half way at half
      // time.
      expect(mid, greaterThan(0.5));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_toastOpacity(tester, text), 1);
      expect(_toastSlide(tester, text), Offset.zero);

      await tester.pump(const Duration(milliseconds: 3800));
      expect(find.text(text), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_toastOpacity(tester, text), lessThan(1));
      await tester.pump(const Duration(milliseconds: 110));
      expect(find.text(text), findsNothing);
    });

    testWidgets('reduce motion: there at once, gone at once', (tester) async {
      final text = _message();
      await _pumpApp(tester, reduced: true, open: (_) => showAppMessage(text));
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(_toastOpacity(tester, text), 1);
      expect(_toastSlide(tester, text), Offset.zero);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(find.text(text), findsNothing);
    });

    testWidgets('a new message takes the old one\'s place', (tester) async {
      final first = _message();
      final second = _message();
      await _pumpApp(tester, open: (_) => showAppMessage(first));
      await tester.tap(find.text('Open'));
      await tester.pump(const Duration(milliseconds: 300));
      showAppMessage(second);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pump();
      expect(find.text(first), findsNothing);
      expect(find.text(second), findsOneWidget);
      await _letGo(tester);
      expect(find.text(second), findsNothing);
    });

    testWidgets('two messages in one go: the first never lingers',
        (tester) async {
      final first = _message();
      final second = _message();
      await _pumpApp(tester, open: (_) {
        showAppMessage(first);
        showAppMessage(second);
      });
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text(first), findsNothing);
      expect(find.text(second), findsOneWidget);
      await _letGo(tester);
    });

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets('${dark ? 'dark' : 'light'}: on-inverse on the inverse',
          (tester) async {
        final text = _message();
        await _pumpApp(tester, dark: dark, open: (_) => showAppMessage(text));
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(RvmMotion.base);
        final box = tester.widget<Container>(find
            .ancestor(of: find.text(text), matching: find.byType(Container))
            .first);
        final decoration = box.decoration! as BoxDecoration;
        expect(decoration.color, p.inverse);
        expect(decoration.borderRadius, BorderRadius.circular(RvmRadius.md));
        expect(decoration.boxShadow, RvmShadow.md);
        expectReads(tester, find.text(text),
            roles: [p.onInverse], background: p.inverse, min: 4.5);
        await _letGo(tester);
      });
    }

    testWidgets('320 px, text x3, keyboard up: fits above the keyboard',
        (tester) async {
      final text = 'Could not reach the server. Check your internet '
          'connection and try again. ${_message()}';
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await _pumpApp(tester,
          size: const Size(320, 568),
          scale: 3,
          open: (_) => showAppMessage(text));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
      // The whole message is on screen, between the top and the keyboard,
      // within the 16 px sides.
      final rect = tester.getRect(find.text(text));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.left, greaterThanOrEqualTo(16));
      expect(rect.right, lessThanOrEqualTo(320 - 16));
      expect(rect.bottom, lessThanOrEqualTo(568 - 300 - 28));
      await _letGo(tester);
    });
  });

  group('dialogs', () {
    Future<void> openDialog(WidgetTester tester,
        {bool destructive = false,
        bool reduced = false,
        Size size = const Size(360, 640),
        double scale = 1,
        VoidCallback? onConfirm}) async {
      await _pumpApp(tester,
          reduced: reduced,
          size: size,
          scale: scale,
          open: (context) => showTeamDialog<void>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Delete this post?'),
                  content: const Text('This cannot be undone.'),
                  actions: [
                    TeamDialogActions(
                      confirmLabel: destructive ? 'Delete' : 'Save',
                      destructive: destructive,
                      onConfirm: onConfirm ?? () {},
                    ),
                  ],
                ),
              ));
      await tester.tap(find.text('Open'));
      await tester.pump();
    }

    // The #156 review: the app's 47 dialogs moved to showTeamDialog with
    // the same arguments. A dialog opened with showDialog directly would
    // fade in Flutter's 150 ms and ignore reduce motion. (The time and date
    // pickers still open their own dialogs: showTimePicker and
    // showDatePicker take no animation style in Flutter 3.35.7.)
    test('every dialog in the app opens through showTeamDialog', () {
      final direct = RegExp(r'\bshowDialog\s*[<(]');
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File ||
            !entity.path.endsWith('.dart') ||
            entity.path.endsWith('team_overlays.dart')) {
          continue;
        }
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].trimLeft().startsWith('//')) continue;
          if (direct.hasMatch(lines[i])) {
            offenders.add('${entity.path}:${i + 1}');
          }
        }
      }
      expect(offenders, isEmpty,
          reason:
              'open dialogs with showTeamDialog (widgets/team_overlays.dart)');
    });

    testWidgets('fades in over 200 ms', (tester) async {
      await openDialog(tester);
      final route = _routeOf(tester, 'Delete this post?');
      expect(route.transitionDuration, RvmMotion.base);
      await tester.pump(const Duration(milliseconds: 100));
      expect(route.animation!.value, lessThan(1));
      await tester.pump(const Duration(milliseconds: 110));
      expect(route.animation!.status, AnimationStatus.completed);
    });

    testWidgets('reduce motion: the dialog is there at once', (tester) async {
      await openDialog(tester, reduced: true);
      await tester.pump();
      expect(_routeOf(tester, 'Delete this post?').animation!.status,
          AnimationStatus.completed);
    });

    testWidgets('Cancel is the kit text button and closes the dialog',
        (tester) async {
      await openDialog(tester);
      await tester.pumpAndSettle();
      expect(find.byType(TeamTextButton), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this post?'), findsNothing);
    });

    testWidgets('confirm is the dark pill', (tester) async {
      var saved = 0;
      await openDialog(tester, onConfirm: () => saved++);
      await tester.pumpAndSettle();
      expect(find.byType(TeamDarkButton), findsOneWidget);
      final save = tester.widget<FilledButton>(find.ancestor(
          of: find.text('Save'), matching: find.byType(FilledButton)));
      expect(
          save.style!.backgroundColor!.resolve({}), RvmPalette.light.inverse);
      await tester.tap(find.text('Save'));
      expect(saved, 1);
    });

    testWidgets('a destructive confirm is the crimson fade', (tester) async {
      await openDialog(tester, destructive: true);
      await tester.pumpAndSettle();
      expect(find.byType(TeamDangerButton), findsOneWidget);
      expect(find.byType(TeamDarkButton), findsNothing);
    });

    testWidgets('320 px, text x3: the actions stack, confirm last',
        (tester) async {
      await openDialog(tester,
          size: const Size(320, 568), scale: 3, destructive: true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final cancel = tester.getRect(find.text('Cancel'));
      final delete = tester.getRect(find.text('Delete'));
      expect(delete.top, greaterThan(cancel.bottom));
    });
  });

  group('the Feedback tab', () {
    late _MockTeamAuthBloc auth;
    late GoRouter router;

    setUp(() {
      auth = _MockTeamAuthBloc();
      when(() => auth.state).thenReturn(const TeamAuthState(
        status: TeamAuthStatus.authenticated,
        identity: StaffIdentity(userId: 'u-test', role: AppRole.admin),
      ));
      feedbackSendEnabled.value = true;
      router = GoRouter(
        navigatorKey: rootNavigatorKey,
        routes: [
          GoRoute(
              path: '/',
              builder: (_, __) => const Scaffold(body: Text('Home'))),
        ],
      );
    });
    tearDown(() {
      feedbackSendEnabled.value = false;
      router.dispose();
    });

    Future<void> pumpTab(WidgetTester tester,
        {bool dark = false,
        bool reduced = false,
        double scale = 1,
        double keyboard = 0}) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(BlocProvider<TeamAuthBloc>.value(
        value: auth,
        child: MaterialApp.router(
          theme: dark ? RvmTheme.dark() : RvmTheme.light(),
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: FeedbackOverlay(router: router, child: child!),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    Finder tab() => find.bySemanticsLabel('Send feedback');

    /// The drawn orange tab.
    Finder pill() => find.ancestor(
        of: find.byIcon(Icons.feedback_outlined),
        matching: find.byType(Container));

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets('${dark ? 'dark' : 'light'}: the orange tab, the dark icon',
          (tester) async {
        await pumpTab(tester, dark: dark);
        final drawn = tester.widget<Container>(pill().first);
        final shape = drawn.decoration! as ShapeDecoration;
        expect(shape.color, p.primary);
        expect(shape.gradient, isNull);
        expect(shape.shadows, RvmShadow.md);
        expect(tester.getSize(pill().first), const Size(48, 64));
        expectReads(tester, find.byIcon(Icons.feedback_outlined),
            roles: [p.onPrimary], background: p.primary, min: 3);
      });
    }

    testWidgets('the drawn 48 px tab is the touch: no unseen strip',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpTab(tester);
      final drawn = tester.getRect(pill().first);
      expect(drawn.left, 0);
      expect(drawn.width, RvmSize.tapMin);
      // The touch area is the drawn tab, nothing wider.
      expect(tester.getRect(find.byType(InkWell)), drawn);
      // Just past the tab is the screen: the tab does not take the tap.
      await tester.tapAt(Offset(drawn.right + 2, drawn.center.dy));
      await tester.pumpAndSettle();
      expect(find.text('Send feedback'), findsNothing);
      // Near its right edge it opens the feedback sheet.
      await tester.tapAt(Offset(drawn.right - 4, drawn.center.dy));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Send feedback'), findsOneWidget);
      semantics.dispose();
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: the sheet at 320 x 568, text x3, '
          'keyboard up: no overflow, both buttons reachable', (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpTab(tester, dark: dark, scale: 3, keyboard: 260);
        await tester.tapAt(tester.getCenter(pill().first));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Send feedback'), findsOneWidget);
        // Above the keyboard: what is left of the 568 px screen.
        const visible = 568.0 - 260;
        for (final label in ['Add a screenshot', 'Send']) {
          final button = find.ancestor(
              of: find.text(label),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: label);
          final rect = tester.getRect(button);
          expect(rect.top, greaterThanOrEqualTo(0), reason: label);
          expect(rect.bottom, lessThanOrEqualTo(visible), reason: label);
          expect(rect.right, lessThanOrEqualTo(320), reason: label);
          expect(rect.height, greaterThanOrEqualTo(44), reason: label);
          // Reachable: a tap at its centre lands on it.
          expect(
              tester.hitTestOnBinding(rect.center).path.any((entry) =>
                  entry.target == tester.renderObject(button) ||
                  (entry.target is RenderObject &&
                      _isUnder(entry.target as RenderObject,
                          tester.renderObject(button)))),
              isTrue,
              reason: label);
        }
        semantics.dispose();
      });
    }

    testWidgets('still drags up and down', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpTab(tester);
      expect(tab(), findsOneWidget);
      final before = tester.getRect(pill().first).top;
      final gesture = await tester.startGesture(tester.getCenter(pill().first),
          kind: PointerDeviceKind.touch);
      await gesture.moveBy(const Offset(0, 40));
      await gesture.moveBy(const Offset(0, 40));
      await gesture.up();
      await tester.pump();
      // The first move is taken by the touch slop; the second moves it.
      expect(
          tester.getRect(pill().first).top, greaterThanOrEqualTo(before + 40));
      expect(find.text('Send feedback'), findsNothing);
      semantics.dispose();
    });

    testWidgets('a press scales the tab to 0.97; not under reduce motion',
        (tester) async {
      for (final reduced in [false, true]) {
        await pumpTab(tester, reduced: reduced);
        final gesture =
            await tester.startGesture(tester.getCenter(pill().first));
        await tester.pump(kPressTimeout);
        await tester.pump(RvmMotion.fast);
        final scale = tester
            .widget<ScaleTransition>(find.ancestor(
                of: pill().first, matching: find.byType(ScaleTransition)))
            .scale
            .value;
        expect(scale, reduced ? 1 : closeTo(RvmMotion.pressScale, 1e-9),
            reason: 'reduced: $reduced');
        await gesture.cancel();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('two taps in the same frame open one sheet and never throw',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpTab(tester);
      final centre = tester.getCenter(pill().first);
      // No pump between the taps: both reach the tab before the sheet has
      // painted, which is the fast double tap that crashed in the field.
      await tester.tapAt(centre);
      await tester.tapAt(centre);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Send feedback'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('after the sheet closes the tab opens it again',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpTab(tester);
      await tester.tapAt(tester.getCenter(pill().first));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Send feedback'), findsNothing);

      await tester.tapAt(tester.getCenter(pill().first));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Send feedback'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a tap after the app is gone does not throw', (tester) async {
      await pumpTab(tester);
      // The subtree is removed while a tap is in flight; the overlay must
      // let go of it without a null assertion.
      final centre = tester.getCenter(pill().first);
      await tester.tapAt(centre);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('the Appearance sheet', () {
    setUpAll(() {
      registerFallbackValue(ThemeChoice.light);
      registerFallbackValue(
          const ThemePreference(choice: ThemeChoice.light, open: true));
    });

    Future<ThemeCubit> openCubit() async {
      final repo = _MockThemeRepo();
      final store = _MockThemeStore();
      when(() => store.read()).thenAnswer((_) async => null);
      when(() => store.write(any())).thenAnswer((_) async {});
      when(() => store.clear()).thenAnswer((_) async {});
      when(() => repo.load()).thenAnswer((_) async =>
          const ThemePreference(choice: ThemeChoice.light, open: true));
      final cubit = ThemeCubit(repository: repo, localStore: store);
      await cubit.load();
      return cubit;
    }

    Future<void> openSheet(WidgetTester tester,
        {bool dark = false,
        Size size = const Size(360, 640),
        double scale = 1}) async {
      final cubit = await openCubit();
      addTearDown(cubit.close);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      // The sheet reads the cubit from the screen that opens it.
      await tester.pumpWidget(BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          navigatorKey: rootNavigatorKey,
          theme: dark ? RvmTheme.dark() : RvmTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showAppearanceSheet(context),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    }

    testWidgets('closes by its buttons only, with no drag handle',
        (tester) async {
      await openSheet(tester);
      expect(find.text('Appearance'), findsOneWidget);
      final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
      expect(sheet.enableDrag, isFalse);
      expect(sheet.showDragHandle, isFalse);
      expect(_routeOf(tester, 'Appearance').transitionDuration, RvmMotion.slow);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsNothing);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(TeamDarkButton), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsNothing);
    });

    testWidgets('the system back button does not close it', (tester) async {
      await openSheet(tester);
      expect(find.text('Appearance'), findsOneWidget);
      // Android's back button / back gesture: the app gets a pop request.
      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue, reason: 'the app keeps the back press');
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      // Its own buttons still close it.
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsNothing);
    });

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets('${dark ? 'dark' : 'light'}: check rows in a soft grey card',
          (tester) async {
        await openSheet(tester, dark: dark);
        // The words on the left, the round check on the right.
        final title = tester.getRect(find.text('Dark'));
        final radio = tester.getRect(find.byType(Radio<ThemeChoice>).last);
        expect(radio.left, greaterThan(title.right));
        final card = tester.widget<Material>(find
            .ancestor(
                of: find.byType(RadioListTile<ThemeChoice>).first,
                matching: find.byType(Material))
            .first);
        expect(card.color, p.surface);
        expectReads(tester, find.text('Dark'),
            roles: [p.text], background: p.surface, min: 4.5);
        expectReads(tester, find.text(ThemeChoice.dark.subtitle),
            roles: [p.textMuted], background: p.surface, min: 4.5);
      });
    }

    testWidgets('320 x 568, text x3: scrolls, nothing overflows',
        (tester) async {
      await openSheet(tester, size: const Size(320, 568), scale: 3);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsNothing);
    });
  });
}
