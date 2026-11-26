// team_app #156, build plan step 30 (last group): the social write screens
// have no kit drawing, so they take the kit's look from the tokens and are
// flagged "needs design". These pin the real strings, the handlers and the
// request bodies, that each screen keeps one orange fade at most, and that
// the edit dialog owns its two controllers (#6dfeda0 pattern: typing then
// closing must not draw a disposed field).
//
// Also the 320 x 568 / text x3 / dark / keyboard-up sweep for all three.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/social/social_write_screens.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

final _account = SocialAccount.tryParse({
  'id': 'a1',
  'brand': 'RVM',
  'platform': 'instagram',
  'name': 'RVM Insta',
  'handle': '@rvm',
})!;

void main() {
  late _MockStage2 repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = _MockStage2();
    when(() => repo.socialAccounts()).thenAnswer((_) async => [_account]);
    when(() => repo.createCard(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.bookShoot(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.freeSlots(
          from: any(named: 'from'),
          employeeIds: any(named: 'employeeIds'),
          minutes: any(named: 'minutes'),
        )).thenAnswer((_) async => const <FreeSlot>[]);
    when(() => repo.updateAccount(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });

  tearDown(() => getIt.reset());

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    Size size = const Size(390, 1400),
    double text = 1,
    double keyboard = 0,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: screen,
    ));
    if (settle) await tester.pumpAndSettle();
  }

  group('Social card form', () {
    testWidgets('the kit fields and rows, the real labels, one fade',
        (tester) async {
      await pump(tester, const SocialCardFormScreen());
      expect(tester.takeException(), isNull);
      for (final label in [
        'Title',
        'Accounts',
        'Editor',
        'Deadline',
        'Hook',
        'Reference link',
        'Notes',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('RVM · RVM Insta'), findsOneWidget);
      expect(find.text('@rvm'), findsOneWidget);
      expect(find.widgetWithText(TeamPrimaryButton, 'Create card'),
          findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(find.byType(TeamField), findsNWidgets(4));
    });

    testWidgets('an account tick and the typed brief go in the body',
        (tester) async {
      await pump(tester, const SocialCardFormScreen());
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, ' Launch reel ');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(1), ' Open with the campus ');
      await tester.enterText(fields.at(2), ' https://ref.test/x ');
      await tester.tap(find.widgetWithText(TeamPrimaryButton, 'Create card'));
      await tester.pumpAndSettle();

      final body =
          verify(() => repo.createCard(captureAny(), key: any(named: 'key')))
              .captured
              .single as Map<String, dynamic>;
      expect(body['title'], 'Launch reel');
      expect(body['accounts'], ['a1']);
      expect(body['brief'], {
        'hook': 'Open with the campus',
        'reference': 'https://ref.test/x',
      });
    });

    testWidgets('no title says so and sends nothing', (tester) async {
      await pump(tester, const SocialCardFormScreen());
      await tester.tap(find.widgetWithText(TeamPrimaryButton, 'Create card'));
      await tester.pumpAndSettle();
      expect(find.text('Add a title.'), findsOneWidget);
      verifyNever(() => repo.createCard(any(), key: any(named: 'key')));
    });
  });

  group('Shoot booking', () {
    testWidgets('the kit fields, the length and the two calls', (tester) async {
      await pump(tester, const ShootBookingScreen());
      expect(tester.takeException(), isNull);
      for (final label in [
        'Title',
        'Day',
        'Start',
        'Length',
        'Place',
        'What to prepare',
        'Tagged people',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('1 hour'), findsOneWidget);
      expect(
          find.widgetWithText(
              TeamOutlineButton, 'Find a slot when all are free'),
          findsOneWidget);
      expect(
          find.widgetWithText(TeamPrimaryButton, 'Book shoot'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);
    });

    testWidgets('no people is said before either call', (tester) async {
      await pump(tester, const ShootBookingScreen());
      final slotButton = find.widgetWithText(
          TeamOutlineButton, 'Find a slot when all are free');
      await tester.ensureVisible(slotButton);
      await tester.pumpAndSettle();
      await tester.tap(slotButton);
      await tester.pumpAndSettle();
      expect(find.text('Tag at least one person first.'), findsOneWidget);
      final book = find.widgetWithText(TeamPrimaryButton, 'Book shoot');
      await tester.ensureVisible(book);
      await tester.pumpAndSettle();
      await tester.tap(book);
      await tester.pumpAndSettle();
      verifyNever(() => repo.freeSlots(
            from: any(named: 'from'),
            employeeIds: any(named: 'employeeIds'),
            minutes: any(named: 'minutes'),
          ));
      verifyNever(() => repo.bookShoot(any(), key: any(named: 'key')));
    });
  });

  group('Social accounts', () {
    testWidgets('the row, its switch toggles and its editor opens',
        (tester) async {
      await pump(tester, const SocialAccountsScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('RVM · RVM Insta'), findsOneWidget);
      expect(find.text('instagram · @rvm'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      final patch = verify(() =>
              repo.updateAccount('a1', captureAny(), key: any(named: 'key')))
          .captured
          .single as Map<String, dynamic>;
      expect(patch, {'active': false});

      await tester.tap(find.text('RVM · RVM Insta'));
      await tester.pumpAndSettle();
      expect(find.text('Edit account'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
    });

    testWidgets('Save gives the trimmed name and handle', (tester) async {
      await pump(tester, const SocialAccountsScreen());
      await tester.tap(find.text('RVM · RVM Insta'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), ' RVM Instagram ');
      await tester.enterText(fields.at(1), ' @rvm.official ');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final patch = verify(() =>
              repo.updateAccount('a1', captureAny(), key: any(named: 'key')))
          .captured
          .single as Map<String, dynamic>;
      expect(patch, {'name': 'RVM Instagram', 'handle': '@rvm.official'});
    });

    // The #6dfeda0 pattern: the dialog's fields belong to its State, so the
    // closing fade still draws them. Made in the caller, they were disposed
    // at once and the fade threw.
    testWidgets('the edit fields survive their closing fade', (tester) async {
      await pump(tester, const SocialAccountsScreen());
      await tester.tap(find.text('RVM · RVM Insta'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Typed but left');
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      verifyNever(
          () => repo.updateAccount(any(), any(), key: any(named: 'key')));
    });
  });

  group('320 x 568, text x3, dark, keyboard up', () {
    Future<void> sweep(WidgetTester tester, Widget screen) async {
      await pump(tester, screen,
          size: const Size(320, 568), text: 3, dark: true, keyboard: 200);
      for (var i = 0; i < 40; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -150),
            warnIfMissed: false);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    }

    testWidgets('the card form', (tester) async {
      await sweep(tester, const SocialCardFormScreen());
    });

    testWidgets('the shoot booking', (tester) async {
      await sweep(tester, const ShootBookingScreen());
    });

    testWidgets('the accounts', (tester) async {
      await sweep(tester, const SocialAccountsScreen());
    });
  });
}
