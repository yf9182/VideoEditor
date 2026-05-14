import UIKit
import SnapKit

final class VideoEditorVolumeView: UIView {
    var onCancel: (() -> Void)?
    var onConfirm: ((Float) -> Void)?
    var onValueChanged: ((Float) -> Void)?

    private let dimmingView = UIView()
    private let containerView = UIView()
    private let titleLabel = UILabel()
    private let slider = CustomSlider()
    private let valueLabel = UILabel()
    private let cancelButton = UIButton(type: .system)
    private let confirmButton = UIButton(type: .system)

    var volume: Float {
        get { slider.value }
        set {
            slider.value = newValue
            updateValueLabel(newValue)
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = .clear

        dimmingView.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        addSubview(dimmingView)
        let tap = UITapGestureRecognizer(target: self, action: #selector(cancelTapped))
        dimmingView.addGestureRecognizer(tap)

        containerView.backgroundColor = UIColor(red: 0.12, green: 0.12, blue: 0.13, alpha: 1)
        containerView.layer.cornerRadius = 18
        containerView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        addSubview(containerView)

        titleLabel.text = "Volume"
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        containerView.addSubview(titleLabel)

        valueLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        valueLabel.textAlignment = .center
        containerView.addSubview(valueLabel)

        slider.minimumValue = 0
        slider.maximumValue = 1
        slider.value = 0.5
        slider.minimumTrackTintColor = .white
        slider.maximumTrackTintColor = UIColor.white.withAlphaComponent(0.15)
        slider.thumbTintColor = .white
        slider.trackHeight = 4
        slider.addTarget(self, action: #selector(sliderChanged(_:)), for: .valueChanged)
        containerView.addSubview(slider)

        cancelButton.setTitle("Cancel", for: .normal)
        cancelButton.setTitleColor(UIColor.white.withAlphaComponent(0.7), for: .normal)
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        containerView.addSubview(cancelButton)

        confirmButton.setTitle("Done", for: .normal)
        confirmButton.setTitleColor(.systemBlue, for: .normal)
        confirmButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        confirmButton.addTarget(self, action: #selector(confirmTapped), for: .touchUpInside)
        containerView.addSubview(confirmButton)

        dimmingView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        containerView.snp.makeConstraints { make in
            make.leading.trailing.bottom.equalToSuperview()
            make.height.equalTo(230)
        }

        titleLabel.snp.makeConstraints { make in
            make.top.equalToSuperview().offset(16)
            make.centerX.equalToSuperview()
        }

        valueLabel.snp.makeConstraints { make in
            make.top.equalTo(titleLabel.snp.bottom).offset(8)
            make.centerX.equalToSuperview()
        }

        slider.snp.makeConstraints { make in
            make.top.equalTo(valueLabel.snp.bottom).offset(20)
            make.leading.equalToSuperview().offset(24)
            make.trailing.equalToSuperview().offset(-24)
        }

        cancelButton.snp.makeConstraints { make in
            make.leading.equalToSuperview().offset(24)
            make.bottom.equalToSuperview().offset(-18)
        }

        confirmButton.snp.makeConstraints { make in
            make.trailing.equalToSuperview().offset(-24)
            make.bottom.equalToSuperview().offset(-18)
        }

        updateValueLabel(slider.value)
    }

    @objc private func sliderChanged(_ sender: UISlider) {
        updateValueLabel(sender.value)
        onValueChanged?(sender.value)
    }

    @objc private func cancelTapped() {
        onCancel?()
    }

    @objc private func confirmTapped() {
        onConfirm?(slider.value)
    }

    private func updateValueLabel(_ value: Float) {
        valueLabel.text = String(format: "%.0f%%", value * 100)
    }
}
