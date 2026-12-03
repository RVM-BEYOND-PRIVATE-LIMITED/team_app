import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_performance_models.dart';
import 'package:rvm_team_app/features/crm/crm_skill_test_screens.dart';
import 'package:rvm_team_app/injection.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

/// Invented question, topic and caller; no real training material.
CrmSkillTestDetail _detail() => CrmSkillTestDetail(
      id: 9,
      name: 'Caller A',
      status: 'open',
      mode: 'oral',
      items: const [
        CrmEvalItem(
          qNo: 1,
          level: 2,
          topic: 'Topic one',
          question: 'Invented question one',
          expected: 'Invented answer one',
        ),
        CrmEvalItem(
          qNo: 2,
          level: 1,
          topic: 'Topic two',
          question: 'Invented question two',
        ),
      ],
    );

void main() {
  late _MockCrmRepository repository;

  setUp(() async {
    await getIt.reset();
    repository = _MockCrmRepository();
    when(() => repository.skillTest(9, opened: any(named: 'opened')))
        .thenAnswer((_) async => _detail());
    when(() => repository.skillTestFinish(9,
            remark: any(named: 'remark'),
            idempotencyKey: any(named: 'idempotencyKey')))
        .thenAnswer((_) async {});
    getIt.registerSingleton<CrmRepository>(repository);
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('the marking screen never draws a percentage', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.light(),
      home: const CrmSkillTestMarkScreen(id: 9),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Invented question one'), findsOneWidget);
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '');
    expect(texts.where((text) => text.contains('%')), isEmpty);
  });

  testWidgets('the finish screen keeps no percentage either', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.light(),
      home: const CrmSkillTestMarkScreen(id: 9),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Finish').first);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Private remark'), 'Invented remark');
    await tester.tap(find.text('Finish').last);
    await tester.pumpAndSettle();

    expect(find.text('Saved. The sales lead sees the result.'), findsOneWidget);
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '');
    expect(texts.where((text) => text.contains('%')), isEmpty);
  });
}
