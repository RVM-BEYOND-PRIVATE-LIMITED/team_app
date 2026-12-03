import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/date_parse.dart';

/// Attendance sends no `date` for today's class, so the route must read the
/// absent value as null without ever throwing. `DateTime.tryParse('')` catches
/// its own FormatException, but a debugger that pauses on thrown exceptions
/// still stops there; this parser does not throw at all.
void main() {
  test('an absent, empty or junk value is null and never throws', () {
    for (final value in [null, '', '   ', 'today', '2026', '2026-12']) {
      expect(() => tryParseCalendarDay(value), returnsNormally,
          reason: '$value');
      expect(tryParseCalendarDay(value), isNull, reason: '$value');
    }
  });

  test('a day that is not on the calendar is null', () {
    for (final value in ['2026-13-01', '2026-00-10', '2026-02-30', '2026-04-31']) {
      expect(tryParseCalendarDay(value), isNull, reason: value);
    }
  });

  test('a plain day and a full timestamp both read their day', () {
    expect(tryParseCalendarDay('2026-12-02'), DateTime(2026, 12, 2));
    expect(tryParseCalendarDay('2026-12-02T00:00:00+05:30'),
        DateTime(2026, 12, 2));
    expect(tryParseCalendarDay(' 2026-12-02 '), DateTime(2026, 12, 2));
  });
}
