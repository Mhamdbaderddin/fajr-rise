import AlarmKit
import AppIntents
import Foundation

extension Notification.Name {
  static let fajrChallengeRequested = Notification.Name("fajrChallengeRequested")
}

/// Runs when the user stops the system alarm.
///
/// iOS always allows this. It only means "dismissed", never "awake": the
/// backup and rescue alarms stay scheduled until the QR challenge is passed.
@available(iOS 26.0, *)
struct AlarmDismissedIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Stop alarm"
  static let isDiscoverable = false

  @Parameter(title: "Alarm ID") var alarmID: String

  init() {}
  init(alarmID: String) { self.alarmID = alarmID }

  func perform() async throws -> some IntentResult {
    AlarmStore.record("dismissed", alarmId: alarmID)
    return .result()
  }
}

/// Runs when the user taps "Scan QR": opens the app on the challenge.
@available(iOS 26.0, *)
struct OpenChallengeIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Scan QR"
  static let isDiscoverable = false
  static var supportedModes: IntentModes { .foreground(.immediate) }

  @Parameter(title: "Alarm ID") var alarmID: String

  init() {}
  init(alarmID: String) { self.alarmID = alarmID }

  func perform() async throws -> some IntentResult {
    // Saved first, so a cold start of Flutter still finds the request.
    AlarmStore.setPendingChallenge(alarmID)
    AlarmStore.record("challengeOpened", alarmId: alarmID)
    if let id = UUID(uuidString: alarmID) {
      // The challenge screen takes over with its own sound.
      try? AlarmManager.shared.stop(id: id)
    }
    await MainActor.run {
      NotificationCenter.default.post(name: .fajrChallengeRequested, object: nil)
    }
    return .result()
  }
}
