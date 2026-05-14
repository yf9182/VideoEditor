import UIKit
import AVFoundation
import Photos

final class VideoEditorExportViewController: UIViewController {
    private let project: Project
    private let renderSize: CGSize

    private let progressView = CircularProgressView()
    private let statusLabel = UILabel()
    private let hintLabel = UILabel()
    private let closeButton = UIButton(type: .system)
    private var exportSession: AVAssetExportSession?
    private var progressTimer: Timer?
    private var hasStarted = false

    init(project: Project, renderSize: CGSize) {
        self.project = project
        self.renderSize = renderSize
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        progressTimer?.invalidate()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasStarted else { return }
        hasStarted = true
        startExport()
    }

    private func setupUI() {
        view.backgroundColor = UIColor(red: 0.05, green: 0.05, blue: 0.06, alpha: 1)

        closeButton.setImage(UIImage(systemName: "xmark"), for: .normal)
        closeButton.tintColor = .white
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        progressView.lineWidth = 5
        progressView.mainColor = .white
        progressView.normalColor = UIColor.white.withAlphaComponent(0.12)

        statusLabel.text = "Exporting..."
        statusLabel.textColor = .white
        statusLabel.font = .systemFont(ofSize: 18, weight: .semibold)
        statusLabel.textAlignment = .center

        hintLabel.text = "Keep this screen open until export finishes."
        hintLabel.textColor = UIColor.white.withAlphaComponent(0.7)
        hintLabel.font = .systemFont(ofSize: 13, weight: .regular)
        hintLabel.numberOfLines = 0
        hintLabel.textAlignment = .center

        [closeButton, progressView, statusLabel, hintLabel].forEach {
            view.addSubview($0)
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        NSLayoutConstraint.activate([
            closeButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),

            progressView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            progressView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -20),
            progressView.widthAnchor.constraint(equalToConstant: 180),
            progressView.heightAnchor.constraint(equalToConstant: 180),

            statusLabel.topAnchor.constraint(equalTo: progressView.bottomAnchor, constant: 28),
            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            hintLabel.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            hintLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            hintLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32)
        ])
    }

    private func startExport() {
        guard let (composition, videoComposition, audioMix) = project.createComposition(videoSize: renderSize) else {
            showError("Unable to create export composition.")
            return
        }

        let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent("videoedit-\(UUID().uuidString).mov")
        try? FileManager.default.removeItem(at: outputURL)

        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            showError("Unable to create export session.")
            return
        }

        session.outputURL = outputURL
        session.outputFileType = .mov
        session.videoComposition = videoComposition
        session.audioMix = audioMix
        self.exportSession = session

        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.progressView.setProgress(session.progress, animated: true)
        }

        session.exportAsynchronously { [weak self] in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.progressTimer?.invalidate()
                self.progressTimer = nil

                switch session.status {
                case .completed:
                    self.progressView.setProgress(1, animated: true)
                    self.saveToPhotos(url: outputURL)
                case .failed:
                    self.showError(session.error?.localizedDescription ?? "Export failed.")
                case .cancelled:
                    self.navigationController?.popViewController(animated: true)
                default:
                    break
                }
            }
        }
    }

    private func saveToPhotos(url: URL) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard let self = self else { return }
            guard status == .authorized || status == .limited || status == .notDetermined else {
                DispatchQueue.main.async {
                    self.showError("Photos permission is required to save the export.")
                }
                return
            }

            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { success, error in
                DispatchQueue.main.async {
                    if success {
                        self.statusLabel.text = "Export complete"
                        let alert = UIAlertController(title: "Done", message: "The video was saved to Photos.", preferredStyle: .alert)
                        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
                            self?.navigationController?.popToRootViewController(animated: true)
                        })
                        self.present(alert, animated: true)
                    } else {
                        self.showError(error?.localizedDescription ?? "Failed to save exported video.")
                    }
                }
            }
        }
    }

    @objc private func closeTapped() {
        exportSession?.cancelExport()
        progressTimer?.invalidate()
        progressTimer = nil
        navigationController?.popViewController(animated: true)
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Export Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        })
        present(alert, animated: true)
    }
}
