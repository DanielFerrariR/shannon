import AVFoundation
import Flutter
import UIKit

/// The iOS side of the `shannon/scan` channel (Android uses ZXing in
/// MainActivity.kt): `scanQr` shows a full-screen camera and returns the
/// first QR code's text, or nil when cancelled.
final class QrScanChannel {
  private let channel: FlutterMethodChannel
  private weak var registrar: FlutterPluginRegistrar?

  init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    channel = FlutterMethodChannel(name: "shannon/scan", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "scanQr" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let prompt = (call.arguments as? [String: Any])?["prompt"] as? String
      self?.scan(prompt: prompt, result: result)
    }
  }

  private func scan(prompt: String?, result: @escaping FlutterResult) {
    guard let host = topViewController() else {
      result(FlutterError(code: "no_view", message: "No screen to show the camera on", details: nil))
      return
    }
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized:
      present(on: host, prompt: prompt, result: result)
    case .notDetermined:
      AVCaptureDevice.requestAccess(for: .video) { granted in
        DispatchQueue.main.async {
          if granted {
            self.present(on: host, prompt: prompt, result: result)
          } else {
            result(FlutterError(code: "denied", message: "Camera access denied", details: nil))
          }
        }
      }
    default:
      result(FlutterError(
        code: "denied",
        message: "Camera access is off. Allow it in Settings › Shannon, or enter the details by hand.",
        details: nil))
    }
  }

  private func present(on host: UIViewController, prompt: String?, result: @escaping FlutterResult) {
    let scanner = QrScannerViewController()
    scanner.prompt = prompt
    scanner.onFinish = { value in result(value) }
    scanner.modalPresentationStyle = .fullScreen
    host.present(scanner, animated: true)
  }

  private func topViewController() -> UIViewController? {
    var vc = registrar?.viewController
    if vc == nil {
      vc = UIApplication.shared.connectedScenes
        .compactMap { ($0 as? UIWindowScene)?.keyWindow }
        .first?.rootViewController
    }
    while let presented = vc?.presentedViewController { vc = presented }
    return vc
  }
}

private final class QrScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
  var prompt: String?
  var onFinish: ((String?) -> Void)?

  private let session = AVCaptureSession()
  private var finished = false

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black

    guard let device = AVCaptureDevice.default(for: .video),
      let input = try? AVCaptureDeviceInput(device: device),
      session.canAddInput(input)
    else {
      showMessage("No camera available")
      addCancelButton()
      return
    }
    session.addInput(input)
    let output = AVCaptureMetadataOutput()
    if session.canAddOutput(output) {
      session.addOutput(output)
      output.setMetadataObjectsDelegate(self, queue: .main)
      output.metadataObjectTypes = [.qr]
    }
    let preview = AVCaptureVideoPreviewLayer(session: session)
    preview.videoGravity = .resizeAspectFill
    preview.frame = view.layer.bounds
    view.layer.addSublayer(preview)

    if let prompt { showMessage(prompt) }
    addCancelButton()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    view.layer.sublayers?.compactMap { $0 as? AVCaptureVideoPreviewLayer }.first?.frame = view.layer.bounds
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    DispatchQueue.global(qos: .userInitiated).async { [session] in session.startRunning() }
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    DispatchQueue.global(qos: .userInitiated).async { [session] in session.stopRunning() }
  }

  func metadataOutput(
    _ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
    from connection: AVCaptureConnection
  ) {
    guard let code = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
      let value = code.stringValue
    else { return }
    UINotificationFeedbackGenerator().notificationOccurred(.success)
    finish(value)
  }

  @objc private func cancel() { finish(nil) }

  private func finish(_ value: String?) {
    guard !finished else { return }
    finished = true
    dismiss(animated: true) { [onFinish] in onFinish?(value) }
  }

  private func showMessage(_ text: String) {
    let label = UILabel()
    label.text = text
    label.textColor = .white
    label.numberOfLines = 0
    label.textAlignment = .center
    label.font = .preferredFont(forTextStyle: .headline)
    label.backgroundColor = UIColor.black.withAlphaComponent(0.55)
    label.layer.cornerRadius = 10
    label.clipsToBounds = true
    label.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(label)
    NSLayoutConstraint.activate([
      label.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
      label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
      label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
      label.heightAnchor.constraint(greaterThanOrEqualToConstant: 56),
    ])
  }

  private func addCancelButton() {
    var config = UIButton.Configuration.filled()
    config.title = "Cancel"
    config.cornerStyle = .capsule
    config.baseBackgroundColor = UIColor.black.withAlphaComponent(0.6)
    let button = UIButton(configuration: config)
    button.addTarget(self, action: #selector(cancel), for: .touchUpInside)
    button.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(button)
    NSLayoutConstraint.activate([
      button.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
      button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      button.widthAnchor.constraint(equalToConstant: 140),
      button.heightAnchor.constraint(equalToConstant: 48),
    ])
  }
}
