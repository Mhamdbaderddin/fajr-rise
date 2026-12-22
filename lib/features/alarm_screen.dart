import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../app/widgets.dart';
import '../domain/alarm_plan.dart';

class AlarmScreen extends StatelessWidget {
  const AlarmScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s;
    final a = c.data.alarm;

    void set({
      bool? enabled,
      int? before,
      int? Function()? backup,
      int? Function()? rescue,
      Set<int>? weekdays,
      String? sound,
      bool? vibrate,
      AlarmIntensity? intensity,
    }) => c.change(
      (d) => d.alarm = AlarmSettings(
        enabled: enabled ?? a.enabled,
        minutesBeforeFajr: before ?? a.minutesBeforeFajr,
        backupAfterMinutes: backup == null ? a.backupAfterMinutes : backup(),
        rescueAfterMinutes: rescue == null ? a.rescueAfterMinutes : rescue(),
        weekdays: weekdays ?? a.weekdays,
        soundId: sound ?? a.soundId,
        vibrate: vibrate ?? a.vibrate,
        intensity: intensity ?? a.intensity,
      ),
    );

    // Material lists the short day names from Sunday; Dart counts from Monday.
    final names = MaterialLocalizations.of(context).narrowWeekdays;
    return CardPage(
      title: s.t('alarm'),
      children: [
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: Text(s.t('alarmEnabled')),
                value: a.enabled,
                onChanged: (v) => set(enabled: v),
              ),
              NumberTile(
                title: s.t('beforeFajr'),
                value: a.minutesBeforeFajr,
                text: s.minutes(a.minutesBeforeFajr),
                min: 0,
                max: 120,
                step: 5,
                onChanged: (v) => set(before: v),
              ),
              SwitchListTile(
                title: Text(s.t('backup')),
                subtitle: Text(s.t('backupHint')),
                value: a.backupAfterMinutes != null,
                onChanged: (v) => set(backup: () => v ? 3 : null),
              ),
              if (a.backupAfterMinutes case final minutes?)
                NumberTile(
                  title: '',
                  value: minutes,
                  text: s.minutes(minutes),
                  min: 1,
                  max: (a.rescueAfterMinutes ?? 31) - 1,
                  onChanged: (v) => set(backup: () => v),
                ),
              SwitchListTile(
                title: Text(s.t('rescue')),
                subtitle: Text(s.t('rescueHint')),
                value: a.rescueAfterMinutes != null,
                onChanged: (v) => set(
                  rescue: () => v ? (a.backupAfterMinutes ?? 0) + 5 : null,
                ),
              ),
              if (a.rescueAfterMinutes case final minutes?)
                NumberTile(
                  title: '',
                  value: minutes,
                  text: s.minutes(minutes),
                  min: (a.backupAfterMinutes ?? 0) + 1,
                  max: 45,
                  onChanged: (v) => set(rescue: () => v),
                ),
              NumberTile(
                title: s.t('snoozeLength'),
                value: c.data.snoozeMinutes,
                text: s.minutes(c.data.snoozeMinutes),
                min: 1,
                max: 15,
                onChanged: (v) => c.change((d) => d.snoozeMinutes = v),
              ),
            ],
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('days')),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final day in [6, 7, 1, 2, 3, 4, 5])
                      FilterChip(
                        label: Text(names[day % 7]),
                        selected: a.weekdays.contains(day),
                        onSelected: (on) => set(
                          weekdays: on
                              ? {...a.weekdays, day}
                              : a.weekdays.difference({day}),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                title: Text(s.t('sound')),
                trailing: DropdownButton<String>(
                  value: a.soundId,
                  underline: const SizedBox(),
                  items: [
                    for (final id in ['dawn', 'rise', 'strong'])
                      DropdownMenuItem(
                        value: id,
                        child: Text(s.t('sound_$id')),
                      ),
                  ],
                  onChanged: (v) => set(sound: v),
                ),
              ),
              ListTile(
                title: Text(s.t('intensity')),
                subtitle: Text(s.t('intensityHint')),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: SegmentedButton<AlarmIntensity>(
                  showSelectedIcon: false,
                  segments: [
                    for (final i in AlarmIntensity.values)
                      ButtonSegment(value: i, label: Text(s.t(i.name))),
                  ],
                  selected: {a.intensity},
                  onSelectionChanged: (v) => set(intensity: v.first),
                ),
              ),
              SwitchListTile(
                title: Text(s.t('vibration')),
                value: a.vibrate,
                onChanged: (v) => set(vibrate: v),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
