// team_app #157, build plan M3: the HOD overview's `kpis` block, which the
// app model did not parse before. A rate is a ring only when the server says
// it is available; an unmeasured KPI keeps its reason and draws nothing.

import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/domain/models.dart';

void main() {
  test('parses the five KPIs, available and not', () {
    final overview = HodOverview.fromJson({
      'month': '2026-11',
      'domain': 'all',
      'actions': [],
      'kpis': {
        'one_on_one_coverage': {
          'value': 72.5,
          'available': true,
          'reason': null,
          'unit': 'pct',
          'numerator': 29,
          'denominator': 40,
        },
        'summary_submission': {
          'value': null,
          'available': false,
          'reason': 'No active faculty on the team roster for this period',
          'unit': 'pct',
          'numerator': 0,
          'denominator': 0,
        },
      },
    });
    expect(overview.kpis.keys,
        containsAll(['one_on_one_coverage', 'summary_submission']));
    final rate = overview.kpis['one_on_one_coverage']!;
    expect(rate.available, isTrue);
    expect(rate.value, 72.5);
    expect(rate.fraction, closeTo(0.725, 1e-9));
    expect(rate.numerator, 29);
    expect(rate.denominator, 40);
    final missing = overview.kpis['summary_submission']!;
    expect(missing.available, isFalse);
    expect(missing.fraction, isNull);
    expect(missing.reason, contains('No active faculty'));
  });

  test('a KPI body that is not an object is skipped, never crashes', () {
    final overview = HodOverview.fromJson({
      'kpis': {
        'broken': 'nope',
        'count_kpi': {
          'value': 4,
          'available': true,
          'unit': 'count',
          'numerator': 4,
          'denominator': 8,
        },
      },
    });
    expect(overview.kpis.keys, ['count_kpi']);
    expect(overview.kpis['count_kpi']!.fraction, 0.5);
  });

  test('an overview with no kpis block still parses its actions', () {
    final overview = HodOverview.fromJson({
      'month': '2026-11',
      'actions': [
        {'key': 'risk', 'label': 'Risk', 'count': 2, 'severity': 'high'}
      ],
    });
    expect(overview.kpis, isEmpty);
    expect(overview.actions.single.count, 2);
  });
}
