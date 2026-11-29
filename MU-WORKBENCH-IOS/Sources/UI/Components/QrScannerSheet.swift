import SwiftUI
import AVFoundation

struct QrScannerSheet: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.muColors) private var colors

    @State private var manualQr: String = ""
    @State private var scannedOnce: Bool = false

    var body: some View {
        NavigationStack {
            ZStack {
                colors.paper.ignoresSafeArea()
                VStack(spacing: 14) {
                    ZStack {
                        QrCameraPreview(isScanning: !scannedOnce && !vm.qrBusy) { code in
                            guard !scannedOnce else { return }
                            scannedOnce = true
                            MuHaptic.impact(.medium)
                            Task { await vm.submitQrCheckin(rawQr: code) }
                        }
                        .frame(height: 290)
                        .clipShape(RoundedRectangle(cornerRadius: colors.cardRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: colors.cardRadius)
                                .stroke(colors.accent, lineWidth: 2)
                        )

                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.white.opacity(0.8), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                            .frame(width: 180, height: 180)

                        if vm.qrBusy {
                            Color.black.opacity(0.45)
                                .clipShape(RoundedRectangle(cornerRadius: colors.cardRadius))
                            ProgressView("正在签到...")
                                .tint(.white)
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal, 16)

                    if let res = vm.qrResult {
                        MuCard {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: res.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                        .foregroundColor(res.ok ? colors.ok : colors.danger)
                                    Text(res.summaryMsg)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(colors.ink)
                                    Spacer()
                                }
                                Text("内容：\(res.qrText)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(colors.ink2)
                                    .lineLimit(2)
                                if !res.ok {
                                    Button("重新扫码") {
                                        vm.qrResult = nil
                                        scannedOnce = false
                                    }
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(colors.accent)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }

                    MuCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("手动粘贴签到码 / 链接")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(colors.ink2)
                            HStack(spacing: 8) {
                                TextField("checkwork|id=... 或 URL", text: $manualQr)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 13))
                                MuTactileButton(action: {
                                    let q = manualQr.trimmingCharacters(in: .whitespacesAndNewlines)
                                    guard !q.isEmpty else { return }
                                    Task { await vm.submitQrCheckin(rawQr: q) }
                                }) {
                                    Text("签到")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(colors.accent)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    Spacer()
                }
                .padding(.top, 12)
            }
            .navigationTitle("云邮扫码签到")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

private struct QrCameraPreview: UIViewControllerRepresentable {
    var isScanning: Bool
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> QrCameraVC {
        let vc = QrCameraVC()
        vc.onCode = onCode
        return vc
    }

    func updateUIViewController(_ uiViewController: QrCameraVC, context: Context) {
        uiViewController.onCode = onCode
        uiViewController.setScanning(isScanning)
    }
}

private final class QrCameraVC: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    private var session: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var active = true
    private let statusLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        statusLabel.textColor = .white
        statusLabel.font = .systemFont(ofSize: 13, weight: .medium)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)
        NSLayoutConstraint.activate([
            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            statusLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16)
        ])
        setupCamera()
    }

    private func setupCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] ok in
                DispatchQueue.main.async {
                    if ok { self?.startSession() }
                    else { self?.statusLabel.text = "请在系统设置中开启相机权限" }
                }
            }
        default:
            statusLabel.text = "相机权限未开启，请在系统设置中授权"
        }
    }

    private func startSession() {
        guard session == nil else { return }
        let sess = AVCaptureSession()
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              sess.canAddInput(input) else {
            statusLabel.text = "当前设备不支持相机扫码"
            return
        }
        sess.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard sess.canAddOutput(output) else { return }
        sess.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]

        let layer = AVCaptureVideoPreviewLayer(session: sess)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.insertSublayer(layer, at: 0)
        self.previewLayer = layer
        self.session = sess
        statusLabel.text = ""
        DispatchQueue.global(qos: .userInitiated).async {
            sess.startRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    func setScanning(_ val: Bool) {
        active = val
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard active,
              let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              obj.type == .qr,
              let str = obj.stringValue, !str.isEmpty else { return }
        onCode?(str)
    }

    deinit {
        session?.stopRunning()
    }
}
