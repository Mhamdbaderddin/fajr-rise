import Foundation
import UserNotifications

/// Bedtime reminders, plus the limited alarm replacement for iOS before 26.
///
/// The replacement is only a notification: silent mode and Focus can mute it.
/// Dart labels it as limited and never as a dependable alarm.
enum Notifications {
  private static let center = UNUserNotificationCenter.current()
  private static let alarmPrefix = "alarm."
  private static let reminderPrefix = "reminder."

  static func requestPermission() async throws -> String {
    _ = try await center.requestAuthorization(options: [.alert, .sound])
    return await permission()
  }

  static func permission() async -> String {
    switch await center.notificationSettings().authorizationStatus {
    case .authorized, .provisional, .ephemeral: return "authorized"
    case .denied: return "denied"
    case .notDetermined: return "notDetermined"
    @unknown default: return "unknown"
    }
  }

  static func replaceReminders(_ items: [[String: Any]]) async throws {
    let old = await center.pendingNotificationRequests()
      .map(\.identifier).filter { $0.hasPrefix(reminderPrefix) }
    center.removePendingNotificationRequests(withIdentifiers: old)
    for (index, item) in items.enumerated() {
      guard let at = item["at"] as? NSNumber, let title = item["title"] as? String,
        let body = item["body"] as? String
      else { continue }
      try await add(
        id: "\(reminderPrefix)\(index)", at: Date(timeIntervalSince1970: at.doubleValue / 1000),
        title: title, body: body, sound: .default, info: [:])
    }
  }

  // MARK: iOS before 26

  static func alarms() async -> [[String: Any]] {
    await center.pendingNotificationRequests()
      .filter { $0.identifier.hasPrefix(alarmPrefix) }
      .map {
        [
          "id": String($0.identifier.dropFirst(alarmPrefix.count)),
          "fingerprint": $0.content.userInfo["fingerprint"] as? String ?? "",
          "alerting": false,
        ]
      }
  }

  static func schedule(_ request: AlarmRequest) async throws {
    guard await permission() == "authorized" else { throw AlarmFailure.notAuthorized }
    guard request.fireAt > Date() else { throw AlarmFailure.inThePast }
    let sound = request.soundFile.map {
      UNNotificationSound(named: UNNotificationSoundName($0))
    }
    try await add(
      id: alarmPrefix + request.id.uuidString.lowercased(), at: request.fireAt,
      title: request.title, body: request.scanLabel, sound: sound ?? .default,
      info: ["fingerprint": request.fingerprint])
  }

  static func cancel(_ id: UUID) {
    center.removePendingNotificationRequests(
      withIdentifiers: [alarmPrefix + id.uuidString.lowercased()])
  }

  private static func add(
    id: String, at: Date, title: String, body: String, sound: UNNotificationSound,
    info: [String: Any]
  ) async throws {
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = sound
    content.userInfo = info
    let trigger = UNTimeIntervalNotificationTrigger(
      timeInterval: max(1, at.timeIntervalSinceNow), repeats: false)
    try await center.add(
      UNNotificationRequest(identifier: id, content: content, trigger: trigger))
  }
}
