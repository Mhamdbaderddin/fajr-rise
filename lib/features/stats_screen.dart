import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app/controller.dart';
import '../app/theme.dart';
import '../domain/calendar_day.dart';
import '../domain/wake_stats.dart';

bool _awake(WakeRecord? r) =>
    r?.outcome == ChallengeOutcome.qrCompleted ||
    r?.outcome == ChallengeOutcome.objectCompleted ||
    r?.outcome == ChallengeOutcome.confirmedWithoutQr;

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _monthShift = 0;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s, stats = c.stats;
    String percent(double? v) => v == null ? '—' : '${(v * 100).round()}%';
    final rows = [
      ('currentStreak', s.f('nDays', stats.currentStreak)),
      ('longestStreak', s.f('nDays', stats.longestStreak)),
      ('wakeUps', '${stats.successes}'),
      ('missed', '${stats.missed}'),
      ('emergency', '${stats.overridden}'),
      ('qrRate', percent(stats.challengeRate)),
      (
        'avgScan',
        stats.averageTimeToScan == null
            ? '—'
            : s.minutes((stats.averageTimeToScan!.inSeconds / 60).round()),
      ),
      ('prayerRate', percent(stats.prayerCompletionRate)),
    ];
    final today = CalendarDay.of(c.now());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            s.t(
              stats.total == 0
                  ? 'noStats'
                  : stats.currentStreak >= 7
                  ? 'encourage2'
                  : stats.currentStreak >= 1
                  ? 'encourage1'
                  : 'encourage0',
            ),
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Card(
          child: Column(
            children: [
              for (final (key, value) in rows)
                ListTile(
                  dense: true,
                  title: Text(s.t(key)),
                  trailing: Text(
                    value,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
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
                Text(s.t('last8weeks')),
                const SizedBox(height: 12),
                _Weeks(records: c.data.records, today: today),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                _month(context, c, today),
                const SizedBox(height: 8),
                Text(
                  s.t('legend'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        if (stats.total > 0)
          Builder(
            builder: (context) => OutlinedButton.icon(
              icon: const Icon(Icons.ios_share),
              label: Text(s.t('exportStats')),
              onPressed: () {
                final box = context.findRenderObject()! as RenderBox;
                SharePlus.instance.share(
                  ShareParams(
                    text: [
                      s.t('appName'),
                      for (final (key, value) in rows) '${s.t(key)}: $value',
                    ].join('\n'),
                    sharePositionOrigin:
                        box.localToGlobal(Offset.zero) & box.size,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _month(BuildContext context, AppController c, CalendarDay today) {
    final names = MaterialLocalizations.of(context);
    final first = CalendarDay(today.year, today.month + _monthShift, 1);
    final length = CalendarDay(first.year, first.month + 1, 0).day;
    final start = names.firstDayOfWeekIndex;
    final blanks = (first.weekday % 7 - start) % 7;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: names.previousMonthTooltip,
              onPressed: () => setState(() => _monthShift--),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(names.formatMonthYear(DateTime(first.year, first.month))),
            IconButton(
              tooltip: names.nextMonthTooltip,
              onPressed: _monthShift >= 0
                  ? null
                  : () => setState(() => _monthShift++),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < 7; i++)
              Center(child: Text(names.narrowWeekdays[(start + i) % 7])),
            for (var i = 0; i < blanks; i++) const SizedBox(),
            for (var d = 1; d <= length; d++)
              _day(
                context,
                d,
                c.data.records[CalendarDay(first.year, first.month, d)],
              ),
          ],
        ),
      ],
    );
  }

  Widget _day(BuildContext context, int day, WakeRecord? record) {
    final colors = Theme.of(context).colorScheme;
    // A symbol as well as a colour, so it is readable without colour vision.
    final (mark, color) = switch (record?.outcome) {
      ChallengeOutcome.qrCompleted ||
      ChallengeOutcome.objectCompleted ||
      ChallengeOutcome.confirmedWithoutQr =>
        record!.prayerConfirmedAt != null ? ('●', emerald) : ('✓', emerald),
      ChallengeOutcome.missed => ('–', colors.outline),
      ChallengeOutcome.overridden => ('!', gold),
      _ => ('', colors.outline),
    };
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$day', style: Theme.of(context).textTheme.bodySmall),
          Text(mark, style: TextStyle(color: color, height: 1)),
        ],
      ),
    );
  }
}

class _Weeks extends StatelessWidget {
  const _Weeks({required this.records, required this.today});
  final Map<CalendarDay, WakeRecord> records;
  final CalendarDay today;

  @override
  Widget build(BuildContext context) {
    final counts = [
      for (var week = 7; week >= 0; week--)
        [
          for (var d = 0; d < 7; d++)
            if (_awake(records[today.addDays(-week * 7 - d)])) 1,
        ].length,
    ];
    return SizedBox(
      height: 110,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final n in counts)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('$n', style: Theme.of(context).textTheme.bodySmall),
                  Container(
                    height: 4 + n * 11,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
