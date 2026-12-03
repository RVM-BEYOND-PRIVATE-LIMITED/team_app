// Pack 01 team.crm_leads in the app's real fonts: the bucket chips, the dark
// "Start calling · [bucket]" pill and the lead cards must fit the phone at
// 390 px (the kit's phone) and at 320 px, at the normal and at a large text
// size. The old "Find by number" / "Refresh" pair these tests used to measure
// moved to the app bar, so they now measure the pack's own controls.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/features/crm/crm_leads_screen.dart';
import 'package:rvm_team_app/features/crm/crm_shared.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

void main() {
  setUpAll(() => registerFallbackValue(CrmBucket.all));

  setUp(() async {
    await getIt.reset();
    final crm = _MockCrmRepository();
    when(() => crm.myLeads(any())).thenAnswer((_) async => CrmLeadPage(
          leads: [
            CrmLeadSummary.tryParse({
              'id': 1,
              'name': 'Rohit Kumar',
              'phone_masked': '98XXXXXX41',
              'campaign': {'id': 1, 'name': 'Enquiries'},
              'stage': {'id': 3, 'name': 'In progress', 'kind': 'in_progress'},
              'status': 'follow_up',
              'next_followup_at': '2026-11-20T11:30:00',
              'attempts': 3,
              'latest_remark': 'Wants the weekend batch at Faridabad.',
            })!,
          ],
          next: null,
        ));
    getIt.registerSingleton<CrmRepository>(crm);
  });

  tearDown(() => getIt.reset());

  Future<void> pump(WidgetTester tester, double width,
      {double text = 1}) async {
    tester.view.physicalSize = Size(width, 1400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
        MaterialApp(theme: RvmTheme.light(), home: const CrmLeadsScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  for (final width in [390.0, 320.0]) {
    testWidgets('$width px: the pack chips, the dark pill and the cards fit',
        (tester) async {
      await pump(tester, width);
      expect(find.widgetWithText(TeamDarkButton, 'Start calling · All'),
          findsOneWidget);
      expect(find.byType(CrmCallCircleButton), findsOneWidget);
      expect(
          tester.getSize(find.byType(CrmCallCircleButton)), const Size(48, 48));
      expect(find.text('Rohit Kumar'), findsOneWidget);
      // The five real buckets are all on screen, wrapping as needed.
      expect(find.byType(ChoiceChip), findsNWidgets(5));
    });
  }

  for (final (width, text) in [(320.0, 2.0), (390.0, 2.0)]) {
    testWidgets('$width px at text x$text: no overflow', (tester) async {
      await pump(tester, width, text: text);
      for (var i = 0; i < 20; i++) {
        await tester.drag(find.byType(Scrollable).first,
            const Offset(0, -150), warnIfMissed: false);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      expect(find.byType(CrmCallCircleButton), findsOneWidget);
    });
  }
}
