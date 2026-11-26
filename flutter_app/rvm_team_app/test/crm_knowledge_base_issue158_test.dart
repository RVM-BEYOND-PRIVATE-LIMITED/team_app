import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:core_ui/core_ui.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/data/datasources/crm_remote_data_source.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/features/crm/crm_knowledge_base_screen.dart';
import 'package:rvm_team_app/features/crm/crm_knowledge_html.dart';
import 'package:rvm_team_app/features/crm/crm_quiz_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/secure_scope.dart';

import 'support/source_scan.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

const _etag = 'W/"kb-mfn3k2o0-4be1f0c2a9d37e15"';

Map<String, dynamic> _kbJson({bool configured = true}) => {
      'configured': configured,
      'doc_name': configured ? 'Sales training' : null,
      'html': configured
          ? '<h1 id="h.abc1">A. RVM</h1>'
              '<p><strong><u>Fees</u></strong> are fixed.</p>'
              '<p>Look <em>here</em> and <b>there</b>.</p>'
              '<ul><li>One</li><li>Two</li></ul>'
              '<table><tr><th>Course</th><th>Months</th></tr>'
              '<tr><td>AutoCAD</td><td>3</td></tr></table>'
              '<h2 id="kb-1-autocad">1. AutoCAD</h2>'
          : null,
      'sections': configured
          ? [
              {
                'id': 'h.abc1',
                'title': 'A. RVM',
                'level': 1,
                'code': 'A',
                'parent': null,
                'hash': '5e1c0a9b7d3f',
              },
              {
                'id': 'kb-1-autocad',
                'title': '1. AutoCAD',
                'level': 2,
                'code': 'A1',
                'parent': 'A',
                'hash': 'a7f3e9c2d5b1',
              },
            ]
          : [],
      'doc_modified_at': configured ? '2026-12-01T09:00:00.000Z' : null,
      'fetched_at': configured ? '2026-12-01T09:02:00.000Z' : null,
      'source': configured ? 'live' : null,
    };

CrmKnowledgeBase _kb({
  bool configured = true,
  String source = 'live',
  DateTime? fetchedAt,
}) =>
    CrmKnowledgeBase.tryParse({
      ..._kbJson(configured: configured),
      'source': configured ? source : null,
      'fetched_at': configured
          ? (fetchedAt ?? DateTime(2026, 12, 1, 9, 2)).toIso8601String()
          : null,
    })!;

ResponseBody _json(Object body,
        {int status = 200, Map<String, List<String>>? headers}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...?headers,
      },
    );

ResponseBody _empty(int status, {Map<String, List<String>>? headers}) =>
    ResponseBody.fromString('', status, headers: headers);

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

Dio _dio(HttpClientAdapter host) =>
    Dio(BaseOptions(baseUrl: 'https://scheduler.test/api'))
      ..httpClientAdapter = host;

CrmModule _module(String level, {bool enabled = true}) => CrmModule(
      enabled: enabled,
      level: enabled ? level : null,
      winbackVisible: true,
      winbackCanManage: false,
      tabs: const ['quiz_me'],
      defaultTab: 'quiz_me',
    );

/// Every TextSpan under [span], so a nested mark can be read.
Iterable<TextSpan> _textSpans(InlineSpan span) sync* {
  if (span is! TextSpan) return;
  yield span;
  for (final child in span.children ?? const <InlineSpan>[]) {
    yield* _textSpans(child);
  }
}

void main() {
  setUpAll(() {
    registerFallbackValue(
        const CrmKnowledgeBaseResult(CrmKnowledgeBaseOutcome.notFound));
  });

  group('the Knowledge Base model', () {
    test('parses the 200 shape, with the section fields and the copy', () {
      final kb = CrmKnowledgeBase.tryParse(_kbJson());

      expect(kb, isNotNull);
      expect(kb!.configured, isTrue);
      expect(kb.docName, 'Sales training');
      expect(kb.html, contains('<strong><u>Fees</u></strong>'));
      expect(kb.sections, hasLength(2));
      expect(kb.sections.last.id, 'kb-1-autocad');
      expect(kb.sections.last.level, 2);
      expect(kb.sections.last.code, 'A1');
      expect(kb.sections.last.parent, 'A');
      expect(kb.sections.last.hash, 'a7f3e9c2d5b1');
      expect(kb.source, 'live');
      expect(kb.isSavedCopy, isFalse);
      expect(kb.fetchedAt, isNotNull);
    });

    test('configured: false is a real answer with no Doc content', () {
      final kb = CrmKnowledgeBase.tryParse(_kbJson(configured: false));

      expect(kb!.configured, isFalse);
      expect(kb.html, isNull);
      expect(kb.sections, isEmpty);
      expect(kb.source, isNull);
    });

    test('a body that is not the documented shape is no answer', () {
      expect(CrmKnowledgeBase.tryParse(null), isNull);
      expect(CrmKnowledgeBase.tryParse(const {}), isNull);
      expect(
          CrmKnowledgeBase.tryParse({
            'configured': true,
            'sections': const [],
            'source': 'live',
          }),
          isNotNull,
          reason: 'the optional fields may be null');
      expect(
          CrmKnowledgeBase.tryParse({
            'configured': true,
            'sections': const [],
            'source': 'elsewhere',
          }),
          isNull,
          reason: 'source is live, last_good or null');
    });
  });

  group('the data source', () {
    test('asks with opened=1 and reads the copy and its weak ETag', () async {
      final host = _Host((_) => _json(_kbJson(), headers: {
            'etag': [_etag],
          }));
      final result =
          await CrmRemoteDataSource(_dio(host)).knowledgeBase(opened: true);

      expect(host.seen.single.method, 'GET');
      expect(host.seen.single.path, '/crm/knowledge-base');
      expect(host.seen.single.queryParameters['opened'], '1');
      expect(host.seen.single.headers['If-None-Match'], isNull);
      expect(result.outcome, CrmKnowledgeBaseOutcome.ok);
      expect(result.etag, _etag);
      expect(result.data!.sections.first.code, 'A');
    });

    test('a refresh sends If-None-Match and a 304 keeps the copy', () async {
      final host = _Host((_) => _empty(304, headers: {
            'etag': [_etag],
          }));
      final result =
          await CrmRemoteDataSource(_dio(host)).knowledgeBase(etag: _etag);

      expect(host.seen.single.queryParameters.containsKey('opened'), isFalse);
      expect(host.seen.single.headers['If-None-Match'], _etag);
      expect(result.outcome, CrmKnowledgeBaseOutcome.notModified);
      expect(result.data, isNull,
          reason: 'the held copy is kept, not replaced');
      expect(result.etag, _etag);
    });

    test('a 404 is the switch off, not an error', () async {
      final host = _Host((_) => _json(
            {'error': 'Not found', 'code': 'NOT_FOUND'},
            status: 404,
          ));
      final result = await CrmRemoteDataSource(_dio(host)).knowledgeBase();

      expect(result.outcome, CrmKnowledgeBaseOutcome.notFound);
      expect(result.data, isNull);
    });

    test('a 409 is the quiz lock', () async {
      final host = _Host((_) => _json({
            'error': 'Answer the quiz question first.',
            'code': 'QUIZ_IN_PROGRESS',
          }, status: 409));
      final result = await CrmRemoteDataSource(_dio(host)).knowledgeBase();

      expect(result.outcome, CrmKnowledgeBaseOutcome.quizInProgress);
    });

    test('a 503 is the Knowledge Base unreadable', () async {
      final host = _Host((_) => _json({
            'error': 'The Knowledge Base cannot be read right now.',
            'code': 'KB_UNAVAILABLE',
          }, status: 503));
      final result = await CrmRemoteDataSource(_dio(host)).knowledgeBase();

      expect(result.outcome, CrmKnowledgeBaseOutcome.unavailable);
    });
  });

  group('the HTML view', () {
    Future<void> pumpHtml(WidgetTester tester, String html,
        {Size size = const Size(390, 900)}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: Scaffold(
          body: ListView(children: [CrmKnowledgeHtmlView(html: html)]),
        ),
      ));
      await tester.pump();
    }

    testWidgets('an underlined run is still underlined', (tester) async {
      await pumpHtml(tester, '<p><strong><u>Fees</u></strong> are fixed.</p>');

      final rich = tester.widget<RichText>(find.descendant(
          of: find.text('Fees are fixed.'), matching: find.byType(RichText)));
      final fees = _textSpans(rich.text).firstWhere((s) => s.text == 'Fees');
      expect(fees.style?.fontWeight, FontWeight.w700);
      expect(fees.style?.decoration, TextDecoration.underline);
    });

    testWidgets('a table scrolls sideways at 320 dp', (tester) async {
      await pumpHtml(
        tester,
        '<table><tr><th>Course</th><th>Months</th><th>Fees</th></tr>'
        '<tr><td>AutoCAD Professional long course name</td><td>3</td>'
        '<td>Fixed</td></tr></table>',
        size: const Size(320, 600),
      );

      expect(
          find.byWidgetPredicate((w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the panel', () {
    setUp(() async {
      await getIt.reset();
    });

    tearDown(() async {
      await getIt.reset();
    });

    Future<void> pumpPanel(WidgetTester tester, _MockCrmRepository crm) async {
      getIt.registerSingleton<CrmRepository>(crm);
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: const CrmKnowledgeBaseScreen(),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('is inside SecureScope on its router route', (tester) async {
      final routes = await appRoutes(tester);
      final route = routes.singleWhere((r) => r.path == '/crm/knowledge-base');

      expect(route.screen, isA<SecureScope>());
    });

    testWidgets('fetches once with opened=1, and a refresh keeps a 304 copy',
        (tester) async {
      final crm = _MockCrmRepository();
      var calls = 0;
      when(() => crm.knowledgeBase(
            opened: any(named: 'opened'),
            etag: any(named: 'etag'),
          )).thenAnswer((invocation) async {
        calls++;
        final opened = invocation.namedArguments[#opened] as bool;
        final etag = invocation.namedArguments[#etag] as String?;
        if (calls == 1) {
          expect(opened, isTrue);
          expect(etag, isNull);
          return CrmKnowledgeBaseResult(
            CrmKnowledgeBaseOutcome.ok,
            data: _kb(),
            etag: _etag,
          );
        }
        expect(opened, isFalse);
        expect(etag, _etag);
        return const CrmKnowledgeBaseResult(CrmKnowledgeBaseOutcome.notModified,
            etag: _etag);
      });
      await pumpPanel(tester, crm);

      expect(find.text('Fees are fixed.'), findsOneWidget);
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(find.text('Fees are fixed.'), findsOneWidget,
          reason: 'the 304 keeps the copy already held');
    });

    testWidgets('configured:false shows "Not set up yet." with no Doc body',
        (tester) async {
      final crm = _MockCrmRepository();
      when(() => crm.knowledgeBase(
            opened: any(named: 'opened'),
            etag: any(named: 'etag'),
          )).thenAnswer((_) async => CrmKnowledgeBaseResult(
            CrmKnowledgeBaseOutcome.ok,
            data: _kb(configured: false),
          ));
      await pumpPanel(tester, crm);

      expect(find.text('Not set up yet.'), findsOneWidget);
      expect(find.text('Fees are fixed.'), findsNothing);
    });

    testWidgets('a 409 asks for the quiz and offers the quiz', (tester) async {
      final crm = _MockCrmRepository();
      when(() => crm.knowledgeBase(
                opened: any(named: 'opened'),
                etag: any(named: 'etag'),
              ))
          .thenAnswer((_) async => const CrmKnowledgeBaseResult(
              CrmKnowledgeBaseOutcome.quizInProgress));
      await pumpPanel(tester, crm);

      expect(find.text('Answer the quiz question first.'), findsOneWidget);
      expect(
          find.widgetWithText(FilledButton, 'Open the quiz'), findsOneWidget);
    });

    testWidgets('a 503 keeps the last in-memory copy and offers Retry',
        (tester) async {
      final crm = _MockCrmRepository();
      var calls = 0;
      when(() => crm.knowledgeBase(
            opened: any(named: 'opened'),
            etag: any(named: 'etag'),
          )).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          return CrmKnowledgeBaseResult(
            CrmKnowledgeBaseOutcome.ok,
            data: _kb(),
            etag: _etag,
          );
        }
        return const CrmKnowledgeBaseResult(
            CrmKnowledgeBaseOutcome.unavailable);
      });
      await pumpPanel(tester, crm);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.text('The Knowledge Base cannot be read right now.'),
          findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
      expect(find.text('Fees are fixed.'), findsOneWidget,
          reason: 'the last copy stays in memory');
    });

    testWidgets('a saved copy is marked with its fetched time', (tester) async {
      final crm = _MockCrmRepository();
      when(() => crm.knowledgeBase(
            opened: any(named: 'opened'),
            etag: any(named: 'etag'),
          )).thenAnswer((_) async => CrmKnowledgeBaseResult(
            CrmKnowledgeBaseOutcome.ok,
            data: _kb(
                source: 'last_good', fetchedAt: DateTime(2026, 12, 1, 9, 2)),
            etag: _etag,
          ));
      await pumpPanel(tester, crm);

      expect(find.textContaining('Saved copy'), findsOneWidget);
      expect(find.textContaining('1 Dec 2026'), findsOneWidget);
    });

    testWidgets('a 404 holds no error body', (tester) async {
      final crm = _MockCrmRepository();
      when(() => crm.knowledgeBase(
                opened: any(named: 'opened'),
                etag: any(named: 'etag'),
              ))
          .thenAnswer((_) async =>
              const CrmKnowledgeBaseResult(CrmKnowledgeBaseOutcome.notFound));
      await pumpPanel(tester, crm);

      expect(find.byType(AppError), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('the hub entry', () {
    Future<void> pumpHub(
        WidgetTester tester, String level, CrmKnowledgeBaseResult answer,
        {Future<CrmKnowledgeBaseResult> Function()? onCall}) async {
      final crm = _MockCrmRepository();
      when(() => crm.knowledgeBase(
            opened: any(named: 'opened'),
            etag: any(named: 'etag'),
          )).thenAnswer((_) async => onCall != null ? await onCall() : answer);
      getIt.registerSingleton<CrmRepository>(crm);
      getIt.registerSingleton<CrmModuleBloc>(
          CrmModuleBloc(() async => _module(level)));
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: const Scaffold(body: CrmQuizLinks()),
      ));
      await tester.pumpAndSettle();
    }

    setUp(() async {
      await getIt.reset();
    });

    tearDown(() async {
      await getIt.reset();
    });

    testWidgets('a 404 hides it with no error', (tester) async {
      await pumpHub(tester, 'counsellor',
          const CrmKnowledgeBaseResult(CrmKnowledgeBaseOutcome.notFound));

      expect(find.text('Knowledge Base'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shown for every CRM level while the switch is open',
        (tester) async {
      for (final level in [
        'counsellor',
        'team_leader',
        'sales_manager',
        'sales_hod',
        'admin',
      ]) {
        await getIt.reset();
        await pumpHub(
          tester,
          level,
          CrmKnowledgeBaseResult(
            CrmKnowledgeBaseOutcome.ok,
            data: _kb(),
            etag: _etag,
          ),
        );
        expect(find.text('Knowledge Base'), findsOneWidget, reason: level);
      }
    });
  });
}
