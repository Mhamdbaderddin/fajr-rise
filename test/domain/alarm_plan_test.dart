import 'package:fajr_rise/domain/alarm_plan.dart';
import 'package:fajr_rise/domain/calendar_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Beirut, 22 December 2026: Fajr 05:20 local time is 03:20 UTC.
  final firstDay = CalendarDay(2026, 12, 22);
  final firstFajr = DateTime.utc(2026, 12, 22, 3, 20);
  final evening = DateTime.utc(2026, 12, 21, 20);

  Map<CalendarDay, DateTime> fajr(int days) => {
    for (var i = 0; i < days; i++)
      firstDay.addDays(i): firstFajr.add(Duration(days: i)),
  };

  Map<String, String> asExisting(List<PlannedAlarm> alarms) => {
    for (final alarm in alarms) alarm.id: alarm.fingerprint,
  };

  test('plans main, backup and rescue relative to Fajr', () {
    final plan = planAlarms(
      settings: const AlarmSettings(),
      fajrByDay: fajr(1),
      now: evening,
    );
    expect(plan.map((a) => a.kind), [
      AlarmKind.main,
      AlarmKind.backup,
      AlarmKind.rescue,
    ]);
    expect(plan.map((a) => a.fireAt), [
      DateTime.utc(2026, 12, 22, 3, 10),
      DateTime.utc(2026, 12, 22, 3, 13),
      DateTime.utc(2026, 12, 22, 3, 18),
    ]);
  });

  test('a disabled alarm plans nothing and cancels what exists', () {
    final before = planAlarms(
      settings: const AlarmSettings(),
      fajrByDay: fajr(2),
      now: evening,
    );
    final after = planAlarms(
      settings: const AlarmSettings(enabled: false),
      fajrByDay: fajr(2),
      now: evening,
    );
    expect(after, isEmpty);
    expect(
      diffAlarms(
        planned: after,
        existing: asExisting(before),
        now: evening,
      ).cancel,
      hasLength(6),
    );
  });

  test('respects weekdays and the day limit', () {
    final plan = planAlarms(
      settings: const AlarmSettings(
        weekdays: {5},
        backupAfterMinutes: null,
        rescueAfterMinutes: null,
      ),
      fajrByDay: fajr(40),
      now: evening,
      maxDays: 3,
    );
    expect(plan.map((a) => a.day.iso), [
      '2026-12-25',
      '2027-01-01',
      '2027-01-08',
    ]);
  });

  test('keeps the later alarms while the main alarm has already rung', () {
    final plan = planAlarms(
      settings: const AlarmSettings(),
      fajrByDay: fajr(1),
      now: DateTime.utc(2026, 12, 22, 3, 11),
    );
    expect(plan.map((a) => a.kind), [AlarmKind.backup, AlarmKind.rescue]);
  });

  test('completing the challenge removes only that day', () {
    final plan = planAlarms(
      settings: const AlarmSettings(),
      fajrByDay: fajr(2),
      now: DateTime.utc(2026, 12, 22, 3, 11),
      completedDays: {firstDay},
      snooze: (day: firstDay, until: DateTime.utc(2026, 12, 22, 3, 16)),
    );
    expect(plan.map((a) => a.day).toSet(), {firstDay.addDays(1)});
    expect(plan, hasLength(3));
  });

  test('an active snooze is planned', () {
    final plan = planAlarms(
      settings: const AlarmSettings(),
      fajrByDay: const {},
      now: DateTime.utc(2026, 12, 22, 3, 11),
      snooze: (day: firstDay, until: DateTime.utc(2026, 12, 22, 3, 16)),
    );
    expect(plan.single.kind, AlarmKind.snooze);
  });

  test('days with no prayer time get no guessed alarm', () {
    expect(
      planAlarms(
        settings: const AlarmSettings(),
        fajrByDay: const {},
        now: evening,
      ),
      isEmpty,
    );
  });

  test('scheduling twice changes nothing', () {
    final plan = planAlarms(
      settings: const AlarmSettings(),
      fajrByDay: fajr(14),
      now: evening,
    );
    expect({for (final a in plan) a.id}, hasLength(plan.length));
    final upperCase = {for (final a in plan) a.id.toUpperCase(): a.fingerprint};
    expect(
      diffAlarms(planned: plan, existing: upperCase, now: evening).isEmpty,
      isTrue,
    );
  });

  test('a moved Fajr replaces alarms under the same IDs', () {
    final old = planAlarms(
      settings: const AlarmSettings(),
      fajrByDay: fajr(1),
      now: evening,
    );
    final moved = planAlarms(
      settings: const AlarmSettings(),
      fajrByDay: {firstDay: firstFajr.add(const Duration(minutes: 1))},
      now: evening,
    );
    final diff = diffAlarms(
      planned: moved,
      existing: asExisting(old),
      now: evening,
    );
    expect(diff.cancel, isEmpty);
    expect(diff.schedule.map((a) => a.id), old.map((a) => a.id));
  });

  test('test alarms and foreign IDs are never cancelled', () {
    final diff = diffAlarms(
      planned: const [],
      now: evening,
      existing: {
        alarmId(firstDay, AlarmKind.test): 'x',
        '11111111-2222-3333-4444-555555555555': 'x',
        alarmId(firstDay, AlarmKind.main): 'x',
      },
    );
    expect(diff.cancel, [alarmId(firstDay, AlarmKind.main)]);
  });

  test('a ringing alarm survives a sync until the challenge is passed', () {
    final existing = asExisting(
      planAlarms(
        settings: const AlarmSettings(),
        fajrByDay: fajr(1),
        now: evening,
      ),
    );
    final ringing = DateTime.utc(2026, 12, 22, 3, 11);
    List<String> cancelled(Set<CalendarDay> completed) => diffAlarms(
      planned: planAlarms(
        settings: const AlarmSettings(),
        fajrByDay: fajr(1),
        now: ringing,
        completedDays: completed,
      ),
      existing: existing,
      now: ringing,
      completedDays: completed,
    ).cancel;
    expect(cancelled({}), isEmpty);
    expect(cancelled({firstDay}), hasLength(3));
  });

  test('over the limit, distant extras go first and main alarms stay', () {
    final plan = planAlarms(
      settings: const AlarmSettings(),
      fajrByDay: fajr(14),
      now: evening,
    );
    expect(plan, hasLength(30));
    expect(plan.where((a) => a.kind == AlarmKind.main), hasLength(14));
    expect(plan.take(3).map((a) => a.kind), [
      AlarmKind.main,
      AlarmKind.backup,
      AlarmKind.rescue,
    ]);
  });

  test('IDs are valid UUIDs and reveal their kind', () {
    for (final kind in AlarmKind.values) {
      final id = alarmId(firstDay, kind);
      expect(
        id,
        matches(RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$')),
      );
      expect(alarmKindOf(id), kind);
    }
    expect(alarmKindOf('nonsense'), isNull);
  });
}
