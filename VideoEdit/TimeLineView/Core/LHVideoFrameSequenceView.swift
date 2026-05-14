import UIKit

public protocol LHVideoFrameSequenceViewDataSource: AnyObject {
    func numberOfItems(in sequenceView: LHVideoFrameSequenceView) -> Int
    func sequenceView(_ sequenceView: LHVideoFrameSequenceView, configItemAt index: Int, imageView: LHVideoFrameImageView)
}

protocol LHVideoFrameSequenceViewImageViewManagerProtocol: AnyObject {
    func requestImageView(in sequenceView: LHVideoFrameSequenceView) -> LHVideoFrameImageView
    func abandonImageView(in sequenceView: LHVideoFrameSequenceView, imageViews: [LHVideoFrameImageView])
}

public final class LHVideoFrameSequenceView: UIView {
    public var itemSize: CGSize = .zero
    public weak var dataSource: LHVideoFrameSequenceViewDataSource?
    weak var imageViewManager: LHVideoFrameSequenceViewImageViewManagerProtocol?

    private var imageViews: [LHVideoFrameImageView?] = []

    func updateActiveArea(areaFrame: CGRect, offset: CGFloat?) {
        guard itemSize.width > 0, itemSize.height > 0 else { return }
        let boundaryStart = max(Int((areaFrame.minX / itemSize.width).rounded(.down)), 0)
        let boundaryEnd = min(Int((areaFrame.maxX / itemSize.width).rounded(.down)), imageViews.count - 1)
        guard boundaryStart <= boundaryEnd else { return }
        applyImageViews(for: boundaryStart...boundaryEnd)
        if boundaryStart > 0 {
            reclaimImageViews(for: 0...(boundaryStart - 1))
        }
        if boundaryEnd < imageViews.count - 1 {
            reclaimImageViews(for: (boundaryEnd + 1)...(imageViews.count - 1))
        }
    }

    private func applyImageViews(for indexRange: ClosedRange<Int>) {
        guard let imageViewManager = imageViewManager, let dataSource = dataSource else { return }
        for index in indexRange where imageViews[index] == nil {
            let imageView = imageViewManager.requestImageView(in: self)
            imageView.frame = CGRect(x: CGFloat(index) * itemSize.width, y: 0, width: itemSize.width, height: itemSize.height)
            addSubview(imageView)
            imageViews[index] = imageView
            dataSource.sequenceView(self, configItemAt: index, imageView: imageView)
        }
    }

    private func reclaimImageViews(for indexRange: ClosedRange<Int>) {
        guard let imageViewManager = imageViewManager else { return }
        var abandonImageViews: [LHVideoFrameImageView] = []
        for index in indexRange where index >= 0 && index < imageViews.count {
            if let imageView = imageViews[index] {
                imageView.removeFromSuperview()
                imageViews[index] = nil
                abandonImageViews.append(imageView)
            }
        }
        imageViewManager.abandonImageView(in: self, imageViews: abandonImageViews)
    }

    func reclaimAllImageView() {
        var abandonImageViews: [LHVideoFrameImageView] = []
        for index in imageViews.indices {
            if let imageView = imageViews[index] {
                abandonImageViews.append(imageView)
            }
            imageViews[index] = nil
        }
        imageViewManager?.abandonImageView(in: self, imageViews: abandonImageViews)
        abandonImageViews.forEach { $0.removeFromSuperview() }
    }

    public func relayoutLoadedImageViews() {
        guard itemSize.width > 0, itemSize.height > 0 else { return }
        for (index, imageView) in imageViews.enumerated() {
            imageView?.frame = CGRect(x: CGFloat(index) * itemSize.width, y: 0, width: itemSize.width, height: itemSize.height)
        }
    }
}

extension LHVideoFrameSequenceView {
    public func reloadData() {
        guard let dataSource = dataSource else { return }
        reclaimAllImageView()
        let number = dataSource.numberOfItems(in: self)
        imageViews = Array(repeating: nil, count: number)
    }
}
