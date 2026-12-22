import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../app/widgets.dart';
import '../domain/calendar_day.dart';

/// From waking up to praying. Only the user can confirm the prayer.
class RoutineScreen extends StatefulWidget {
  const RoutineScreen({super.key, required this.day});
  final CalendarDay day;

  @override
  State<RoutineScreen> createState() => _RoutineScreenState();
}

class _RoutineScreenState extends State<RoutineScreen> {
  final _done = <int>{1};

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s;
    final record = c.data.records[widget.day];
    final prayed = record?.prayerConfirmedAt != null;
    final fajr = c.fajrByDay[widget.day];
    final left = fajr == null
        ? null
        : c.fajrEnds(widget.day, fajr).difference(c.now());
    return CardPage(
      title: s.t('success'),
      children: [
        if (left != null && !left.isNegative)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              s.f('fajrEndsIn', s.duration(left)),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        Card(
          child: Column(
            children: [
              for (var i = 1; i <= 4; i++)
                CheckboxListTile(
                  title: Text(s.t('routine$i')),
                  value: _done.contains(i),
                  onChanged: (on) =>
                      setState(() => on! ? _done.add(i) : _done.remove(i)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (prayed)
          Text(
            s.t('prayerSaved'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          )
        else
          FilledButton(
            onPressed: () => c.confirmPrayer(widget.day),
            child: Text(s.t('confirmPrayer')),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.t('home')),
        ),
      ],
    );
  }
}
