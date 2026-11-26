import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/push/push_service.dart';

/// team_app #159: the six Sales performance notices open My schedule, from a
/// push tap and from a notifications-list tap. A row without a kind keeps the
/// old CRM route.
void main() {
  const kinds = [
    'crm_one_on_one_scheduled',
    'crm_one_on_one_changed',
    'crm_one_on_one_reminder',
    'crm_training_invite',
    'crm_training_changed',
    'crm_training_reminder',
  ];

  test('every one of the six kinds opens My schedule', () {
    for (final kind in kinds) {
      expect(crmScheduleRouteFor({'kind': kind}), '/crm/training',
          reason: kind);
    }
  });

  test('a notifications-list row with a kind opens My schedule', () {
    for (final kind in kinds) {
      expect(
        notificationRowRoute('crm_alert', {
          'kind': kind,
          'one_on_one_id': '1',
          'session_id': '2',
        }),
        '/crm/training',
        reason: kind,
      );
    }
  });

  test('a push data map with a kind routes to My schedule', () {
    expect(crmScheduleRouteFor({'kind': 'crm_training_changed'}),
        '/crm/training');
    expect(crmScheduleRouteFor({'kind': 'sales_quiz'}), isNull);
    expect(crmScheduleRouteFor({'kind': 'crm_followup'}), isNull);
  });

  test('a crm_followup without a kind still opens the calendar', () {
    expect(crmScheduleRouteFor({'category': 'crm_followup'}), isNull);
    expect(notificationRowRoute('crm_followup', const {}), '/crm/calendar');
  });
}
