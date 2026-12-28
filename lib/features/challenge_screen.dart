import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../app/theme.dart';
import '../app/widgets.dart';
import '../domain/calendar_day.dart';
import '../domain/challenge_method.dart';
import '../domain/qr_challenge.dart';
import '../domain/wake_stats.dart';
import '../platform/alarm_engine.dart';
import '../platform/native_alarm.dart';
import 'routine_screen.dart';

/// The wake-up challenge. It ends with a scan or the emergency option only.
class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key, required this.day});
  final CalendarDay day;

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  late final AppController c;
  String? _message;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    c = AppScope.of(context);
    unawaited(_sound(true));
  }

  @override
  void dispose() {
    unawaited(_sound(false));
    super.dispose();
  }

  /// iPhone only: the system alarm has stopped, so the app keeps ringing.
  Future<void> _sound(bool on) async {
    if (c.report?.engine == AlarmEngineKind.androidAlarm) return;
    try {
      await (on
          ? c.native.startChallengeSound()
          : c.native.stopChallengeSound());
    } on AlarmEngineException {
      // The backup and rescue alarms are still set and do not need this sound.
    }
  }

  Future<void> _scan() async {
    try {
      final result = await c.scanCode();
      if (!mounted || result == null) return;
      if (result == QrScanResult.match) {
        await _finish(ChallengeOutcome.qrCompleted);
      } else {
        setState(
          () => _message = c.s.t(
            result == QrScanResult.unrelatedCode ? 'wrongCode' : 'oldCode',
          ),
        );
      }
    } on AlarmEngineException catch (e) {
      if (mounted) setState(() => _message = c.s.f('error', e.code));
    }
  }

  Future<void> _findObject() async {
    try {
      switch (await c.findObject()) {
        case ObjectAnswer.match:
          if (mounted) await _finish(ChallengeOutcome.objectCompleted);
        case ObjectAnswer.useBackup:
          if (mounted) await _scan();
        case ObjectAnswer.closed:
          break;
      }
    } on AlarmEngineException catch (e) {
      if (mounted) setState(() => _message = c.s.f('error', e.code));
    }
  }

  Future<void> _finish(ChallengeOutcome outcome) async {
    await _sound(false);
    await c.finishChallenge(widget.day, outcome);
    if (!mounted) return;
    if (widget.day == testDay) {
      say(context, c.s.t('testDone'));
      Navigator.pop(context);
    } else {
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => RoutineScreen(day: widget.day)),
      );
    }
  }

  Future<void> _emergency() async {
    final s = c.s;
    if (!await ask(context, s, s.t('emergencyAsk')) || !mounted) return;
    if (!await ask(context, s, s.t('emergencyConfirm')) || !mounted) return;
    await _finish(ChallengeOutcome.overridden);
  }

  Future<void> _snooze() async {
    final done = await c.snooze(widget.day);
    if (!mounted) return;
    if (!done) return setState(() => _message = c.s.t('snoozeFailed'));
    say(context, c.s.t('snoozed'));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final (title, place, icon, action, press) = switch (c.data.method) {
      ChallengeMethod.none => (
        'alarmTitle',
        null,
        Icons.check,
        'iAmAwake',
        () => _finish(ChallengeOutcome.confirmedWithoutQr),
      ),
      ChallengeMethod.qr => (
        'challengeTitle',
        c.data.qr!.placeLabel,
        Icons.qr_code_scanner,
        'scan',
        _scan,
      ),
      ChallengeMethod.object => (
        'objectTitle',
        c.data.object!.label,
        Icons.photo_camera,
        'openCamera',
        _findObject,
      ),
    };
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: navy,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.wb_twilight, color: gold, size: 72),
                const SizedBox(height: 24),
                Text(
                  s.t(title),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 28),
                ),
                const SizedBox(height: 8),
                Text(
                  _message ??
                      switch (c.data.method) {
                        ChallengeMethod.none => '',
                        ChallengeMethod.qr => s.f('challengeAt', place!),
                        ChallengeMethod.object => place!,
                      },
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: gold, fontSize: 18),
                ),
                const SizedBox(height: 40),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: gold,
                    foregroundColor: navy,
                    minimumSize: const Size.fromHeight(64),
                  ),
                  icon: Icon(icon),
                  label: Text(
                    s.t(action),
                    style: const TextStyle(fontSize: 20),
                  ),
                  onPressed: press,
                ),
                const SizedBox(height: 16),
                if (widget.day != testDay && c.data.snooze == null)
                  TextButton(
                    onPressed: _snooze,
                    child: Text(
                      s.t('snooze'),
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                TextButton(
                  onPressed: _emergency,
                  child: Text(
                    s.t('emergency'),
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
