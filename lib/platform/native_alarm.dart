import 'package:flutter/services.dart';

import '../domain/alarm_plan.dart';
import 'alarm_engine.dart';

/// Everything besides time and sound that native code needs in order to ring
/// without Flutter: translated text and, on Android, the expected QR code.
class AlarmPayload {
  const AlarmPayload({
    required this.labels,
    required this.rtl,
    required this.snoozeMinutes,
    this.qrPayload,
    this.actionLabel = 'awake',
  });
  final Map<String, String> labels;
  final bool rtl;
  final int snoozeMinutes;
  final String? qrPayload;

  /// Which of [labels] names the button that opens the challenge on iPhone.
  final String actionLabel;
}

enum ObjectAnswer { match, useBackup, closed }

class Reminder {
  const Reminder(this.at, this.title, this.body);
  final DateTime at;
  final String title;
  final String body;
}

class NativeAlarm implements AlarmEngine {
  NativeAlarm(this._payload, {this.onChallengeRequested}) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'challengeRequested') onChallengeRequested?.call();
    });
  }

  static const _channel = MethodChannel('fajrrise/alarm');
  final AlarmPayload Function() _payload;
  final void Function()? onChallengeRequested;

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw AlarmEngineException(e.code, e.message);
    } on MissingPluginException {
      throw AlarmEngineException('UNSUPPORTED', method);
    }
  }

  @override
  Future<AlarmEngineKind> kind() async =>
      AlarmEngineKind.values.byName((await _call<String>('engine'))!);

  static AlarmPermission _permission(String? name) => switch (name) {
    'authorized' => AlarmPermission.granted,
    'denied' => AlarmPermission.denied,
    'notDetermined' => AlarmPermission.notAsked,
    _ => AlarmPermission.unknown,
  };

  @override
  Future<AlarmPermission> permission() async =>
      _permission(await _call<String>('authorization'));

  @override
  Future<AlarmPermission> requestPermission() async =>
      _permission(await _call<String>('requestAuthorization'));

  @override
  Future<List<SystemAlarm>> list() async => [
    for (final item in await _call<List<Object?>>('list') ?? const [])
      if (item is Map)
        SystemAlarm(
          id: item['id'] as String,
          fingerprint: item['fingerprint'] as String,
          alerting: item['alerting'] as bool,
        ),
  ];

  @override
  Future<void> schedule(PlannedAlarm alarm) {
    final payload = _payload();
    return _call<void>('schedule', {
      'id': alarm.id,
      'fireAt': alarm.fireAt.millisecondsSinceEpoch,
      'fingerprint': alarm.fingerprint,
      'title': payload.labels['title'],
      'scanLabel': payload.labels[payload.actionLabel],
      'stopLabel': payload.labels['stop'],
      'soundFile': alarm.intensity == AlarmIntensity.strong
          ? 'strong.wav'
          : '${alarm.soundId}.wav',
      'vibrate': alarm.vibrate,
      'intensity': alarm.intensity.name,
      'snoozeMinutes': payload.snoozeMinutes,
      'qrPayload': payload.qrPayload ?? '',
      'rtl': payload.rtl,
      'labels': payload.labels,
    });
  }

  @override
  Future<void> cancel(String id) => _call<void>('cancel', id);

  @override
  Future<DateTime?> signingExpiry() async {
    final millis = await _call<int>('signingExpiry');
    return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  Future<List<Map<Object?, Object?>>> events() async => [
    for (final item in await _call<List<Object?>>('events') ?? const [])
      if (item is Map) item,
  ];

  Future<void> removeEvents(int count) => _call<void>('removeEvents', count);

  Future<String?> takePendingChallenge() =>
      _call<String>('takePendingChallenge');

  Future<bool> isRinging() async => await _call<bool>('isRinging') ?? false;
  Future<void> openRinging() => _call<void>('openRinging');

  Future<String?> scan({required String hint, required String noCamera}) =>
      _call<String>('scan', {'hint': hint, 'noCamera': noCamera});

  /// Opens the camera to photograph the object. True when photos were saved.
  Future<bool> setUpObject(Map<String, String> texts) async =>
      await _call<String>('objectSetup', texts) == 'saved';

  /// Watches the live camera for the object.
  Future<ObjectAnswer> matchObject(Map<String, String> texts) async =>
      switch (await _call<String>('objectMatch', texts)) {
        'match' => ObjectAnswer.match,
        'backup' => ObjectAnswer.useBackup,
        _ => ObjectAnswer.closed,
      };

  Future<void> removeObject() => _call<void>('objectRemove');

  Future<({double latitude, double longitude})> locate() async {
    final place = (await _call<Map<Object?, Object?>>('locate'))!;
    return (
      latitude: place['latitude']! as double,
      longitude: place['longitude']! as double,
    );
  }

  Future<Map<String, bool>> diagnostics() async => {
    for (final e in (await _call<Map<Object?, Object?>>(
      'diagnostics',
    ))!.entries)
      e.key! as String: e.value! as bool,
  };

  Future<void> openSettings(String which) => _call<void>('openSettings', which);

  Future<void> requestReminderPermission() =>
      _call<String>('requestReminderPermission');

  Future<void> setReminders(List<Reminder> reminders) =>
      _call<void>('setReminders', [
        for (final r in reminders)
          {'at': r.at.millisecondsSinceEpoch, 'title': r.title, 'body': r.body},
      ]);

  Future<void> startChallengeSound() =>
      _call<void>('startChallengeSound', 'strong.wav');
  Future<void> stopChallengeSound() => _call<void>('stopChallengeSound');
}
