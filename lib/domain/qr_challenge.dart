import 'dart:convert';
import 'dart:math';

/// The user's own QR code. It is stored and checked only on this device.
class QrIdentity {
  const QrIdentity({required this.secret, required this.placeLabel});

  /// Creates a new code. Any code printed earlier stops working.
  factory QrIdentity.generate({required String placeLabel, Random? random}) {
    final source = random ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => source.nextInt(256));
    return QrIdentity(
      secret: base64Url.encode(bytes).replaceAll('=', ''),
      placeLabel: placeLabel,
    );
  }

  static const _prefix = 'fajrrise:v1:';

  final String secret;

  /// Where the printed code hangs, for example "bathroom mirror".
  final String placeLabel;

  String get payload => '$_prefix$secret';

  /// Moving the printed code only changes the label, so it needs no reprint.
  QrIdentity movedTo(String place) =>
      QrIdentity(secret: secret, placeLabel: place);

  QrScanResult check(String? scanned) {
    final text = scanned?.trim() ?? '';
    if (text == payload) return QrScanResult.match;
    return text.startsWith(_prefix)
        ? QrScanResult.oldOrOtherFajrRiseCode
        : QrScanResult.unrelatedCode;
  }
}

enum QrScanResult { match, oldOrOtherFajrRiseCode, unrelatedCode }
