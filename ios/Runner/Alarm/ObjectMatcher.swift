import CoreGraphics
import Foundation
import Vision

enum ObjectMatchError: Error {
  /// The object's photos cannot be told apart from the photos taken at the bed.
  case tooSimilar
  case unreadable
}

/// Decides whether a picture shows the user's own object.
///
/// Apple's Vision turns each picture into a "feature print" on the phone. The
/// distance between two prints has no fixed scale (it changed in iOS 17), so
/// nothing here uses absolute numbers. The limit is learned from the user's own
/// photos: some of the object, and some taken at the bed.
struct ObjectMatcher {
  private let object: [VNFeaturePrintObservation]
  private let elsewhere: [VNFeaturePrintObservation]
  private let limit: Float

  /// A match must also be this much closer to the object than to the bed.
  private static let margin: Float = 0.8

  init(object objectImages: [CGImage], elsewhere otherImages: [CGImage]) throws {
    let object = try objectImages.map(Self.print(of:))
    let elsewhere = try otherImages.map(Self.print(of:))
    guard object.count > 1, !elsewhere.isEmpty else { throw ObjectMatchError.unreadable }

    // How much the object's own photos differ from each other.
    var spread: Float = 0
    for (index, photo) in object.enumerated() {
      var others = object
      others.remove(at: index)
      spread = max(spread, try Self.nearest(photo, others))
    }
    // How far the object is from anything seen at the bed.
    let gap = try object.map { try Self.nearest($0, elsewhere) }.min() ?? 0
    guard spread < gap * Self.margin else { throw ObjectMatchError.tooSimilar }
    // Live pictures vary more than careful photos, so allow half the gap, but
    // never so much that the bed could match.
    limit = min(max(spread * 1.2, gap * 0.5), gap * Self.margin)
    self.object = object
    self.elsewhere = elsewhere
  }

  func matches(_ image: CGImage) throws -> Bool {
    let seen = try Self.print(of: image)
    let distance = try Self.nearest(seen, object)
    let other = try Self.nearest(seen, elsewhere)
    return distance <= limit && distance < other * Self.margin
  }

  private static func print(of image: CGImage) throws -> VNFeaturePrintObservation {
    let request = VNGenerateImageFeaturePrintRequest()
    request.imageCropAndScaleOption = .scaleFill
    try VNImageRequestHandler(cgImage: image).perform([request])
    guard let result = request.results?.first as? VNFeaturePrintObservation else {
      throw ObjectMatchError.unreadable
    }
    return result
  }

  private static func nearest(
    _ print: VNFeaturePrintObservation, _ others: [VNFeaturePrintObservation]
  ) throws -> Float {
    var best = Float.greatestFiniteMagnitude
    for other in others {
      var distance: Float = 0
      try print.computeDistance(&distance, to: other)
      best = min(best, distance)
    }
    return best
  }
}
