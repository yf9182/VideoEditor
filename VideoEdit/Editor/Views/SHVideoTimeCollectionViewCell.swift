import UIKit

final class SHVideoTimeCollectionViewCell: UICollectionViewCell {
    private let videoTimeLabel = UILabel()
    private let dotView = UIView()

    override var isSelected: Bool {
        didSet {
            refreshSelectedStyle()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        initSubViews()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func initSubViews() {
        videoTimeLabel.text = "00:00"
        videoTimeLabel.textColor = UIColor.white.withAlphaComponent(0.4)
        videoTimeLabel.font = .systemFont(ofSize: 8, weight: .regular)
        videoTimeLabel.textAlignment = .center
        addSubview(videoTimeLabel)

        dotView.backgroundColor = videoTimeLabel.textColor
        dotView.layer.cornerRadius = 1
        dotView.layer.masksToBounds = true
        addSubview(dotView)

        isUserInteractionEnabled = false
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        videoTimeLabel.frame = CGRect(x: 0, y: 0, width: min(40, bounds.width), height: bounds.height)
        let spaceWidth = max(0, bounds.width - videoTimeLabel.frame.maxX)
        dotView.frame = CGRect(x: videoTimeLabel.frame.maxX + max(0, (spaceWidth - 2) / 2), y: (bounds.height - 2) / 2, width: 2, height: 2)
        dotView.layer.cornerRadius = 1
    }

    private func refreshSelectedStyle() {
        videoTimeLabel.backgroundColor = isSelected ? .gray : .clear
    }

    func setTimeLabelText(text: String) {
        videoTimeLabel.text = text
        setNeedsLayout()
    }
}
