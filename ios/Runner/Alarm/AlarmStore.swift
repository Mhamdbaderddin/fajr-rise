import Foundation

/// Small facts that must survive while Flutter is not running.
///
/// App Intents run in the app's process, often before Flutter has started, so
/// they write here and Dart collects the entries later.
enum AlarmStore {
  private static let defaults = UserDefaults.standard
  private static let fingerprintsKey = "alarm.fingerprints"
  private static let eventsKey = "alarm.events"
  private static let pendingKey = "alarm.pendingChallenge"
  private static let lock = NSLock()

  // MARK: Fingerprints

  /// AlarmKit does not report an alarm's sound or label, so we remember what
  /// each alarm was scheduled with in order to notice changes.
  static func fingerprint(for id: String) -> String {
    lock.withLock { fingerprints()[id.lowercased()] ?? "" }
  }

  static func setFingerprint(_ value: String?, for id: String) {
    lock.withLock {
      var all = fingerprints()
      all[id.lowercased()] = value
      defaults.set(all, forKey: fingerprintsKey)
    }
  }

  private static func fingerprints() -> [String: String] {
    defaults.dictionary(forKey: fingerprintsKey) as? [String: String] ?? [:]
  }

  // MARK: Events

  static func record(_ type: String, alarmId: String) {
    lock.withLock {
      var events = defaults.array(forKey: eventsKey) as? [[String: Any]] ?? []
      events.append([
        "type": type,
        "alarmId": alarmId.lowercased(),
        "at": Int64(Date().timeIntervalSince1970 * 1000),
      ])
      defaults.set(events, forKey: eventsKey)
    }
  }

  /// Events stay stored until Dart confirms it has saved them.
  static func events() -> [[String: Any]] {
    lock.withLock { defaults.array(forKey: eventsKey) as? [[String: Any]] ?? [] }
  }

  static func removeEvents(first count: Int) {
    lock.withLock {
      let events = defaults.array(forKey: eventsKey) as? [[String: Any]] ?? []
      defaults.set(Array(events.dropFirst(max(0, count))), forKey: eventsKey)
    }
  }

  // MARK: Challenge requested from the alarm screen

  static func setPendingChallenge(_ alarmId: String) {
    lock.withLock { defaults.set(alarmId.lowercased(), forKey: pendingKey) }
  }

  static func takePendingChallenge() -> String? {
    lock.withLock {
      let id = defaults.string(forKey: pendingKey)
      defaults.removeObject(forKey: pendingKey)
      return id
    }
  }
}
