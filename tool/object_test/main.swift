// Checks ObjectMatcher on a Mac with real pictures and Apple's real Vision.
// Usage: object_test <folder with pictures>
// Each picture in turn plays "the object"; the others play the bed and strangers.
import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
  .sorted { $0.path < $1.path }
let pictures: [CIImage] = files.compactMap { CIImage(contentsOf: $0) }
  .filter { min($0.extent.width, $0.extent.height) > 200 }
let context = CIContext()

/// A square view of a picture, as if the phone were held a little differently.
func view(_ image: CIImage, zoom: CGFloat, shift: CGFloat, turn: CGFloat, light: CGFloat) -> CGImage {
  let side = min(image.extent.width, image.extent.height) * zoom
  let middle = CGPoint(x: image.extent.midX + side * shift, y: image.extent.midY - side * shift)
  let scale = 512 / side
  let changed = image
    .applyingFilter("CIExposureAdjust", parameters: ["inputEV": light])
    .transformed(by: CGAffineTransform(translationX: -middle.x, y: -middle.y))
    .transformed(by: CGAffineTransform(rotationAngle: turn))
    .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    .transformed(by: CGAffineTransform(translationX: 256, y: 256))
  return context.createCGImage(changed, from: CGRect(x: 0, y: 0, width: 512, height: 512))!
}

var accepted = 0, live = 0, wrong = 0, strangers = 0, refused = 0
for (index, object) in pictures.enumerated() {
  let others = (1..<pictures.count).map { pictures[(index + $0) % pictures.count] }
  let photos = [(0.75, 0.0, 0.0, 0.0), (0.7, 0.04, 0.05, 0.2), (0.65, -0.04, -0.05, -0.2), (0.7, 0.02, 0.08, 0)]
    .map { view(object, zoom: $0.0, shift: $0.1, turn: $0.2, light: $0.3) }
  let bed = others.prefix(3).map { view($0, zoom: 0.7, shift: 0, turn: 0, light: 0) }
  guard let matcher = try? ObjectMatcher(object: photos, elsewhere: Array(bed)) else {
    refused += 1
    continue
  }
  for (zoom, shift, turn, light) in [(0.72, -0.03, 0.03, 0.4), (0.68, 0.05, -0.07, -0.5), (0.8, 0.0, 0.1, 0.0)] {
    live += 1
    if try matcher.matches(view(object, zoom: zoom, shift: shift, turn: turn, light: light)) { accepted += 1 }
  }
  for other in others.prefix(3) {
    strangers += 1
    if try matcher.matches(view(other, zoom: 0.65, shift: 0.05, turn: 0.05, light: 0.3)) { wrong += 1 }
  }
  for other in others.dropFirst(3) {
    strangers += 1
    if try matcher.matches(view(other, zoom: 0.7, shift: 0, turn: 0, light: 0)) { wrong += 1 }
  }
}
let summary = "\(pictures.count) pictures. Object recognised \(accepted)/\(live). "
  + "Something else accepted \(wrong)/\(strangers). Setup refused \(refused)."
let good = pictures.count >= 5 && refused <= pictures.count / 4
  && Double(accepted) >= Double(live) * 0.9 && Double(wrong) <= Double(strangers) * 0.02
print("::\(good ? "notice" : "error") title=Object matching::\(summary)")
exit(good ? 0 : 1)
