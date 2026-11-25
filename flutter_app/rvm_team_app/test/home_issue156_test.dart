// team_app #156, build plan step 14: the hand-drawn Home (kit team.home).
//
// What these pin: a pull on Home reloads every card's data and ends when
// they have answered (it was `onRefresh: () async {}`); one bell serves the
// hero and the collapsed bar (C01 + C02); the punch button's three looks
// (the orange fade with the glow, the dark pill with the live clock, the
// grey cooldown) and its pulse, which reduce motion turns off; the faculty
// card's two buttons side by side only when both fit; the loading
// skeletons; and the whole screen on a 320 x 568 phone at text x3 in light
// and dark with the keyboard up. home_punch_timer_test keeps the strings.

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/connectivity_bloc.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/domain/attendance_models.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/features/attendance/bloc/punch_bloc.dart';
import 'package:rvm_team_app/features/home/home_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockPunchBloc extends MockBloc<PunchEvent, PunchState>
    implements PunchBloc {}

class _MockConnectivityBloc
    extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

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

/// How often each Home card asked the server.
class _Reads {
  int offWeek = 0, inbox = 0, interviews = 0, announcements = 0;
  int approvals = 0;

  List<int> get all => [offWeek, inbox, interviews, announcements, approvals];
}

/// A day on duty since an hour ago, inside the geofence.
PunchState _onDuty() {
  final now = DateTime.now();
  return PunchState(
    status: LoadStatus.success,
    data: MyAttendance(
      linked: true,
      shift: const AttendanceShift(start: '09:30', end: '18:30'),
      branch: const AttendanceBranch(
        id: 'b1',
        name: 'Test Branch',
        latitude: 12.97,
        longitude: 77.59,
        radiusM: 200,
        configured: true,
      ),
      today: PunchToday(
        day: '2026-11-25',
        punchedIn: true,
        done: false,
        firstIn: now.subtract(const Duration(hours: 1)),
        punches: [
          AttendancePunch(
              kind: 'in', at: now.subtract(const Duration(hours: 1))),
        ],
      ),
    ),
    distanceMeters: 120,
    allowedRadiusMeters: 200,
    accuracyMeters: 8,
  );
}

/// The Home cards' blocs, counting their reads. A second announcements read
/// waits on [hold] when one is given.
_MockPunchBloc _registerHome(_Reads reads,
    {PunchState punch = const PunchState(), Completer<void>? hold}) {
  final punchBloc = _MockPunchBloc();
  when(() => punchBloc.state).thenReturn(punch);
  getIt
    ..registerFactory<PunchBloc>(() => punchBloc)
    ..registerFactory<LoadBloc<TeamOffWeek>>(
        () => LoadBloc<TeamOffWeek>(() async {
              reads.offWeek++;
              return const TeamOffWeek(
                  from: '2026-11-23', to: '2026-11-29', people: []);
            }))
    ..registerFactory<InboxBloc>(() => LoadBloc<PriorityInbox>(() async {
          reads.inbox++;
          return const PriorityInbox(tasks: [], outstanding: 2, unread: 1);
        }))
    ..registerFactory<InterviewsBloc>(
        () => LoadBloc<List<InterviewRound>>(() async {
              reads.interviews++;
              return [
                InterviewRound(
                  id: 'r1',
                  candidateName: 'Test Candidate',
                  position: 'Test Position',
                  scheduledAt: DateTime(2026, 11, 25, 15, 30),
                ),
              ];
            }, isEmpty: (l) => l.isEmpty))
    ..registerFactory<HomeAnnouncementsBloc>(
        () => LoadBloc<List<TeamAnnouncement>>(() async {
              reads.announcements++;
              if (reads.announcements > 1 && hold != null) await hold.future;
              return const [
                TeamAnnouncement(
                    id: 'a1', title: 'Test notice', message: 'Test message'),
              ];
            }, isEmpty: (l) => l.isEmpty))
    ..registerFactory<ApprovalsSummaryBloc>(
        () => LoadBloc<ApprovalsSummary>(() async {
              reads.approvals++;
              return const ApprovalsSummary(
                  pending: 3, canApproveLeave: true, pendingPhones: 1);
            }));
  return punchBloc;
}

/// The look a [HomePunchButton] asks for: the fade's opacity, the flat fill
/// under it, the glow and whether it can be pressed.
({double fade, Color flat, List<BoxShadow> glow, bool enabled}) _punchLook(
    WidgetTester tester) {
  final under = find.byType(HomePunchButton);
  final decorations = tester
      .widgetList<AnimatedContainer>(
          find.descendant(of: under, matching: find.byType(AnimatedContainer)))
      .map((c) => c.decoration)
      .whereType<BoxDecoration>()
      .toList();
  return (
    fade: tester
        .widget<AnimatedOpacity>(
            find.descendant(of: under, matching: find.byType(AnimatedOpacity)))
        .opacity,
    flat: decorations.map((d) => d.color).whereType<Color>().single,
    glow:
        decorations.map((d) => d.boxShadow).whereType<List<BoxShadow>>().single,
    enabled: tester
            .widget<FilledButton>(
                find.descendant(of: under, matching: find.byType(FilledButton)))
            .onPressed !=
        null,
  );
}

/// The punch button's change pulse (its outermost ScaleTransition).
double _pulse(WidgetTester tester) => tester
    .widget<ScaleTransition>(find
        .descendant(
            of: find.byType(HomePunchButton),
            matching: find.byType(ScaleTransition))
        .first)
    .scale
    .value;

void main() {
  late _MockTeamAuthBloc auth;
  late _MockConnectivityBloc connectivity;
  late LoadBloc<EssCapabilities> caps;

  setUpAll(() => registerFallbackValue(const PunchRefreshed()));

  setUp(() async {
    await getIt.reset();
    auth = _MockTeamAuthBloc();
    connectivity = _MockConnectivityBloc();
    when(() => connectivity.state)
        .thenReturn(const ConnectivityState(online: true));
    caps = LoadBloc<EssCapabilities>(() async => _caps)
      ..add(const LoadSucceeded(_caps));
  });

  tearDown(() async {
    await caps.close();
    await getIt.reset();
  });

  Future<void> pumpHome(
    WidgetTester tester, {
    required AppRole role,
    bool dark = false,
    Size size = const Size(390, 844),
    double text = 1,
    double keyboard = 0,
    bool settle = true,
  }) async {
    when(() => auth.state).thenReturn(TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(
        userId: 'u-test',
        role: role,
        username: 'Test Sales',
        locationName: 'Test Branch',
      ),
    ));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<TeamAuthBloc>.value(value: auth),
        BlocProvider<ConnectivityBloc>.value(value: connectivity),
        BlocProvider<CapabilitiesBloc>.value(value: caps),
      ],
      child: MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: const HomeScreen(),
      ),
    ));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  group('pull to refresh', () {
    testWidgets('a pull reloads every card and ends when they have answered',
        (tester) async {
      final reads = _Reads();
      final hold = Completer<void>();
      final punch = _registerHome(reads, punch: _onDuty(), hold: hold);
      // Tall enough that every card is built: a card the list has not built
      // yet loads when it is.
      await pumpHome(tester, role: AppRole.ceo, size: const Size(390, 2400));
      expect(tester.takeException(), isNull);
      expect(reads.all, [1, 1, 1, 1, 1]);
      expect(
          verify(() => punch.add(captureAny())).captured.single,
          isA<PunchLoadRequested>()
              .having((e) => e.withDistance, 'withDistance', isTrue));

      // A pull past the indicator's arming point (a sixth of the list's
      // height).
      await tester.fling(find.byType(ListView), const Offset(0, 800), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Every card asked again: the day and the distance, the inbox counts,
      // the interviews, the announcements, who is off and the approvals.
      expect(reads.all, [2, 2, 2, 2, 2]);
      expect(
          verify(() => punch.add(captureAny())).captured.single,
          isA<PunchLoadRequested>()
              .having((e) => e.withDistance, 'withDistance', isTrue));
      // The announcements have not answered: the indicator waits for them.
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);

      hold.complete();
      await tester.pumpAndSettle();
      expect(find.byType(RefreshProgressIndicator), findsNothing);
      expect(find.text('Test notice'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a pull on a sales Home reloads only what it shows',
        (tester) async {
      final reads = _Reads();
      _registerHome(reads);
      await pumpHome(tester,
          role: AppRole.salesExecutive, size: const Size(390, 2400));
      expect(reads.all, [1, 0, 0, 0, 1]);

      // A pull past the indicator's arming point (a sixth of the list's
      // height).
      await tester.fling(find.byType(ListView), const Offset(0, 800), 1000);
      await tester.pumpAndSettle();

      // Sales sees no priority tasks, interviews or announcements, so only
      // the cards on screen are asked again.
      expect(reads.all, [2, 0, 0, 0, 2]);
      expect(find.byType(RefreshProgressIndicator), findsNothing);
    });
  });

  group('the hero', () {
    testWidgets('logo, one bell, two initials, the name, role and centre',
        (tester) async {
      _registerHome(_Reads());
      await pumpHome(tester, role: AppRole.salesExecutive);

      expect(find.byType(RvmLogo), findsOneWidget);
      expect(tester.getSize(find.byType(RvmLogo)).width, RvmLogo.hero);
      expect(find.text('TS'), findsOneWidget);
      expect(find.text('Test Sales'), findsOneWidget);
      expect(find.text('SALES EXECUTIVE'), findsOneWidget);
      expect(find.text('Test Branch'), findsOneWidget);
      // No greeting and no always-on dot: the design has neither.
      expect(find.textContaining('Good '), findsNothing);
      expect(find.byTooltip('Notifications'), findsOneWidget);
    });

    testWidgets('one bell for the hero and the collapsed bar (C01 + C02)',
        (tester) async {
      _registerHome(_Reads(), punch: _onDuty());
      await pumpHome(tester, role: AppRole.salesExecutive);

      BorderSide? ring() => tester
          .widget<IconButton>(find.descendant(
              of: find.byType(TeamHeaderAction),
              matching: find.byType(IconButton)))
          .style!
          .side
          ?.resolve(const {});

      final bell = find.byTooltip('Notifications');
      expect(bell, findsOneWidget);
      // At rest: the hero's first row, inside its 20 px side, 16 below the
      // (here zero) status bar, with the shell-border ring.
      expect(tester.getRect(bell).right, 390 - 20);
      expect(tester.getRect(bell).top, 16);
      expect(ring()?.color, RvmPalette.light.shellBorder);

      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();

      // Collapsed: still one bell, now in the bar's slot, plain.
      expect(bell, findsOneWidget);
      expect(tester.getRect(bell).right, 390 - 12);
      expect(tester.getRect(bell).top, (RvmSize.appBar - RvmSize.tapMin) / 2);
      expect(ring(), isNull);
      // The hero (its two initials) has faded out.
      expect(find.text('TS'), findsNothing);
    });
  });

  group('the punch button', () {
    Future<void> pumpButton(WidgetTester tester,
        {required bool onDuty,
        required DateTime? last,
        bool busy = false,
        bool dark = false,
        bool reduced = false}) async {
      final now = DateTime.now();
      await tester.pumpWidget(MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: HomePunchButton(
                  onDuty: onDuty,
                  busy: busy,
                  lastPunchAt: last,
                  onDutySince:
                      onDuty ? now.subtract(const Duration(minutes: 28)) : null,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
    }

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      final name = dark ? 'dark' : 'light';
      final hourAgo = DateTime.now().subtract(const Duration(hours: 1));

      testWidgets('$name: punch in is the orange fade with the glow',
          (tester) async {
        await pumpButton(tester, onDuty: false, last: hourAgo, dark: dark);
        final look = _punchLook(tester);
        expect(look.fade, 1);
        expect(look.flat, p.primaryFrom);
        expect(look.glow, RvmShadow.glowPrimary);
        expect(look.enabled, isTrue);
        expect(find.text('Punch In'), findsOneWidget);
      });

      testWidgets('$name: on duty is the dark pill with the live clock',
          (tester) async {
        await pumpButton(tester, onDuty: true, last: hourAgo, dark: dark);
        final look = _punchLook(tester);
        expect(look.fade, 0);
        expect(look.flat, p.inverse);
        expect(look.glow, isEmpty);
        expect(look.enabled, isTrue);
        expect(find.text('Punch Out'), findsOneWidget);
        // The clock is its own text beside the label.
        expect(find.text('28:00'), findsOneWidget);
        final words = tester.widget<Text>(find.text('Punch Out')).style!;
        expect(words.color, p.onInverse);
      });

      testWidgets('$name: the cooldown is the grey with its countdown',
          (tester) async {
        await pumpButton(tester,
            onDuty: true, last: DateTime.now(), dark: dark);
        final look = _punchLook(tester);
        expect(look.fade, 0);
        expect(look.flat, p.surface2);
        expect(look.glow, isEmpty);
        expect(look.enabled, isFalse);
        expect(find.textContaining('Punch Out in 2:5'), findsOneWidget);
        final words =
            tester.widget<Text>(find.textContaining('Punch Out in')).style!;
        expect(words.color, p.textMuted);
      });

      testWidgets('$name: busy shows the spinner and cannot be pressed',
          (tester) async {
        await pumpButton(tester,
            onDuty: false, last: hourAgo, busy: true, dark: dark);
        expect(_punchLook(tester).enabled, isFalse);
        expect(
            find.descendant(
                of: find.byType(HomePunchButton),
                matching: find.byType(CircularProgressIndicator)),
            findsOneWidget);
        expect(find.text('Punch In'), findsNothing);
      });
    }

    testWidgets('a change of state pulses and crossfades the fill',
        (tester) async {
      final hourAgo = DateTime.now().subtract(const Duration(hours: 1));
      await pumpButton(tester, onDuty: false, last: hourAgo);
      expect(_pulse(tester), 1);

      // Punched in: the cooldown starts.
      await pumpButton(tester, onDuty: true, last: DateTime.now());
      await tester.pump(const Duration(milliseconds: 200));
      expect(_pulse(tester), greaterThan(1));
      // The fade is on its way out over 320 ms.
      final opacity = tester
          .widget<FadeTransition>(find
              .descendant(
                  of: find.byType(AnimatedOpacity),
                  matching: find.byType(FadeTransition))
              .first)
          .opacity
          .value;
      expect(opacity, inExclusiveRange(0, 1));

      await tester.pump(const Duration(seconds: 1));
      expect(_pulse(tester), 1);
    });

    testWidgets('reduce motion: no pulse, the new look at once',
        (tester) async {
      final hourAgo = DateTime.now().subtract(const Duration(hours: 1));
      await pumpButton(tester, onDuty: false, last: hourAgo, reduced: true);
      await pumpButton(tester,
          onDuty: true, last: DateTime.now(), reduced: true);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_pulse(tester), 1);
      final opacity = tester
          .widget<FadeTransition>(find
              .descendant(
                  of: find.byType(AnimatedOpacity),
                  matching: find.byType(FadeTransition))
              .first)
          .opacity
          .value;
      expect(opacity, 0);
      expect(find.textContaining('Punch Out in'), findsOneWidget);
    });
  });

  group('the cards', () {
    testWidgets('the schedule card: the yellow pill on duty, the distance',
        (tester) async {
      _registerHome(_Reads(), punch: _onDuty());
      await pumpHome(tester, role: AppRole.salesExecutive);

      expect(find.text("Today's schedule"), findsOneWidget);
      expect(find.text('9:30 AM – 6:30 PM'), findsOneWidget);
      final pill = tester.widget<TeamPill>(find.ancestor(
          of: find.text('On Duty'), matching: find.byType(TeamPill)));
      expect(pill.tone, TeamPillTone.success);
      expect(find.text('View logs'), findsOneWidget);
      expect(find.textContaining('Inside the office geofence'), findsOneWidget);
      expect(find.byTooltip('Refresh distance'), findsOneWidget);
      expect(tester.getSize(find.byTooltip('Refresh distance')).height,
          greaterThanOrEqualTo(RvmSize.tapMin));
    });

    testWidgets('the schedule card loads as grey blocks, pulsing in flight',
        (tester) async {
      final punch = _registerHome(_Reads(),
          punch: const PunchState(status: LoadStatus.loading));
      // Not settled: the pulse runs as long as the day is on its way.
      await pumpHome(tester, role: AppRole.salesExecutive, settle: false);
      expect(find.text("Today's schedule"), findsNothing);
      expect(find.byType(TeamSkeletonPulse), findsOneWidget);
      expect(find.byType(HomePunchButton), findsNothing);
      await tester.pumpWidget(const SizedBox());

      // Before the first request (a bloc's initial state) the blocks stand
      // still.
      when(() => punch.state).thenReturn(const PunchState());
      await pumpHome(tester, role: AppRole.salesExecutive);
      expect(find.byType(TeamSkeletonPulse), findsNothing);
      expect(find.byType(TeamSkeleton), findsWidgets);
      expect(find.byType(HomePunchButton), findsNothing);
    });

    testWidgets('the faculty buttons stack when they do not fit side by side',
        (tester) async {
      _registerHome(_Reads());
      await pumpHome(tester, role: AppRole.hod, size: const Size(320, 2400));
      final first = tester.getRect(find.text('My batches'));
      final second = tester.getRect(find.text('Student attendance health'));
      expect(second.top, greaterThan(first.bottom));

      await tester.pumpWidget(const SizedBox());
      await pumpHome(tester, role: AppRole.hod, size: const Size(1080, 2400));
      final wideFirst = tester.getRect(find.text('My batches'));
      final wideSecond = tester.getRect(find.text('Student attendance health'));
      expect(wideSecond.center.dy, closeTo(wideFirst.center.dy, 1));
      expect(wideSecond.left, greaterThan(wideFirst.right));
    });

    testWidgets('quick actions: the h3 above the card, counts on the tiles',
        (tester) async {
      final semantics = tester.ensureSemantics();
      _registerHome(_Reads());
      await pumpHome(tester, role: AppRole.ceo, size: const Size(320, 2400));
      expect(find.text('Quick actions'), findsOneWidget);
      // The heading is outside the tiles' card.
      expect(
          find.ancestor(
              of: find.text('Quick actions'), matching: find.byType(TeamCard)),
          findsNothing);
      expect(find.text('My day'), findsOneWidget);
      expect(find.text('Approvals'), findsOneWidget);
      expect(find.text('New phones'), findsOneWidget);
      // The waiting counts sit on the icon boxes; their words are spoken.
      expect(find.text('3'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(
          find.bySemanticsLabel(
              RegExp('Approvals, Pending reviews, 3 pending')),
          findsOneWidget);
      semantics.dispose();
    });
  });

  group('a 320 x 568 phone at text x3 with the keyboard up', () {
    for (final role in [AppRole.hod, AppRole.ceo, AppRole.salesExecutive]) {
      for (final dark in [false, true]) {
        testWidgets(
            '${role.name}, ${dark ? 'dark' : 'light'}: nothing overflows',
            (tester) async {
          _registerHome(_Reads(), punch: _onDuty());
          await pumpHome(tester,
              role: role,
              dark: dark,
              size: const Size(320, 568),
              text: 3,
              keyboard: 300);
          expect(tester.takeException(), isNull);
          // Down to the last card, a frame at a time.
          for (var i = 0; i < 60; i++) {
            // The whole scroll view: at text x3 with the keyboard up the
            // hero fills it until it collapses.
            await tester.drag(
                find.byType(NestedScrollView), const Offset(0, -150),
                warnIfMissed: false);
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
          expect(find.byTooltip('Notifications'), findsOneWidget);
          // And without the keyboard, back to the top.
          tester.view.viewInsets = FakeViewPadding.zero;
          await tester.pumpAndSettle();
          for (var i = 0; i < 60; i++) {
            await tester.drag(
                find.byType(NestedScrollView), const Offset(0, 150),
                warnIfMissed: false);
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
          expect(find.text('TS'), findsOneWidget);
        });
      }
    }
  });
}
