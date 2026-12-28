import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../app/widgets.dart';
import '../domain/challenge_method.dart';
import '../platform/alarm_engine.dart';

class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key});

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  AppController? _c;
  Map<String, bool> _native = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Runs again after every refresh, including a return from Settings.
    _c = AppScope.of(context);
    _load();
  }

  Future<void> _load() async {
    try {
      final result = await _c!.native.diagnostics();
      if (mounted) setState(() => _native = result);
    } on AlarmEngineException {
      if (mounted) setState(() => _native = {});
    }
  }

  Future<void> _test() async {
    final c = _c!, s = c.s;
    String text;
    try {
      text = await c.startTest()
          ? s.t('testSet')
          : s.f('testFailed', 'NOT_CONFIRMED');
    } on AlarmEngineException catch (e) {
      text = s.f('testFailed', e.code);
    }
    if (mounted) say(context, text);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c!, s = c.s, report = c.report;
    final colors = Theme.of(context).colorScheme;
    final status = alarmStatus(context, c);
    final iphone = report?.engine == AlarmEngineKind.alarmKit;
    final expiry = report?.signingExpiry;
    final error = c.failure ?? report?.error?.toString();

    Widget row(String title, bool ok, [VoidCallback? fix]) => ListTile(
      leading: Icon(
        ok ? Icons.check_circle : Icons.error,
        color: ok ? Colors.green : colors.error,
      ),
      title: Text(title),
      trailing: ok || fix == null
          ? null
          : TextButton(onPressed: fix, child: Text(s.t('fix'))),
    );

    return CardPage(
      title: s.t('diagnostics'),
      children: [
        Card(
          child: ListTile(
            title: Text(
              status.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            subtitle: Text(status.detail),
          ),
        ),
        Card(
          child: Column(
            children: [
              if (iphone)
                row(
                  s.t('d_alarmKit'),
                  report!.permission == AlarmPermission.granted,
                  () => report.permission == AlarmPermission.notAsked
                      ? c.requestPermission()
                      : c.native.openSettings('app'),
                ),
              for (final e in _native.entries)
                row(
                  s.t('d_${e.key}'),
                  e.value,
                  () => c.native.openSettings(e.key),
                ),
              row(s.t('d_next'), status.health == AlarmHealth.ready),
              if ((report?.missing.length ?? 0) > 0)
                row(s.f('d_missing', report!.missing.length), false, c.refresh),
              row(s.t('d_qr'), c.data.method != ChallengeMethod.none),
              row(s.t('d_test'), c.data.testedAt != null),
              if (expiry != null)
                row(
                  s.f('d_expiry', dateText(context, expiry)),
                  expiry.difference(c.now()) > const Duration(days: 2),
                ),
              if (error != null)
                ListTile(dense: true, title: SelectableText(error)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          icon: const Icon(Icons.alarm_on),
          label: Text(s.t('testAlarm')),
          onPressed: _test,
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            title: Text(s.t('limits')),
            subtitle: Text(s.t('limitsText')),
          ),
        ),
      ],
    );
  }
}
