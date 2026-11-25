// team_app #156 review of plan step 18: My Leads' "Find by number" and
// "Refresh" (kit team.crm_leads C01, C02) in the app's real fonts. The kit
// pairs them in a `.hstack`, whose buttons have 8 px sides instead of 20
// (`.hstack>.btn{flex:1 1 0;min-width:0;padding:0 var(--space-2)}`), and
// draws them side by side on its 390 px phone (preview-phone.png). Where a
// label would not fit its half on one line (a 320 px phone, large text)
// they stack, each a full-width pill with the standard 20 px sides.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/features/crm/crm_leads_screen.dart';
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
              'next_followup_at': null,
              'attempts': 1,
            })!,
          ],
          next: null,
        ));
    getIt.registerSingleton<CrmRepository>(crm);
  });

  tearDown(() => getIt.reset());

  const labels = ['Find by number', 'Refresh'];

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

  /// The lines [label] is drawn on.
  int lines(WidgetTester tester, String label) => tester
      .renderObject<RenderParagraph>(find.descendant(
          of: find.text(label), matching: find.byType(RichText)))
      .getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: label.length))
      .map((box) => box.top.round())
      .toSet()
      .length;

  /// The left and right padding of [label]'s pill.
  EdgeInsets sides(WidgetTester tester, String label) => tester
      .widget<OutlinedButton>(find.descendant(
          of: find.widgetWithText(TeamOutlineButton, label),
          matching: find.byType(OutlinedButton)))
      .style!
      .padding!
      .resolve(const {})! as EdgeInsets;

  void expectSideBySide(WidgetTester tester) {
    final find0 = tester.getRect(find.text(labels[0]));
    final refresh = tester.getRect(find.text(labels[1]));
    expect(refresh.center.dy, closeTo(find0.center.dy, 1));
    expect(refresh.left, greaterThan(find0.right));
    // Equal halves, 8 apart (`.hstack{gap:var(--space-2)}`).
    final a = tester.getRect(find.widgetWithText(TeamOutlineButton, labels[0]));
    final b = tester.getRect(find.widgetWithText(TeamOutlineButton, labels[1]));
    expect(a.width, closeTo(b.width, 0.5));
    expect(b.left - a.right, closeTo(RvmSpacing.sm, 0.5));
    for (final label in labels) {
      expect(sides(tester, label).left, RvmSpacing.sm, reason: label);
      expect(sides(tester, label).right, RvmSpacing.sm, reason: label);
      expect(lines(tester, label), 1, reason: label);
    }
  }

  void expectStacked(WidgetTester tester) {
    final find0 = tester.getRect(find.text(labels[0]));
    final refresh = tester.getRect(find.text(labels[1]));
    expect(refresh.top, greaterThan(find0.bottom));
    for (final label in labels) {
      expect(sides(tester, label).left, RvmSpacing.s5, reason: label);
      expect(sides(tester, label).right, RvmSpacing.s5, reason: label);
      expect(lines(tester, label), 1, reason: label);
    }
  }

  testWidgets('390 px, the kit\'s phone: side by side with 8 px sides',
      (tester) async {
    await pump(tester, 390);
    expectSideBySide(tester);
  });

  testWidgets('412 px: side by side', (tester) async {
    await pump(tester, 412);
    expectSideBySide(tester);
  });

  testWidgets('320 px: one under the other, each label on one line',
      (tester) async {
    await pump(tester, 320);
    expectStacked(tester);
  });

  testWidgets('390 px at text x2: one under the other', (tester) async {
    await pump(tester, 390, text: 2);
    expectStacked(tester);
  });
}
