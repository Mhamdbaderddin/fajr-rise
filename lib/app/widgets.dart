import 'package:material_ui/material_ui.dart';

import 'controller.dart';
import 'strings.dart';

String clockText(BuildContext context, DateTime at) =>
    TimeOfDay.fromDateTime(at.toLocal()).format(context);

String minutesText(BuildContext context, int minutes) =>
    TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

String dateText(BuildContext context, DateTime at) =>
    MaterialLocalizations.of(context).formatMediumDate(at.toLocal());

void open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

void say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

Future<bool> ask(
  BuildContext context,
  Strings s,
  String text, {
  String? yes,
  String? no,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(no ?? s.t('no')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(yes ?? s.t('yes')),
          ),
        ],
      ),
    ) ??
    false;

/// A page with a title and scrolling cards.
class CardPage extends StatelessWidget {
  const CardPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: children,
    ),
  );
}

/// A number with minus and plus buttons.
class NumberTile extends StatelessWidget {
  const NumberTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.text,
    required this.min,
    required this.max,
    this.step = 1,
    required this.onChanged,
  });
  final String title;
  final String? subtitle;
  final int value, min, max, step;
  final String text;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: '$title −',
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value - step < min ? null : () => onChanged(value - step),
        ),
        Text(text, style: Theme.of(context).textTheme.titleMedium),
        IconButton(
          tooltip: '$title +',
          icon: const Icon(Icons.add_circle_outline),
          onPressed: value + step > max ? null : () => onChanged(value + step),
        ),
      ],
    ),
  );
}

enum AlarmHealth { ready, limited, off, problem, checking }

/// The one place that decides what the app says about the next alarm.
({AlarmHealth health, String title, String detail}) alarmStatus(
  BuildContext context,
  AppController c,
) {
  final s = c.s;
  if (!c.data.alarm.enabled) {
    return (health: AlarmHealth.off, title: s.t('alarmOff'), detail: '');
  }
  final report = c.report;
  if (report == null) {
    return c.failure == null
        ? (health: AlarmHealth.checking, title: s.t('checking'), detail: '')
        : (
            health: AlarmHealth.problem,
            title: s.t('alarmNotSet'),
            detail: s.t('alarmCheck'),
          );
  }
  final next = report.nextConfirmed;
  if (report.nextIsDependable) {
    return (
      health: AlarmHealth.ready,
      title: s.t('alarmSet'),
      detail: s.f(
        'alarmSetAt',
        '${dateText(context, next!.fireAt)}, ${clockText(context, next.fireAt)}',
      ),
    );
  }
  if (next != null && report.engine.name == 'notification') {
    return (
      health: AlarmHealth.limited,
      title: s.t('alarmLimited'),
      detail: s.t('alarmLimitedHint'),
    );
  }
  final expiry = report.signingExpiry;
  return (
    health: AlarmHealth.problem,
    title: s.t('alarmNotSet'),
    detail: report.permission.name != 'granted'
        ? s.t('alarmNoPermission')
        : next != null && expiry != null && !next.fireAt.isBefore(expiry)
        ? s.t('alarmExpires')
        : s.t('alarmCheck'),
  );
}
