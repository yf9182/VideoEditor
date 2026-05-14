import Foundation
import AVFoundation

public protocol LHMediaTimelineVideoSource {
    var asset: AVURLAsset { get }
    var completeDuration: Double { get }
    var clippingDuration: Double { get }
    var speed: Double { get }
    var leftInset: Double { get set }
    var rightInset: Double { get set }

    func canClippingForLeft(offsetDuration: Double, minDuration: Double) -> Double
    func canClippingForRight(offsetDuration: Double, minDuration: Double) -> Double
}

public extension LHMediaTimelineVideoSource {
    var completeDuration: Double { CMTimeGetSeconds(asset.duration) }
    var clippingDuration: Double { completeDuration / speed - leftInset - rightInset }

    func canClippingForLeft(offsetDuration: Double, minDuration: Double) -> Double {
        if offsetDuration > 0 {
            return min(offsetDuration, clippingDuration - minDuration)
        } else {
            return -min(leftInset, abs(offsetDuration))
        }
    }

    func canClippingForRight(offsetDuration: Double, minDuration: Double) -> Double {
        if offsetDuration > 0 {
            return min(rightInset, offsetDuration)
        } else {
            return -min(abs(offsetDuration), clippingDuration - minDuration)
        }
    }
}
