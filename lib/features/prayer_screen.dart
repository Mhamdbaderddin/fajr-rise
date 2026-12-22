import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../app/widgets.dart';
import '../data/prayer_api.dart';
import '../domain/calendar_day.dart';
import '../platform/alarm_engine.dart';

/// AlAdhan's methods. The Shia methods come first.
const _methods = {
  0: '',
  7: '',
  3: 'Muslim World League',
  5: 'Egyptian General Authority of Survey',
  4: 'Umm Al-Qura University, Makkah',
  1: 'University of Islamic Sciences, Karachi',
  2: 'Islamic Society of North America (ISNA)',
  8: 'Gulf Region',
  9: 'Kuwait',
  10: 'Qatar',
  11: 'Singapore (MUIS)',
  12: 'France (UOIF)',
  13: 'Turkey (Diyanet)',
  14: 'Russia',
  15: 'Moonsighting Committee Worldwide',
  16: 'Dubai',
  17: 'Malaysia (JAKIM)',
  18: 'Tunisia',
  19: 'Algeria',
  20: 'Indonesia (KEMENAG)',
};

class PrayerScreen extends StatelessWidget {
  const PrayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return CardPage(
      title: s.t('prayerTimes'),
      children: const [PrayerSettings()],
    );
  }
}

/// Also used during onboarding.
class PrayerSettings extends StatefulWidget {
  const PrayerSettings({super.key});

  @override
  State<PrayerSettings> createState() => _PrayerSettingsState();
}

class _PrayerSettingsState extends State<PrayerSettings> {
  bool _busy = false;

  Future<void> _work(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _locate(AppController c) async {
    final s = c.s;
    if (!await ask(
      context,
      s,
      s.t('locationNote'),
      yes: s.t('agree'),
      no: s.t('notNow'),
    )) {
      return;
    }
    await _work(() async {
      try {
        final at = await c.native.locate();
        // Only the rounded position is kept, as promised above.
        double round(double v) => double.parse(v.toStringAsFixed(2));
        await c.change(
          (d) => d
            ..place = Place.at(
              round(at.latitude),
              round(at.longitude),
              s.t('myLocation'),
            )
            ..manualFajr = null,
        );
      } on AlarmEngineException {
        if (mounted) say(context, s.t('locationFailed'));
      }
    });
  }

  Future<void> _city(AppController c) async {
    final s = c.s;
    final city = TextEditingController(), country = TextEditingController();
    final wanted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('chooseCity')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: city,
              decoration: InputDecoration(labelText: s.t('city')),
            ),
            TextField(
              controller: country,
              decoration: InputDecoration(labelText: s.t('country')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.t('search')),
          ),
        ],
      ),
    );
    final name = city.text.trim(), land = country.text.trim();
    if (wanted != true || name.isEmpty || land.isEmpty) return;
    await _work(() async {
      try {
        final now = c.now();
        final place = Place.city(name, land);
        final month = await c.api.month(
          place,
          year: now.year,
          month: now.month,
          methodId: c.data.methodId,
        );
        if (!mounted) return;
        final today = month.days.firstWhere(
          (d) => d.day == CalendarDay.of(now),
        );
        // A search can match the wrong town. The user can compare today's times
        // with a timetable they trust.
        final right = await ask(
          context,
          s,
          '${s.t('isThisRight')}\n\n${place.name}\n${month.timeZone}\n'
          '${s.t('todayFajr')}: ${s.t('fajr')} '
          '${clockText(context, today.fajr)}, '
          '${s.t('sunrise')} ${clockText(context, today.sunrise)}',
        );
        if (!right) return;
        await c.change(
          (d) => d
            ..place = place
            ..manualFajr = null,
        );
      } on PrayerApiException {
        if (mounted) say(context, s.t('cityFailed'));
      }
    });
  }

  Future<void> _manual(AppController c) async {
    final old = c.data.manualFajr ?? 5 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: old ~/ 60, minute: old % 60),
    );
    if (picked != null) {
      await c.change((d) => d.manualFajr = picked.hour * 60 + picked.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s, d = c.data;
    final next = c.nextFajr;
    return Column(
      children: [
        if (_busy) const LinearProgressIndicator(),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.place_outlined),
                title: Text(s.t('place')),
                subtitle: Text(d.place?.name ?? s.t('noPlace')),
              ),
              ListTile(
                leading: const Icon(Icons.my_location),
                title: Text(s.t('useLocation')),
                onTap: _busy ? null : () => _locate(c),
              ),
              ListTile(
                leading: const Icon(Icons.location_city),
                title: Text(s.t('chooseCity')),
                onTap: _busy ? null : () => _city(c),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.edit_outlined),
                title: Text(s.t('manualTime')),
                subtitle: Text(
                  d.manualFajr == null
                      ? s.t('off')
                      : '${minutesText(context, d.manualFajr!)}\n${s.t('manualHint')}',
                ),
                value: d.manualFajr != null,
                onChanged: (on) =>
                    on ? _manual(c) : c.change((d) => d.manualFajr = null),
              ),
            ],
          ),
        ),
        if (d.manualFajr == null)
          Card(
            child: Column(
              children: [
                ListTile(title: Text(s.t('method'))),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: DropdownButton<int>(
                    isExpanded: true,
                    value: d.methodId,
                    items: [
                      for (final e in _methods.entries)
                        DropdownMenuItem(
                          value: e.key,
                          child: Text(
                            e.value.isEmpty ? s.t('method${e.key}') : e.value,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => c.change((d) => d.methodId = v!),
                  ),
                ),
                NumberTile(
                  title: s.t('offset'),
                  subtitle: s.t('offsetHint'),
                  value: d.fajrOffset,
                  text: s.minutes(d.fajrOffset),
                  min: -30,
                  max: 30,
                  onChanged: (v) => c.change((d) => d.fajrOffset = v),
                ),
              ],
            ),
          ),
        if (next != null)
          ListTile(
            title: Text(s.t('nextFajr')),
            trailing: Text(
              clockText(context, next.at),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
        if (c.prayerProblem != null)
          Text(
            s.t('offlineWarning'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}
