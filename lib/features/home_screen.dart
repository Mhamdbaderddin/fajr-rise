import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../app/theme.dart';
import '../app/widgets.dart';
import '../domain/challenge_method.dart';
import 'alarm_screen.dart';
import 'challenge_screen.dart';
import 'diagnostics_screen.dart';
import 'prayer_screen.dart';
import 'qr_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s;
    final hour = c.now().hour;
    final today = c.todaysFajr;
    final bed = c.bedtime;
    final covered = c.report?.coveredUntil;
    final status = alarmStatus(context, c);
    final colors = Theme.of(context).colorScheme;
    final (icon, color) = switch (status.health) {
      AlarmHealth.ready => (Icons.check_circle, emerald),
      AlarmHealth.limited => (Icons.warning_amber, Colors.orange),
      AlarmHealth.problem => (Icons.error, colors.error),
      AlarmHealth.off => (Icons.alarm_off, colors.outline),
      AlarmHealth.checking => (Icons.hourglass_empty, colors.outline),
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(
          s.t(
            hour < 4
                ? 'greetNight'
                : hour < 12
                ? 'greetMorning'
                : 'greetEvening',
          ),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        const _Countdown(),
        if (c.challengeDay case final day?)
          Card(
            color: colors.primaryContainer,
            child: ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: Text(s.t('challengeWaiting')),
              onTap: () => open(context, ChallengeScreen(day: day)),
            ),
          ),
        Card(
          child: ListTile(
            leading: Icon(icon, color: color),
            title: Text(status.title),
            subtitle: Text(
              [
                if (status.detail.isNotEmpty) status.detail,
                if (covered != null && status.health == AlarmHealth.ready)
                  s.f(
                    'coveredUntil',
                    dateText(
                      context,
                      DateTime(covered.year, covered.month, covered.day),
                    ),
                  ),
              ].join('\n'),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => open(
              context,
              status.health == AlarmHealth.off
                  ? const AlarmScreen()
                  : const DiagnosticsScreen(),
            ),
          ),
        ),
        if (c.prayerProblem != null)
          Card(
            child: ListTile(
              leading: Icon(Icons.cloud_off, color: colors.error),
              title: Text(s.t('offlineWarning')),
              onTap: c.refresh,
            ),
          ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.wb_twilight),
                title: Text('${s.t('prayerTimes')} · ${s.t('todayFajr')}'),
                trailing: Text(
                  today == null ? '—' : clockText(context, today),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                onTap: () => open(context, const PrayerScreen()),
              ),
              ListTile(
                leading: const Icon(Icons.alarm),
                title: Text(s.t('alarm')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => open(context, const AlarmScreen()),
              ),
              ListTile(
                leading: const Icon(Icons.bedtime_outlined),
                title: Text(s.t('bedtime')),
                trailing: Text(
                  bed == null ? '—' : clockText(context, bed),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.qr_code),
                title: Text(s.t('qrChallenge')),
                subtitle: Text(
                  !c.data.challengeEnabled
                      ? s.t('off')
                      : switch (c.data.method) {
                          ChallengeMethod.none => s.t('qrMissing'),
                          ChallengeMethod.qr => s.f(
                            'qrReady',
                            c.data.qr!.placeLabel,
                          ),
                          ChallengeMethod.object => s.f(
                            'qrReady',
                            c.data.object!.label,
                          ),
                        },
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => open(context, const QrScreen()),
              ),
              ListTile(
                leading: const Icon(Icons.local_fire_department_outlined),
                title: Text(s.t('streak')),
                trailing: Text(
                  s.f('nDays', c.stats.currentStreak),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Countdown extends StatefulWidget {
  const _Countdown();

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s;
    final next = c.nextFajr;
    String two(int n) => n.toString().padLeft(2, '0');
    final left = next?.at.difference(c.now());
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: CustomPaint(
        // In front of the gradient, otherwise the card would hide it.
        foregroundPainter: StarPattern(gold.withValues(alpha: 0.12)),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF14213D).withValues(alpha: 0.94),
                const Color(0xFF274060).withValues(alpha: 0.94),
              ],
            ),
          ),
          child: next == null
              ? Column(
                  children: [
                    Text(
                      s.t('noTimes'),
                      style: const TextStyle(color: Colors.white, fontSize: 24),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => open(context, const PrayerScreen()),
                      child: Text(s.t('noTimesHint')),
                    ),
                  ],
                )
              : Column(
                  children: [
                    FittedBox(
                      child: Text(
                        '${two(left!.inHours)}:${two(left.inMinutes % 60)}'
                        ':${two(left.inSeconds % 60)}',
                        // Digits always read left to right, in Arabic too.
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 64,
                          fontWeight: FontWeight.w300,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Text(
                      s.t('untilFajr'),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${s.t('nextFajr')}  ${clockText(context, next.at)}',
                      style: const TextStyle(color: gold, fontSize: 22),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
