import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/app_data.dart';
import '../data/prayer_api.dart';
import '../domain/alarm_plan.dart';
import '../domain/calendar_day.dart';
import '../domain/challenge_method.dart';
import '../domain/qr_challenge.dart';
import '../domain/sleep_plan.dart';
import '../domain/wake_stats.dart';
import '../platform/alarm_engine.dart';
import '../platform/alarm_sync.dart';
import '../platform/native_alarm.dart';
import 'strings.dart';

/// Test alarms use a day of their own, so finishing a test can never cancel a
/// real alarm.
final testDay = CalendarDay(2000, 1, 1);

/// Holds the app's state and keeps the phone's alarms in step with it.
class AppController extends ChangeNotifier with WidgetsBindingObserver {
  AppController({
    required this.data,
    required Future<void> Function(AppData) save,
    required this.api,
    DateTime Function()? clock,
    NativeAlarm Function(AppController)? native,
  }) : _save = save,
       now = clock ?? DateTime.now {
    this.native =
        native?.call(this) ??
        NativeAlarm(payload, onChallengeRequested: refresh);
    _sync = AlarmSync(this.native);
  }

  final AppData data;
  final Future<void> Function(AppData) _save;
  final PrayerApi api;
  final DateTime Function() now;
  late final NativeAlarm native;
  late final AlarmSync _sync;

  AlarmSyncReport? report;

  /// Set when saved prayer times are running out and could not be renewed.
  PrayerApiProblem? prayerProblem;

  /// Set when something unexpected stopped the alarm check.
  String? failure;

  /// The challenge the user should see now.
  CalendarDay? challengeDay;

  /// Set when Android's own alarm screen just finished the challenge, so the
  /// app continues with the morning routine.
  CalendarDay? routineDay;

  Future<void> _last = Future.value();

  Strings get s => Strings(data.language);

  // ---- Prayer times ----

  Map<CalendarDay, DateTime> get fajrByDay {
    final manual = data.manualFajr;
    if (manual != null) {
      final today = CalendarDay.of(now());
      return {
        for (var i = -1; i < 40; i++)
          // Local time, so the clock time stays the same over DST changes.
          today.addDays(i): DateTime(
            today.year,
            today.month,
            today.day + i,
            manual ~/ 60,
            manual % 60,
          ),
      };
    }
    return {
      for (final e in data.fajr.entries)
        e.key: DateTime.fromMillisecondsSinceEpoch(e.value)
            .add(Duration(minutes: data.fajrOffset)),
    };
  }

  ({CalendarDay day, DateTime at})? get nextFajr {
    final t = now();
    final all = fajrByDay;
    for (final day in all.keys.toList()..sort()) {
      if (all[day]!.isAfter(t)) return (day: day, at: all[day]!);
    }
    return null;
  }

  DateTime? get todaysFajr => fajrByDay[CalendarDay.of(now())];

  /// The end of the time for Fajr: sunrise, or 90 minutes later if unknown.
  DateTime fajrEnds(CalendarDay day, DateTime alarmAt) {
    final sunrise = data.sunrise[day];
    return data.manualFajr == null && sunrise != null
        ? DateTime.fromMillisecondsSinceEpoch(sunrise)
        : alarmAt.add(const Duration(minutes: 90));
  }

  String _keyFor(Place place) =>
      '${place.query.values.join(',')},${data.methodId}';

  /// Saves three months, so the alarm works offline for a long time.
  Future<void> _ensurePrayerTimes() async {
    final place = data.place;
    if (data.manualFajr != null || place == null) {
      prayerProblem = null;
      return;
    }
    final key = _keyFor(place);
    final today = CalendarDay.of(now());
    final fresh = key != data.prayerKey;
    final fajr = fresh ? <CalendarDay, int>{} : data.fajr;
    final sunrise = fresh ? <CalendarDay, int>{} : data.sunrise;
    PrayerApiProblem? problem;
    for (var i = 0; i < 3; i++) {
      final first = CalendarDay(today.year, today.month + i, 1);
      final last = CalendarDay(first.year, first.month + 1, 0);
      if (fajr.containsKey(last)) continue;
      try {
        final month = await api.month(
          place,
          year: first.year,
          month: first.month,
          methodId: data.methodId,
        );
        for (final day in month.days) {
          fajr[day.day] = day.fajr.millisecondsSinceEpoch;
          sunrise[day.day] = day.sunrise.millisecondsSinceEpoch;
        }
      } on PrayerApiException catch (e) {
        problem = e.problem;
        break;
      }
    }
    // Times for another place or method would be wrong, so they are dropped
    // even when the new ones could not be downloaded.
    data
      ..prayerKey = key
      ..fajr = fajr
      ..sunrise = sunrise;
    final old = today.addDays(-40);
    fajr.removeWhere((day, _) => day.compareTo(old) < 0);
    sunrise.removeWhere((day, _) => day.compareTo(old) < 0);
    final enough = fajr.containsKey(today.addDays(14));
    prayerProblem = enough ? null : problem;
  }

  // ---- Alarms ----

  AlarmSettings get _settings {
    final a = data.alarm;
    return AlarmSettings(
      enabled: a.enabled && data.onboarded,
      minutesBeforeFajr: a.minutesBeforeFajr,
      backupAfterMinutes: a.backupAfterMinutes,
      rescueAfterMinutes: a.rescueAfterMinutes,
      weekdays: a.weekdays,
      soundId: a.soundId,
      vibrate: a.vibrate,
      intensity: a.intensity,
      configTag: _tag,
    );
  }

  String get _tag => _hash(
    '${data.language}/${data.snoozeMinutes}/'
    '${data.challengeEnabled ? data.qr?.payload : ''}/${data.method.name}',
  );

  /// A stable short hash (FNV-1a). It only detects changes.
  static String _hash(String text) {
    var h = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      h = ((h ^ unit) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16);
  }

  AlarmPayload payload() => AlarmPayload(
    labels: s.alarmLabels,
    rtl: s.isArabic,
    snoozeMinutes: data.snoozeMinutes,
    qrPayload: data.challengeEnabled ? data.qr?.payload : null,
    actionLabel: switch (data.method) {
      ChallengeMethod.none => 'awake',
      ChallengeMethod.qr => 'scan',
      ChallengeMethod.object => 'camera',
    },
  );

  Set<CalendarDay> get _finishedDays => {
    for (final r in data.records.values)
      if (r.isFinished) r.day,
  };

  List<PlannedAlarm> get plan => planAlarms(
    settings: _settings,
    fajrByDay: fajrByDay,
    now: now(),
    completedDays: _finishedDays,
    snooze: data.snooze,
  );

  /// Brings everything up to date. Calls run one after another.
  Future<void> refresh() {
    final run = _last.then((_) => _refresh());
    _last = run;
    return run;
  }

  Future<void> _refresh() async {
    try {
      await _readEvents();
      await _ensurePrayerTimes();
      _closeOldMornings();
      final result = await _sync.run(
        planned: plan,
        clock: now,
        completedDays: _finishedDays,
      );
      report = result;
      _rememberExpected(result);
      await _findChallenge();
      await _save(data);
      failure = null;
    } on Object catch (e) {
      // Never keep showing an older, possibly wrong "alarm is set" status.
      report = null;
      failure = '$e';
    }
    notifyListeners();
    try {
      await native.setReminders(_reminders());
    } on AlarmEngineException {
      // Bedtime reminders are optional and must not affect the alarm status.
    }
  }

  Future<void> _readEvents() async {
    final events = await native.events();
    if (events.isEmpty) return;
    for (final event in events) {
      _apply(event);
    }
    await _save(data);
    // Only now is it safe for the native side to forget them.
    await native.removeEvents(events.length);
  }

  void _apply(Map<Object?, Object?> event) {
    final day = alarmDayOf(event['alarmId']! as String);
    if (day == null) return;
    final at = DateTime.fromMillisecondsSinceEpoch(event['at']! as int);
    final type = event['type']! as String;
    if (day == testDay) {
      if (type != 'fired' && type != 'timedOut') data.testedAt = at;
      return;
    }
    final record = data.records[day] ?? WakeRecord(day: day);
    WakeRecord finish(ChallengeOutcome outcome) => record.isFinished
        ? record
        : record.copyWith(
            alarmFiredAt: record.alarmFiredAt ?? _expectedAt(day),
            challengeEndedAt: at,
            outcome: outcome,
          );
    switch (type) {
      case 'fired':
        // The backup firing later must not move the start time.
        if (record.alarmFiredAt == null) {
          data.records[day] = record.copyWith(alarmFiredAt: at);
        }
      case 'dismissed':
        data.records[day] = record.copyWith(alarmDismissedAt: at);
      case 'snoozed':
        data.snooze = (
          day: day,
          until: DateTime.fromMillisecondsSinceEpoch(event['until']! as int),
        );
      case 'qrCompleted':
        data.records[day] = finish(ChallengeOutcome.qrCompleted);
        if (now().difference(at) < const Duration(minutes: 30)) {
          routineDay = day;
        }
      case 'confirmedWithoutQr':
        data.records[day] = finish(ChallengeOutcome.confirmedWithoutQr);
      case 'overridden':
        data.records[day] = finish(ChallengeOutcome.overridden);
    }
  }

  DateTime? _expectedAt(CalendarDay day) {
    final millis = data.expected[day];
    return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  void _rememberExpected(AlarmSyncReport result) {
    final t = now().millisecondsSinceEpoch;
    data.expected.removeWhere((_, at) => at > t);
    for (final alarm in result.confirmed) {
      if (alarm.kind == AlarmKind.main) {
        data.expected[alarm.day] = alarm.fireAt.millisecondsSinceEpoch;
      }
    }
  }

  /// A morning whose Fajr time has ended without an answer counts as missed.
  void _closeOldMornings() {
    for (final day in data.expected.keys.toList()) {
      final at = _expectedAt(day)!;
      final record = data.records[day] ?? WakeRecord(day: day);
      if (!record.isFinished && !now().isAfter(fajrEnds(day, at))) continue;
      if (!record.isFinished) {
        data.records[day] = record.copyWith(
          alarmFiredAt: record.alarmFiredAt ?? at,
          outcome: ChallengeOutcome.missed,
        );
      }
      data.expected.remove(day);
    }
    if (data.snooze case final z? when !z.until.isAfter(now())) {
      data.snooze = null;
    }
  }

  Future<void> _findChallenge() async {
    final pending = await native.takePendingChallenge();
    if (pending != null) {
      final day = alarmDayOf(pending);
      if (day != null && !(data.records[day]?.isFinished ?? false)) {
        challengeDay = day;
        return;
      }
    }
    if (challengeDay == testDay) return;
    challengeDay = null;
    for (final e in data.expected.entries) {
      // During a snooze the phone stays quiet until the snooze alarm rings.
      if (data.snooze?.day == e.key) continue;
      if (e.value <= now().millisecondsSinceEpoch) challengeDay = e.key;
    }
  }

  Future<AlarmPermission> requestPermission() async {
    final result = await native.requestPermission();
    await refresh();
    return result;
  }

  /// Schedules a real alarm one minute ahead and checks that the OS holds it.
  Future<bool> startTest() async {
    final alarm = PlannedAlarm(
      day: testDay,
      kind: AlarmKind.test,
      fireAt: now().add(const Duration(minutes: 1)),
      soundId: data.alarm.soundId,
      vibrate: data.alarm.vibrate,
      intensity: data.alarm.intensity,
      configTag: _tag,
    );
    await native.schedule(alarm);
    return (await native.list()).any(
      (held) => held.id.toLowerCase() == alarm.id,
    );
  }

  // ---- Challenge and prayer ----

  Future<QrScanResult?> scanCode() async {
    final text = await native.scan(
      hint: s.t('scanHint'),
      noCamera: s.t('noCamera'),
    );
    return text == null ? null : data.qr?.check(text);
  }

  /// Android has no camera matching yet, so it is not offered there.
  bool get objectSupported =>
      report != null && report!.engine != AlarmEngineKind.androidAlarm;

  Map<String, String> _cameraTexts({required bool withBackup}) => {
    'hint': s.f('objectHint', data.object?.label ?? ''),
    'noCamera': s.t('noCamera'),
    'missing': s.t('objectMissing'),
    'light': s.t('cameraLight'),
    'take': s.t('takePhoto'),
    'objectStep': s.t('objectStep'),
    'bedStep': s.t('bedStep'),
    'tooSimilar': s.t('objectTooSimilar'),
    'saveFailed': s.t('objectSaveFailed'),
    if (withBackup && data.qr != null) 'backup': s.t('useQr'),
  };

  /// New photos always need a new test before the alarm relies on them.
  Future<bool> photographObject() async {
    if (!await native.setUpObject(_cameraTexts(withBackup: false))) {
      return false;
    }
    await change(
      (d) => d.object = ObjectTarget(
        label: d.object?.label ?? s.t('objectDefault'),
      ),
    );
    return true;
  }

  Future<bool> testObject() async {
    final answer = await native.matchObject(_cameraTexts(withBackup: false));
    if (answer != ObjectAnswer.match) return false;
    await change(
      (d) => d.object = ObjectTarget(label: d.object!.label, tested: true),
    );
    return true;
  }

  Future<void> deleteObject() async {
    await native.removeObject();
    await change(
      (d) => d
        ..object = null
        ..preferObject = false,
    );
  }

  Future<ObjectAnswer> findObject() =>
      native.matchObject(_cameraTexts(withBackup: true));

  Future<void> finishChallenge(
    CalendarDay day,
    ChallengeOutcome outcome,
  ) async {
    challengeDay = null;
    if (day == testDay) {
      data.testedAt = now();
    } else {
      final record = data.records[day] ?? WakeRecord(day: day);
      if (!record.isFinished) {
        data.records[day] = record.copyWith(
          alarmFiredAt: record.alarmFiredAt ?? _expectedAt(day),
          challengeEndedAt: now(),
          outcome: outcome,
        );
      }
    }
    await _save(data);
    await refresh();
  }

  Future<bool> snooze(CalendarDay day) async {
    final until = now().add(Duration(minutes: data.snoozeMinutes));
    data.snooze = (day: day, until: until);
    await refresh();
    // Only say yes if the phone really holds the snooze alarm.
    return report?.confirmed.any((a) => a.kind == AlarmKind.snooze) ?? false;
  }

  Future<void> confirmPrayer(CalendarDay day) async {
    final record = data.records[day] ?? WakeRecord(day: day);
    data.records[day] = record.copyWith(prayerConfirmedAt: now());
    await _save(data);
    notifyListeners();
  }

  WakeStats get stats => WakeStats.from(data.records.values);

  // ---- Sleep ----

  /// The next main alarm, whether planned or already confirmed.
  PlannedAlarm? get nextWake {
    for (final alarm in plan) {
      if (alarm.kind == AlarmKind.main) return alarm;
    }
    return null;
  }

  DateTime? bedtimeGoal(PlannedAlarm wake) => recommendedBedtime(
    wake.fireAt,
    Duration(minutes: data.sleepMinutes),
  ).toLocal();

  /// Tonight's suggested bedtime, moving gradually from the usual one.
  DateTime? get bedtime {
    final wake = nextWake;
    if (wake == null) return null;
    final goal = bedtimeGoal(wake)!;
    final usual = data.usualBedtime;
    if (usual == null) return goal;
    // Of the usual bedtimes around that night, take the one nearest the goal.
    DateTime at(int shift) => DateTime(
      goal.year,
      goal.month,
      goal.day + shift,
      usual ~/ 60,
      usual % 60,
    );
    final nearest = [at(-1), at(0), at(1)].reduce(
      (a, b) => a.difference(goal).abs() <= b.difference(goal).abs() ? a : b,
    );
    return gradualBedtime(
      usual: nearest,
      goal: goal,
      step: Duration(minutes: data.bedtimeStep),
    );
  }

  Future<void> goToBed() async {
    final wake = nextWake;
    if (wake == null) return;
    final target = bedtime!;
    data.bedAt[wake.day] = now().millisecondsSinceEpoch;
    // Take the next small step only on nights the user actually follows it.
    if (data.usualBedtime != null) {
      data.usualBedtime = target.hour * 60 + target.minute;
    }
    await _save(data);
    notifyListeners();
  }

  /// From "going to bed" to finishing the challenge.
  Duration? sleptBefore(CalendarDay day) {
    final bed = data.bedAt[day];
    final woke = data.records[day]?.challengeEndedAt;
    if (bed == null || woke == null) return null;
    final slept = woke.difference(DateTime.fromMillisecondsSinceEpoch(bed));
    return slept.isNegative ? null : slept;
  }

  List<Reminder> _reminders() {
    final list = <Reminder>[];
    final t = now();
    void add(DateTime at, String title, String body) {
      if (at.isAfter(t)) list.add(Reminder(at, s.t(title), s.t(body)));
    }

    if (data.bedtimeReminders) {
      final mains = plan.where((a) => a.kind == AlarmKind.main).take(7);
      for (final (index, wake) in mains.indexed) {
        final bed = index == 0 ? bedtime! : bedtimeGoal(wake)!;
        add(
          bed.subtract(Duration(minutes: data.windDownMinutes)),
          'windDownTitle',
          'windDownBody',
        );
        add(bed, 'bedtimeTitle', 'bedtimeBody');
      }
    }
    final covered = report?.coveredUntil;
    if (covered != null) {
      add(
        DateTime(covered.year, covered.month, covered.day - 2, 18),
        'openAppTitle',
        'openAppBody',
      );
    }
    if (report?.signingExpiry case final expiry?) {
      add(
        expiry.subtract(const Duration(days: 2)),
        'expiryTitle',
        'expiryBody',
      );
    }
    return list;
  }

  // ---- Changes ----

  /// Applies a change, saves it and reschedules the alarms.
  Future<void> change(void Function(AppData data) edit) async {
    edit(data);
    notifyListeners();
    await _save(data);
    await refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }
}

/// Gives widgets access to the controller and rebuilds them on changes.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
