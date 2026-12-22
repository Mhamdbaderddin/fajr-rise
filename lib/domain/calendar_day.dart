/// A calendar date with no time or time zone.
///
/// Using a plain [DateTime] for dates causes off-by-one-day bugs around
/// daylight-saving changes, so dates and instants are kept as separate types.
class CalendarDay implements Comparable<CalendarDay> {
  CalendarDay(int year, int month, int day)
      : _utc = DateTime.utc(year, month, day);

  CalendarDay.of(DateTime local) : this(local.year, local.month, local.day);

  factory CalendarDay.parse(String iso) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
    if (match == null) throw FormatException('Not a yyyy-MM-dd date', iso);
    final day = CalendarDay(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
    if (day.iso != iso) throw FormatException('No such date', iso);
    return day;
  }

  final DateTime _utc;

  int get year => _utc.year;
  int get month => _utc.month;
  int get day => _utc.day;

  /// 1 = Monday … 7 = Sunday, as in [DateTime.weekday].
  int get weekday => _utc.weekday;

  CalendarDay addDays(int days) => CalendarDay(year, month, day + days);

  int differenceInDays(CalendarDay other) =>
      _utc.difference(other._utc).inDays;

  String get iso => '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  @override
  int compareTo(CalendarDay other) => _utc.compareTo(other._utc);

  @override
  bool operator ==(Object other) => other is CalendarDay && other._utc == _utc;

  @override
  int get hashCode => _utc.hashCode;

  @override
  String toString() => iso;
}
