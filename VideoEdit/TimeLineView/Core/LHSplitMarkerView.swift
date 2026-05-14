import UIKit

final class LHSplitMarkerView: UIView {
    static let markerSize: CGFloat = 18
    static let hollowHeight: CGFloat = 8.5
    static let hollowWidth: CGFloat = 1

    private let containerView = UIView()
    private let lineView = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = .clear
        clipsToBounds = false
        isUserInteractionEnabled = false

        containerView.backgroundColor = .white
        containerView.layer.cornerRadius = 4
        containerView.layer.shadowColor = UIColor.black.cgColor
        containerView.layer.shadowOffset = CGSize(width: 0, height: 2)
        containerView.layer.shadowRadius = 4
        containerView.layer.shadowOpacity = 0.3
        addSubview(containerView)

        lineView.backgroundColor = .black
        lineView.layer.cornerRadius = Self.hollowWidth / 2
        containerView.addSubview(lineView)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        containerView.frame = CGRect(x: (bounds.width - Self.markerSize) * 0.5,
                                     y: (bounds.height - Self.markerSize) * 0.5,
                                     width: Self.markerSize,
                                     height: Self.markerSize)
        lineView.frame = CGRect(x: (Self.markerSize - Self.hollowWidth) * 0.5,
                                y: (Self.markerSize - Self.hollowHeight) * 0.5,
                                width: Self.hollowWidth,
                                height: Self.hollowHeight)
    }

    func updatePosition(x: CGFloat, y: CGFloat, clipHeight: CGFloat) {
        frame.origin.x = x - Self.markerSize / 2
        let clipCenterY = y + clipHeight / 2
        frame.origin.y = clipCenterY - Self.markerSize / 2
        frame.size = CGSize(width: Self.markerSize, height: Self.markerSize)
    }
}
