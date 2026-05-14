import Foundation
import AVFoundation
import Combine

public final class LHVideoFrameInfo: Equatable, NSDiscardableContent {
    public enum Status {
        case loading
        case loaded
        case canceled
        case failed
    }

    let asset: AVURLAsset
    let time: CMTime
    let isKeyFrame: Bool

    private let cgImageSubject = CurrentValueSubject<CGImage?, Never>(nil)
    public var cgImagePublisher: AnyPublisher<CGImage?, Never> {
        cgImageSubject.eraseToAnyPublisher()
    }

    public private(set) var cgImage: CGImage? {
        didSet { cgImageSubject.send(cgImage) }
    }

    public private(set) var status: Status = .loading
    public var placeholder: CGImage? { cgImage }

    private(set) var accessCounter: UInt = 0
    private let accessLock = NSLock()

    init(asset: AVURLAsset, time: CMTime, isKeyFrame: Bool, cgImage: CGImage? = nil) {
        self.asset = asset
        self.time = time
        self.isKeyFrame = isKeyFrame
        self.cgImage = cgImage
    }

    public func updateContent(image: CGImage?, status: Status?) {
        if let image = image {
            cgImage = image
        }
        if let status = status {
            self.status = status
        }
    }

    public func updateStatus(_ status: Status) {
        self.status = status
    }

    public func updateImage(_ image: CGImage?) {
        cgImage = image
    }

    public func beginContentAccess() -> Bool {
        accessLock.lock()
        defer { accessLock.unlock() }
        accessCounter += 1
        return true
    }

    public func endContentAccess() {
        accessLock.lock()
        defer { accessLock.unlock() }
        if accessCounter > 0 { accessCounter -= 1 }
    }

    public func discardContentIfPossible() {
        accessLock.lock()
        defer { accessLock.unlock() }
        guard !isKeyFrame, accessCounter == 0 else { return }
        cgImage = nil
    }

    public func isContentDiscarded() -> Bool {
        cgImage == nil && status == .loaded
    }

    public static func == (lhs: LHVideoFrameInfo, rhs: LHVideoFrameInfo) -> Bool {
        lhs.asset.url == rhs.asset.url && lhs.time == rhs.time
    }
}
