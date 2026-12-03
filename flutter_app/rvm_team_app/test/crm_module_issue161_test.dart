import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:dio/dio.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/auth/team_permissions.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/data/datasources/crm_remote_data_source.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/crm/crm_quiz_screen.dart';
import 'package:rvm_team_app/features/crm/crm_shared.dart';
import 'package:rvm_team_app/features/shell/tab_registry.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/router/module_routes.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

ResponseBody _json(Object body) => ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

class _Host implements HttpClientAdapter {
  _Host(this.answer);

  final FutureOr<ResponseBody> Function(RequestOptions o) answer;
  final List<RequestOptions> seen = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    seen.add(options);
    return answer(options);
  }

  @override
  void close({bool force = false}) {}
}

CrmModule _module(List<String> tabs, {bool enabled = true}) => CrmModule(
      enabled: enabled,
      level: enabled ? 'counsellor' : null,
      winbackVisible: true,
      winbackCanManage: false,
      tabs: tabs,
      defaultTab: tabs.isEmpty ? null : tabs.first,
    );

const _allTabs = [
  'dialer',
  'quiz_me',
  'quiz_results',
  'performance',
  'training',
  'skill_tests',
];

const _caps = EssCapabilities(
  tabs: ['home', 'wall', 'team', 'me'],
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

void main() {
  setUp(() async {
    await getIt.reset();
  });

  tearDown(() async {
    await getIt.reset();
  });

  group('CrmModule parses the SalesModule reply', () {
    test('all fields, with unknown tab names ignored and order kept', () {
      final module = CrmModule.tryParse({
        'crm': {'enabled': true, 'level': 'team_leader'},
        'winback': {'visible': true, 'can_manage': false},
        'tabs': [
          'quiz_me',
          'dashboard',
          'not_a_tab',
          'quiz_results',
          'audit',
          '179',
        ],
        'default_tab': 'dialer',
      });

      expect(module, isNotNull);
      expect(module!.enabled, isTrue);
      expect(module.level, 'team_leader');
      expect(module.winbackVisible, isTrue);
      expect(module.winbackCanManage, isFalse);
      expect(module.tabs, ['quiz_me', 'dashboard', 'quiz_results', 'audit']);
      expect(module.defaultTab, 'dialer');
    });

    test('a closed CRM switch has a null level', () {
      final module = CrmModule.tryParse({
        'crm': {'enabled': false, 'level': null},
        'winback': {'visible': true, 'can_manage': true},
        'tabs': ['winback'],
        'default_tab': 'winback',
      });

      expect(module!.enabled, isFalse);
      expect(module.level, isNull);
      expect(module.tabs, ['winback']);
    });

    test('a body that is not the documented shape is no answer', () {
      expect(CrmModule.tryParse(null), isNull);
      expect(CrmModule.tryParse(const {}), isNull);
      expect(
          CrmModule.tryParse({
            'crm': {'enabled': true, 'level': 'counsellor'},
            'tabs': ['quiz_me'],
            'default_tab': null,
          }),
          isNull,
          reason: 'winback is required');
    });
  });

  group('the data source', () {
    test('asks GET /crm/module and parses the tab list', () async {
      final host = _Host((_) => _json({
            'crm': {'enabled': true, 'level': 'counsellor'},
            'winback': {'visible': true, 'can_manage': false},
            'tabs': ['quiz_me', 'training'],
            'default_tab': 'quiz_me',
          }));
      final dio = Dio(BaseOptions(baseUrl: 'https://scheduler.test/api'))
        ..httpClientAdapter = host;

      final module = await CrmRemoteDataSource(dio).module();

      expect(host.seen, hasLength(1));
      expect(host.seen.single.method, 'GET');
      expect(host.seen.single.path, '/crm/module');
      expect(module.tabs, ['quiz_me', 'training']);
    });

    test('a 404 is the module off', () async {
      final host = _Host((_) => ResponseBody.fromString(
            jsonEncode({'error': 'Not found', 'code': 'NOT_FOUND'}),
            404,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ));
      final dio = Dio(BaseOptions(baseUrl: 'https://scheduler.test/api'))
        ..httpClientAdapter = host;

      await expectLater(
          CrmRemoteDataSource(dio).module(), throwsA(isA<NotFoundFailure>()));
    });
  });

  group('the CRM hub shows only the tabs the server lists', () {
    Future<void> pumpHub(WidgetTester tester, CrmModule module) async {
      await tester.pumpWidget(const SizedBox.shrink());
      getIt.registerSingleton<CrmModuleBloc>(CrmModuleBloc(() async => module));
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: const Scaffold(body: CrmQuizLinks()),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('a counsellor: My quiz and Training, no results or tests',
        (tester) async {
      await pumpHub(tester, _module(['quiz_me', 'training']));

      expect(find.text('My quiz'), findsOneWidget);
      expect(find.text('Training'), findsOneWidget);
      expect(find.text('Quiz results'), findsNothing);
      expect(find.text('Performance'), findsNothing);
      expect(find.text('Skill tests'), findsNothing);
    });

    testWidgets(
        'a Team Lead not named as a viewer sees no results or performance',
        (tester) async {
      await pumpHub(tester, _module(['quiz_me', 'training']));

      expect(find.text('My quiz'), findsOneWidget);
      expect(find.text('Training'), findsOneWidget);
      expect(find.text('Quiz results'), findsNothing);
      expect(find.text('Performance'), findsNothing);
    });

    testWidgets('the named sales lead sees the tab list, in its order',
        (tester) async {
      await pumpHub(tester,
          _module(['quiz_results', 'performance', 'quiz_me', 'training']));

      expect(find.text('Quiz results'), findsOneWidget);
      expect(find.text('Performance'), findsOneWidget);
      expect(find.text('My quiz'), findsOneWidget);
      expect(find.text('Training'), findsOneWidget);
      expect(find.text('Skill tests'), findsNothing);
      final tops = [
        'Quiz results',
        'Performance',
        'My quiz',
        'Training',
      ].map((text) => tester.getTopLeft(find.text(text)).dy).toList();
      expect(tops, [...tops]..sort());
    });

    testWidgets('Skill tests only when the server lists the tab',
        (tester) async {
      await pumpHub(tester, _module(['quiz_me', 'skill_tests']));
      expect(find.text('Skill tests'), findsOneWidget);
    });

    testWidgets('a closed CRM switch removes every entry with no error',
        (tester) async {
      await pumpHub(tester, _module(_allTabs, enabled: false));

      for (final title in [
        'My quiz',
        'Quiz results',
        'Performance',
        'Training',
        'Skill tests',
      ]) {
        expect(find.text(title), findsNothing, reason: title);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('a 404 hides every entry with no error', (tester) async {
      getIt.registerSingleton<CrmModuleBloc>(
          CrmModuleBloc(() async => throw const NotFoundFailure()));
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: CrmQuizLinks()),
      ));
      await tester.pumpAndSettle();

      expect(find.text('My quiz'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no CrmMe.level check can show Quiz results', (tester) async {
      final crm = _MockCrmRepository();
      // A counsellor and a team leader both answer /crm/me; the hub must not
      // read either level to decide.
      when(() => crm.me()).thenAnswer((_) async => const CrmMe(
            userId: 'u',
            name: 'Caller',
            level: 'counsellor',
            capabilities: {},
            allCampaigns: false,
            onBreak: false,
            openCallId: null,
          ));
      getIt.registerSingleton<CrmRepository>(crm);

      await pumpHub(tester, _module(['quiz_me', 'quiz_results']));
      expect(find.text('Quiz results'), findsOneWidget,
          reason: 'the server listed the tab; a counsellor may see it');
      verifyNever(() => crm.me());

      await getIt.reset();
      await pumpHub(tester, _module(['quiz_me']));
      expect(find.text('Quiz results'), findsNothing,
          reason: 'the server did not list the tab');
      verifyNever(() => crm.me());
    });
  });

  group('the CRM tab follows crm.enabled and the server module switch', () {
    Future<CrmModuleBloc> ready(CrmModule module) async {
      final bloc = CrmModuleBloc(() async => module);
      getIt.registerSingleton<CrmModuleBloc>(bloc);
      bloc.add(const CrmModuleLoadRequested());
      await bloc.stream
          .firstWhere((state) => state.status == CrmModuleStatus.ready);
      return bloc;
    }

    Future<CrmModuleBloc> off() async {
      final bloc = CrmModuleBloc(() async => throw const NotFoundFailure());
      getIt.registerSingleton<CrmModuleBloc>(bloc);
      bloc.add(const CrmModuleLoadRequested());
      await bloc.stream
          .firstWhere((state) => state.status == CrmModuleStatus.ready);
      return bloc;
    }

    List<String> tabs(Set<TeamModule> modules) => [
          for (final tab in teamTabsFor(TeamViewer(
            role: AppRole.salesExecutive,
            caps: _caps,
            modules: modules,
          )))
            tab.id,
        ];

    test('an enabled CRM and the server switch show the tab', () async {
      await ready(_module(['quiz_me']));
      expect(tabs(const {TeamModule.crm}), contains('crm'));
    });

    test('crm.enabled false hides the tab even when the switch is open',
        () async {
      await ready(_module(['quiz_me'], enabled: false));
      expect(tabs(const {TeamModule.crm}), isNot(contains('crm')));
    });

    test('a 404 hides the tab even when the switch is open', () async {
      await off();
      expect(tabs(const {TeamModule.crm}), isNot(contains('crm')));
    });

    test('without the server module switch the role alone does not show it',
        () async {
      await ready(_module(['quiz_me']));
      expect(tabs(const {}), isNot(contains('crm')));
    });

    test('a non-CRM role never gets the tab, even with the switch', () async {
      await ready(_module(['quiz_me']));
      final viewer = TeamViewer(
        role: AppRole.faculty,
        caps: _caps,
        modules: const {TeamModule.crm},
      );
      expect(viewer.canUseModule(TeamModule.crm), isFalse);
      expect([for (final tab in teamTabsFor(viewer)) tab.id],
          isNot(contains('crm')));
    });
  });

  test('403 PERFORMANCE_RESTRICTED maps to the exact words', () {
    expect(
        isCrmPerformanceRestricted(
            const ForbiddenFailure('Not for you', 'PERFORMANCE_RESTRICTED')),
        isTrue);
    expect(isCrmPerformanceRestricted(const ForbiddenFailure()), isFalse);
    expect(crmPerformanceRestrictedMessage,
        'Performance is only for the sales lead the CEO has named.');
  });
}
