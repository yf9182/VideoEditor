import UIKit

public final class LHElementSelectBar: UIView {
    public enum Style {
        case editable
        case indicator
    }

    private enum Constants {
        static let defaultContentInsets = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)
    }

    public var barWidth: CGFloat = 20 { didSet { setNeedsLayout() } }
    public var selectedBorderWidth: CGFloat = 1.5 {
        didSet { layer.borderWidth = selectedBorderWidth; setNeedsLayout() }
    }
    public var contentEdgeInsets: UIEdgeInsets = Constants.defaultContentInsets

    private let lineWidth: CGFloat = 2
    private let lineHeight: CGFloat = 12
    private var leftBarLine: UIView?
    private var rightBarLine: UIView?
    private var currentStyle: Style = .editable

    public lazy var leftBar: UIImageView = {
        let imageView = UIImageView()
        imageView.backgroundColor = .white
        imageView.layer.cornerRadius = 2
        imageView.isUserInteractionEnabled = true
        let line = UIView()
        line.backgroundColor = .black
        line.layer.cornerRadius = 1
        imageView.addSubview(line)
        leftBarLine = line
        return imageView
    }()

    public lazy var rightBar: UIImageView = {
        let imageView = UIImageView()
        imageView.backgroundColor = .white
        imageView.layer.cornerRadius = 2
        imageView.isUserInteractionEnabled = true
        let line = UIView()
        line.backgroundColor = .black
        line.layer.cornerRadius = 1
        imageView.addSubview(line)
        rightBarLine = line
        return imageView
    }()

    private lazy var borderLayer: CALayer = {
        let layer = CALayer()
        layer.borderColor = UIColor.white.cgColor
        layer.borderWidth = selectedBorderWidth
        self.layer.insertSublayer(layer, at: 0)
        return layer
    }()

    public var videoTime: Double = 0 {
        didSet {
            let minutes = Int(videoTime / 60)
            let seconds = Int(videoTime.truncatingRemainder(dividingBy: 60))
            let timeString = String(format: "%02d:%02d", minutes, seconds)
            timeLabel.text = timeString
            setNeedsLayout()
        }
    }

    private lazy var timeLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 8, weight: .regular)
        label.textAlignment = .center
        label.textColor = .white
        label.layer.cornerRadius = 0
        label.layer.masksToBounds = true
        label.text = "00:00"
        label.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        addSubview(label)
        return label
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        clipsToBounds = true
        addSubview(leftBar)
        addSubview(timeLabel)
        addSubview(rightBar)
        apply(style: currentStyle)
    }

    override public func layoutSubviews() {
        super.layoutSubviews()

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let leftInset = max(contentEdgeInsets.left - selectedBorderWidth, 0)
        let rightInset = max(contentEdgeInsets.right - selectedBorderWidth, 0)
        borderLayer.frame = CGRect(x: leftInset, y: 0, width: bounds.width - leftInset - rightInset, height: bounds.height)
        CATransaction.commit()

        leftBar.frame = CGRect(x: 0, y: 0, width: barWidth, height: bounds.height)
        rightBar.frame = CGRect(x: bounds.width - barWidth, y: 0, width: barWidth, height: bounds.height)
        leftBarLine?.frame = CGRect(x: (barWidth - lineWidth) / 2, y: (bounds.height - lineHeight) / 2, width: lineWidth, height: lineHeight)
        rightBarLine?.frame = CGRect(x: (barWidth - lineWidth) / 2, y: (bounds.height - lineHeight) / 2, width: lineWidth, height: lineHeight)
    }

    public func updateLayout(with frame: CGRect) {
        if frame.width > 0, frame.height > 0 {
            self.frame = CGRect(x: frame.minX - contentEdgeInsets.left,
                                y: frame.minY - selectedBorderWidth,
                                width: frame.width + contentEdgeInsets.left + contentEdgeInsets.right,
                                height: frame.height + selectedBorderWidth * 2)
        } else {
            self.frame = .zero
        }
    }

    public func apply(style: Style) {
        currentStyle = style
        switch style {
        case .editable:
            contentEdgeInsets = Constants.defaultContentInsets
            leftBar.isHidden = false
            rightBar.isHidden = false
            timeLabel.frame = CGRect(x: barWidth, y: 0, width: 46, height: 14)
        case .indicator:
            contentEdgeInsets = .zero
            leftBar.isHidden = true
            rightBar.isHidden = true
            timeLabel.frame = CGRect(x: 1.5, y: 1.5, width: 46, height: 14)
        }
        setNeedsLayout()
    }
}
