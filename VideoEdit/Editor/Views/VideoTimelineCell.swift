import UIKit
import AVFoundation

final class VideoTimelineCell: UICollectionViewCell {
    enum TrimSide {
        case left
        case right
    }

    var onTrim: ((VideoTimelineCell, TrimSide, CGFloat, UIGestureRecognizer.State) -> Void)?

    private let thumbnailView = UIImageView()
    private let selectionOverlay = UIView()
    private let leftHandle = UIView()
    private let rightHandle = UIView()
    private let titleLabel = UILabel()
    private let trimShadeView = UIView()

    private var previewLeftInset: CGFloat = 0
    private var previewRightInset: CGFloat = 0
    private var panStartLeftInset: CGFloat = 0
    private var panStartRightInset: CGFloat = 0
    private var lastLeftTranslationX: CGFloat = 0
    private var lastRightTranslationX: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        thumbnailView.image = nil
        previewLeftInset = 0
        previewRightInset = 0
        lastLeftTranslationX = 0
        lastRightTranslationX = 0
        selectionOverlay.isHidden = true
        trimShadeView.alpha = 0
    }

    private func setupUI() {
        contentView.backgroundColor = .clear
        layer.cornerRadius = 12
        layer.masksToBounds = true

        thumbnailView.contentMode = .scaleAspectFill
        thumbnailView.clipsToBounds = true
        thumbnailView.backgroundColor = UIColor.white.withAlphaComponent(0.06)
        contentView.addSubview(thumbnailView)

        selectionOverlay.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.18)
        selectionOverlay.layer.borderColor = UIColor.systemBlue.cgColor
        selectionOverlay.layer.borderWidth = 2
        selectionOverlay.isHidden = true
        contentView.addSubview(selectionOverlay)

        trimShadeView.backgroundColor = UIColor.black.withAlphaComponent(0.28)
        trimShadeView.alpha = 0
        contentView.addSubview(trimShadeView)

        [leftHandle, rightHandle].forEach {
            $0.backgroundColor = UIColor.white.withAlphaComponent(0.9)
            $0.layer.cornerRadius = 2
            contentView.addSubview($0)
        }

        titleLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        titleLabel.layer.cornerRadius = 4
        titleLabel.layer.masksToBounds = true
        contentView.addSubview(titleLabel)

        let leftPan = UIPanGestureRecognizer(target: self, action: #selector(handleLeftPan(_:)))
        leftHandle.addGestureRecognizer(leftPan)

        let rightPan = UIPanGestureRecognizer(target: self, action: #selector(handleRightPan(_:)))
        rightHandle.addGestureRecognizer(rightPan)
    }

    func configure(clip: Clip, selected: Bool, durationText: String) {
        selectionOverlay.isHidden = !selected
        titleLabel.text = " \(durationText) "
        thumbnailView.backgroundColor = UIColor.white.withAlphaComponent(0.06)
        trimShadeView.alpha = 0
        previewLeftInset = 0
        previewRightInset = 0
        lastLeftTranslationX = 0
        lastRightTranslationX = 0
        setNeedsLayout()
    }

    func setThumbnail(_ image: UIImage?) {
        thumbnailView.image = image
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let handleWidth: CGFloat = 6
        let handleHeight = bounds.height * 0.55
        let activeRect = bounds.inset(by: UIEdgeInsets(top: 0, left: previewLeftInset, bottom: 0, right: previewRightInset))

        thumbnailView.frame = activeRect
        selectionOverlay.frame = bounds
        trimShadeView.frame = bounds

        leftHandle.frame = CGRect(
            x: activeRect.minX + 1,
            y: (bounds.height - handleHeight) * 0.5,
            width: handleWidth,
            height: handleHeight
        )

        rightHandle.frame = CGRect(
            x: max(activeRect.maxX - handleWidth - 1, activeRect.minX + 1),
            y: (bounds.height - handleHeight) * 0.5,
            width: handleWidth,
            height: handleHeight
        )

        titleLabel.sizeToFit()
        let titleSize = titleLabel.bounds.size
        titleLabel.frame = CGRect(
            x: max(8, (bounds.width - titleSize.width) * 0.5),
            y: bounds.height - 22,
            width: min(bounds.width - 16, titleSize.width + 12),
            height: 16
        )
    }

    @objc private func handleLeftPan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: contentView)
        if gesture.state == .began {
            panStartLeftInset = previewLeftInset
            lastLeftTranslationX = 0
            trimShadeView.alpha = 1
        }

        let minimumPreviewInset: CGFloat = 0
        let current = max(minimumPreviewInset, panStartLeftInset + translation.x)
        previewLeftInset = min(current, max(0, bounds.width - 72))
        trimShadeView.alpha = 1
        setNeedsLayout()
        let delta = translation.x - lastLeftTranslationX
        lastLeftTranslationX = translation.x
        onTrim?(self, .left, delta, gesture.state)
        if gesture.state == .ended || gesture.state == .cancelled || gesture.state == .failed {
            gesture.setTranslation(.zero, in: contentView)
            lastLeftTranslationX = 0
            trimShadeView.alpha = 0
        }
    }

    @objc private func handleRightPan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: contentView)
        if gesture.state == .began {
            panStartRightInset = previewRightInset
            lastRightTranslationX = 0
            trimShadeView.alpha = 1
        }

        let minimumPreviewInset: CGFloat = 0
        let current = max(minimumPreviewInset, panStartRightInset - translation.x)
        previewRightInset = min(current, max(0, bounds.width - 72))
        trimShadeView.alpha = 1
        setNeedsLayout()
        let delta = translation.x - lastRightTranslationX
        lastRightTranslationX = translation.x
        onTrim?(self, .right, delta, gesture.state)
        if gesture.state == .ended || gesture.state == .cancelled || gesture.state == .failed {
            gesture.setTranslation(.zero, in: contentView)
            lastRightTranslationX = 0
            trimShadeView.alpha = 0
        }
    }
}
