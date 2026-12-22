import 'package:fajr_rise/domain/calendar_day.dart';
import 'package:fajr_rise/domain/qr_challenge.dart';
import 'package:fajr_rise/domain/sleep_plan.dart';
import 'package:fajr_rise/domain/wake_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CalendarDay', () {
    test('steps over months, years and leap days', () {
      expect(CalendarDay(2026, 12, 31).addDays(1).iso, '2027-01-01');
      expect(CalendarDay(2028, 2, 28).addDays(1).iso, '2028-02-29');
      expect(
        CalendarDay(2027, 1, 1).differenceInDays(CalendarDay(2026, 12, 22)),
        10,
      );
    });

    test('rejects malformed and impossible dates', () {
      expect(() => CalendarDay.parse('22-12-2026'), throwsFormatException);
      expect(() => CalendarDay.parse('2026-02-30'), throwsFormatException);
    });
  });

  group('QR challenge', () {
    final mine = QrIdentity.generate(placeLabel: 'Bathroom');

    test('accepts only the current code', () {
      final other = QrIdentity.generate(placeLabel: 'Bathroom');
      expect(mine.check(mine.payload), QrScanResult.match);
      expect(mine.check(other.payload), QrScanResult.oldOrOtherFajrRiseCode);
      expect(mine.check('https://example.com'), QrScanResult.unrelatedCode);
      expect(mine.check(''), QrScanResult.unrelatedCode);
      expect(mine.check(null), QrScanResult.unrelatedCode);
    });

    test('moving the code keeps it valid', () {
      expect(mine.movedTo('Kitchen').check(mine.payload), QrScanResult.match);
    });
  });

  group('Bedtime', () {
    test('counts back across midnight', () {
      expect(
        recommendedBedtime(
          DateTime.utc(2026, 12, 23, 5, 20),
          const Duration(hours: 8),
        ),
        DateTime.utc(2026, 12, 22, 21, 20),
      );
    });

    test('moves gradually and stops at the goal', () {
      final usual = DateTime.utc(2026, 12, 23, 0, 30);
      final goal = DateTime.utc(2026, 12, 22, 21, 20);
      expect(
        gradualBedtime(usual: usual, goal: goal),
        DateTime.utc(2026, 12, 23, 0, 15),
      );
      expect(
        gradualBedtime(
          usual: goal.add(const Duration(minutes: 10)),
          goal: goal,
        ),
        goal,
      );
      expect(
        gradualBedtime(
          usual: goal.subtract(const Duration(hours: 1)),
          goal: goal,
        ),
        goal.subtract(const Duration(minutes: 45)),
      );
    });

    test('refuses steps outside 15 to 30 minutes', () {
      final t = DateTime.utc(2026);
      expect(
        () => gradualBedtime(
          usual: t,
          goal: t,
          step: const Duration(minutes: 45),
        ),
        throwsArgumentError,
      );
    });
  });

  group('Statistics', () {
    WakeRecord record(
      int day,
      ChallengeOutcome outcome, {
      int? scanMinutes,
      bool prayed = false,
    }) => WakeRecord(
      day: CalendarDay(2026, 12, day),
      outcome: outcome,
      alarmFiredAt: DateTime.utc(2026, 12, day, 3),
      challengeEndedAt: scanMinutes == null
          ? null
          : DateTime.utc(2026, 12, day, 3, scanMinutes),
      prayerConfirmedAt: prayed ? DateTime.utc(2026, 12, day, 4) : null,
    );

    test('no data gives no rates instead of 0%', () {
      final stats = WakeStats.from(const []);
      expect(stats.qrCompletionRate, isNull);
      expect(stats.prayerCompletionRate, isNull);
      expect(stats.averageTimeToScan, isNull);
    });

    test('scans, overrides and prayers are counted separately', () {
      final stats = WakeStats.from([
        // Deliberately out of order.
        record(5, ChallengeOutcome.qrCompleted, scanMinutes: 6),
        record(1, ChallengeOutcome.qrCompleted, scanMinutes: 2, prayed: true),
        record(2, ChallengeOutcome.qrCompleted, scanMinutes: 4),
        record(3, ChallengeOutcome.missed, prayed: true),
        record(4, ChallengeOutcome.overridden),
        record(6, ChallengeOutcome.pending),
      ]);
      expect(stats.successes, 3);
      expect(stats.missed, 1);
      expect(stats.overridden, 1);
      expect(stats.prayersConfirmed, 2);
      expect(stats.averageTimeToScan, const Duration(minutes: 4));
      expect(stats.currentStreak, 1);
      expect(stats.longestStreak, 2);
      expect(stats.qrCompletionRate, closeTo(0.6, 1e-9));
    });

    test('an override does not break a streak', () {
      final stats = WakeStats.from([
        record(1, ChallengeOutcome.qrCompleted),
        record(2, ChallengeOutcome.overridden),
        record(3, ChallengeOutcome.qrCompleted),
      ]);
      expect(stats.currentStreak, 2);
    });
  });
}
