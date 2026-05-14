import UIKit
import AVFoundation

final class VideoThumbnailStore {
    static let shared = VideoThumbnailStore()

    private let cache = NSCache<NSString, UIImage>()

    private init() {}

    func thumbnail(for asset: AVURLAsset, time: CMTime, maxSize: CGSize, completion: @escaping (UIImage?) -> Void) {
        let key = cacheKey(for: asset, time: time, maxSize: maxSize)
        if let cached = cache.object(forKey: key as NSString) {
            completion(cached)
            return
        }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        generator.maximumSize = maxSize

        let requestTime = NSValue(time: time)
        generator.generateCGImagesAsynchronously(forTimes: [requestTime]) { [weak self] _, cgImage, _, result, error in
            guard let self = self else { return }

            let image: UIImage?
            if result == .succeeded, let cgImage = cgImage {
                image = UIImage(cgImage: cgImage)
            } else {
                image = nil
                if let error = error {
                    debugPrint("thumbnail generation failed: \(error.localizedDescription)")
                }
            }

            if let image = image {
                self.cache.setObject(image, forKey: key as NSString)
            }

            DispatchQueue.main.async {
                completion(image)
            }
        }
    }

    private func cacheKey(for asset: AVURLAsset, time: CMTime, maxSize: CGSize) -> String {
        let seconds = String(format: "%.3f", time.seconds)
        return "\(asset.url.absoluteString)|\(seconds)|\(Int(maxSize.width))x\(Int(maxSize.height))"
    }
}

