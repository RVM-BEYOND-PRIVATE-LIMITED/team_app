// team_app #156, build plan step 24 (review): Personal details and Profile as
// template passes (kit team.personal_details, team.profile): the kit look and
// order, the real strings, data and handlers.
//
// What these pin:
// - Personal details: the HR record rows, the editable kit fields, the work
//   experience cards with Edit / Remove / Add another role, and Save changes
//   as the one fade; the work-experience sheet owns its controllers and closes
//   without a disposed-controller error.
// - Profile: the HR summary, Job / Personal / Contact, the Timeline, About you
//   with Edit, Work experience and the praise medals; the About sheet owns its
//   controllers, saves, and leaves no disposed-controller error.
// - each at 320 x 568 at text x3 (personal with the keyboard up), light and
//   dark: no exception and the last control reachable.

import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/me/bloc/personal_bloc.dart';
import 'package:rvm_team_app/features/me/personal_details_screen.dart';
import 'package:rvm_team_app/features/me/profile_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

const _personal = PersonalDetails(
  dateOfBirth: '1990-01-01',
  bloodGroup: 'B+',
  addressLine1: '12 Main Road',
  city: 'Faridabad',
  state: 'Haryana',
  emergencyName: 'Asha Rao',
  emergencyRelation: 'Sister',
  emergencyPhone: '9876543210',
  updatedByName: 'HR Desk',
);

const _work = WorkExperience(
  id: 'w1',
  company: 'RVM Academy',
  roleTitle: 'Counsellor',
  fromDate: '2022-04-01',
  isCurrent: true,
  isVisible: true,
);

MyProfile _profile() => MyProfile(
      employee: const MyProfileEmployee(
        id: '1',
        fullName: 'Rishi Ojha',
        employeeCode: 'RVM/0217',
        designation: 'Counsellor',
        department: BranchRef(id: 'd1', name: 'Sales'),
        branch: BranchRef(id: 'b1', name: 'Faridabad'),
        dateOfJoining: '2022-06-22',
        employmentStatus: 'active',
        noticePeriod: false,
        email: 'rishi@example.test',
        phone: '9876543210',
      ),
      personal: _personal,
      timeline: [
        TimelineEvent(
            id: 't1',
            kind: 'JOINING_RECORDED',
            title: 'Joining recorded',
            at: DateTime(2022, 6, 22)),
      ],
    );

const _praise = PraisePage(
  badges: [PraiseBadge(id: 'mentor', label: 'Mentor', forGroup: 'people')],
  praise: [
    WallPost(
      id: 'p1',
      kind: 'praise',
      mine: false,
      edited: false,
      hidden: false,
      deleted: false,
      badgeId: 'mentor',
      badgeLabel: 'Mentor',
      body: 'You always make time to help the team.',
      author: WallPerson(id: 'u2', fullName: 'Asha Rao'),
    ),
  ],
);

void main() {
  setUp(() => getIt.reset());
  tearDown(() => getIt.reset());

  void smallPhone(WidgetTester tester, {bool keyboard = false}) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    if (keyboard) {
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    }
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> reach(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final r = tester.getRect(target);
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(tester.view.physicalSize.width));
    expect(tester.takeException(), isNull);
  }

  Widget app(Widget home, {bool dark = false}) => MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: home,
      );

  void registerPersonal(_MockEssRepository repo) {
    when(() => repo.personal()).thenAnswer((_) async => _personal);
    when(() => repo.workExperience()).thenAnswer((_) async => [_work]);
    getIt
      ..registerSingleton<EssRepository>(repo)
      ..registerFactory<PersonalBloc>(() => PersonalBloc(repo));
  }

  void registerProfile(_MockEssRepository repo) {
    when(() => repo.socialProfile())
        .thenAnswer((_) async => const SocialProfile(about: 'I like tea.'));
    getIt
      ..registerSingleton<EssRepository>(repo)
      ..registerSingleton<LoadBloc<MyProfile>>(
          LoadBloc<MyProfile>(() async => _profile()))
      ..registerSingleton<LoadBloc<PraisePage>>(
          LoadBloc<PraisePage>(() async => _praise))
      ..registerFactory<WorkExperienceBloc>(
          () => LoadBloc<List<WorkExperience>>(() async => [_work]));
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: personal details in the kit, one fade', (tester) async {
      tester.view.physicalSize = const Size(400, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      registerPersonal(_MockEssRepository());
      await tester.pumpWidget(app(const PersonalDetailsScreen(), dark: dark));
      await tester.pumpAndSettle();

      expect(find.text('Personal details'), findsOneWidget);
      expect(find.text('HR record'), findsOneWidget);
      expect(find.text('Date of birth'), findsOneWidget);
      expect(find.text('You can change'), findsOneWidget);
      expect(find.text('Blood group'), findsOneWidget);
      expect(find.text('Emergency contact name'), findsOneWidget);
      expect(find.text('Relationship'), findsOneWidget);
      expect(find.text('Emergency phone'), findsOneWidget);
      expect(find.text('Work experience'), findsOneWidget);
      expect(find.text('RVM Academy'), findsOneWidget);
      expect(find.widgetWithText(TeamPrimaryButton, 'Save changes'),
          findsOneWidget);
      expect(find.byType(TeamPrimaryButton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: personal details 320 x 568, text x3, keyboard',
        (tester) async {
      smallPhone(tester, keyboard: true);
      registerPersonal(_MockEssRepository());
      await tester.pumpWidget(app(const PersonalDetailsScreen(), dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(
          tester, find.widgetWithText(TeamPrimaryButton, 'Save changes'));
    });
  }

  testWidgets('the work experience sheet owns its fields and closes cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    registerPersonal(_MockEssRepository());
    await tester.pumpWidget(app(const PersonalDetailsScreen()));
    await tester.pumpAndSettle();

    final add = find.widgetWithText(TeamOutlineButton, 'Add another role');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add another role'));
    await tester.pumpAndSettle();
    expect(find.text('Add work experience'), findsOneWidget);
    final company = find.ancestor(
        of: find.text('Company'), matching: find.byType(TeamField));
    await tester.enterText(
        find.descendant(of: company, matching: find.byType(TextField)), 'X');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Add work experience'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: profile in the kit, About you and the medals',
        (tester) async {
      tester.view.physicalSize = const Size(400, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      registerProfile(_MockEssRepository());
      await tester.pumpWidget(app(const ProfileScreen(), dark: dark));
      await tester.pumpAndSettle();

      expect(find.text('My profile'), findsOneWidget);
      expect(find.text('Rishi Ojha'), findsOneWidget);
      expect(find.text('Job'), findsOneWidget);
      expect(find.text('Personal'), findsOneWidget);
      expect(find.text('Contact'), findsOneWidget);
      expect(find.text('Timeline'), findsOneWidget);
      expect(find.text('About you'), findsOneWidget);
      expect(find.text('I like tea.'), findsOneWidget);
      expect(find.text('Work experience'), findsOneWidget);
      expect(find.text('Praise received'), findsOneWidget);
      expect(find.text('Mentor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: profile 320 x 568, text x3: praise reachable',
        (tester) async {
      smallPhone(tester);
      registerProfile(_MockEssRepository());
      await tester.pumpWidget(app(const ProfileScreen(), dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(tester, find.text('Praise received'));
    });
  }

  testWidgets('the About sheet owns its fields, saves and closes cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(400, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _MockEssRepository();
    when(() => repo.updateSocialProfile(any()))
        .thenAnswer((_) async => const SocialProfile(about: 'New about'));
    registerProfile(repo);
    await tester.pumpWidget(app(const ProfileScreen()));
    await tester.pumpAndSettle();

    final edit = find.widgetWithText(TeamTextButton, 'Edit');
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit about'), findsOneWidget);
    final about =
        find.ancestor(of: find.text('About'), matching: find.byType(TeamField));
    await tester.enterText(
        find.descendant(of: about, matching: find.byType(TextField)),
        'New about');
    final save = find.widgetWithText(TeamPrimaryButton, 'Save about');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save about'));
    await tester.pumpAndSettle();

    expect(find.text('Edit about'), findsNothing);
    expect(find.text('New about'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
