import UIKit
import AVFoundation

open class LHVideoFragmentCell: LHMediaTimelineElementCell {
    open var videoSource: LHMediaTimelineVideoSource? {
        didSet {
            refreshSequenceViewLayout(reloadContent: true)
        }
    }

    open var isDraging: Bool = false
    open var isWithinEffectiveArea: Bool = false {
        didSet { if !isWithinEffectiveArea { sequenceView.reclaimAllImageView() } }
    }
    open var sequenceView: LHVideoFrameSequenceView = LHVideoFrameSequenceView()

    open override var isSelected: Bool {
        didSet { spacingView.isHidden = isSelected }
    }

    var timeUnit: LHTimeUnit = .normal()
    private let spacingView = UIView()

    public convenience init() {
        self.init(frame: .zero)
    }

    override public init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required public init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        clipsToBounds = true
        backgroundColor = .clear
        addSubview(sequenceView)
        addSubview(spacingView)
        sequenceView.dataSource = self
        spacingView.backgroundColor = .black
    }

    private func refreshSequenceViewLayout(reloadContent: Bool) {
        sequenceView.itemSize = CGSize(width: timeUnit.unitWidth, height: timeUnit.unitWidth)
        guard let source = videoSource else { return }
        let width = CGFloat(numberOfItems(in: sequenceView)) * sequenceView.itemSize.width
        sequenceView.frame = CGRect(
            x: -source.leftInset.toWidth(timeUnit: timeUnit),
            y: 0,
            width: width,
            height: sequenceView.itemSize.height
        )
        if reloadContent {
            sequenceView.reloadData()
        } else {
            sequenceView.relayoutLoadedImageViews()
        }
        updateOffset()
        setNeedsLayout()
    }

    func updateTailPseudoSpacing(_ spacing: CGFloat, isLastFragment: Bool) {
        spacingView.frame = CGRect(x: bounds.width - spacing, y: 0, width: spacing, height: bounds.height)
        spacingView.isHidden = isSelected
    }

    open func updateOffset() {
        if let source = videoSource {
            sequenceView.frame.origin.x = -source.leftInset.toWidth(timeUnit: timeUnit)
        }
    }

    open func updateActiveArea(areaFrame: CGRect, offset: CGFloat?) {
        var fixAreaFrame = areaFrame
        fixAreaFrame.origin.x -= sequenceView.frame.minX
        sequenceView.updateActiveArea(areaFrame: fixAreaFrame, offset: offset)
    }

    open func numberOfFragmentFrames() -> Int {
        guard let source = videoSource else { return 0 }
        return Int((source.completeDuration / source.speed / timeUnit.unitTime.seconds).rounded(.up))
    }

    open func configFragmentFrame(at index: Int, for imageView: LHVideoFrameImageView) {
        if let source = videoSource, isWithinEffectiveArea {
            let firstFrameTimeOfItem = CMTimeMultiplyByFloat64(timeUnit.unitTime, multiplier: Double(index) * source.speed)
            imageView.set(asset: source.asset, time: firstFrameTimeOfItem)
        }
    }
}

extension LHVideoFragmentCell: LHVideoFrameSequenceViewDataSource {
    public func numberOfItems(in sequenceView: LHVideoFrameSequenceView) -> Int {
        numberOfFragmentFrames()
    }

    public func sequenceView(_ sequenceView: LHVideoFrameSequenceView, configItemAt index: Int, imageView: LHVideoFrameImageView) {
        configFragmentFrame(at: index, for: imageView)
    }
}
