import UIKit
import AVFoundation
import Photos
import UniformTypeIdentifiers

final class VideoImportViewController: UIViewController {
    private var didPresentPicker = false

    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let importButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !didPresentPicker else { return }
        didPresentPicker = true
        presentPicker()
    }

    private func setupUI() {
        view.backgroundColor = UIColor(red: 0.06, green: 0.06, blue: 0.07, alpha: 1)

        titleLabel.text = "VideoEdit"
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 34, weight: .bold)
        titleLabel.textAlignment = .center

        subtitleLabel.text = "Select a video from Photos to start editing."
        subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.7)
        subtitleLabel.font = .systemFont(ofSize: 15, weight: .regular)
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 0

        importButton.setTitle("Choose Video", for: .normal)
        importButton.setTitleColor(.black, for: .normal)
        importButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        importButton.backgroundColor = .white
        importButton.layer.cornerRadius = 14
        importButton.contentEdgeInsets = .init(top: 14, left: 20, bottom: 14, right: 20)
        importButton.addTarget(self, action: #selector(importButtonTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, importButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 18
        view.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24)
        ])
    }

    @objc private func importButtonTapped() {
        didPresentPicker = false
        presentPicker()
    }

    private func presentPicker() {
        guard UIImagePickerController.isSourceTypeAvailable(.photoLibrary) else { return }
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.mediaTypes = [UTType.movie.identifier]
        picker.delegate = self
        picker.videoExportPreset = AVAssetExportPresetPassthrough
        present(picker, animated: true)
    }

    private func openEditor(with url: URL) {
        let editor = VideoEditorViewController(videoURL: url)
        navigationController?.pushViewController(editor, animated: true)
    }
}

extension VideoImportViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)

        if let url = info[.mediaURL] as? URL {
            openEditor(with: url)
        } else if let image = info[.originalImage] as? UIImage {
            debugPrint("Picked image instead of video: \(image)")
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
}
