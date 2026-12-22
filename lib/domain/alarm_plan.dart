import 'calendar_day.dart';

enum AlarmKind {
  main(1),
  backup(2),
  rescue(3),
  snooze(4),
  test(9);

  const AlarmKind(this.code);
  final int code;
}

enum AlarmIntensity { gentle, progressive, strong }

/// User settings that affect which alarms exist and how they sound.
class AlarmSettings {
  const AlarmSettings({
    this.enabled = true,
    this.minutesBeforeFajr = 10,
    this.backupAfterMinutes = 3,
    this.rescueAfterMinutes = 8,
    this.weekdays = const {1, 2, 3, 4, 5, 6, 7},
    this.soundId = 'dawn',
    this.vibrate = true,
    this.intensity = AlarmIntensity.progressive,
    this.configTag = '',
  });

  final bool enabled;
  final int minutesBeforeFajr;

  /// Minutes after the main alarm, or null when switched off.
  final int? backupAfterMinutes;
  final int? rescueAfterMinutes;

  /// 1 = Monday … 7 = Sunday. Refers to the date of Fajr itself.
  final Set<int> weekdays;
  final String soundId;
  final bool vibrate;
  final AlarmIntensity intensity;

  /// Changes when anything else stored with an alarm changes, such as the QR
  /// code or the language, so that already scheduled alarms are replaced.
  final String configTag;
}

/// One alarm the operating system should hold.
class PlannedAlarm {
  PlannedAlarm({
    required this.day,
    required this.kind,
    required DateTime fireAt,
    required this.soundId,
    required this.vibrate,
    required this.intensity,
    this.configTag = '',
  }) : fireAt = fireAt.toUtc();

  /// The date of the Fajr this alarm belongs to.
  final CalendarDay day;
  final AlarmKind kind;
  final DateTime fireAt;
  final String soundId;
  final bool vibrate;
  final AlarmIntensity intensity;
  final String configTag;

  String get id => alarmId(day, kind);

  /// Changes whenever the OS copy would have to be replaced.
  String get fingerprint =>
      '${fireAt.millisecondsSinceEpoch}|$soundId|'
      '$vibrate|${intensity.name}|$configTag';

  @override
  String toString() => '${kind.name}@$day ${fireAt.toIso8601String()}';
}

const _idPrefix = 'f4a14153-0000-4000-8000-';

/// The same day and kind always give the same ID, so scheduling twice replaces
/// an alarm instead of duplicating it. AlarmKit requires the UUID format.
String alarmId(CalendarDay day, AlarmKind kind) =>
    '$_idPrefix${day.iso.replaceAll('-', '')}'
    '${kind.code.toString().padLeft(4, '0')}';

/// The kind encoded in [id], or null if FajrRise did not create it.
AlarmKind? alarmKindOf(String id) {
  // iOS reports UUIDs in upper case.
  final lower = id.toLowerCase();
  if (!lower.startsWith(_idPrefix) || lower.length != 36) return null;
  final code = int.tryParse(lower.substring(32));
  for (final kind in AlarmKind.values) {
    if (kind.code == code) return kind;
  }
  return null;
}

/// The day encoded in one of our own IDs, or null for any other ID.
CalendarDay? alarmDayOf(String id) {
  if (alarmKindOf(id) == null) return null;
  final d = id.substring(24, 32);
  try {
    return CalendarDay.parse(
      '${d.substring(0, 4)}-${d.substring(4, 6)}-${d.substring(6)}',
    );
  } on FormatException {
    return null;
  }
}

/// Works out every alarm that should exist after [now].
///
/// [fajrByDay] holds the adjusted Fajr instants. Days without an entry get no
/// alarm: a missing prayer time is reported to the user, never guessed.
/// Days in [completedDays] have passed the QR challenge, so their remaining
/// alarms are dropped.
///
/// AlarmKit limits the number of alarms but does not document the limit. Above
/// [maxAlarms], the backup and rescue alarms furthest away are left out first,
/// so every covered day keeps its main alarm for as long as possible.
List<PlannedAlarm> planAlarms({
  required AlarmSettings settings,
  required Map<CalendarDay, DateTime> fajrByDay,
  required DateTime now,
  Set<CalendarDay> completedDays = const {},
  ({CalendarDay day, DateTime until})? snooze,
  int maxDays = 14,
  int maxAlarms = 30,
}) {
  if (!settings.enabled) return const [];

  PlannedAlarm build(CalendarDay day, AlarmKind kind, DateTime at) =>
      PlannedAlarm(
        day: day,
        kind: kind,
        fireAt: at,
        soundId: settings.soundId,
        vibrate: settings.vibrate,
        // Later alarms mean the first one did not work, so they are stronger.
        intensity: kind == AlarmKind.main
            ? settings.intensity
            : AlarmIntensity.strong,
        configTag: settings.configTag,
      );

  final result = <PlannedAlarm>[];
  var daysUsed = 0;
  for (final day in fajrByDay.keys.toList()..sort()) {
    if (daysUsed == maxDays) break;
    if (!settings.weekdays.contains(day.weekday)) continue;
    if (completedDays.contains(day)) continue;

    final wake = fajrByDay[day]!.toUtc().subtract(
      Duration(minutes: settings.minutesBeforeFajr),
    );
    final backup = settings.backupAfterMinutes;
    final rescue = settings.rescueAfterMinutes;
    final upcoming = [
      build(day, AlarmKind.main, wake),
      if (backup != null)
        build(day, AlarmKind.backup, wake.add(Duration(minutes: backup))),
      if (rescue != null)
        build(day, AlarmKind.rescue, wake.add(Duration(minutes: rescue))),
    ].where((alarm) => alarm.fireAt.isAfter(now)).toList();

    if (upcoming.isEmpty) continue;
    result.addAll(upcoming);
    daysUsed++;
  }

  if (snooze != null &&
      snooze.until.isAfter(now) &&
      !completedDays.contains(snooze.day)) {
    result.add(build(snooze.day, AlarmKind.snooze, snooze.until));
  }
  result.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  while (result.length > maxAlarms) {
    final extra = result.lastIndexWhere(
      (a) => a.kind == AlarmKind.backup || a.kind == AlarmKind.rescue,
    );
    result.removeAt(extra >= 0 ? extra : result.length - 1);
  }
  return result;
}

/// The changes that turn what the OS holds into what was planned.
class AlarmDiff {
  const AlarmDiff({required this.cancel, required this.schedule});
  final List<String> cancel;
  final List<PlannedAlarm> schedule;
  bool get isEmpty => cancel.isEmpty && schedule.isEmpty;
}

/// [existing] maps the IDs reported by the OS to their fingerprints.
///
/// Test alarms are left alone, and so are IDs that FajrRise did not create.
/// An alarm whose time has come may be ringing right now, so opening the app
/// must not cancel it. Only passing that day's challenge does.
AlarmDiff diffAlarms({
  required List<PlannedAlarm> planned,
  required Map<String, String> existing,
  required DateTime now,
  Set<CalendarDay> completedDays = const {},
}) {
  final current = {
    for (final entry in existing.entries) entry.key.toLowerCase(): entry.value,
  };
  final wantedIds = {for (final alarm in planned) alarm.id};
  final completedPrefixes = {
    for (final day in completedDays)
      alarmId(day, AlarmKind.main).substring(0, 32),
  };

  bool mayBeRinging(String id, String fingerprint) {
    final millis = int.tryParse(fingerprint.split('|').first);
    return millis != null &&
        millis <= now.millisecondsSinceEpoch &&
        !completedPrefixes.contains(id.substring(0, 32));
  }

  return AlarmDiff(
    cancel: [
      for (final MapEntry(key: id, value: fingerprint) in current.entries)
        if (!wantedIds.contains(id) &&
            alarmKindOf(id) != null &&
            alarmKindOf(id) != AlarmKind.test &&
            !mayBeRinging(id, fingerprint))
          id,
    ],
    schedule: [
      for (final alarm in planned)
        if (current[alarm.id] != alarm.fingerprint) alarm,
    ],
  );
}
