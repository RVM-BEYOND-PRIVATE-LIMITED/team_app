// team_app #156, build plan step 29 (third group): the request limits and the
// HR tools as template passes.
//
// - request_limits: "Monthly caps per employee", two editable limits, two
//   "Switched off" rows, "Refresh";
// - hr_tools: the six desks as chips, the three queues as tabs, two data
//   requests (one open, one done) and the "Refresh" outline.
//
// 320 wide, light and dark. [brackets] stand for data, as in the kit.

import 'package:core_bloc/core_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/hr/bloc/hr_tools_bloc.dart';
import 'package:rvm_team_app/features/hr/hr_tools_screen.dart';
import 'package:rvm_team_app/features/hr/request_limits_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockEss extends Mock implements EssRepository {}

const _caps = EssCapabilities(
  tabs: ['home'],
  sectionTime: true,
  sectionHelpdesk: true,
  sectionDocuments: true,
  sectionProfile: true,
  sectionWork: true,
  hasReports: false,
  directReports: 0,
  approvalsOwnReports: false,
  approvalsAnyRequest: true,
  approvalRequestTypes: ['on_duty'],
  hrScope: ['bank'],
  wallPost: false,
  wallAnnounce: false,
  wallModerate: true,
  pushEnabled: false,
  integrityRequired: false,
);

const _employee = EmployeeCard(
    id: 'e1', fullName: '[Employee name]', employeeCode: 'RVM-0217');

const _limits = [
  RequestLimit(type: 'fix_a_day', limitCount: 3, updatedByName: '[HR name]'),
  RequestLimit(type: 'on_duty', limitCount: 2),
  RequestLimit(type: 'excuse_late', limitCount: 0),
  RequestLimit(type: 'short_leave', limitMinutes: 0),
];

const _requests = [
  EssDataRequest(
    id: 'r1',
    kind: 'correct',
    details: '[What the person asked to change.]',
    status: 'open',
    employee: _employee,
  ),
  EssDataRequest(
    id: 'r2',
    kind: 'delete',
    details: '[What the person asked to remove.]',
    status: 'done',
    employee: _employee,
  ),
];

void main() {
  setUp(() {
    final repo = _MockEss();
    when(() => repo.capabilities()).thenAnswer((_) async => _caps);
    when(() => repo.requestLimits()).thenAnswer((_) async => _limits);
    when(() => repo.hrDataRequests())
        .thenAnswer((_) async => (requests: _requests, truncated: false));
    getIt.registerSingleton<EssRepository>(repo);
    getIt.registerFactory<HrToolsBloc>(() => HrToolsBloc(repo));
    getIt.registerFactory<CapabilitiesBloc>(
        () => LoadBloc<EssCapabilities>(() => repo.capabilities()));
  });
  tearDown(() => getIt.reset());

  for (final dark in [false, true]) {
    testWidgets('request_limits ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'request_limits',
          size: const Size(320, 640),
          screen: const RequestLimitsScreen(),
          dark: dark);
    });

    testWidgets('hr_tools ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'hr_tools',
          size: const Size(320, 700),
          screen: const HrToolsScreen(),
          dark: dark);
    });
  }
}
