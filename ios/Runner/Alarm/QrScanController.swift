import AVFoundation
import UIKit

/// Reads one QR code with Apple's built-in detector, entirely on the phone.
final class QrScanController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
  private let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "fajrrise.camera")
  private let hint: String
  private let noCamera: String
  private var completion: ((String?) -> Void)?
  private var previewLayer: AVCaptureVideoPreviewLayer?
  private let label = UILabel()

  init(hint: String, noCamera: String, completion: @escaping (String?) -> Void) {
    self.hint = hint
    self.noCamera = noCamera
    self.completion = completion
    super.init(nibName: nil, bundle: nil)
    modalPresentationStyle = .fullScreen
  }

  required init?(coder: NSCoder) { nil }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    let layer = AVCaptureVideoPreviewLayer(session: session)
    layer.videoGravity = .resizeAspectFill
    view.layer.addSublayer(layer)
    previewLayer = layer

    label.text = hint
    label.textColor = .white
    label.numberOfLines = 0
    label.textAlignment = .center
    label.font = .preferredFont(forTextStyle: .title3)
    let close = UIButton(type: .close, primaryAction: UIAction { [weak self] _ in
      self?.finish(nil)
    })
    for item in [label, close] as [UIView] {
      item.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(item)
    }
    let safe = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      close.topAnchor.constraint(equalTo: safe.topAnchor, constant: 16),
      close.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
      close.widthAnchor.constraint(equalToConstant: 44),
      close.heightAnchor.constraint(equalToConstant: 44),
      label.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 24),
      label.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -24),
      label.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -32),
    ])
    AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
      DispatchQueue.main.async { granted ? self?.startCamera() : self?.showNoCamera() }
    }
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    previewLayer?.frame = view.bounds
  }

  private func showNoCamera() { label.text = noCamera }

  private func startCamera() {
    let output = AVCaptureMetadataOutput()
    guard let camera = AVCaptureDevice.default(for: .video),
      let input = try? AVCaptureDeviceInput(device: camera),
      session.canAddInput(input), session.canAddOutput(output)
    else { return showNoCamera() }
    session.addInput(input)
    session.addOutput(output)
    guard output.availableMetadataObjectTypes.contains(.qr) else { return showNoCamera() }
    output.setMetadataObjectsDelegate(self, queue: .main)
    output.metadataObjectTypes = [.qr]
    queue.async { [session] in session.startRunning() }
  }

  func metadataOutput(
    _ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject],
    from connection: AVCaptureConnection
  ) {
    let codes = objects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
    if let text = codes.first { finish(text) }
  }

  private func finish(_ text: String?) {
    guard let completion else { return }
    self.completion = nil
    queue.async { [session] in session.stopRunning() }
    dismiss(animated: true) { completion(text) }
  }
}
