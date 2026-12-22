import Flutter
import Foundation

/// Connects Dart to the native alarm code. Contains no alarm logic itself.
final class AlarmChannel {
  private let channel: FlutterMethodChannel
  private var observer: NSObjectProtocol?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "fajrrise/alarm", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
    // Covers the case where the app was already running.
    observer = NotificationCenter.default.addObserver(
      forName: .fajrChallengeRequested, object: nil, queue: .main
    ) { [weak self] _ in
      self?.channel.invokeMethod("challengeRequested", arguments: nil)
    }
  }

  deinit {
    if let observer { NotificationCenter.default.removeObserver(observer) }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "engine":
      if #available(iOS 26.0, *) { result("alarmKit") } else { result("notification") }
    case "signingExpiry":
      result(SigningInfo.expiryDate().map { Int64($0.timeIntervalSince1970 * 1000) })
    case "events":
      result(AlarmStore.events())
    case "removeEvents":
      AlarmStore.removeEvents(first: call.arguments as? Int ?? 0)
      result(nil)
    case "takePendingChallenge":
      result(AlarmStore.takePendingChallenge())
    default:
      guard #available(iOS 26.0, *) else {
        result(FlutterError(
          code: "UNSUPPORTED", message: "AlarmKit needs iOS 26", details: nil))
        return
      }
      handleAlarmKit(call, result)
    }
  }

  @available(iOS 26.0, *)
  private func handleAlarmKit(
    _ call: FlutterMethodCall, _ result: @escaping FlutterResult
  ) {
    switch call.method {
    case "authorization":
      result(AlarmKitScheduler.authorization)
    case "requestAuthorization":
      run(result) { try await AlarmKitScheduler.requestAuthorization() }
    case "list":
      run(result) { try AlarmKitScheduler.list() }
    case "schedule":
      guard let request = AlarmRequest(call.arguments) else { return badArguments(result) }
      run(result) {
        try await AlarmKitScheduler.schedule(request)
        return nil
      }
    case "cancel":
      guard let id = (call.arguments as? String).flatMap(UUID.init(uuidString:)) else {
        return badArguments(result)
      }
      run(result) {
        try AlarmKitScheduler.cancel(id)
        return nil
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func badArguments(_ result: FlutterResult) {
    result(FlutterError(code: "BAD_ARGUMENTS", message: nil, details: nil))
  }

  /// Every failure reaches Dart as an error. None is turned into a success.
  private func run(
    _ result: @escaping FlutterResult, _ work: @escaping () async throws -> Any?
  ) {
    Task { @MainActor in
      do {
        result(try await work())
      } catch let failure as AlarmFailure {
        result(FlutterError(code: failure.code, message: failure.detail, details: nil))
      } catch {
        result(FlutterError(
          code: "SYSTEM_ERROR", message: String(describing: error), details: nil))
      }
    }
  }
}
