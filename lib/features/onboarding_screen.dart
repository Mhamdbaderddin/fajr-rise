import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../platform/alarm_engine.dart';
import 'prayer_screen.dart';
import 'qr_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;

  Future<void> _next(AppController c) async {
    if (_step == 3) {
      try {
        await c.requestPermission();
        if (c.report?.engine != AlarmEngineKind.androidAlarm) {
          await c.native.requestReminderPermission();
        }
      } on AlarmEngineException {
        // The home screen shows clearly that the alarm is not set.
      }
      await c.change((d) => d.onboarded = true);
      return;
    }
    setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s;
    final title = Theme.of(context).textTheme.headlineMedium;
    final ready = _step != 1 || c.nextFajr != null;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(value: (_step + 1) / 4),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: switch (_step) {
                  0 => [
                    const SizedBox(height: 40),
                    const Icon(Icons.wb_twilight, size: 96),
                    const SizedBox(height: 24),
                    Text(
                      s.t('welcome'),
                      style: title,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(s.t('welcomeText'), textAlign: TextAlign.center),
                    const SizedBox(height: 32),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'ar', label: Text('العربية')),
                        ButtonSegment(value: 'en', label: Text('English')),
                      ],
                      selected: {c.data.language},
                      onSelectionChanged: (v) =>
                          c.change((d) => d.language = v.first),
                    ),
                  ],
                  1 => [
                    Text(s.t('prayerTimes'), style: title),
                    const PrayerSettings(),
                  ],
                  2 => [
                    Text(s.t('qrChallenge'), style: title),
                    const QrSetup(),
                  ],
                  _ => [
                    Text(s.t('allowAlarm'), style: title),
                    const SizedBox(height: 12),
                    Text(s.t('allowAlarmText')),
                  ],
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  if (_step > 0)
                    TextButton(
                      onPressed: () => setState(() => _step--),
                      child: Text(s.t('back')),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: ready ? () => _next(c) : null,
                    child: Text(s.t(_step == 3 ? 'finish' : 'next')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
