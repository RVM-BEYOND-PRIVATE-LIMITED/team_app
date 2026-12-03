// team_app #156, build plan step 17: the shell.
//
// - tab_bar: the floating dark tab bar in the #156 matrix, five tabs with
//   Home open, six (a sales sign-in) with My Team open, six with the
//   faculty's "Attendance" and the CEO's eight; the capsule behind the
//   open icon, the orange icon and label. Since the #156 review the labels
//   never go below 10 px (they wrap between words instead), the tabs are
//   48 px targets where the width allows, and the margins give way first.
// - shell_loading: checking access, the logo and the kit's grey blocks.
// - shell_access_error: the kit's state, "Try again" as the fade beside
//   "Sign out" as the danger outline.
// - shell_home: Home in the shell with the bar under it, on a 320 x 568
//   phone.
//
// Light and dark; fixed data, no clock running.

import 'dart:async';

import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/shell/team_shell.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_tab_bar.dart';

import '../support/home_fixture.dart';
import 'golden_matrix.dart';
import 'screen_golden.dart';

class _MockEssRepository extends Mock implements EssRepository {}

const _caps = EssCapabilities(
  tabs: ['home', 'inbox', 'wall', 'team', 'me'],
  sectionTime: true,
  sectionHelpdesk: true,
  sectionDocuments: true,
  sectionProfile: true,
  sectionWork: false,
  hasReports: false,
  directReports: 0,
  approvalsOwnReports: false,
  approvalsAnyRequest: false,
  approvalRequestTypes: [],
  hrScope: [],
  wallPost: true,
  wallAnnounce: false,
  wallModerate: false,
  pushEnabled: true,
  integrityRequired: false,
);

const _five = [
  TeamTabItem(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded),
  TeamTabItem(
      label: 'Inbox',
      icon: Icons.inbox_outlined,
      selectedIcon: Icons.inbox_rounded),
  TeamTabItem(
      label: 'Wall',
      icon: Icons.forum_outlined,
      selectedIcon: Icons.forum_rounded),
  TeamTabItem(
      label: 'My Team',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded),
  TeamTabItem(
      label: 'Me',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded),
];

const _six = [
  TeamTabItem(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded),
  TeamTabItem(
      label: 'CRM',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent),
  TeamTabItem(
      label: 'Tasks',
      icon: Icons.event_note_outlined,
      selectedIcon: Icons.event_note),
  TeamTabItem(
      label: 'Wall',
      icon: Icons.forum_outlined,
      selectedIcon: Icons.forum_rounded),
  TeamTabItem(
      label: 'My Team',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded),
  TeamTabItem(
      label: 'Me',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded),
];

/// A faculty sign-in: "Attendance" where the others have Inbox.
const _faculty = [
  TeamTabItem(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded),
  TeamTabItem(
      label: 'Attendance',
      icon: Icons.fact_check_outlined,
      selectedIcon: Icons.fact_check_rounded),
  TeamTabItem(
      label: 'Tasks',
      icon: Icons.event_note_outlined,
      selectedIcon: Icons.event_note),
  TeamTabItem(
      label: 'Wall',
      icon: Icons.forum_outlined,
      selectedIcon: Icons.forum_rounded),
  TeamTabItem(
      label: 'My Team',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded),
  TeamTabItem(
      label: 'Me',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded),
];

/// The CEO's eight.
const _eight = [
  TeamTabItem(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded),
  TeamTabItem(
      label: 'CRM',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent),
  TeamTabItem(
      label: 'Inbox',
      icon: Icons.inbox_outlined,
      selectedIcon: Icons.inbox_rounded),
  TeamTabItem(
      label: 'Tasks',
      icon: Icons.event_note_outlined,
      selectedIcon: Icons.event_note),
  TeamTabItem(
      label: 'Social',
      icon: Icons.photo_camera_back_outlined,
      selectedIcon: Icons.photo_camera_back),
  TeamTabItem(
      label: 'Wall',
      icon: Icons.forum_outlined,
      selectedIcon: Icons.forum_rounded),
  TeamTabItem(
      label: 'My Team',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded),
  TeamTabItem(
      label: 'Me',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded),
];

/// [items] in a bar across a 320 px phone's whole width, as the shell lays
/// it out: the sheet's 16 px sides would make it a 288 px phone, narrower
/// than any the app is for.
Widget _bar(List<TeamTabItem> items, int selected) => OverflowBox(
      minWidth: 320,
      maxWidth: 320,
      fit: OverflowBoxFit.deferToChild,
      child:
          TeamTabBar(items: items, selectedIndex: selected, onSelected: (_) {}),
    );

void main() {
  goldenMatrix(
      'tab_bar',
      (context) => [
            caption(context, 'five tabs, Home open'),
            _bar(_five, 0),
            caption(context, 'six tabs (sales), My Team open'),
            _bar(_six, 4),
            caption(context, 'six tabs (faculty), Attendance open'),
            _bar(_faculty, 1),
            caption(context, 'eight tabs (CEO), Home open'),
            _bar(_eight, 0),
          ]);

  group('the shell', () {
    late HomeFixture home;
    late _MockEssRepository ess;

    setUp(() async {
      home = HomeFixture();
      await home.setUp();
      ess = _MockEssRepository();
      getIt
        ..registerSingleton<EssRepository>(ess)
        ..registerFactory<CapabilitiesBloc>(
            () => LoadBloc<EssCapabilities>(() async => _caps));
      home.signIn(AppRole.ceo);
    });

    tearDown(() => home.tearDown());

    for (final dark in [false, true]) {
      final theme = dark ? 'dark' : 'light';

      testWidgets('shell_loading, $theme', (tester) async {
        when(() => ess.capabilitiesSafe()).thenAnswer((_) =>
            Completer<({EssCapabilities? data, Failure? failure})>().future);
        await expectScreenGolden(tester, 'shell_loading',
            dark: dark, screen: const TeamShell(), wrap: home.wrap);
      });

      testWidgets('shell_access_error, $theme', (tester) async {
        when(() => ess.capabilitiesSafe()).thenAnswer((_) async => (
              data: null,
              failure: const ForbiddenFailure(
                  'Your login is not linked to an employee record yet.'),
            ));
        await expectScreenGolden(tester, 'shell_access_error',
            dark: dark, screen: const TeamShell(), wrap: home.wrap);
      });

      testWidgets('shell_home, $theme', (tester) async {
        when(() => ess.capabilitiesSafe())
            .thenAnswer((_) async => (data: _caps, failure: null));
        await expectScreenGolden(tester, 'shell_home',
            dark: dark, screen: const TeamShell(), wrap: home.wrap);
      });
    }
  });
}
