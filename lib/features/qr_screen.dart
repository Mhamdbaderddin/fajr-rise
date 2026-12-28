import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';
import 'package:share_plus/share_plus.dart';

import '../app/controller.dart';
import '../app/widgets.dart';
import '../domain/qr_challenge.dart';
import '../platform/alarm_engine.dart';
import 'object_setup.dart';

class QrScreen extends StatelessWidget {
  const QrScreen({super.key});

  @override
  Widget build(BuildContext context) => CardPage(
    title: AppScope.of(context).s.t('qrChallenge'),
    children: const [QrSetup()],
  );
}

/// Also used during onboarding.
class QrSetup extends StatelessWidget {
  const QrSetup({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.s;
    final qr = c.data.qr;

    Future<void> create() => c.change(
      (d) => d
        ..challengeEnabled = true
        ..qr = QrIdentity.generate(
          placeLabel: qr?.placeLabel ?? s.t('qrPlaceDefault'),
        ),
    );

    Future<void> share() async {
      final box = context.findRenderObject()! as RenderBox;
      final area = box.localToGlobal(Offset.zero) & const Size(1, 1);
      final png = await _png(qr!.payload);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(png, mimeType: 'image/png')],
          fileNameOverrides: ['fajrrise-qr.png'],
          sharePositionOrigin: area,
        ),
      );
    }

    Future<void> test() async {
      try {
        final result = await c.scanCode();
        if (result != null && context.mounted) {
          say(
            context,
            s.t(switch (result) {
              QrScanResult.match => 'scanWorks',
              QrScanResult.oldOrOtherFajrRiseCode => 'oldCode',
              QrScanResult.unrelatedCode => 'wrongCode',
            }),
          );
        }
      } on AlarmEngineException catch (e) {
        if (context.mounted) say(context, s.f('error', e.code));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: SwitchListTile(
            title: Text(s.t('qrChallenge')),
            value: c.data.challengeEnabled,
            onChanged: (v) => c.change((d) => d.challengeEnabled = v),
          ),
        ),
        if (c.data.challengeEnabled && c.objectSupported) const ObjectSetup(),
        if (c.data.challengeEnabled) ...[
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(s.t('qrIntro')),
          ),
          if (qr == null)
            FilledButton.icon(
              icon: const Icon(Icons.qr_code),
              label: Text(s.t('createQr')),
              onPressed: create,
            )
          else ...[
            Center(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(20),
                child: CustomPaint(
                  size: const Size.square(220),
                  painter: QrPainter(qr.payload),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: qr.placeLabel,
              maxLength: 40,
              decoration: InputDecoration(labelText: s.t('qrPlace')),
              onFieldSubmitted: (v) =>
                  c.change((d) => d.qr = d.qr!.movedTo(v.trim())),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.ios_share),
              label: Text(s.t('share')),
              onPressed: share,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.qr_code_scanner),
              label: Text(s.t('tryScan')),
              onPressed: test,
            ),
            TextButton(
              onPressed: () async {
                if (await ask(context, s, s.t('newCodeAsk'))) await create();
              },
              child: Text(s.t('newCode')),
            ),
          ],
        ],
      ],
    );
  }
}

/// Draws a QR code. Created on the phone; nothing is sent anywhere.
class QrPainter extends CustomPainter {
  QrPainter(this.payload);
  final String payload;
  late final QrImage _image = QrImage(
    QrCode(
      payload: QrPayload.fromString(payload),
      errorCorrectLevel: QrErrorCorrectLevel.medium,
    ),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final n = _image.moduleCount;
    final cell = size.width / n;
    final paint = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (_image.isDark(y, x)) {
          canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(QrPainter old) => old.payload != payload;
}

Future<ui.Image> _draw(String payload) {
  const size = 1000.0, margin = 100.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(
      const Rect.fromLTWH(0, 0, size, size),
      Paint()..color = Colors.white,
    )
    ..translate(margin, margin);
  QrPainter(payload).paint(canvas, const Size.square(size - 2 * margin));
  return recorder.endRecording().toImage(size.toInt(), size.toInt());
}

Future<Uint8List> _png(String payload) async {
  final image = await _draw(payload);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}
