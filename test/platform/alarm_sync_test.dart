import 'package:fajr_rise/domain/alarm_plan.dart';
import 'package:fajr_rise/domain/calendar_day.dart';
import 'package:fajr_rise/platform/alarm_engine.dart';
import 'package:fajr_rise/platform/alarm_sync.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeEngine implements AlarmEngine {
  final Map<String, String> held = {};
  final List<String> calls = [];
  AlarmEngineKind engineKind = AlarmEngineKind.alarmKit;
  AlarmPermission state = AlarmPermission.granted;
  DateTime? expiry;
  int limit = 1000;

  /// Accepts alarms without keeping them, like a silent OS failure.
  bool dropSilently = false;

  @override
  Future<AlarmEngineKind> kind() async => engineKind;
  @override
  Future<AlarmPermission> permission() async => state;
  @override
  Future<AlarmPermission> requestPermission() async => state;
  @override
  Future<DateTime?> signingExpiry() async => expiry;
  @override
  Future<List<SystemAlarm>> list() async => [
    for (final e in held.entries)
      SystemAlarm(id: e.key.toUpperCase(), fingerprint: e.value),
  ];
  @override
  Future<void> cancel(String id) async {
    calls.add('cancel');
    held.remove(id);
  }

  @override
  Future<void> schedule(PlannedAlarm alarm) async {
    calls.add('schedule');
    if (held.length >= limit) {
      throw const AlarmEngineException(AlarmEngineException.limitReached);
    }
    if (!dropSilently) held[alarm.id] = alarm.fingerprint;
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 21, 20);
  final day = CalendarDay(2026, 12, 22);
  final plan = planAlarms(
    settings: const AlarmSettings(),
    fajrByDay: {
      for (var i = 0; i < 3; i++)
        day.addDays(i): DateTime.utc(2026, 12, 22 + i, 3, 20),
    },
    now: now,
  );
  late FakeEngine engine;
  late AlarmSync sync;
  setUp(() {
    engine = FakeEngine();
    sync = AlarmSync(engine);
  });
  Future<AlarmSyncReport> run() => sync.run(planned: plan, clock: () => now);

  test('confirms alarms, and a second sync touches nothing', () async {
    final report = await run();
    expect(report.confirmed, hasLength(9));
    expect(report.missing, isEmpty);
    expect(report.nextIsDependable, isTrue);
    expect(report.coveredUntil, day.addDays(2));
    engine.calls.clear();
    await run();
    expect(engine.calls, isEmpty);
  });

  test('overlapping syncs do not duplicate work', () async {
    await Future.wait([run(), run(), run()]);
    expect(engine.calls, hasLength(9));
    expect(engine.held, hasLength(9));
  });

  test('never claims success when the OS did not keep the alarm', () async {
    engine.dropSilently = true;
    final report = await run();
    expect(report.confirmed, isEmpty);
    expect(report.missing, hasLength(9));
    expect(report.nextIsDependable, isFalse);
  });

  test('without permission nothing is scheduled or claimed', () async {
    engine.state = AlarmPermission.denied;
    final report = await run();
    expect(engine.calls, isEmpty);
    expect(report.nextIsDependable, isFalse);
    expect(report.error!.code, AlarmEngineException.notAuthorized);
  });

  test('permission revoked later is noticed', () async {
    await run();
    engine.state = AlarmPermission.denied;
    expect((await run()).nextIsDependable, isFalse);
  });

  test(
    'a system limit keeps the nearest alarms and reports the rest',
    () async {
      engine.limit = 4;
      final report = await run();
      expect(report.confirmed, plan.take(4));
      expect(report.missing, hasLength(5));
      expect(report.nextIsDependable, isTrue);
      expect(report.coveredUntil, day.addDays(1));
    },
  );

  test('an alarm after the signature expires is not dependable', () async {
    engine.expiry = plan.first.fireAt.subtract(const Duration(minutes: 1));
    expect((await run()).nextIsDependable, isFalse);
  });

  test('the notification fallback is never called dependable', () async {
    engine.engineKind = AlarmEngineKind.notification;
    expect((await run()).nextIsDependable, isFalse);
  });
}
