import UIKit
import AVFoundation

public final class LHVideoFrameImageLoader {
    public let asset: AVURLAsset
    public let imageSize: CGSize
    private lazy var assetDuration: CMTime = asset.duration
    let assetGenerator: AVAssetImageGenerator

    init(asset: AVURLAsset, imageSize: CGSize) {
        self.asset = asset
        self.imageSize = imageSize
        assetGenerator = AVAssetImageGenerator(asset: asset)
        assetGenerator.requestedTimeToleranceAfter = .zero
        assetGenerator.requestedTimeToleranceBefore = .zero
        assetGenerator.appliesPreferredTrackTransform = true
        assetGenerator.maximumSize = imageSize
    }

    public func actualRequestTime(with time: CMTime) -> CMTime {
        time.convertScale(assetDuration.timescale, method: .roundTowardZero)
    }
}
