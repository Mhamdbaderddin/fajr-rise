import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../app/widgets.dart';

class SleepScreen extends StatefulWidget {
  const SleepScreen({super.key});

  @override
  State<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends State<SleepScreen> {
  final _checked = <int>{};

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s, d = c.data;
    final wake = c.nextWake, bed = c.bedtime;
    final goal = wake == null ? null : c.bedtimeGoal(wake);
    final days = d.bedAt.keys.toList()..sort();
    final slept = days.reversed
        .map(c.sleptBefore)
        .whereType<Duration>()
        .firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(s.t('goToBedAt')),
                Text(
                  bed == null ? '—' : clockText(context, bed),
                  style: Theme.of(context).textTheme.displayMedium,
                ),
                if (goal != null && goal != bed)
                  Text(
                    s.f('goalIs', clockText(context, goal)),
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: wake == null
                      ? null
                      : () async {
                          await c.goToBed();
                          if (context.mounted) say(context, s.t('goodNight'));
                        },
                  child: Text(s.t('goingToBed')),
                ),
                if (slept != null) ...[
                  const SizedBox(height: 8),
                  Text(s.f('lastSleep', s.duration(slept))),
                ],
              ],
            ),
          ),
        ),
        Card(
          child: Column(
            children: [
              NumberTile(
                title: s.t('sleepTarget'),
                value: d.sleepMinutes,
                text: s.duration(Duration(minutes: d.sleepMinutes)),
                min: 5 * 60,
                max: 11 * 60,
                step: 15,
                onChanged: (v) => c.change((d) => d.sleepMinutes = v),
              ),
              ListTile(
                title: Text(s.t('usualBedtime')),
                trailing: Text(
                  d.usualBedtime == null
                      ? s.t('noPlace')
                      : minutesText(context, d.usualBedtime!),
                ),
                onTap: () async {
                  final old = d.usualBedtime ?? 23 * 60;
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: old ~/ 60, minute: old % 60),
                  );
                  if (picked != null) {
                    await c.change(
                      (d) => d.usualBedtime = picked.hour * 60 + picked.minute,
                    );
                  }
                },
              ),
              if (d.usualBedtime != null)
                NumberTile(
                  title: s.t('step'),
                  value: d.bedtimeStep,
                  text: s.minutes(d.bedtimeStep),
                  min: 15,
                  max: 30,
                  step: 5,
                  onChanged: (v) => c.change((d) => d.bedtimeStep = v),
                ),
              SwitchListTile(
                title: Text(s.t('reminders')),
                value: d.bedtimeReminders,
                onChanged: (v) => c.change((d) => d.bedtimeReminders = v),
              ),
              if (d.bedtimeReminders)
                NumberTile(
                  title: s.t('windDown'),
                  value: d.windDownMinutes,
                  text: s.minutes(d.windDownMinutes),
                  min: 15,
                  max: 120,
                  step: 15,
                  onChanged: (v) => c.change((d) => d.windDownMinutes = v),
                ),
            ],
          ),
        ),
        Card(
          child: Column(
            children: [
              ListTile(title: Text(s.t('checklist'))),
              for (var i = 1; i <= 6; i++)
                CheckboxListTile(
                  title: Text(s.t('check$i')),
                  value: _checked.contains(i),
                  onChanged: (on) => setState(
                    () => on! ? _checked.add(i) : _checked.remove(i),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(s.t('sleepNote'), textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
