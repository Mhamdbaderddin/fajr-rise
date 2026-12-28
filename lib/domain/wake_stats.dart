import 'calendar_day.dart';

/// How the wake-up challenge ended. An override is never counted as a scan.
enum ChallengeOutcome {
  pending,
  qrCompleted,

  /// The live camera recognised the user's own object.
  objectCompleted,

  /// The user had switched the challenge off and confirmed being awake.
  confirmedWithoutQr,
  overridden,
  missed,
}

/// What happened on one morning.
///
/// Dismissing the alarm, passing the challenge and praying are three separate
/// facts. None of them is ever inferred from another.
class WakeRecord {
  const WakeRecord({
    required this.day,
    this.alarmFiredAt,
    this.alarmDismissedAt,
    this.challengeEndedAt,
    this.outcome = ChallengeOutcome.pending,
    this.prayerConfirmedAt,
  });

  final CalendarDay day;
  final DateTime? alarmFiredAt;
  final DateTime? alarmDismissedAt;
  final DateTime? challengeEndedAt;
  final ChallengeOutcome outcome;

  /// Set only when the user confirms the prayer.
  final DateTime? prayerConfirmedAt;

  bool get isFinished => outcome != ChallengeOutcome.pending;

  WakeRecord copyWith({
    DateTime? alarmFiredAt,
    DateTime? alarmDismissedAt,
    DateTime? challengeEndedAt,
    ChallengeOutcome? outcome,
    DateTime? prayerConfirmedAt,
  }) => WakeRecord(
    day: day,
    alarmFiredAt: alarmFiredAt ?? this.alarmFiredAt,
    alarmDismissedAt: alarmDismissedAt ?? this.alarmDismissedAt,
    challengeEndedAt: challengeEndedAt ?? this.challengeEndedAt,
    outcome: outcome ?? this.outcome,
    prayerConfirmedAt: prayerConfirmedAt ?? this.prayerConfirmedAt,
  );
}

class WakeStats {
  const WakeStats({
    required this.successes,
    required this.withoutQr,
    required this.missed,
    required this.overridden,
    required this.prayersConfirmed,
    required this.averageTimeToScan,
    required this.currentStreak,
    required this.longestStreak,
  });

  /// [records] holds one entry for each day that had an alarm. Days with no
  /// alarm have no entry and do not break a streak.
  factory WakeStats.from(Iterable<WakeRecord> records) {
    final finished = records.where((r) => r.isFinished).toList()
      ..sort((a, b) => a.day.compareTo(b.day));

    var successes = 0, withoutQr = 0, missed = 0, overridden = 0, prayers = 0;
    var streak = 0, longest = 0;
    final scanTimes = <Duration>[];

    for (final record in finished) {
      if (record.prayerConfirmedAt != null) prayers++;
      switch (record.outcome) {
        case ChallengeOutcome.qrCompleted || ChallengeOutcome.objectCompleted:
          successes++;
          streak++;
          if (streak > longest) longest = streak;
          final fired = record.alarmFiredAt, ended = record.challengeEndedAt;
          if (fired != null && ended != null && !ended.isBefore(fired)) {
            scanTimes.add(ended.difference(fired));
          }
        case ChallengeOutcome.confirmedWithoutQr:
          successes++;
          withoutQr++;
          streak++;
          if (streak > longest) longest = streak;
        case ChallengeOutcome.overridden:
          // Being ill or travelling neither extends nor breaks a streak.
          overridden++;
        case ChallengeOutcome.missed:
          missed++;
          streak = 0;
        case ChallengeOutcome.pending:
          break;
      }
    }

    return WakeStats(
      successes: successes,
      withoutQr: withoutQr,
      missed: missed,
      overridden: overridden,
      prayersConfirmed: prayers,
      averageTimeToScan: scanTimes.isEmpty
          ? null
          : scanTimes.reduce((a, b) => a + b) ~/ scanTimes.length,
      currentStreak: streak,
      longestStreak: longest,
    );
  }

  final int successes;

  /// The part of [successes] on days when the challenge was off.
  final int withoutQr;
  final int missed;
  final int overridden;
  final int prayersConfirmed;
  final Duration? averageTimeToScan;
  final int currentStreak;
  final int longestStreak;

  int get total => successes + missed + overridden;

  /// Null when there is nothing to measure yet, which is not the same as 0%.
  double? get challengeRate {
    final challengeDays = total - withoutQr;
    return challengeDays == 0 ? null : (successes - withoutQr) / challengeDays;
  }

  double? get prayerCompletionRate =>
      total == 0 ? null : prayersConfirmed / total;
}
