import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/alarm_plan.dart';
import '../domain/calendar_day.dart';
import '../domain/challenge_method.dart';
import '../domain/qr_challenge.dart';
import '../domain/wake_stats.dart';
import 'prayer_api.dart';

/// Everything the app remembers. It stays on this phone.
class AppData {
  String language = 'ar';
  String theme = 'system';
  bool onboarded = false;

  Place? place;
  int methodId = jafariMethodId;
  int fajrOffset = 0;

  /// Minutes after midnight when the user sets Fajr by hand, otherwise null.
  int? manualFajr;

  AlarmSettings alarm = const AlarmSettings();
  int snoozeMinutes = 5;
  bool challengeEnabled = true;
  QrIdentity? qr;
  bool preferObject = false;
  ObjectTarget? object;

  ChallengeMethod get method => challengeMethod(
    enabled: challengeEnabled,
    preferObject: preferObject,
    object: object,
    hasQr: qr != null,
  );

  int sleepMinutes = 8 * 60;

  /// The user's usual bedtime in minutes after midnight, if they gave one.
  int? usualBedtime;
  int bedtimeStep = 15;
  bool bedtimeReminders = true;
  int windDownMinutes = 45;

  /// Downloaded times, by day, for [prayerKey] only.
  String prayerKey = '';
  Map<CalendarDay, int> fajr = {};
  Map<CalendarDay, int> sunrise = {};

  /// Main alarms the OS confirmed, so a morning with no answer is noticed.
  Map<CalendarDay, int> expected = {};
  Map<CalendarDay, WakeRecord> records = {};

  /// When the user went to bed before the Fajr of that day.
  Map<CalendarDay, int> bedAt = {};
  ({CalendarDay day, DateTime until})? snooze;
  DateTime? testedAt;

  Map<String, Object?> toJson() => {
    'version': 1,
    'language': language,
    'theme': theme,
    'onboarded': onboarded,
    if (place case final p?)
      'place': [p.latitude, p.longitude, p.name, p.city, p.country],
    'methodId': methodId,
    'fajrOffset': fajrOffset,
    'manualFajr': manualFajr,
    'alarm': {
      'enabled': alarm.enabled,
      'before': alarm.minutesBeforeFajr,
      'backup': alarm.backupAfterMinutes,
      'rescue': alarm.rescueAfterMinutes,
      'weekdays': alarm.weekdays.toList(),
      'sound': alarm.soundId,
      'vibrate': alarm.vibrate,
      'intensity': alarm.intensity.name,
    },
    'snoozeMinutes': snoozeMinutes,
    'qrEnabled': challengeEnabled,
    if (qr case final q?) 'qr': [q.secret, q.placeLabel],
    'preferObject': preferObject,
    if (object case final o?) 'object': [o.label, o.tested],
    'sleepMinutes': sleepMinutes,
    'usualBedtime': usualBedtime,
    'bedtimeStep': bedtimeStep,
    'bedtimeReminders': bedtimeReminders,
    'windDownMinutes': windDownMinutes,
    'prayerKey': prayerKey,
    'fajr': _days(fajr),
    'sunrise': _days(sunrise),
    'expected': _days(expected),
    'bedAt': _days(bedAt),
    if (snooze case final s?)
      'snooze': [s.day.iso, s.until.millisecondsSinceEpoch],
    'testedAt': testedAt?.millisecondsSinceEpoch,
    'records': [
      for (final r in records.values)
        {
          'day': r.day.iso,
          'fired': r.alarmFiredAt?.millisecondsSinceEpoch,
          'dismissed': r.alarmDismissedAt?.millisecondsSinceEpoch,
          'ended': r.challengeEndedAt?.millisecondsSinceEpoch,
          'outcome': r.outcome.name,
          'prayed': r.prayerConfirmedAt?.millisecondsSinceEpoch,
        },
    ],
  };

  static AppData fromJson(Map<String, dynamic> json) {
    DateTime? time(Object? millis) => millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis as int, isUtc: true);
    Map<CalendarDay, int> days(String key) => {
      for (final e in (json[key] as Map<String, dynamic>).entries)
        CalendarDay.parse(e.key): e.value as int,
    };
    final alarm = json['alarm'] as Map<String, dynamic>;
    final place = json['place'] as List?;
    final qr = json['qr'] as List?;
    final object = json['object'] as List?;
    final snooze = json['snooze'] as List?;
    return AppData()
      ..language = json['language'] as String
      ..theme = json['theme'] as String
      ..onboarded = json['onboarded'] as bool
      ..place = place == null
          ? null
          : place[3] != null
          ? Place.city(place[3] as String, place[4] as String)
          : Place.at(
              (place[0] as num).toDouble(),
              (place[1] as num).toDouble(),
              place[2] as String,
            )
      ..methodId = json['methodId'] as int
      ..fajrOffset = json['fajrOffset'] as int
      ..manualFajr = json['manualFajr'] as int?
      ..alarm = AlarmSettings(
        enabled: alarm['enabled'] as bool,
        minutesBeforeFajr: alarm['before'] as int,
        backupAfterMinutes: alarm['backup'] as int?,
        rescueAfterMinutes: alarm['rescue'] as int?,
        weekdays: (alarm['weekdays'] as List).cast<int>().toSet(),
        soundId: alarm['sound'] as String,
        vibrate: alarm['vibrate'] as bool,
        intensity: AlarmIntensity.values.byName(alarm['intensity'] as String),
      )
      ..snoozeMinutes = json['snoozeMinutes'] as int
      ..challengeEnabled = json['qrEnabled'] as bool
      ..qr = qr == null
          ? null
          : QrIdentity(secret: qr[0] as String, placeLabel: qr[1] as String)
      // Absent in data saved by the first version of the app.
      ..preferObject = json['preferObject'] as bool? ?? false
      ..object = object == null
          ? null
          : ObjectTarget(label: object[0] as String, tested: object[1] as bool)
      ..sleepMinutes = json['sleepMinutes'] as int
      ..usualBedtime = json['usualBedtime'] as int?
      ..bedtimeStep = json['bedtimeStep'] as int
      ..bedtimeReminders = json['bedtimeReminders'] as bool
      ..windDownMinutes = json['windDownMinutes'] as int
      ..prayerKey = json['prayerKey'] as String
      ..fajr = days('fajr')
      ..sunrise = days('sunrise')
      ..expected = days('expected')
      ..bedAt = days('bedAt')
      ..snooze = snooze == null
          ? null
          : (
              day: CalendarDay.parse(snooze[0] as String),
              until: time(snooze[1])!,
            )
      ..testedAt = time(json['testedAt'])
      ..records = {
        for (final r in (json['records'] as List).cast<Map<String, dynamic>>())
          CalendarDay.parse(r['day'] as String): WakeRecord(
            day: CalendarDay.parse(r['day'] as String),
            alarmFiredAt: time(r['fired']),
            alarmDismissedAt: time(r['dismissed']),
            challengeEndedAt: time(r['ended']),
            outcome: ChallengeOutcome.values.byName(r['outcome'] as String),
            prayerConfirmedAt: time(r['prayed']),
          ),
      };
  }

  static Map<String, int> _days(Map<CalendarDay, int> map) => {
    for (final e in map.entries) e.key.iso: e.value,
  };
}

class AppStore {
  AppStore(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'fajrrise.data';

  static Future<AppStore> open() async =>
      AppStore(await SharedPreferences.getInstance());

  AppData load() {
    final text = _prefs.getString(_key);
    if (text == null) return AppData();
    try {
      return AppData.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } catch (_) {
      // Keep the unreadable copy, so a bug never destroys someone's history.
      _prefs.setString('$_key.unreadable', text);
      return AppData();
    }
  }

  Future<void> save(AppData data) async {
    if (!await _prefs.setString(_key, jsonEncode(data.toJson()))) {
      throw StateError('Settings could not be saved');
    }
  }
}
