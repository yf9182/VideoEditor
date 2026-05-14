import UIKit
import AVFoundation

final class LHVideoFrameCacheKey: NSObject {
    let urlPath: String
    let time: CMTime

    init(urlPath: String, time: CMTime) {
        self.urlPath = urlPath
        self.time = time
        super.init()
    }

    override var hash: Int {
        var hasher = Hasher()
        hasher.combine(urlPath)
        hasher.combine(time.microseconds)
        return hasher.finalize()
    }

    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? LHVideoFrameCacheKey else { return false }
        return urlPath == other.urlPath && time.microseconds == other.time.microseconds
    }
}

extension CMTime {
    var microseconds: Int64 {
        CMTimeConvertScale(self, timescale: 1_000_000, method: .default).value
    }
}

public final class LHMediaVideoFrameImageManager: NSObject {
    public static let share = LHMediaVideoFrameImageManager()
    public var maximumSize: CGSize = .init(width: 44 * UIScreen.main.scale, height: 44 * UIScreen.main.scale)
    public var keyFrameTimescale: Int32 = 600

    private let frameInfoCache = NSCache<LHVideoFrameCacheKey, LHVideoFrameInfo>()
    private lazy var videoFrameImageLoaderCache: [String: LHVideoFrameImageLoader] = [:]

    required override init() {
        super.init()
        frameInfoCache.countLimit = 500
        frameInfoCache.totalCostLimit = 64 * 1024 * 1024
    }

    public func add(asset: AVURLAsset, startSecond: Double = 0, timeInterval: Double = 1) {
        guard videoFrameImageLoaderCache[asset.url.path] == nil else { return }
        videoFrameImageLoaderCache[asset.url.path] = LHVideoFrameImageLoader(asset: asset, imageSize: maximumSize)
    }

    func loadImage(for asset: AVURLAsset, time: CMTime) -> LHVideoFrameInfo? {
        guard let loader = videoFrameImageLoaderCache[asset.url.path] else {
            add(asset: asset)
            guard let newLoader = videoFrameImageLoaderCache[asset.url.path] else { return nil }
            return loadImage(for: newLoader, asset: asset, time: time)
        }
        return loadImage(for: loader, asset: asset, time: time)
    }

    private func loadImage(for loader: LHVideoFrameImageLoader, asset: AVURLAsset, time: CMTime) -> LHVideoFrameInfo {
        let normalizedTime = loader.actualRequestTime(with: time)
        let key = LHVideoFrameCacheKey(urlPath: asset.url.path, time: normalizedTime)
        if let cached = frameInfoCache.object(forKey: key) { return cached }

        let frameInfo = LHVideoFrameInfo(asset: asset, time: normalizedTime, isKeyFrame: normalizedTime.seconds.rounded(.towardZero) == normalizedTime.seconds)
        frameInfo.beginContentAccess()
        frameInfoCache.setObject(frameInfo, forKey: key)

        let requestTime = NSValue(time: normalizedTime)
        loader.assetGenerator.generateCGImagesAsynchronously(forTimes: [requestTime]) { [weak self] _, imageRef, _, result, _ in
            guard let self = self else { return }
            switch result {
            case .succeeded:
                frameInfo.updateContent(image: imageRef, status: .loaded)
            case .failed:
                frameInfo.updateStatus(.failed)
            case .cancelled:
                frameInfo.updateStatus(.canceled)
            @unknown default:
                frameInfo.updateStatus(.failed)
            }
            frameInfo.endContentAccess()
            if let imageRef = imageRef {
                self.frameInfoCache.setObject(frameInfo, forKey: key, cost: imageRef.bytesPerRow * imageRef.height)
            }
        }
        return frameInfo
    }

    public func keyFrameImage(asset: AVURLAsset, time: CMTime) -> CGImage? {
        guard let loader = videoFrameImageLoaderCache[asset.url.path] else { return nil }
        let keyFrameSeconds = time.seconds.rounded(.down)
        let keyFrameTime = CMTime(seconds: keyFrameSeconds, preferredTimescale: keyFrameTimescale)
        let normalizedTime = loader.actualRequestTime(with: keyFrameTime)
        let key = LHVideoFrameCacheKey(urlPath: asset.url.path, time: normalizedTime)
        return frameInfoCache.object(forKey: key)?.cgImage
    }

    public func cancelAllRequests() {
        videoFrameImageLoaderCache.values.forEach { $0.assetGenerator.cancelAllCGImageGeneration() }
    }

    public func removeAll() {
        cancelAllRequests()
        videoFrameImageLoaderCache.removeAll()
        frameInfoCache.removeAllObjects()
    }

    public func isKeyFrame(_ time: CMTime) -> Bool {
        let seconds = time.seconds
        return seconds.rounded(.towardZero) == seconds
    }
}
