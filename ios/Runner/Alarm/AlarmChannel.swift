import AVFoundation
import Flutter
import UIKit

/// Connects Dart to the native alarm code. Contains no alarm logic itself.
final class AlarmChannel {
  private let channel: FlutterMethodChannel
  private var observer: NSObjectProtocol?
  private let sound = ChallengeSound()
  private let location = LocationOnce()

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
    case "startChallengeSound":
      let file = call.arguments as? String ?? "strong.wav"
      run(result) { [sound] in
        try sound.start(file: file)
        return nil
      }
    case "stopChallengeSound":
      sound.stop()
      result(nil)
    case "locate":
      location.request { answer in
        switch answer {
        case .success(let place):
          result(["latitude": place.latitude, "longitude": place.longitude])
        case .failure(let failure):
          let code = failure.code == "NOT_AUTHORIZED" ? "LOCATION_DENIED" : "LOCATION_UNAVAILABLE"
          result(FlutterError(code: code, message: failure.detail, details: nil))
        }
      }
    case "scan":
      scan(call, result)
    case "objectSetup":
      openObjectCamera(.setup, call, result)
    case "objectMatch":
      openObjectCamera(.match, call, result)
    case "objectRemove":
      ObjectPhotos.remove()
      result(nil)
    case "setReminders":
      let items = call.arguments as? [[String: Any]] ?? []
      run(result) {
        try await Notifications.replaceReminders(items)
        return nil
      }
    case "requestReminderPermission":
      run(result) { try await Notifications.requestPermission() }
    case "diagnostics":
      run(result) {
        [
          "notifications": await Notifications.permission() == "authorized",
          "camera": AVCaptureDevice.authorizationStatus(for: .video) == .authorized,
        ]
      }
    case "openSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    default:
      if #available(iOS 26.0, *) {
        handleAlarmKit(call, result)
      } else {
        handleFallback(call, result)
      }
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

  /// iOS before 26 has no system alarms for apps, only notifications.
  private func handleFallback(
    _ call: FlutterMethodCall, _ result: @escaping FlutterResult
  ) {
    switch call.method {
    case "authorization":
      run(result) { await Notifications.permission() }
    case "requestAuthorization":
      run(result) { try await Notifications.requestPermission() }
    case "list":
      run(result) { await Notifications.alarms() }
    case "schedule":
      guard let request = AlarmRequest(call.arguments) else { return badArguments(result) }
      run(result) {
        try await Notifications.schedule(request)
        return nil
      }
    case "cancel":
      guard let id = (call.arguments as? String).flatMap(UUID.init(uuidString:)) else {
        return badArguments(result)
      }
      Notifications.cancel(id)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func scan(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let texts = call.arguments as? [String: Any]
    let scanner = QrScanController(
      hint: texts?["hint"] as? String ?? "",
      noCamera: texts?["noCamera"] as? String ?? ""
    ) { result($0) }
    present(scanner, result)
  }

  private func openObjectCamera(
    _ mode: ObjectCameraController.Mode, _ call: FlutterMethodCall,
    _ result: @escaping FlutterResult
  ) {
    let texts = call.arguments as? [String: String] ?? [:]
    present(ObjectCameraController(mode: mode, texts: texts) { result($0) }, result)
  }

  private func present(_ screen: UIViewController, _ result: FlutterResult) {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow)
    guard let root = window?.rootViewController else {
      return result(FlutterError(code: "SYSTEM_ERROR", message: "No window", details: nil))
    }
    root.present(screen, animated: true)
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
