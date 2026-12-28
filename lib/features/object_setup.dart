import 'package:material_ui/material_ui.dart';

import '../app/controller.dart';
import '../app/widgets.dart';
import '../domain/challenge_method.dart';
import '../platform/alarm_engine.dart';

/// Chooses between the QR code and an object, and sets the object up.
class ObjectSetup extends StatelessWidget {
  const ObjectSetup({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s;
    final object = c.data.object;

    Future<void> run(Future<void> Function() job) async {
      try {
        await job();
      } on AlarmEngineException catch (e) {
        if (context.mounted) say(context, s.f('error', e.code));
      }
    }

    Future<void> test() => run(() async {
      if (await c.testObject() && context.mounted) {
        say(context, s.t('objectWorks'));
      }
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(s.t('methodQr'))),
            ButtonSegment(value: true, label: Text(s.t('methodObject'))),
          ],
          selected: {c.data.preferObject},
          onSelectionChanged: (v) => c.change((d) => d.preferObject = v.first),
        ),
        if (c.data.preferObject) ...[
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(s.t('objectIntro')),
          ),
          if (object == null)
            FilledButton.icon(
              icon: const Icon(Icons.photo_camera),
              label: Text(s.t('takePhotos')),
              onPressed: () => run(c.photographObject),
            )
          else ...[
            ListTile(
              leading: Icon(
                object.tested ? Icons.check_circle : Icons.error,
                color: object.tested
                    ? Colors.green
                    : Theme.of(context).colorScheme.error,
              ),
              title: Text(object.label),
              subtitle: Text(
                s.t(object.tested ? 'objectTested' : 'objectUntested'),
              ),
            ),
            TextFormField(
              initialValue: object.label,
              maxLength: 40,
              decoration: InputDecoration(labelText: s.t('objectName')),
              onFieldSubmitted: (v) {
                if (v.trim().isEmpty) return;
                c.change(
                  (d) => d.object = ObjectTarget(
                    label: v.trim(),
                    tested: d.object!.tested,
                  ),
                );
              },
            ),
            FilledButton.icon(
              icon: const Icon(Icons.photo_camera),
              label: Text(s.t('testObject')),
              onPressed: test,
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => run(c.photographObject),
              child: Text(s.t('retakePhotos')),
            ),
            TextButton(
              onPressed: () async {
                if (await ask(context, s, s.t('deleteObjectAsk'))) {
                  await run(c.deleteObject);
                }
              },
              child: Text(s.t('deleteObject')),
            ),
          ],
          const Divider(height: 32),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              s.t('backupQr'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (c.data.qr == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Text(s.t('objectNoBackup')),
            ),
        ],
      ],
    );
  }
}
