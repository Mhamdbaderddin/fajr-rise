import AVFoundation
import CoreImage
import UIKit

/// Takes the reference photos, or watches the live camera for the object.
///
/// It only ever uses live camera pictures. Nothing can be picked from the photo
/// library. A photo shown on another screen may still fool it.
final class ObjectCameraController: UIViewController,
  AVCaptureVideoDataOutputSampleBufferDelegate
{
  enum Mode { case setup, match }

  private static let objectCount = 4
  private static let elsewhereCount = 3
  /// About one second of agreement, so one lucky picture is not enough.
  private static let matchesNeeded = 4
  private static let interval = 0.25
  private static let backupAfter = 60.0

  private let mode: Mode
  private let texts: [String: String]
  private var completion: ((String?) -> Void)?

  private let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "fajrrise.object")
  private let context = CIContext()
  private var camera: AVCaptureDevice?

  // Used only on `queue`.
  private var matcher: ObjectMatcher?
  private var object: [CGImage] = []
  private var elsewhere: [CGImage] = []
  private var takeNext = false
  private var streak = 0
  private var lastCheck = 0.0

  private var previewLayer: AVCaptureVideoPreviewLayer?
  private let frame = UIView()
  private let label = UILabel()
  private let shutter = UIButton(type: .custom)
  private let backup = UIButton(type: .system)
  private var backupTimer: Timer?

  init(mode: Mode, texts: [String: String], completion: @escaping (String?) -> Void) {
    self.mode = mode
    self.texts = texts
    self.completion = completion
    super.init(nibName: nil, bundle: nil)
    modalPresentationStyle = .fullScreen
  }

  required init?(coder: NSCoder) { nil }

  private func text(_ key: String) -> String { texts[key] ?? "" }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    let layer = AVCaptureVideoPreviewLayer(session: session)
    layer.videoGravity = .resizeAspect
    view.layer.addSublayer(layer)
    previewLayer = layer
    buildControls()
    label.text = mode == .match ? text("hint") : stepText(taken: 0)
    AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
      DispatchQueue.main.async {
        granted ? self?.startCamera() : self?.showProblem("noCamera")
      }
    }
  }

  private func buildControls() {
    frame.layer.borderColor = UIColor.white.cgColor
    frame.layer.borderWidth = 3
    frame.layer.cornerRadius = 16
    frame.isUserInteractionEnabled = false
    view.addSubview(frame)

    label.textColor = .white
    label.numberOfLines = 0
    label.textAlignment = .center
    label.font = .preferredFont(forTextStyle: .title3)

    let close = UIButton(type: .close, primaryAction: UIAction { [weak self] _ in
      self?.finish(nil)
    })
    let torch = UIButton(type: .system, primaryAction: UIAction { [weak self] _ in
      self?.toggleTorch()
    })
    torch.setImage(UIImage(systemName: "flashlight.on.fill"), for: .normal)
    torch.tintColor = .white
    torch.accessibilityLabel = text("light")

    shutter.backgroundColor = .white
    shutter.layer.cornerRadius = 36
    shutter.accessibilityLabel = text("take")
    shutter.isHidden = true
    shutter.addAction(UIAction { [weak self] _ in self?.takePhoto() }, for: .touchUpInside)

    backup.setTitle(text("backup"), for: .normal)
    backup.titleLabel?.font = .preferredFont(forTextStyle: .title3)
    backup.tintColor = .white
    backup.isHidden = true
    backup.addAction(UIAction { [weak self] _ in self?.finish("backup") }, for: .touchUpInside)

    for item in [close, torch, label, shutter, backup] as [UIView] {
      item.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(item)
    }
    let safe = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      close.topAnchor.constraint(equalTo: safe.topAnchor, constant: 12),
      close.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
      close.widthAnchor.constraint(equalToConstant: 44),
      close.heightAnchor.constraint(equalToConstant: 44),
      torch.centerYAnchor.constraint(equalTo: close.centerYAnchor),
      torch.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
      torch.widthAnchor.constraint(equalToConstant: 44),
      torch.heightAnchor.constraint(equalToConstant: 44),
      label.topAnchor.constraint(equalTo: close.bottomAnchor, constant: 8),
      label.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 24),
      label.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -24),
      shutter.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
      shutter.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -24),
      shutter.widthAnchor.constraint(equalToConstant: 72),
      shutter.heightAnchor.constraint(equalToConstant: 72),
      backup.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
      backup.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -32),
    ])
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    previewLayer?.frame = view.bounds
    // The camera picture is 9:16 and fully visible, and the middle square of
    // it is what gets compared.
    let side = min(view.bounds.width, view.bounds.height * 9 / 16)
    frame.bounds = CGRect(x: 0, y: 0, width: side, height: side)
    frame.center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
  }

  private func showProblem(_ key: String) {
    label.text = text(key)
    shutter.isHidden = true
    offerBackup()
  }

  private func offerBackup() {
    backup.isHidden = mode == .setup || text("backup").isEmpty
  }

  private func startCamera() {
    let output = AVCaptureVideoDataOutput()
    guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
      let input = try? AVCaptureDeviceInput(device: camera),
      session.canAddInput(input), session.canAddOutput(output)
    else { return showProblem("noCamera") }
    session.beginConfiguration()
    session.sessionPreset = .hd1280x720
    session.addInput(input)
    session.addOutput(output)
    output.alwaysDiscardsLateVideoFrames = true
    output.setSampleBufferDelegate(self, queue: queue)
    if let connection = output.connection(with: .video), connection.isVideoOrientationSupported {
      connection.videoOrientation = .portrait
    }
    session.commitConfiguration()
    self.camera = camera

    queue.async { [weak self] in
      guard let self else { return }
      if self.mode == .match {
        do {
          self.matcher = try ObjectPhotos.matcher()
        } catch {
          return DispatchQueue.main.async { self.showProblem("missing") }
        }
      }
      self.session.startRunning()
    }
    if mode == .setup {
      shutter.isHidden = false
    } else {
      backupTimer = Timer.scheduledTimer(
        withTimeInterval: Self.backupAfter, repeats: false
      ) { [weak self] _ in self?.offerBackup() }
    }
  }

  private func toggleTorch() {
    guard let camera, camera.hasTorch, (try? camera.lockForConfiguration()) != nil else { return }
    camera.torchMode = camera.torchMode == .on ? .off : .on
    camera.unlockForConfiguration()
  }

  // MARK: Pictures

  func captureOutput(
    _ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    let now = CACurrentMediaTime()
    switch mode {
    case .setup:
      guard takeNext, let image = square(buffer) else { return }
      takeNext = false
      keep(image)
    case .match:
      guard let matcher, now - lastCheck >= Self.interval, let image = square(buffer) else { return }
      lastCheck = now
      streak = (try? matcher.matches(image)) == true ? streak + 1 : 0
      let good = streak > 0
      let done = streak >= Self.matchesNeeded
      DispatchQueue.main.async { [weak self] in
        self?.frame.layer.borderColor = (good ? UIColor.systemGreen : .white).cgColor
        if done { self?.finish("match") }
      }
    }
  }

  /// The middle square, made smaller. Setup and matching use the same steps.
  private func square(_ buffer: CMSampleBuffer) -> CGImage? {
    guard let pixels = CMSampleBufferGetImageBuffer(buffer) else { return nil }
    let image = CIImage(cvPixelBuffer: pixels)
    let side = min(image.extent.width, image.extent.height)
    let area = CGRect(
      x: image.extent.midX - side / 2, y: image.extent.midY - side / 2, width: side, height: side)
    let scale = 512 / side
    let small = image.cropped(to: area)
      .transformed(by: CGAffineTransform(translationX: -area.minX, y: -area.minY))
      .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    return context.createCGImage(small, from: CGRect(x: 0, y: 0, width: 512, height: 512))
  }

  // MARK: Setup

  private func takePhoto() {
    shutter.isEnabled = false
    queue.async { [weak self] in self?.takeNext = true }
  }

  private func stepText(taken: Int) -> String {
    let atObject = taken < Self.objectCount
    let number = atObject ? taken + 1 : taken - Self.objectCount + 1
    let total = atObject ? Self.objectCount : Self.elsewhereCount
    return text(atObject ? "objectStep" : "bedStep")
      .replacingOccurrences(of: "{}", with: "\(number)/\(total)")
  }

  /// Runs on `queue`.
  private func keep(_ image: CGImage) {
    if object.count < Self.objectCount { object.append(image) } else { elsewhere.append(image) }
    let taken = object.count + elsewhere.count
    guard taken == Self.objectCount + Self.elsewhereCount else {
      return DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        self.label.text = self.stepText(taken: taken)
        self.shutter.isEnabled = true
      }
    }
    do {
      // Only photos that work are saved, so older ones are never lost.
      _ = try ObjectMatcher(object: object, elsewhere: elsewhere)
      try ObjectPhotos.save(object: object, elsewhere: elsewhere)
      DispatchQueue.main.async { [weak self] in self?.finish("saved") }
    } catch {
      object = []
      elsewhere = []
      let key = error is ObjectMatchError ? "tooSimilar" : "saveFailed"
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        self.label.text = self.text(key) + "\n" + self.stepText(taken: 0)
        self.shutter.isEnabled = true
      }
    }
  }

  private func finish(_ answer: String?) {
    guard let completion else { return }
    self.completion = nil
    backupTimer?.invalidate()
    // Stopping the camera also turns the light off.
    queue.async { [session] in session.stopRunning() }
    dismiss(animated: true) { completion(answer) }
  }
}
