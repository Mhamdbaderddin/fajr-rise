import Foundation

/// Reads when this copy of the app stops opening.
///
/// Apps signed with a free Apple Account expire after 7 days. App Store copies
/// contain no profile, so the result is nil and no warning is needed.
enum SigningInfo {
  static func expiryDate() -> Date? {
    guard
      let url = Bundle.main.url(
        forResource: "embedded", withExtension: "mobileprovision"),
      let data = try? Data(contentsOf: url),
      // The profile is a signed container with a readable plist inside.
      let start = data.range(of: Data("<?xml".utf8)),
      let end = data.range(
        of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
      let plist = try? PropertyListSerialization.propertyList(
        from: data.subdata(in: start.lowerBound..<end.upperBound),
        format: nil) as? [String: Any]
    else { return nil }
    return plist["ExpirationDate"] as? Date
  }
}
