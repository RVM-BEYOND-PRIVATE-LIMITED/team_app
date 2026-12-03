// HRMS plan, Upgrade 1: at month close the Scheduler covers days cut for
// lateness, short hours or absence with the CL left, and its leave balance
// says so (`covered`, `cover_days`; migration 20261231000190). The model
// reads them, and a balance without them (an older server) as no covers.

import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/domain/ess_models.dart';

void main() {
  test('reads the covered CL and its days', () {
    final cl = LeaveBalanceType.fromJson({
      'type': 'leave_cl',
      'allowed': 1,
      'used': 1,
      'pending': 0,
      'remaining': 0,
      'over_limit': false,
      'unit': 'days',
      'covered': 0.5,
      'cover_days': [
        {'day': '2026-11-03', 'units': 0.5, 'kind': 'late_half_day'},
      ],
    });
    expect(cl.used, 1);
    expect(cl.covered, 0.5);
    expect(cl.coverDays, [
      const LeaveCoverDay(day: '2026-11-03', units: 0.5, kind: 'late_half_day'),
    ]);
  });

  test('a balance without covers has none', () {
    final cl = LeaveBalanceType.fromJson({
      'type': 'leave_cl',
      'allowed': 1,
      'used': 0,
      'pending': 0,
      'remaining': 1,
      'unit': 'days',
    });
    expect(cl.covered, 0);
    expect(cl.coverDays, isEmpty);
  });

  test('the leave overview hands its covers on to the quota card', () {
    final overview = LeaveOverview.fromJson({
      'month': '2026-11',
      'balances': [
        {
          'type': 'leave_cl',
          'allowed': 1,
          'used': 1,
          'pending': 0,
          'remaining': 0,
          'unit': 'days',
          'covered': 1,
          'cover_days': [
            {'day': '2026-11-12', 'units': 1, 'kind': 'absent'},
          ],
        },
      ],
    });
    final cl = overview.balances.single;
    expect(cl.covered, 1);
    expect(cl.coverDays.single.kind, 'absent');
  });
}
