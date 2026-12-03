// team_app #156 / Pack 02: the social write screens (new card, book a shoot,
// accounts). These pin the pack labels and order, the real handlers and the
// request bodies, and the free-slot booking.
//
// Also the 320 x 568 / text x3 / dark / keyboard-up sweep for all three.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/social/social_write_screens.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

class _MockEss extends Mock implements EssRepository {}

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
    when(() => repo.createAccount(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    getIt.registerSingleton<TeamStage2Repository>(repo);
    final ess = _MockEss();
    when(() => ess.directory(
            query: any(named: 'query'),
            branchId: any(named: 'branchId'),
            departmentId: any(named: 'departmentId')))
        .thenAnswer((_) async => const DirectoryPage(
            people: [
              OrgCard(
                  id: 'e1',
                  fullName: 'Asha Test',
                  designation: 'Video editor',
                  noticePeriod: false)
            ],
            truncated: false));
    getIt.registerSingleton<EssRepository>(ess);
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

  Future<void> pickAsha(WidgetTester tester, String openLabel) async {
    await tester.tap(find.text(openLabel));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'Asha');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asha Test'));
    await tester.pumpAndSettle();
  }

  group('New card', () {
    testWidgets('the pack fields, the kind tabs and Create and allot',
        (tester) async {
      await pump(tester, const SocialCardFormScreen());
      expect(tester.takeException(), isNull);
      for (final label in [
        'Title',
        'Accounts',
        'Editor',
        'Deadline (optional)',
        'Hook',
        'Reference link',
        'Notes',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Single video'), findsOneWidget);
      expect(find.text('Shoot'), findsOneWidget);
      expect(find.text('Add'), findsOneWidget);
      expect(
          find.widgetWithText(TeamFadeButton, 'Create and allot'),
          findsOneWidget);
      expect(find.byType(TeamPrimaryButton), findsNothing);
    });

    testWidgets('a picked account and editor and the typed brief go in the body',
        (tester) async {
      await pump(tester, const SocialCardFormScreen());
      await tester.enterText(find.byType(TextField).first, ' Launch reel ');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('RVM Insta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await pickAsha(tester, 'Pick an editor');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(1), ' Open with the campus ');
      await tester.enterText(fields.at(2), ' https://ref.test/x ');
      await tester.tap(
          find.widgetWithText(TeamFadeButton, 'Create and allot'));
      await tester.pumpAndSettle();

      final body =
          verify(() => repo.createCard(captureAny(), key: any(named: 'key')))
              .captured
              .single as Map<String, dynamic>;
      expect(body['title'], 'Launch reel');
      expect(body['kind'], 'single');
      expect(body['accounts'], ['a1']);
      expect(body['editor'], 'e1');
      expect(body['brief'], {
        'hook': 'Open with the campus',
        'reference': 'https://ref.test/x',
      });
    });

    testWidgets('no title says so and sends nothing', (tester) async {
      await pump(tester, const SocialCardFormScreen());
      await tester.tap(
          find.widgetWithText(TeamFadeButton, 'Create and allot'));
      await tester.pumpAndSettle();
      expect(find.text('Add a title.'), findsOneWidget);
      verifyNever(() => repo.createCard(any(), key: any(named: 'key')));
    });

    testWidgets('a title needs an account and an editor', (tester) async {
      await pump(tester, const SocialCardFormScreen());
      await tester.enterText(find.byType(TextField).first, 'Launch reel');
      await tester.tap(
          find.widgetWithText(TeamFadeButton, 'Create and allot'));
      await tester.pumpAndSettle();
      expect(find.text('Pick an account.'), findsOneWidget);
      verifyNever(() => repo.createCard(any(), key: any(named: 'key')));
    });
  });

  group('Book a shoot', () {
    testWidgets('the pack fields, the length and the tags', (tester) async {
      await pump(tester, const ShootBookingScreen());
      expect(tester.takeException(), isNull);
      for (final label in [
        'What is being shot',
        'People in the shoot',
        'Place',
        'Length',
        'Free slots',
        'What to prepare',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('1 hour'), findsOneWidget);
      expect(find.text('Tag someone'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Book'), findsOneWidget);
      expect(find.text('Day'), findsNothing);
      expect(find.text('Start'), findsNothing);
    });

    testWidgets('a free slot is picked and booked with the tagged people',
        (tester) async {
      when(() => repo.freeSlots(
            from: any(named: 'from'),
            employeeIds: any(named: 'employeeIds'),
            minutes: any(named: 'minutes'),
          )).thenAnswer((_) async => const [
            FreeSlot(day: '2026-12-01', startTime: '11:00', endTime: '12:00'),
          ]);
      await pump(tester, const ShootBookingScreen());
      await pickAsha(tester, 'Tag someone');

      verify(() => repo.freeSlots(
            from: any(named: 'from'),
            employeeIds: ['e1'],
            minutes: 60,
          )).called(1);
      expect(find.text('11:00 am'), findsOneWidget);
      await tester.tap(find.text('11:00 am'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(
          TeamFadeButton, 'Book Tue 1 Dec, 11:00 am'));
      await tester.pumpAndSettle();

      final body =
          verify(() => repo.bookShoot(captureAny(), key: any(named: 'key')))
              .captured
              .single as Map<String, dynamic>;
      expect(body['people'], ['e1']);
      expect(body['day'], '2026-12-01');
      expect(body['start_time'], '11:00');
      expect(body['minutes'], 60);
    });

    testWidgets('no people is said before booking', (tester) async {
      await pump(tester, const ShootBookingScreen());
      final book = find.widgetWithText(TeamFadeButton, 'Book');
      await tester.ensureVisible(book);
      await tester.pumpAndSettle();
      await tester.tap(book);
      await tester.pumpAndSettle();
      expect(find.text('Tag at least one person first.'), findsOneWidget);
      verifyNever(() => repo.bookShoot(any(), key: any(named: 'key')));
    });

    testWidgets('people but no slot says to pick one', (tester) async {
      await pump(tester, const ShootBookingScreen());
      await pickAsha(tester, 'Tag someone');
      final book = find.widgetWithText(TeamFadeButton, 'Book');
      await tester.ensureVisible(book);
      await tester.pumpAndSettle();
      await tester.tap(book);
      await tester.pumpAndSettle();
      expect(find.text('Pick a free slot.'), findsOneWidget);
      verifyNever(() => repo.bookShoot(any(), key: any(named: 'key')));
    });
  });

  group('Social accounts', () {
    testWidgets('the grouped row, its switch and its editor', (tester) async {
      await pump(tester, const SocialAccountsScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('RVM'), findsOneWidget);
      expect(find.text('RVM Insta'), findsOneWidget);
      expect(find.text('instagram · Active'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      final patch = verify(() =>
              repo.updateAccount('a1', captureAny(), key: any(named: 'key')))
          .captured
          .single as Map<String, dynamic>;
      expect(patch, {'active': false});

      await tester.tap(find.text('RVM Insta'));
      await tester.pumpAndSettle();
      expect(find.text('Edit account'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Save'), findsOneWidget);
    });

    testWidgets('Save gives the trimmed name and handle', (tester) async {
      await pump(tester, const SocialAccountsScreen());
      await tester.tap(find.text('RVM Insta'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), ' RVM Instagram ');
      await tester.enterText(fields.at(3), ' @rvm.official ');
      await tester.tap(find.widgetWithText(TeamFadeButton, 'Save'));
      await tester.pumpAndSettle();
      final patch = verify(() =>
              repo.updateAccount('a1', captureAny(), key: any(named: 'key')))
          .captured
          .single as Map<String, dynamic>;
      expect(patch['name'], 'RVM Instagram');
      expect(patch['handle'], '@rvm.official');
    });

    testWidgets('the add-account form creates through POST /social/accounts',
        (tester) async {
      await pump(tester, const SocialAccountsScreen());
      await tester.tap(find.byTooltip('Add account'));
      await tester.pumpAndSettle();
      expect(find.text('Add an account'), findsOneWidget);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), ' RVM CAD Pune ');
      await tester.enterText(fields.at(1), ' RVM CAD ');
      await tester.enterText(fields.at(2), ' Instagram ');
      await tester.enterText(fields.at(3), ' @rvm.pune ');
      final add = find.widgetWithText(TeamFadeButton, 'Add account');
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      final body = verify(() =>
              repo.createAccount(captureAny(), key: any(named: 'key')))
          .captured
          .single as Map<String, dynamic>;
      expect(body, {
        'name': 'RVM CAD Pune',
        'handle': '@rvm.pune',
        'brand': 'RVM CAD',
        'platform': 'Instagram',
      });
    });

    // The closing fade still draws its fields: the form owns them.
    testWidgets('the edit fields survive their closing fade', (tester) async {
      await pump(tester, const SocialAccountsScreen());
      await tester.tap(find.text('RVM Insta'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Typed but left');
      await tester.tap(find.byTooltip('Close'));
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
