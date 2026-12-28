import UIKit

/// The user's reference photos. They stay in the app's own folder and are kept
/// out of iCloud and computer backups.
enum ObjectPhotos {
  private static func folder() throws -> URL {
    try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
    ).appendingPathComponent("object", isDirectory: true)
  }

  static func save(object: [CGImage], elsewhere: [CGImage]) throws {
    let files = FileManager.default
    let target = try folder()
    // Written beside the old photos first, so a failure keeps the old ones.
    var fresh = target.deletingLastPathComponent()
      .appendingPathComponent("object-new", isDirectory: true)
    try? files.removeItem(at: fresh)
    try files.createDirectory(at: fresh, withIntermediateDirectories: true)
    for (name, images) in [("object", object), ("elsewhere", elsewhere)] {
      for (index, image) in images.enumerated() {
        guard let data = UIImage(cgImage: image).jpegData(compressionQuality: 0.9) else {
          throw ObjectMatchError.unreadable
        }
        try data.write(to: fresh.appendingPathComponent("\(name)-\(index).jpg"))
      }
    }
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try fresh.setResourceValues(values)
    try? files.removeItem(at: target)
    try files.moveItem(at: fresh, to: target)
  }

  /// Compares again from the photos each time, because prints made by one iOS
  /// version cannot be compared with those of another.
  static func matcher() throws -> ObjectMatcher {
    try ObjectMatcher(object: load("object"), elsewhere: load("elsewhere"))
  }

  private static func load(_ name: String) throws -> [CGImage] {
    try FileManager.default
      .contentsOfDirectory(at: folder(), includingPropertiesForKeys: nil)
      .filter { $0.lastPathComponent.hasPrefix(name + "-") }
      .compactMap { UIImage(contentsOfFile: $0.path)?.cgImage }
  }

  static func remove() {
    if let folder = try? folder() { try? FileManager.default.removeItem(at: folder) }
  }
}
