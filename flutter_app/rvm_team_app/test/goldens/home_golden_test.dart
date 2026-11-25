// team_app #156, build plan step 14: the hand-drawn Home (kit team.home).
//
// - punch_button: the punch button's four looks in the #156 matrix: punch
//   in (the orange fade with the glow), on duty (the dark pill with its
//   clock), the cooldown (grey, its countdown) and busy.
// - home_ceo, home_hod: the whole screen at 320 wide, light and dark: the
//   hero, then the cards a CEO and a head of department see, in the
//   registry's order. Fixed data with no clock running, so the images do not
//   change from run to run; [brackets] stand for data, as in the kit.

import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/features/home/home_screen.dart';

import '../support/home_fixture.dart';
import 'golden_matrix.dart';
import 'screen_golden.dart';

void main() {
  goldenMatrix('punch_button', (context) {
    final now = DateTime.now();
    final hourAgo = now.subtract(const Duration(hours: 1));
    return [
      caption(context, 'punch in: the orange fade with the glow'),
      HomePunchButton(
          onDuty: false,
          busy: false,
          lastPunchAt: hourAgo,
          onDutySince: null,
          onPressed: () {}),
      caption(context, 'on duty: the dark pill with the live clock'),
      HomePunchButton(
          onDuty: true,
          busy: false,
          lastPunchAt: hourAgo,
          onDutySince: now.subtract(const Duration(hours: 3, minutes: 12)),
          onPressed: () {}),
      caption(context, 'the three-minute cooldown, still on duty'),
      HomePunchButton(
          onDuty: true,
          busy: false,
          lastPunchAt: now,
          onDutySince: now.subtract(const Duration(minutes: 28)),
          onPressed: () {}),
      caption(context, 'busy: the punch is on its way'),
      HomePunchButton(
          onDuty: false,
          busy: true,
          lastPunchAt: hourAgo,
          onDutySince: null,
          onPressed: () {}),
    ];
  });

  group('the Home screen', () {
    late HomeFixture home;

    setUp(() async {
      home = HomeFixture();
      await home.setUp();
    });

    tearDown(() => home.tearDown());

    for (final (name, role) in [
      ('home_ceo', AppRole.ceo),
      ('home_hod', AppRole.hod),
    ]) {
      for (final dark in [false, true]) {
        testWidgets('$name, ${dark ? 'dark' : 'light'}', (tester) async {
          home.signIn(role);
          await expectScreenGolden(
            tester,
            name,
            dark: dark,
            // Tall enough for every card.
            size: const Size(320, 1900),
            screen: const HomeScreen(),
            wrap: home.wrap,
          );
        });
      }
    }
  });
}
