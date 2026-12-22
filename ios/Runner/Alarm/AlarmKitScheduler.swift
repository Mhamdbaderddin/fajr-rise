import ActivityKit
import AlarmKit
import Foundation
import SwiftUI

struct AlarmRequest {
  let id: UUID
  let fireAt: Date
  let title: String
  let scanLabel: String
  let stopLabel: String
  /// A file in the app bundle or Library/Sounds. Nil uses the system sound.
  let soundFile: String?
  let fingerprint: String

  init?(_ arguments: Any?) {
    guard let map = arguments as? [String: Any],
      let id = (map["id"] as? String).flatMap(UUID.init(uuidString:)),
      let millis = map["fireAt"] as? NSNumber,
      let title = map["title"] as? String,
      let scanLabel = map["scanLabel"] as? String,
      let stopLabel = map["stopLabel"] as? String,
      let fingerprint = map["fingerprint"] as? String
    else { return nil }
    self.id = id
    self.fireAt = Date(timeIntervalSince1970: millis.doubleValue / 1000)
    self.title = title
    self.scanLabel = scanLabel
    self.stopLabel = stopLabel
    self.soundFile = map["soundFile"] as? String
    self.fingerprint = fingerprint
  }
}

enum AlarmFailure: Error {
  case notAuthorized
  case inThePast
  case soundMissing(String)
  case limitReached
  case notConfirmed
  case system(String)

  var code: String {
    switch self {
    case .notAuthorized: return "NOT_AUTHORIZED"
    case .inThePast: return "IN_THE_PAST"
    case .soundMissing: return "SOUND_MISSING"
    case .limitReached: return "LIMIT_REACHED"
    case .notConfirmed: return "NOT_CONFIRMED"
    case .system: return "SYSTEM_ERROR"
    }
  }

  var detail: String? {
    switch self {
    case .soundMissing(let name): return name
    case .system(let message): return message
    default: return nil
    }
  }
}

@available(iOS 26.0, *)
struct FajrAlarmMetadata: AlarmMetadata {}

@available(iOS 26.0, *)
enum AlarmKitScheduler {
  static var authorization: String {
    name(of: AlarmManager.shared.authorizationState)
  }

  static func requestAuthorization() async throws -> String {
    name(of: try await AlarmManager.shared.requestAuthorization())
  }

  private static func name(of state: AlarmManager.AuthorizationState) -> String {
    switch state {
    case .authorized: return "authorized"
    case .denied: return "denied"
    case .notDetermined: return "notDetermined"
    @unknown default: return "unknown"
    }
  }

  /// What iOS holds right now. This list, not our own notes, decides whether
  /// the app may show an alarm as scheduled.
  static func list() throws -> [[String: Any]] {
    try AlarmManager.shared.alarms.map { alarm in
      let id = alarm.id.uuidString.lowercased()
      return [
        "id": id,
        "fingerprint": AlarmStore.fingerprint(for: id),
        "alerting": alarm.state == .alerting,
      ]
    }
  }

  static func schedule(_ request: AlarmRequest) async throws {
    let manager = AlarmManager.shared
    guard manager.authorizationState == .authorized else {
      throw AlarmFailure.notAuthorized
    }
    guard request.fireAt > Date() else { throw AlarmFailure.inThePast }

    // Check before cancelling anything, so a missing file cannot cost an alarm.
    if let file = request.soundFile, !soundExists(file) {
      throw AlarmFailure.soundMissing(file)
    }

    let id = request.id.uuidString
    let configuration = AlarmManager.AlarmConfiguration<FajrAlarmMetadata>.alarm(
      schedule: .fixed(request.fireAt),
      attributes: AlarmAttributes(
        presentation: AlarmPresentation(alert: alert(for: request)),
        metadata: FajrAlarmMetadata(),
        tintColor: Color(red: 0.83, green: 0.66, blue: 0.33)
      ),
      stopIntent: AlarmDismissedIntent(alarmID: id),
      secondaryIntent: OpenChallengeIntent(alarmID: id),
      sound: request.soundFile.map { .named($0) } ?? .default
    )

    if try manager.alarms.contains(where: { $0.id == request.id }) {
      try manager.cancel(id: request.id)
      AlarmStore.setFingerprint(nil, for: id)
    }
    do {
      _ = try await manager.schedule(id: request.id, configuration: configuration)
    } catch AlarmManager.AlarmError.maximumLimitReached {
      throw AlarmFailure.limitReached
    } catch {
      throw AlarmFailure.system(String(describing: error))
    }

    // Read it back: an alarm counts only when iOS itself lists it.
    guard try manager.alarms.contains(where: { $0.id == request.id }) else {
      throw AlarmFailure.notConfirmed
    }
    AlarmStore.setFingerprint(request.fingerprint, for: id)
  }

  static func cancel(_ id: UUID) throws {
    if try AlarmManager.shared.alarms.contains(where: { $0.id == id }) {
      try AlarmManager.shared.cancel(id: id)
    }
    AlarmStore.setFingerprint(nil, for: id.uuidString)
  }

  private static func alert(for request: AlarmRequest) -> AlarmPresentation.Alert {
    let title = LocalizedStringResource(stringLiteral: request.title)
    let scan = AlarmButton(
      text: LocalizedStringResource(stringLiteral: request.scanLabel),
      textColor: .black,
      systemImageName: "qrcode.viewfinder")
    // From iOS 26.1 the system draws the stop button itself.
    if #available(iOS 26.1, *) {
      return AlarmPresentation.Alert(
        title: title, secondaryButton: scan, secondaryButtonBehavior: .custom)
    }
    return AlarmPresentation.Alert(
      title: title,
      stopButton: AlarmButton(
        text: LocalizedStringResource(stringLiteral: request.stopLabel),
        textColor: .white,
        systemImageName: "stop.fill"),
      secondaryButton: scan,
      secondaryButtonBehavior: .custom)
  }

  private static func soundExists(_ file: String) -> Bool {
    if Bundle.main.url(forResource: file, withExtension: nil) != nil { return true }
    guard let library = FileManager.default.urls(
      for: .libraryDirectory, in: .userDomainMask).first
    else { return false }
    return FileManager.default.fileExists(
      atPath: library.appendingPathComponent("Sounds/\(file)").path)
  }
}
