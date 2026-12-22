import '../domain/alarm_plan.dart';

enum AlarmEngineKind {
  /// iOS 26 and later: real system alarms.
  alarmKit,

  /// Android: AlarmManager with a ringing service.
  androidAlarm,

  /// iOS before 26: notifications only. Never described as a reliable alarm.
  notification,
}

enum AlarmPermission { granted, denied, notAsked, unknown }

/// An alarm the operating system says it holds.
class SystemAlarm {
  const SystemAlarm({
    required this.id,
    required this.fingerprint,
    this.alerting = false,
  });
  final String id;
  final String fingerprint;
  final bool alerting;
}

/// Codes match the native side.
class AlarmEngineException implements Exception {
  const AlarmEngineException(this.code, [this.detail]);
  static const limitReached = 'LIMIT_REACHED';
  static const notAuthorized = 'NOT_AUTHORIZED';

  final String code;
  final String? detail;

  @override
  String toString() => 'AlarmEngineException($code, $detail)';
}

/// The boundary to native alarm code. Tests use a fake in its place.
abstract interface class AlarmEngine {
  Future<AlarmEngineKind> kind();
  Future<AlarmPermission> permission();
  Future<AlarmPermission> requestPermission();
  Future<List<SystemAlarm>> list();
  Future<void> schedule(PlannedAlarm alarm);
  Future<void> cancel(String id);

  /// When this copy of the app stops opening, or null if it does not expire.
  Future<DateTime?> signingExpiry();
}
