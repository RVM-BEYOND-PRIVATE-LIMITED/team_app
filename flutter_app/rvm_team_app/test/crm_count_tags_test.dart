// The Sales Head's requests (KP, 4 Dec 2026), the Team app's part:
// - the whole list's count under My Leads and the filter's results
//   (CRM contract 0.54.0 sends `total` on a first page);
// - the tag filter shows tags only: one chip per name, A to Z, standing for
//   that name in every stage, never the website's system hot tag on OPEN.

import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/features/crm/bloc/crm_blocs.dart';
import 'package:rvm_team_app/features/crm/crm_shared.dart';

void main() {
  group('the count under a list', () {
    test('says how many of the whole list are shown', () {
      expect(crmCountLine(50, 1248), 'Showing 50 of 1,248 leads');
      expect(crmCountLine(50, 123456), 'Showing 50 of 1,23,456 leads');
      expect(crmCountLine(3, 3), '3 leads');
      expect(crmCountLine(1, null), '1 lead');
      expect(crmCountLine(0, 0), '0 leads');
    });

    test('reads total from the first page, and nothing from an older server', () {
      final page = CrmLeadPage.fromJson(const {'leads': [], 'next': '9', 'total': 1248});
      expect(page.total, 1248);
      expect(CrmLeadPage.fromJson(const {'leads': [], 'next': null}).total, isNull);
      expect(CrmLeadPage.fromJson(const {'leads': [], 'total': null}).total, isNull);
      expect(CrmLeadPage.fromJson(const {'leads': [], 'total': -1}).total, isNull);
    });

    test('a bucket counts the server total, never fewer than are loaded', () {
      const state = CrmLeadsState(
        byBucket: {CrmBucket.all: []},
        totals: {CrmBucket.all: 312},
      );
      expect(state.count(CrmBucket.all), 312);
      expect(const CrmLeadsState().count(CrmBucket.all), 0);
    });
  });

  group('the tag chips', () {
    const stages = [
      CrmStage(id: 1, name: 'OPEN', kind: CrmStageKind.open, position: 1, tags: [
        CrmTag(id: 19, name: 'hot'),
        CrmTag(id: 11, name: 'diploma lead'),
      ]),
      CrmStage(id: 3, name: 'IN PROGRESS', kind: CrmStageKind.inProgress, position: 3, tags: [
        CrmTag(id: 31, name: 'Warm'),
        CrmTag(id: 32, name: 'hot'),
        CrmTag(id: 36, name: 'diploma lead'),
      ]),
      CrmStage(id: 5, name: 'LOST', kind: CrmStageKind.lost, position: 5, tags: [
        CrmTag(id: 52, name: 'already purchased'),
      ]),
    ];

    test('one chip per name, A to Z, with every id that carries it', () {
      final choices = crmTagChoices(stages);
      expect(choices.map((c) => c.name).toList(),
          ['already purchased', 'diploma lead', 'hot', 'Warm']);
      expect(choices.firstWhere((c) => c.name == 'diploma lead').ids, [11, 36]);
    });

    test('the system hot tag on OPEN is left out', () {
      expect(crmTagChoices(stages).firstWhere((c) => c.name == 'hot').ids, [32]);
    });
  });
}
