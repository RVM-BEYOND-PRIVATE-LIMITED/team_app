// team_app #156, plan step 16: the CRM lead's actions in the app's real
// fonts. The kit draws them two by two (design.html `.grid2`); on a 360 px
// phone they still fit two columns on one line each, and on the narrowest,
// 320 px, a label would break, so they stack in one column. The kit's own
// labels and icons ("Add reference" and "Transfer to me" have none).

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/features/crm/crm_lead_screen.dart';
import 'package:rvm_team_app/injection.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

/// `/crm/module` and `/crm/me` open to a Team Leader, ready without a round
/// trip: the lead's actions are strict until /crm/me names the caller.
class _FixedCrmBloc extends CrmModuleBloc {
  _FixedCrmBloc()
      : super(() async => const CrmModule(
              enabled: false,
              level: null,
              winbackVisible: false,
              winbackCanManage: false,
              tabs: [],
              defaultTab: null));

  @override
  CrmModuleState get state => const CrmModuleState(
        status: CrmModuleStatus.ready,
        module: CrmModule(
          enabled: true,
          level: 'team_leader',
          winbackVisible: false,
          winbackCanManage: false,
          tabs: [],
          defaultTab: null,
        ),
        me: CrmMe(
          userId: 'me-1',
          name: 'Caller',
          level: 'team_leader',
          capabilities: {'self_transfer', 'reallot'},
          allCampaigns: false,
          onBreak: false,
          openCallId: null,
        ),
      );
}

void main() {
  setUp(() async {
    await getIt.reset();
    final crm = _MockCrmRepository();
    when(() => crm.lead(501)).thenAnswer((_) async => CrmLeadDetail.tryParse({
          'id': 501,
          'name': 'Rohit Kumar',
          'phone_masked': '98XXXXXX41',
          'campaign': {'id': 1, 'name': 'Enquiries'},
          'stage': {'id': 3, 'name': 'In progress', 'kind': 'in_progress'},
          'attempts': 0,
          'props': {},
          'whatsapp_opt_out': false,
          'open_call_id': 9001,
        })!);
    when(() => crm.timeline(501))
        .thenAnswer((_) async => const CrmTimelinePage(events: [], next: null));
    when(() => crm.waTemplates()).thenAnswer((_) async => const [
          CrmWaTemplate(
              id: 11,
              name: 'Batch timings',
              language: 'en',
              purpose: 'follow_up',
              approved: true,
              preview: null),
        ]);
    getIt.registerSingleton<CrmRepository>(crm);
    getIt.registerSingleton<CrmModuleBloc>(_FixedCrmBloc());
  });

  tearDown(() => getIt.reset());

  const labels = ['Finish form', 'WhatsApp', 'Add reference', 'Transfer to me'];

  Future<List<Rect>> pump(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(), home: const CrmLeadScreen(leadId: 501)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Each label on one line: its height is one 14 px button line.
    for (final label in labels) {
      expect(tester.getSize(find.text(label)).height, lessThan(24),
          reason: label);
    }
    return [for (final l in labels) tester.getRect(find.text(l))];
  }

  testWidgets('360 px: two by two, in the kit order', (tester) async {
    final at = await pump(tester, 360);
    expect(at[0].center.dy, closeTo(at[1].center.dy, 1));
    expect(at[1].left, greaterThan(at[0].right));
    expect(at[2].center.dy, closeTo(at[3].center.dy, 1));
    expect(at[2].top, greaterThan(at[0].bottom));
  });

  testWidgets('320 px: one column, no label broken', (tester) async {
    final at = await pump(tester, 320);
    for (var i = 1; i < at.length; i++) {
      expect(at[i].top, greaterThan(at[i - 1].bottom), reason: labels[i]);
    }
  });
}
