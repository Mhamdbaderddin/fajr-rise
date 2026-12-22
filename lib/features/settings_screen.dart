import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../app/widgets.dart';
import 'alarm_screen.dart';
import 'diagnostics_screen.dart';
import 'prayer_screen.dart';
import 'qr_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Column(
            children: [
              for (final (icon, key, page) in [
                (Icons.alarm, 'alarm', const AlarmScreen()),
                (Icons.wb_twilight, 'prayerTimes', const PrayerScreen()),
                (Icons.qr_code, 'qrChallenge', const QrScreen()),
                (
                  Icons.health_and_safety,
                  'diagnostics',
                  const DiagnosticsScreen(),
                ),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(s.t(key)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => open(context, page),
                ),
            ],
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.t('language')),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'ar', label: Text('العربية')),
                    ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {c.data.language},
                  onSelectionChanged: (v) =>
                      c.change((d) => d.language = v.first),
                ),
                const SizedBox(height: 16),
                Text(s.t('theme')),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: [
                    for (final t in ['system', 'light', 'dark'])
                      ButtonSegment(value: t, label: Text(s.t(t))),
                  ],
                  selected: {c.data.theme},
                  onSelectionChanged: (v) => c.change((d) => d.theme = v.first),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(s.t('privacy')),
            subtitle: Text(s.t('privacyText')),
          ),
        ),
      ],
    );
  }
}
