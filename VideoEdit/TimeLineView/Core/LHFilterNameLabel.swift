import UIKit

public final class LHFilterNameLabel: UILabel {
    public var maxWidth: CGFloat = 44 {
        didSet { frame.size.width = maxWidth }
    }

    public var filterName: String? {
        didSet { text = filterName }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        font = .systemFont(ofSize: 8, weight: .regular)
        textAlignment = .center
        textColor = .white
        backgroundColor = UIColor.black.withAlphaComponent(0.7)
        layer.cornerRadius = 0
        layer.masksToBounds = true
        numberOfLines = 1
        lineBreakMode = .byTruncatingTail
        frame.size.width = maxWidth
        frame.size.height = 14
    }

    public func update(frame: CGRect, filterName: String?, maxWidth: CGFloat) {
        self.maxWidth = maxWidth
        self.filterName = filterName
        self.frame = frame
    }
}
