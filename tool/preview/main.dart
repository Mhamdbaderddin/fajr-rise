import 'dart:async';

import 'package:fajr_rise/app/controller.dart';
import 'package:fajr_rise/data/app_data.dart';
import 'package:fajr_rise/data/prayer_api.dart';
import 'package:fajr_rise/domain/alarm_plan.dart';
import 'package:fajr_rise/main.dart';
import 'package:fajr_rise/platform/alarm_engine.dart';
import 'package:fajr_rise/platform/native_alarm.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

/// A browser preview of the screens, for development only.
///
/// It uses a pretend phone and can never ring a real alarm. It is not part of
/// the app, and a banner says so on every screen.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AppStore.open();
  final controller = AppController(
    data: store.load(),
    save: store.save,
    api: PrayerApi(http.Client()),
    native: PretendPhone.new,
  );
  WidgetsBinding.instance.addObserver(controller);
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.orange,
            padding: const EdgeInsets.all(6),
            child: const Text(
              'PREVIEW: no real alarm will ring · معاينة: لن يرن أي منبه',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black, fontSize: 12),
            ),
          ),
          Expanded(child: FajrRiseApp(controller: controller)),
        ],
      ),
    ),
  );
  await controller.refresh();
}

/// Remembers alarms in memory and opens the challenge when one is due.
class PretendPhone extends NativeAlarm {
  PretendPhone(this._controller) : super(_controller.payload);
  final AppController _controller;
  final Map<String, (PlannedAlarm, Timer?)> _alarms = {};
  String? _pending;

  @override
  Future<AlarmEngineKind> kind() async => AlarmEngineKind.alarmKit;
  @override
  Future<AlarmPermission> permission() async => AlarmPermission.granted;
  @override
  Future<AlarmPermission> requestPermission() => permission();
  @override
  Future<DateTime?> signingExpiry() async => null;

  @override
  Future<List<SystemAlarm>> list() async => [
    for (final (alarm, _) in _alarms.values)
      SystemAlarm(
        id: alarm.id,
        fingerprint: alarm.fingerprint,
        alerting: false,
      ),
  ];

  @override
  Future<void> schedule(PlannedAlarm alarm) async {
    _alarms.remove(alarm.id)?.$2?.cancel();
    final wait = alarm.fireAt.difference(DateTime.now());
    _alarms[alarm.id] = (
      alarm,
      // Browsers cannot hold timers longer than about 24 days.
      wait.inDays > 20
          ? null
          : Timer(wait, () {
              _alarms.remove(alarm.id);
              _pending = alarm.id;
              unawaited(_controller.refresh());
            }),
    );
  }

  @override
  Future<void> cancel(String id) async => _alarms.remove(id)?.$2?.cancel();
  @override
  Future<List<Map<Object?, Object?>>> events() async => [];
  @override
  Future<void> removeEvents(int count) async {}
  @override
  Future<String?> takePendingChallenge() async {
    final id = _pending;
    _pending = null;
    return id;
  }

  @override
  Future<bool> isRinging() async => false;

  /// There is no scanner here, so the user's own code is always "scanned".
  @override
  Future<String?> scan({
    required String hint,
    required String noCamera,
  }) async => _controller.data.qr?.payload;
  @override
  Future<bool> setUpObject(Map<String, String> texts) async => true;
  @override
  Future<ObjectAnswer> matchObject(Map<String, String> texts) async =>
      ObjectAnswer.match;
  @override
  Future<void> removeObject() async {}
  @override
  Future<({double latitude, double longitude})> locate() async =>
      throw const AlarmEngineException('LOCATION_UNAVAILABLE');
  @override
  Future<Map<String, bool>> diagnostics() async => {
    'notifications': true,
    'camera': true,
  };
  @override
  Future<void> openSettings(String which) async {}
  @override
  Future<void> requestReminderPermission() async {}
  @override
  Future<void> setReminders(List<Reminder> reminders) async {}
  @override
  Future<void> startChallengeSound() async {}
  @override
  Future<void> stopChallengeSound() async {}
}
