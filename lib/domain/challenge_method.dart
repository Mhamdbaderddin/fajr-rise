/// How the user proves that they are out of bed.
enum ChallengeMethod { none, qr, object }

/// The object the user photographed, such as the bathroom sink. The photos
/// themselves stay with the native code.
class ObjectTarget {
  const ObjectTarget({required this.label, this.tested = false});
  final String label;

  /// Set after the camera recognised the object once. Until then the alarm does
  /// not rely on it.
  final bool tested;
}

/// The method an alarm really uses. An object that was never recognised in a
/// test is not trusted, so the QR code is used in its place.
ChallengeMethod challengeMethod({
  required bool enabled,
  required bool preferObject,
  required ObjectTarget? object,
  required bool hasQr,
}) {
  if (!enabled) return ChallengeMethod.none;
  if (preferObject && (object?.tested ?? false)) return ChallengeMethod.object;
  return hasQr ? ChallengeMethod.qr : ChallengeMethod.none;
}
