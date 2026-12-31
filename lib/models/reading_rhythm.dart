/// What a reader's own marks say about when and how often they read: their
/// usual time, the days a week they show up, and their best month.
class ReadingRhythm {
  /// The most recent days that the usual time and the weekdays look at.
  static const int windowDays = 56;

  /// Days shown up before there is a rhythm to describe.
  static const int minDays = 7;

  /// Marks with a time before a usual time is named.
  static const int minTimedDays = 7;

  /// A usual time needs more than half the marks to fall within this span.
  static const int _usualSpanMinutes = 90;
  static const int _dayMinutes = 24 * 60;

  /// How long before the usual time a reminder should come.
  static const int _reminderLeadMinutes = 15;

  const ReadingRhythm._({
    required this.daysShownUp,
    this.since,
    this.daysPerWeek = 0,
    this.everyDay = false,
    this.weekdays = const [0, 0, 0, 0, 0, 0, 0],
    this.steadiest = const [],
    this.minutes = const [],
    this.usualMinute,
    this.bestMonth,
    this.bestMonthDays = 0,
    this.bestIsThisMonth = false,
    this.thisMonthDays = 0,
  });

  /// Every day the reader has shown up.
  final int daysShownUp;

  /// The first day looked at, when that is less than [windowDays] ago.
  final DateTime? since;

  /// Days shown up a week, rounded; 0 when that rounds to none.
  final int daysPerWeek;

  /// Whether no day was missed.
  final bool everyDay;

  /// The share of each weekday shown up on, Sunday first, from 0 to 1.
  final List<double> weekdays;

  /// The one or two weekdays with the highest share, Sunday as 0. Empty when
  /// more tie.
  final List<int> steadiest;

  /// The time of each mark, in minutes after midnight.
  final List<int> minutes;

  /// The usual time in minutes after midnight, to the quarter hour. Null when
  /// too few marks have a time or no one time stands out.
  final int? usualMinute;

  /// The first day of the month with the most days shown up. Null while there
  /// is only this month.
  final DateTime? bestMonth;
  final int bestMonthDays;
  final bool bestIsThisMonth;
  final int thisMonthDays;

  /// Whether the reader is still in their first days.
  bool get isNew => daysShownUp < minDays;

  /// Whether there are enough times, but no usual one among them.
  bool get timesVary => usualMinute == null && minutes.length >= minTimedDays;

  /// When a daily reminder would come just before the usual time.
  int? get reminderMinute => usualMinute == null
      ? null
      : (usualMinute! - _reminderLeadMinutes) % _dayMinutes;

  /// Whether a reminder at [minute] already comes shortly before the usual
  /// time.
  bool remindsInTime(int minute) =>
      usualMinute != null &&
      (usualMinute! - minute) % _dayMinutes <= 3 * _reminderLeadMinutes;

  /// Works out the rhythm as of [today] from the days shown up, each with the
  /// local time it was first marked if that is known.
  factory ReadingRhythm.from(
    Map<DateTime, DateTime?> days, {
    required DateTime today,
  }) {
    final now = DateTime(today.year, today.month, today.day);
    final dates = days.keys.where((date) => !date.isAfter(now)).toSet();
    if (dates.isEmpty) return const ReadingRhythm._(daysShownUp: 0);

    // An unmarked today may still be read, so it is not a gap yet.
    final end = dates.contains(now) ? now : _shift(now, -1);
    final earliest = _shift(end, 1 - windowDays);
    final first = dates.reduce((a, b) => a.isBefore(b) ? a : b);
    final newer = first.isAfter(earliest);

    final total = List.filled(7, 0);
    final read = List.filled(7, 0);
    final minutes = <int>[];
    for (var date = newer ? first : earliest;
        !date.isAfter(end);
        date = _shift(date, 1)) {
      final weekday = date.weekday % 7;
      total[weekday]++;
      if (!dates.contains(date)) continue;
      read[weekday]++;
      final time = days[date];
      if (time != null) minutes.add(time.hour * 60 + time.minute);
    }
    final readDays = read.reduce((a, b) => a + b);
    final allDays = total.reduce((a, b) => a + b);
    final shares = [
      for (var i = 0; i < 7; i++) total[i] == 0 ? 0.0 : read[i] / total[i],
    ];
    final top = shares.reduce((a, b) => a > b ? a : b);
    final steadiest = [
      for (var i = 0; i < 7; i++)
        if (top > 0 && shares[i] == top) i,
    ];

    final months = <DateTime, int>{};
    for (final date in dates) {
      final month = DateTime(date.year, date.month);
      months[month] = (months[month] ?? 0) + 1;
    }
    final thisMonth = DateTime(now.year, now.month);
    DateTime? best;
    if (months.keys.any((month) => month != thisMonth)) {
      for (final month in months.keys) {
        final lead = best == null ? 1 : months[month]! - months[best]!;
        if (lead > 0 || (lead == 0 && month.isAfter(best!))) best = month;
      }
    }

    return ReadingRhythm._(
      daysShownUp: dates.length,
      since: newer ? first : null,
      daysPerWeek: (readDays * 7 / allDays).round(),
      everyDay: readDays == allDays,
      weekdays: shares,
      steadiest: steadiest.length <= 2 ? steadiest : const [],
      minutes: minutes,
      usualMinute: _usual(minutes),
      bestMonth: best,
      bestMonthDays: months[best] ?? 0,
      bestIsThisMonth: best == thisMonth,
      thisMonthDays: months[thisMonth] ?? 0,
    );
  }

  /// The middle of the busiest [_usualSpanMinutes], if it holds more than half
  /// of [minutes].
  static int? _usual(List<int> minutes) {
    final count = minutes.length;
    if (count < minTimedDays) return null;
    final sorted = [...minutes]..sort();
    // The clock is a ring: 11:50 PM and 12:10 AM are 20 minutes apart.
    final ring = [...sorted, for (final minute in sorted) minute + _dayMinutes];
    var most = 0;
    var start = 0;
    var to = 0;
    for (var from = 0; from < count; from++) {
      while (to < from + count && ring[to] - ring[from] <= _usualSpanMinutes) {
        to++;
      }
      if (to - from > most) {
        most = to - from;
        start = from;
      }
    }
    if (most * 2 <= count) return null;
    final middle = ring[start + most ~/ 2];
    return (middle / 15).round() * 15 % _dayMinutes;
  }

  static DateTime _shift(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);
}
