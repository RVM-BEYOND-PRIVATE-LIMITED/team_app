/// Parses the calendar day at the start of an ISO date/timestamp string
/// (`YYYY-MM-DD`, optionally followed by a time or offset).
///
/// It never throws — not even internally. `DateTime.tryParse('')` catches its
/// own `FormatException`, but a debugger configured to pause on thrown
/// exceptions still stops on it, which made opening a batch look like a crash.
/// Everything is read from the string by hand here instead.
///
/// Returns null for an empty, short or non-date value, and for a day that is
/// not a real calendar day (month 13, 30 February).
DateTime? tryParseCalendarDay(String? value) {
  final text = value?.trim() ?? '';
  if (text.length < 10 || text[4] != '-' || text[7] != '-') return null;
  final year = int.tryParse(text.substring(0, 4));
  final month = int.tryParse(text.substring(5, 7));
  final day = int.tryParse(text.substring(8, 10));
  if (year == null || month == null || day == null) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final date = DateTime(year, month, day);
  // Rejects 31 April, 30 February and the like, which DateTime would roll on.
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}
