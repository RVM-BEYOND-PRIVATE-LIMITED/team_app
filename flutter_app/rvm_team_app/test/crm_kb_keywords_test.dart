import 'dart:convert';
import 'dart:typed_data';

import 'package:core_ui/core_ui.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/datasources/crm_remote_data_source.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/features/crm/crm_kb_keywords.dart';
import 'package:rvm_team_app/features/crm/crm_knowledge_base_screen.dart';
import 'package:rvm_team_app/features/crm/crm_knowledge_html.dart';
import 'package:rvm_team_app/injection.dart';

// The Knowledge Base keyword buttons (KP, 4 Dec 2026), the web's list
// (Scheduler_frontend client/lib/crm/kbKeywords.ts) in the Team app: a tap
// marks every place the course is in the training Doc, with next and
// previous, and the team's taps put the most used first (contract 0.56.0).

class _MockCrmRepository extends Mock implements CrmRepository {}

/// A host that answers every request with [status] and [body], and keeps
/// what it was asked.
class _Host implements HttpClientAdapter {
  _Host(this.status, [this.body]);

  final int status;
  final Object? body;
  final List<RequestOptions> seen = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    seen.add(options);
    final body = this.body;
    return body == null
        ? ResponseBody.fromString('', status)
        : ResponseBody.fromString(jsonEncode(body), status, headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          });
  }

  @override
  void close({bool force = false}) {}
}

CrmRemoteDataSource _remote(_Host host) => CrmRemoteDataSource(
    Dio(BaseOptions(baseUrl: 'https://scheduler.test/api'))
      ..httpClientAdapter = host);

CrmKbKeyword _kw(String key) => crmKbKeywords.singleWhere((k) => k.key == key);

/// The words a keyword marks in a text.
List<String> _marked(String key, String text) => [
      for (final r in crmKbKeywordRanges(_kw(key), text))
        text.substring(r.start, r.end),
    ];

bool _mentions(String key, String text) =>
    crmKbKeywordRanges(_kw(key), text).isNotEmpty;

/// Every TextSpan under [span].
Iterable<TextSpan> _textSpans(InlineSpan span) sync* {
  if (span is! TextSpan) return;
  yield span;
  for (final child in span.children ?? const <InlineSpan>[]) {
    yield* _textSpans(child);
  }
}

/// The marked runs on screen, in reading order.
List<TextSpan> _marks(WidgetTester tester) => [
      for (final rich in tester.widgetList<RichText>(find.byType(RichText)))
        ..._textSpans(rich.text)
            .where((s) => s.style?.backgroundColor != null && s.text != null),
    ];

const _html = '<h1 id="h.a">A. Courses</h1>'
    '<p>UG NX is advanced. Siemens NX too.</p>'
    '<ul><li>NX CAD</li><li>CNC turning</li></ul>'
    '<p>Revit MEP for services.</p>';

CrmKnowledgeBase _kb() => CrmKnowledgeBase.tryParse({
      'configured': true,
      'doc_name': 'Sales training',
      'html': _html,
      'sections': [
        {
          'id': 'h.a',
          'title': 'A. Courses',
          'level': 1,
          'code': 'A',
          'parent': null,
          'hash': '5e1c0a9b7d3f',
        },
      ],
      'doc_modified_at': '2026-12-04T09:00:00.000Z',
      'fetched_at': '2026-12-04T09:02:00.000Z',
      'source': 'live',
    })!;

void main() {
  group("KP's keywords", () {
    test('13 Mechanical and 13 Civil & Interior, keyed as on the web', () {
      expect(
        crmKbKeywords
            .where((k) => k.group == CrmKbKeywordGroup.mechanical)
            .map((k) => k.label),
        [
          'AutoCAD',
          'SolidWorks',
          'UG NX',
          'Creo',
          'CATIA',
          'Delcam / PowerMill',
          'Mastercam',
          'CNC',
          'VMC',
          'Advance mold',
          'Sheet metal + Die',
          'Sliding head',
          'ArtCAM',
        ],
      );
      // A tap is counted under its key on the web and in the app alike:
      // never change one, or its count starts again.
      expect(crmKbKeywords.map((k) => k.key), [
        'autocad',
        'solidworks',
        'ug-nx',
        'creo',
        'catia',
        'delcam',
        'mastercam',
        'cnc',
        'vmc',
        'mold',
        'sheet-metal-die',
        'sliding-head',
        'artcam',
        'autocad-2d',
        'revit-architecture',
        'revit-structure',
        'revit-mep',
        'staad-pro',
        'lumion',
        'sketchup',
        '3ds-max',
        'v-ray',
        'filmora',
        'canva',
        'photoshop',
        'enscape',
      ]);
      expect(
          crmKbKeywords
              .where((k) => k.group == CrmKbKeywordGroup.civil)
              .length,
          13);
      expect(CrmKbKeywordGroup.civil.label, 'Civil & Interior');
    });
  });

  group('what a keyword marks (the words the Doc uses)', () {
    test("UG NX is the Doc's 'UG NX' and 'Siemens NX', never 'anxiety'", () {
      expect(_marked('ug-nx', '4. UG NX Headline: SolidWorks se zyada'),
          ['UG NX']);
      expect(_mentions('ug-nx', 'Siemens NX'), isTrue);
      expect(_mentions('ug-nx', 'VMC NX CAM 4 AXIS'), isTrue);
      expect(_mentions('ug-nx', 'anxiety, next batch, phoenix'), isFalse);
    });

    test('short words match whole words; a term with * takes longer words',
        () {
      expect(_marked('cnc', 'CNC turning, CNC-router, CNCs'), ['CNC', 'CNC']);
      expect(
          _marked('sheet-metal-die',
              'Sheet Metal Tool & Die Design; die-mould; diesel; studied'),
          ['Sheet Metal', 'Tool & Die', 'die']);
      expect(_marked('mold', 'Plastic Mold Design, molding, die-mould, Moulds'),
          ['Mold', 'molding', 'mould', 'Moulds']);
      expect(_mentions('canva', 'a canvas print'), isFalse);
      expect(_mentions('canva', 'Canva'), isTrue);
    });

    test('the sliding head course is the Esprit one; ArtCAM, the router', () {
      expect(_marked('sliding-head', 'CNC Sliding Head (ESPRIT)'),
          ['Sliding Head', 'ESPRIT']);
      expect(_marked('artcam', 'ArtCAM + CNC Router'), ['ArtCAM', 'CNC Router']);
      expect(_marked('creo', 'Pro/E or Creo'), ['Pro/E', 'Creo']);
      expect(_marked('staad-pro', 'STAAD.Pro and Staad Pro'),
          ['STAAD.Pro', 'Staad Pro']);
    });

    test('Civil & Interior: the course names as admissions have them', () {
      expect(_mentions('autocad-2d', 'AutoCAD Civil'), isTrue);
      expect(_mentions('autocad-2d', 'AutoCAD Mechanical'), isFalse);
      expect(_mentions('lumion', 'Lumion Walkthru'), isTrue);
      expect(_marked('v-ray', 'V-Ray aur Lumion; Sketchup with vray'),
          ['V-Ray', 'vray']);
      expect(_mentions('enscape', 'EndScape'), isTrue);
      expect(_mentions('revit-mep', 'Revit Structure'), isFalse);
    });
  });

  group('the most used first', () {
    test("the team's taps order each group; equal counts keep KP's order", () {
      expect(
          crmKbKeywordsByUse(CrmKbKeywordGroup.mechanical, null)
              .take(3)
              .map((k) => k.key),
          ['autocad', 'solidworks', 'ug-nx']);
      expect(
          crmKbKeywordsByUse(CrmKbKeywordGroup.mechanical,
                  {'cnc': 9, 'vmc': 9, 'catia': 30, 'revit-mep': 99})
              .take(4)
              .map((k) => k.key),
          ['catia', 'cnc', 'vmc', 'autocad']);
      final civil =
          crmKbKeywordsByUse(CrmKbKeywordGroup.civil, {'revit-mep': 5});
      expect(civil.first.key, 'revit-mep');
      expect(civil, hasLength(13));
    });

    test('the group shown first is the one the team taps more', () {
      expect(crmKbFirstGroup(null), CrmKbKeywordGroup.mechanical);
      expect(crmKbFirstGroup({'cnc': 5, 'canva': 3, 'photoshop': 4}),
          CrmKbKeywordGroup.civil);
      expect(crmKbFirstGroup({'cnc': 5}), CrmKbKeywordGroup.mechanical);
    });
  });

  group('the counts (contract 0.56.0)', () {
    test('reads the 30-day counts, leaving out what is not a count', () async {
      final host = _Host(200, {
        'days': 30,
        'since': '2026-11-04T10:00:00.000Z',
        'uses': {'cnc': 4, 'ug-nx': 9.0, 'canva': 'many', 'vmc': null},
      });
      final uses = await _remote(host).kbKeywordUses();

      expect(host.seen.single.method, 'GET');
      expect(host.seen.single.path, '/crm/knowledge-base/keywords');
      expect(uses, {'cnc': 4, 'ug-nx': 9});
    });

    test('a count the server could not read is no counts', () async {
      final uses = await _remote(_Host(200, {
        'days': 30,
        'since': null,
        'uses': <String, int>{},
      })).kbKeywordUses();

      expect(uses, isEmpty);
    });

    test('a tap is recorded under its key', () async {
      final host = _Host(204);
      await _remote(host).kbKeywordUsed('sheet-metal-die');

      expect(host.seen.single.method, 'POST');
      expect(host.seen.single.path,
          '/crm/knowledge-base/keywords/sheet-metal-die/used');
    });
  });

  group('the Doc with a keyword', () {
    Future<void> pumpHtml(
      WidgetTester tester,
      String html, {
      CrmKbKeyword? keyword,
      int current = 0,
      ValueChanged<int>? onMatches,
      Map<String, GlobalKey> sectionKeys = const {},
      Size size = const Size(390, 900),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: Scaffold(
          body: ListView(children: [
            CrmKnowledgeHtmlView(
              html: html,
              keyword: keyword,
              current: current,
              onMatches: onMatches,
              sectionKeys: sectionKeys,
            ),
          ]),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('marks every place, the current one stronger, and counts them',
        (tester) async {
      final told = <int>[];
      await pumpHtml(tester, _html,
          keyword: _kw('ug-nx'), current: 1, onMatches: told.add);

      final marks = _marks(tester);
      expect(marks.map((s) => s.text), ['UG NX', 'Siemens NX', 'NX']);
      expect(marks[0].style!.backgroundColor, marks[2].style!.backgroundColor);
      expect(marks[1].style!.backgroundColor,
          isNot(marks[0].style!.backgroundColor));
      expect(told, [3]);
      expect(find.text('UG NX is advanced. Siemens NX too.'), findsOneWidget,
          reason: 'the marks keep the words as they are');
    });

    testWidgets('no keyword, no marks; a course the Doc lacks counts 0',
        (tester) async {
      await pumpHtml(tester, _html);
      expect(_marks(tester), isEmpty);

      final told = <int>[];
      await pumpHtml(tester, _html,
          keyword: _kw('photoshop'), onMatches: told.add);
      expect(_marks(tester), isEmpty);
      expect(told, [0]);
    });

    testWidgets('scrolls to the current place', (tester) async {
      final html = StringBuffer();
      for (var i = 0; i < 80; i++) {
        html.write('<p>Filler line $i.</p>');
      }
      html.write('<p>CNC turning at the end.</p>');
      await pumpHtml(tester, html.toString(), size: const Size(390, 600));
      expect(tester.getRect(find.text('CNC turning at the end.')).top,
          greaterThan(600));

      await pumpHtml(tester, html.toString(),
          keyword: _kw('cnc'), size: const Size(390, 600));
      final top = tester.getRect(find.text('CNC turning at the end.')).top;
      expect(top, inInclusiveRange(0, 600));
    });

    testWidgets('the section keys reach the headings, so a jump finds them',
        (tester) async {
      final key = GlobalKey();
      await pumpHtml(tester, _html, sectionKeys: {'h.a': key});

      expect(key.currentContext, isNotNull);
    });
  });

  group('the screen', () {
    setUp(() async {
      await getIt.reset();
      resetCrmKbKeywordSession();
    });

    tearDown(() async {
      await getIt.reset();
    });

    _MockCrmRepository repo({
      Future<Map<String, int>> Function()? uses,
      Future<void> Function()? used,
    }) {
      final crm = _MockCrmRepository();
      when(() => crm.knowledgeBase(
            opened: any(named: 'opened'),
            etag: any(named: 'etag'),
          )).thenAnswer((_) async => CrmKnowledgeBaseResult(
            CrmKnowledgeBaseOutcome.ok,
            data: _kb(),
          ));
      when(() => crm.kbKeywordUses())
          .thenAnswer((_) => uses != null ? uses() : Future.value({}));
      when(() => crm.kbKeywordUsed(any()))
          .thenAnswer((_) => used != null ? used() : Future.value());
      return crm;
    }

    Future<void> pumpScreen(WidgetTester tester, _MockCrmRepository crm,
        {Size size = const Size(390, 900)}) async {
      getIt.registerSingleton<CrmRepository>(crm);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: const CrmKnowledgeBaseScreen(),
      ));
      await tester.pumpAndSettle();
    }

    String chipLabel(ChoiceChip chip) => (chip.label as Text).data!;

    List<String> chips(WidgetTester tester) => [
          for (final chip
              in tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)))
            chipLabel(chip),
        ];

    testWidgets(
        'the most used first; a tap marks the places, steps round them and '
        'is recorded; a second tap clears', (tester) async {
      final crm = repo(uses: () async => {'ug-nx': 9, 'cnc': 4});
      await pumpScreen(tester, crm);

      expect(chips(tester).take(3), ['UG NX', 'CNC', 'AutoCAD']);
      expect(find.byTooltip('Next match'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'UG NX'));
      await tester.pumpAndSettle();

      expect(find.text('UG NX: 1 of 3'), findsOneWidget);
      expect(_marks(tester).map((s) => s.text), ['UG NX', 'Siemens NX', 'NX']);
      verify(() => crm.kbKeywordUsed('ug-nx')).called(1);

      await tester.tap(find.byTooltip('Next match'));
      await tester.pumpAndSettle();
      expect(find.text('UG NX: 2 of 3'), findsOneWidget);

      await tester.tap(find.byTooltip('Previous match'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Previous match'));
      await tester.pumpAndSettle();
      expect(find.text('UG NX: 3 of 3'), findsOneWidget,
          reason: 'before the first is the last');

      expect(chips(tester).take(3), ['UG NX', 'CNC', 'AutoCAD'],
          reason: 'the buttons stay put while they are used');

      await tester.tap(find.widgetWithText(ChoiceChip, 'UG NX'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Next match'), findsNothing);
      expect(_marks(tester), isEmpty);
      verifyNever(() => crm.kbKeywordUsed('cnc'));
    });

    testWidgets(
        'Civil & Interior first when the team taps it more; a course the '
        'Doc lacks says so', (tester) async {
      final crm = repo(uses: () async => {'canva': 3, 'cnc': 1});
      await pumpScreen(tester, crm);

      expect(chips(tester).first, 'Canva');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Canva'));
      await tester.pumpAndSettle();

      expect(find.text('Canva: not in the training yet'), findsOneWidget);
      final next = tester.widget<IconButton>(find.ancestor(
          of: find.byIcon(Icons.keyboard_arrow_down_rounded),
          matching: find.byType(IconButton)));
      expect(next.onPressed, isNull);

      await tester.tap(find.text('Mechanical'));
      await tester.pumpAndSettle();
      expect(chips(tester).first, 'CNC');
      expect(find.text('Canva: not in the training yet'), findsOneWidget,
          reason: 'the pick stays while the other group is shown');

      await tester.tap(find.byTooltip('Clear keyword'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Clear keyword'), findsNothing);
    });

    testWidgets(
        "with no counts and a lost tap, KP's order and the marks still work",
        (tester) async {
      final crm = repo(
        uses: () async => throw Exception('offline'),
        used: () async => throw Exception('offline'),
      );
      await pumpScreen(tester, crm);

      expect(chips(tester).take(3), ['AutoCAD', 'SolidWorks', 'UG NX']);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'UG NX'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'UG NX'));
      await tester.pumpAndSettle();

      expect(find.text('UG NX: 1 of 3'), findsOneWidget);
      expect(_marks(tester).map((s) => s.text), ['UG NX', 'Siemens NX', 'NX']);

      await tester.tap(find.text('Civil & Interior'));
      await tester.pumpAndSettle();
      expect(chips(tester).first, 'AutoCAD 2D & Isometric');
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a wide screen the buttons sit over the page',
        (tester) async {
      final crm = repo();
      await pumpScreen(tester, crm, size: const Size(1200, 900));

      expect(find.text('Mechanical'), findsOneWidget);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'CNC'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'CNC'));
      await tester.pumpAndSettle();
      expect(find.text('CNC: 1 of 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
