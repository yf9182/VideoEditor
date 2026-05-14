import UIKit

final class CustomSlider: UISlider {
    var trackHeight: CGFloat?

    override func trackRect(forBounds bounds: CGRect) -> CGRect {
        guard let trackHeight = trackHeight else { return super.trackRect(forBounds: bounds) }
        let frame = super.trackRect(forBounds: bounds)
        return CGRect(
            x: frame.minX,
            y: frame.minY - (trackHeight - frame.height) * 0.5,
            width: frame.width,
            height: trackHeight
        )
    }
}

