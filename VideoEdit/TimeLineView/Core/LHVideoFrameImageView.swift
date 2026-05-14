import UIKit
import AVFoundation
import Combine

public final class LHVideoFrameImageView: UIView {
    var frameInfo: LHVideoFrameInfo? {
        didSet {
            guard frameInfo != oldValue else { return }
            oldValue?.endContentAccess()
            cancellable = nil

            guard let frameInfo = frameInfo else {
                layer.contents = nil
                return
            }

            _ = frameInfo.beginContentAccess()
            if let cgImage = frameInfo.cgImage {
                layer.contents = cgImage
                return
            }

            layer.contents = frameInfo.placeholder
            cancellable = frameInfo.cgImagePublisher
                .receive(on: DispatchQueue.main)
                .sink { [weak self] cgImage in
                    self?.layer.contents = cgImage
                }
        }
    }

    private var cancellable: AnyCancellable?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        frameInfo?.endContentAccess()
        cancellable?.cancel()
    }

    private func setupUI() {
        layer.contentsGravity = .resizeAspectFill
        layer.drawsAsynchronously = true
        clipsToBounds = true
    }

    func set(asset: AVURLAsset, time: CMTime) {
        frameInfo = LHMediaVideoFrameImageManager.share.loadImage(for: asset, time: time)
    }
}
