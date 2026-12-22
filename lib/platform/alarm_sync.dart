import '../domain/alarm_plan.dart';
import '../domain/calendar_day.dart';
import 'alarm_engine.dart';

/// The result of comparing the plan with what the OS really holds.
class AlarmSyncReport {
  const AlarmSyncReport({
    required this.confirmed,
    required this.missing,
    required this.engine,
    required this.permission,
    this.signingExpiry,
    this.error,
  });

  /// Planned alarms the OS listed after scheduling, sorted by time.
  final List<PlannedAlarm> confirmed;

  /// Planned alarms the OS does not hold. The user must be told about these.
  final List<PlannedAlarm> missing;
  final AlarmEngineKind engine;
  final AlarmPermission permission;
  final DateTime? signingExpiry;
  final AlarmEngineException? error;

  PlannedAlarm? get nextConfirmed => confirmed.firstOrNull;

  /// The last day covered without a gap by a confirmed main alarm.
  CalendarDay? get coveredUntil {
    final gaps = missing.where((a) => a.kind == AlarmKind.main);
    final firstGap = gaps.isEmpty ? null : gaps.first.fireAt;
    CalendarDay? last;
    for (final alarm in confirmed) {
      if (firstGap != null && !alarm.fireAt.isBefore(firstGap)) break;
      if (alarm.kind == AlarmKind.main) last = alarm.day;
    }
    return last;
  }

  /// Whether the app may show the next alarm as set.
  ///
  /// False without permission, when the nearest planned alarm is missing, when
  /// it is due after the app's signature expires, and on the notification
  /// fallback, which is shown with its own "limited reliability" status.
  bool get nextIsDependable {
    final next = nextConfirmed;
    if (next == null || permission != AlarmPermission.granted) return false;
    if (engine == AlarmEngineKind.notification) return false;
    if (missing.isNotEmpty && missing.first.fireAt.isBefore(next.fireAt)) {
      return false;
    }
    final expiry = signingExpiry;
    return expiry == null || next.fireAt.isBefore(expiry);
  }
}

class AlarmSync {
  AlarmSync(this._engine);

  final AlarmEngine _engine;
  Future<void> _last = Future.value();

  /// Makes the OS match [planned]. Calls run one after another, because two
  /// overlapping syncs could cancel each other's alarms.
  Future<AlarmSyncReport> run({
    required List<PlannedAlarm> planned,
    required DateTime Function() clock,
    Set<CalendarDay> completedDays = const {},
  }) {
    final result = _last.then((_) => _run(planned, clock, completedDays));
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<AlarmSyncReport> _run(
    List<PlannedAlarm> planned,
    DateTime Function() clock,
    Set<CalendarDay> completedDays,
  ) async {
    final engine = await _engine.kind();
    final permission = await _engine.permission();
    final before = await _engine.list();
    final diff = diffAlarms(
      planned: planned,
      existing: {for (final alarm in before) alarm.id: alarm.fingerprint},
      now: clock(),
      completedDays: completedDays,
    );

    AlarmEngineException? error;
    for (final id in diff.cancel) {
      try {
        await _engine.cancel(id);
      } on AlarmEngineException catch (e) {
        error ??= e;
      }
    }
    if (permission == AlarmPermission.granted) {
      // Nearest first, so a limit costs the most distant alarms.
      for (final alarm in diff.schedule) {
        try {
          await _engine.schedule(alarm);
        } on AlarmEngineException catch (e) {
          error ??= e;
          if (e.code == AlarmEngineException.limitReached ||
              e.code == AlarmEngineException.notAuthorized) {
            break;
          }
        }
      }
    } else {
      error ??= const AlarmEngineException(AlarmEngineException.notAuthorized);
    }

    // Trust only what the OS reports now, not the calls that appeared to work.
    final held = {
      for (final alarm in await _engine.list())
        alarm.id.toLowerCase(): alarm.fingerprint,
    };
    final now = clock();
    final due = planned.where((alarm) => alarm.fireAt.isAfter(now));
    bool isHeld(PlannedAlarm alarm) => held[alarm.id] == alarm.fingerprint;
    return AlarmSyncReport(
      confirmed: due.where(isHeld).toList(),
      missing: due.where((alarm) => !isHeld(alarm)).toList(),
      engine: engine,
      permission: permission,
      signingExpiry: await _engine.signingExpiry(),
      error: error,
    );
  }
}
