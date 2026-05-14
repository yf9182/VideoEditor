import UIKit

public final class VerticalButton: UIButton {
    var spacing: CGFloat = 4 {
        didSet { setNeedsLayout() }
    }

    public func configure(image: UIImage?, title: String) {
        setImage(image, for: .normal)
        setTitle(title, for: .normal)
        setTitleColor(.white, for: .normal)
        tintColor = .white
        titleLabel?.font = .systemFont(ofSize: 11, weight: .regular)
        spacing = 4
    }

    public override var intrinsicContentSize: CGSize {
        let imageSize = imageView?.intrinsicContentSize ?? .zero
        let titleSize = titleLabel?.intrinsicContentSize ?? .zero
        return .init(width: max(imageSize.width, titleSize.width), height: imageSize.height + spacing + titleSize.height)
    }

    public override func layoutSubviews() {
        super.layoutSubviews()

        guard let imageView = imageView, let titleLabel = titleLabel else { return }
        let imageSize = imageView.intrinsicContentSize
        let titleSize = titleLabel.sizeThatFits(.init(width: bounds.width, height: .greatestFiniteMagnitude))
        let contentSize = CGSize(width: bounds.width, height: imageSize.height + spacing + titleSize.height)

        imageView.frame = .init(
            x: (bounds.width - imageSize.width) * 0.5,
            y: (bounds.height - contentSize.height) * 0.5,
            width: imageSize.width,
            height: imageSize.height
        )

        titleLabel.frame = CGRect(
            x: (bounds.width - titleSize.width) * 0.5,
            y: imageView.frame.maxY + spacing,
            width: titleSize.width,
            height: titleSize.height
        )
    }
}
