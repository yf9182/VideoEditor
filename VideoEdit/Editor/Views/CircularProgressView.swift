import UIKit

final class CircularProgressView: UIView {
    var lineWidth: CGFloat = 2 {
        didSet {
            backgroundLayer.lineWidth = lineWidth
            progressLayer.lineWidth = lineWidth
            setNeedsLayout()
        }
    }

    var mainColor: UIColor = .white {
        didSet { progressLayer.strokeColor = mainColor.cgColor }
    }

    var normalColor: UIColor = .white.withAlphaComponent(0.1) {
        didSet { backgroundLayer.strokeColor = normalColor.cgColor }
    }

    private let backgroundLayer = CAShapeLayer()
    private let progressLayer = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }

    private func setupView() {
        backgroundLayer.strokeColor = normalColor.cgColor
        backgroundLayer.lineWidth = lineWidth
        backgroundLayer.fillColor = UIColor.clear.cgColor
        backgroundLayer.lineCap = .round
        layer.addSublayer(backgroundLayer)

        progressLayer.strokeColor = mainColor.cgColor
        progressLayer.lineWidth = lineWidth
        progressLayer.fillColor = UIColor.clear.cgColor
        progressLayer.lineCap = .round
        progressLayer.strokeEnd = 0
        layer.addSublayer(progressLayer)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        backgroundLayer.frame = bounds
        progressLayer.frame = bounds
        let path = circularPath().cgPath
        backgroundLayer.path = path
        progressLayer.path = path
    }

    private func circularPath() -> UIBezierPath {
        guard bounds.width > 4, bounds.height > 4 else { return UIBezierPath() }
        let center = CGPoint(x: bounds.width / 2, y: bounds.height / 2)
        let radius = min(bounds.width, bounds.height) / 2 - lineWidth
        return UIBezierPath(arcCenter: center, radius: radius, startAngle: -CGFloat.pi / 2, endAngle: 1.5 * CGFloat.pi, clockwise: true)
    }

    func setProgress(_ progress: Float, animated: Bool) {
        let clamped = min(max(progress, 0), 1)
        if animated {
            let animation = CABasicAnimation(keyPath: "strokeEnd")
            animation.fromValue = progressLayer.strokeEnd
            animation.toValue = clamped
            animation.duration = 0.2
            progressLayer.add(animation, forKey: "progress")
        }
        progressLayer.strokeEnd = CGFloat(clamped)
    }
}

