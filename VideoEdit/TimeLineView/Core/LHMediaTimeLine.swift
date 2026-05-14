import UIKit
import AVFoundation

private let kTimeLineRulerTrackHeight: CGFloat = 14
private let kVideoPreviewTrackHeight: CGFloat = 50
private let kVideoFragmentSpacing: CGFloat = 2
private let kTrackVerticalSpacing: CGFloat = 8

public protocol LHMediaTimelineDataSource: AnyObject {
    func numberFragment(in mediaTimeline: LHMediaTimeline) -> Int
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, sizeForFragmentAt index: Int) -> CGSize
    func videoFragmentSpacing(in mediaTimeline: LHMediaTimeline) -> CGFloat
    func createFragmentCell(for mediaTimeline: LHMediaTimeline) -> LHVideoFragmentCell
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, configFragmentAt index: Int, videFragmentCell: LHVideoFragmentCell)
    func timeForFragment(_ mediaTimeLine: LHMediaTimeline, index: Int) -> Double
}

public extension LHMediaTimelineDataSource {
    func videoFragmentSpacing(in mediaTimeline: LHMediaTimeline) -> CGFloat { kVideoFragmentSpacing }
}

public protocol LHMediaTimelineDelegate: AnyObject {
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didSelectFragmentAt index: Int)
    func mediaTimelineDidDeselectFragment(_ mediaTimeline: LHMediaTimeline)
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, beginDragFragmentAt index: Int, direction: LHMediaTimeline.Direction)
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, willChangeFragmentAt index: Int, on direction: LHMediaTimeline.Direction, offset: CGFloat) -> CGFloat
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didChangeFragmentAt index: Int, on direction: LHMediaTimeline.Direction, offset: CGFloat)
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, endDragFragmentAt index: Int, direction: LHMediaTimeline.Direction)
    func mediaTimelineDidScroll(_ mediaTimeline: LHMediaTimeline)
    func mediaTimelineWillBeginDragging(_ mediaTimeline: LHMediaTimeline)
    func mediaTimelineDidEndScrolling(_ mediaTimeline: LHMediaTimeline)
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, insetForTrackAt trackIndex: Int) -> UIEdgeInsets
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, heightForTrackAt trackIndex: Int) -> CGFloat
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, beginExchangeVideoFragmentIndexAt index: Int)
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didExchangeVideoFragmentIndexAt fromIndex: Int, toVideoFragmentIndexAt toIndex: Int)
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, finishExchangeVideoFragmentIndexAt fromIndex: Int, toVideoFragmentIndexAt toIndex: Int)
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didEnterEffectiveArea videoFragmentCell: LHVideoFragmentCell, forVideoFragmentAt index: Int)
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didExitEffectiveArea videoFragmentCell: LHVideoFragmentCell, forVideoFragmentAt index: Int)
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didTapMuteOriginalSoundButton button: VerticalButton)
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didChangeTimeUnit timeUnit: LHTimeUnit)
}

public extension LHMediaTimelineDelegate {
    func mediaTimelineDidDeselectFragment(_ mediaTimeline: LHMediaTimeline) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didSelectFragmentAt index: Int) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, beginDragFragmentAt index: Int, direction: LHMediaTimeline.Direction) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, willChangeFragmentAt index: Int, on direction: LHMediaTimeline.Direction, offset: CGFloat) -> CGFloat { offset }
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didChangeFragmentAt index: Int, on direction: LHMediaTimeline.Direction, offset: CGFloat) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, endDragFragmentAt index: Int, direction: LHMediaTimeline.Direction) {}
    func mediaTimelineDidScroll(_ mediaTimeline: LHMediaTimeline) {}
    func mediaTimelineWillBeginDragging(_ mediaTimeline: LHMediaTimeline) {}
    func mediaTimelineDidEndScrolling(_ mediaTimeline: LHMediaTimeline) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, insetForTrackAt trackIndex: Int) -> UIEdgeInsets { .zero }
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, heightForTrackAt trackIndex: Int) -> CGFloat {
        switch trackIndex {
        case 0: return kTimeLineRulerTrackHeight
        case 1: return kVideoPreviewTrackHeight
        default: return 0
        }
    }
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, beginExchangeVideoFragmentIndexAt index: Int) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didExchangeVideoFragmentIndexAt fromIndex: Int, toVideoFragmentIndexAt toIndex: Int) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, finishExchangeVideoFragmentIndexAt fromIndex: Int, toVideoFragmentIndexAt toIndex: Int) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didEnterEffectiveArea videoFragmentCell: LHVideoFragmentCell, forVideoFragmentAt index: Int) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didExitEffectiveArea videoFragmentCell: LHVideoFragmentCell, forVideoFragmentAt index: Int) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didTapMuteOriginalSoundButton button: VerticalButton) {}
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didChangeTimeUnit timeUnit: LHTimeUnit) {}
}

public struct LHTimeUnit: Equatable {
    public var unitTime: CMTime
    public var unitWidth: CGFloat
    public static func normal() -> LHTimeUnit {
        LHTimeUnit(unitTime: CMTime(seconds: 2, preferredTimescale: 600), unitWidth: 50)
    }
}

public final class LHMediaTimeline: UIView {
    public enum Direction { case left, right }
    public enum ScrollPosition { case left, right, auto }

    public var timeUnit: LHTimeUnit
    public private(set) var scrollView: UIScrollView!
    public private(set) var timeLineRuler: UICollectionView!
    public private(set) var videoPreviewView: LHVideoPreviewView!
    public var centerLine: UIView!
    public private(set) var muteOriginalSoundButton: VerticalButton!

    public weak var dataSource: LHMediaTimelineDataSource?
    public weak var delegate: LHMediaTimelineDelegate?

    public var minimumSpacingOfEachRoll: CGFloat = 1
    public var maximumSpacingOfEachRoll: CGFloat = 20
    private var currentSpacingOfEachRoll: CGFloat = 0
    public var contentInset: UIEdgeInsets = UIEdgeInsets(top: 0, left: UIScreen.main.bounds.width * 0.5, bottom: 0, right: UIScreen.main.bounds.width * 0.5)
    public var contentOffset: CGPoint {
        set {
            scrollView.contentOffset = newValue
            timeLineRuler.contentOffset = CGPoint(x: newValue.x - contentInset.left, y: timeLineRuler.contentOffset.y)
        }
        get { scrollView.contentOffset }
    }
    public var centerLineInset: UIEdgeInsets = UIEdgeInsets(top: 26, left: 0, bottom: 26, right: 0)
    private(set) var isScrolling: Bool = false
    private var displayLink: CADisplayLink?
    private var multipleTracks: [UIView]?
    private var isUpdatingContentSizeOfScrollView: Bool = false
    private var initialTimeUnit: LHTimeUnit?
    private var pinchStartLocationX: CGFloat?
    private var pinchStartTime: Double?
    private var isPinching: Bool = false
    public var rulerTickInterval: Double = 2.0
    public var rulerMinTickWidth: CGFloat = 44.0
    public var rulerMaxTickWidth: CGFloat = 88.0

    private lazy var tapGestureRecognizer: UITapGestureRecognizer = {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.delegate = self
        tap.cancelsTouchesInView = false
        tap.requiresExclusiveTouchType = false
        return tap
    }()

    public required init(frame: CGRect = .zero, timeUnit: LHTimeUnit = .normal()) {
        self.timeUnit = timeUnit
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public override func layoutSubviews() {
        super.layoutSubviews()
        scrollView.frame = bounds
        centerLine.frame = CGRect(x: bounds.width * 0.5 - centerLine.frame.width * 0.5, y: centerLineInset.top, width: 2, height: bounds.height - centerLineInset.top - centerLineInset.bottom)
        if !videoPreviewView.frame.isEmpty { updateMuteButtonPosition() }
        updateContentSize()
    }

    private func setupUI() {
        scrollView = UIScrollView(frame: bounds)
        scrollView.delegate = self
        scrollView.showsHorizontalScrollIndicator = false
        addSubview(scrollView)
        scrollView.addGestureRecognizer(tapGestureRecognizer)

        let pinchGesture = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        addGestureRecognizer(pinchGesture)

        let layout = UICollectionViewFlowLayout()
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        layout.sectionInset = UIEdgeInsets(top: 0, left: -20, bottom: 0, right: 0)
        layout.scrollDirection = .horizontal
        timeLineRuler = UICollectionView(frame: .zero, collectionViewLayout: layout)
        timeLineRuler.isScrollEnabled = false
        timeLineRuler.clipsToBounds = false
        timeLineRuler.showsHorizontalScrollIndicator = false
        timeLineRuler.backgroundColor = .clear
        timeLineRuler.dataSource = self
        timeLineRuler.delegate = self
        timeLineRuler.register(SHVideoTimeCollectionViewCell.self, forCellWithReuseIdentifier: "SHVideoTimeCollectionViewCell")
        addSubview(timeLineRuler)

        videoPreviewView = LHVideoPreviewView(frame: .zero, timeUnit: timeUnit)
        videoPreviewView.dataSource = self
        videoPreviewView.delegate = self
        scrollView.addSubview(videoPreviewView)

        muteOriginalSoundButton = VerticalButton()
        muteOriginalSoundButton.adjustsImageWhenDisabled = false
        muteOriginalSoundButton.spacing = 4
        muteOriginalSoundButton.titleLabel?.font = .systemFont(ofSize: 10, weight: .regular)
        muteOriginalSoundButton.addTarget(self, action: #selector(muteOriginalSoundButtonTapped), for: .touchUpInside)
        scrollView.addSubview(muteOriginalSoundButton)

        centerLine = UIView(frame: CGRect(x: bounds.width * 0.5 - 1, y: centerLineInset.top, width: 2, height: bounds.height - centerLineInset.top - centerLineInset.bottom))
        centerLine.backgroundColor = .white
        centerLine.layer.cornerRadius = 1
        centerLine.layer.masksToBounds = true
        addSubview(centerLine)
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        let location = gesture.location(in: videoPreviewView)
        let isOnClip = videoPreviewView.isPointOnAnyFragment(location)
        if !isOnClip && videoPreviewView.isDeselectOnBlankAreaEnabled {
            videoPreviewView.selectFragment(at: nil)
        }
    }

    @objc private func muteOriginalSoundButtonTapped() {
        delegate?.mediaTimeline(self, didTapMuteOriginalSoundButton: muteOriginalSoundButton)
    }

    @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        switch gesture.state {
        case .began:
            isPinching = true
            scrollView.isScrollEnabled = false
            initialTimeUnit = timeUnit
            let centerX = bounds.width * 0.5
            let contentX = centerX + scrollView.contentOffset.x
            pinchStartLocationX = centerX
            pinchStartTime = calculateTime(at: contentX)
        case .changed:
            guard let initialTimeUnit, let pinchStartTime, let pinchStartLocationX else { return }
            let scale = gesture.scale
            var newUnitTime = CMTimeMultiplyByFloat64(initialTimeUnit.unitTime, multiplier: 1.0 / Double(scale))
            let minTime = CMTime(value: 1, timescale: 30)
            let maxTime = CMTime(seconds: 10, preferredTimescale: 600)
            newUnitTime = CMTimeMaximum(minTime, CMTimeMinimum(maxTime, newUnitTime))
            let newTimeUnit = LHTimeUnit(unitTime: newUnitTime, unitWidth: initialTimeUnit.unitWidth)
            guard timeUnit != newTimeUnit else { return }
            timeUnit = newTimeUnit
            videoPreviewView.timeUnit = newTimeUnit
            delegate?.mediaTimeline(self, didChangeTimeUnit: newTimeUnit)
            LHMediaVideoFrameImageManager.share.cancelAllRequests()
            updateTimeUnitLayoutPreservingVisibleContent()
            let newContentX = calculateContentX(at: pinchStartTime)
            let newOffsetX = newContentX - pinchStartLocationX
            contentOffset = CGPoint(x: newOffsetX, y: scrollView.contentOffset.y)
        case .ended, .cancelled:
            isPinching = false
            scrollView.isScrollEnabled = true
            initialTimeUnit = nil
            pinchStartLocationX = nil
            pinchStartTime = nil
            reloadData()
        default:
            break
        }
    }

    public func reloadData() {
        videoPreviewView.reloadData()
        updateContentSize()
        updateEffectiveArea(mode: .recalculate)
        timeLineRuler.reloadData()
    }

    public func insertVideoFragment(at index: Int) {
        videoPreviewView.insertFragment(at: index)
        updateContentSize()
        updateEffectiveArea(mode: .recalculateFromIndex(index))
        timeLineRuler.reloadData()
    }

    public func replaceVideoFragment(at index: Int, toVideoFragmentCount videoFragmentCount: Int) {
        videoPreviewView.replaceFragment(at: index, toFragmentCount: videoFragmentCount)
        updateContentSize()
        updateEffectiveArea(mode: .recalculate)
        timeLineRuler.reloadData()
    }

    public func deleteVideoFragment(at index: Int) {
        videoPreviewView.deleteFragment(at: index)
        updateContentSize()
        updateEffectiveArea(mode: .recalculate)
        timeLineRuler.reloadData()
    }

    public func reconfigureVideoFragments(at indexs: [Int]) {
        videoPreviewView.reconfigureFragments(at: indexs)
        updateContentSize()
        updateEffectiveArea(mode: .recalculate)
        timeLineRuler.reloadData()
    }

    public func selectVideoFragment(index: Int?) { videoPreviewView.selectFragment(at: index) }

    public func scrollToVideoFragment(at index: Int, at scrollPosition: ScrollPosition, animated: Bool) {
        guard let cell = videoPreviewView.fragmentCell(at: index) else { return }
        var offset: CGFloat = 0
        switch scrollPosition {
        case .left: offset = cell.frame.minX
        case .right: offset = cell.frame.maxX
        case .auto:
            let x = scrollView.contentOffset.x + scrollView.contentInset.left
            offset = abs(cell.frame.minX - x) > abs(cell.frame.maxX - x) ? cell.frame.maxX : cell.frame.minX
        }
        scrollView.setContentOffset(CGPoint(x: offset - scrollView.contentInset.left, y: scrollView.contentOffset.y), animated: animated)
    }

    public func updateVideoFragmentOffset(at index: Int) { videoPreviewView.updateFragmentOffset(at: index) }
    public func videoFragmentAtCenterLine() -> LHVideoFragmentCell? { videoPreviewView.fragmentCell(at: contentOffset.x) }
    public func videoFragmentIndexAtCenterLine() -> Int? { guard let cell = videoPreviewView.fragmentCell(at: contentOffset.x) else { return nil }; return videoPreviewView.firstIndex(of: cell) }
    public func videoFragmentIndexOfOwningRegionAtCenterLine() -> Int? { videoPreviewView.indexOfOwningRegion(at: contentOffset.x) }
    public func addMultipleTrack(tracks: [UIView]) { multipleTracks = tracks }
    public func contentOffsetX(for time: Double) -> CGFloat { calculateContentX(at: time) - contentInset.left }
    public func setLongPressExchangeEnabled(_ enabled: Bool) { videoPreviewView.isLongPressExchangePositionEnabled = enabled }
    public func setDeselectOnBlankAreaEnabled(_ enabled: Bool) { videoPreviewView.isDeselectOnBlankAreaEnabled = enabled }
    public func setClips<T: LHMediaTimelineVideoSource>(_ clips: [T], selectedIndex: Int? = nil) {
        reloadData()
        selectVideoFragment(index: selectedIndex)
    }
    public func currentTime() -> Double {
        calculateTime(at: scrollView.contentOffset.x + contentInset.left)
    }
    public func setCurrentTime(_ time: Double, animated: Bool = false) {
        let x = contentOffsetX(for: time)
        let target = CGPoint(x: x, y: scrollView.contentOffset.y)
        scrollView.setContentOffset(target, animated: animated)
        timeLineRuler.setContentOffset(CGPoint(x: x - contentInset.left, y: timeLineRuler.contentOffset.y), animated: animated)
    }

    public func updateMuteOriginalSoundButtonState(isMuted: Bool, mutedTitle: String? = nil, unmutedTitle: String? = nil) {
        let finalMutedTitle = mutedTitle ?? "Mute"
        let finalUnmutedTitle = unmutedTitle ?? "Unmute"
        let normalColor = UIColor.white
        let dimColor = UIColor.white.withAlphaComponent(0.6)
        muteOriginalSoundButton.setTitle(finalUnmutedTitle, for: .normal)
        muteOriginalSoundButton.setTitle(finalMutedTitle, for: .selected)
        muteOriginalSoundButton.setTitle(finalUnmutedTitle, for: .disabled)
        muteOriginalSoundButton.setTitle(finalMutedTitle, for: [.selected, .disabled])
        muteOriginalSoundButton.setTitleColor(normalColor, for: .normal)
        muteOriginalSoundButton.setTitleColor(dimColor, for: .selected)
        muteOriginalSoundButton.setTitleColor(dimColor, for: .disabled)
        muteOriginalSoundButton.setTitleColor(dimColor, for: [.selected, .disabled])
        muteOriginalSoundButton.setImage(UIImage(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill"), for: .normal)
        muteOriginalSoundButton.isSelected = isMuted
        updateMuteButtonPosition()
    }

    public func updateMuteOriginalSoundButtonEnabled(_ enabled: Bool) {
        muteOriginalSoundButton.isEnabled = enabled
    }

    public func updateTimeUnitLayoutPreservingVisibleContent() {
        videoPreviewView.updateTimeUnitLayoutPreservingVisibleContent()
        updateContentSize()
        timeLineRuler.reloadData()
    }

    private func startScroll(direction: Direction) {
        if isScrolling {
            let sign: CGFloat = direction == .left ? 1 : -1
            let newSpacingOfEachRoll = sign * min(abs(currentSpacingOfEachRoll + sign * 0.5), maximumSpacingOfEachRoll)
            currentSpacingOfEachRoll = newSpacingOfEachRoll
            return
        }
        isScrolling = true
        currentSpacingOfEachRoll = direction == .left ? minimumSpacingOfEachRoll : -minimumSpacingOfEachRoll
        if displayLink == nil {
            displayLink = CADisplayLink(target: self, selector: #selector(displayLinkHandler(_:)))
            displayLink?.preferredFramesPerSecond = 60
            displayLink?.add(to: .main, forMode: .common)
        }
        displayLink?.isPaused = false
    }

    private func stopScroll() { isScrolling = false; displayLink?.isPaused = true }

    @objc private func displayLinkHandler(_ displayLink: CADisplayLink) {
        guard isScrolling else { displayLink.isPaused = true; return }
        let offset = videoPreviewView.canScroll(offset: currentSpacingOfEachRoll)
        guard offset != 0 else { return }
        UIView.animate(withDuration: 0.02, delay: 0, options: [.curveLinear, .layoutSubviews]) {
            self.scrollView.contentOffset = CGPoint(x: self.scrollView.contentOffset.x + offset, y: self.scrollView.contentOffset.y)
            self.videoPreviewView.finishScroll(offset: offset)
        }
    }

    private func updateMuteButtonPosition() {
        guard !videoPreviewView.frame.isEmpty else { return }
        let buttonSize = muteOriginalSoundButton.intrinsicContentSize
        let buttonX = videoPreviewView.frame.minX - buttonSize.width - 70
        let buttonY = videoPreviewView.frame.midY - buttonSize.height / 2
        muteOriginalSoundButton.frame = CGRect(x: buttonX, y: buttonY, width: buttonSize.width, height: buttonSize.height)
    }

    private func updateContentSize() {
        let width = videoPreviewView.contentSize.width
        var height: CGFloat = 0
        let timeLineRulerInset = delegate?.mediaTimeline(self, insetForTrackAt: 0) ?? .zero
        let timeLineRulerHeight = delegate?.mediaTimeline(self, heightForTrackAt: 0) ?? kTimeLineRulerTrackHeight
        timeLineRuler.contentInset = UIEdgeInsets(top: 0, left: contentInset.left + timeLineRulerInset.left, bottom: 0, right: contentInset.right + timeLineRulerInset.right)
        timeLineRuler.frame = CGRect(x: 0, y: contentInset.top + timeLineRulerInset.top, width: bounds.width, height: timeLineRulerHeight)
        let videoPreviewViewInset = delegate?.mediaTimeline(self, insetForTrackAt: 1) ?? .zero
        let videoPreviewViewHeight = delegate?.mediaTimeline(self, heightForTrackAt: 1) ?? kVideoPreviewTrackHeight
        let trackSpacing = max(kTrackVerticalSpacing, timeLineRulerInset.bottom + videoPreviewViewInset.top)
        let centeredPreviewY = max(
            timeLineRuler.frame.maxY + trackSpacing,
            (bounds.height - videoPreviewViewHeight) * 0.5
        )
        videoPreviewView.frame = CGRect(x: contentInset.left + videoPreviewViewInset.left, y: centeredPreviewY, width: width, height: videoPreviewViewHeight)
        updateMuteButtonPosition()
        height = videoPreviewView.frame.maxY + videoPreviewViewInset.bottom
        if let multipleTracks, !multipleTracks.isEmpty {
            for index in 0..<multipleTracks.count {
                let track = multipleTracks[index]
                let trackInset = delegate?.mediaTimeline(self, insetForTrackAt: index + 2) ?? .zero
                let trackHeight = delegate?.mediaTimeline(self, heightForTrackAt: index + 2) ?? 0
                track.frame = CGRect(x: contentInset.left + trackInset.left, y: videoPreviewView.frame.maxY + videoPreviewViewInset.bottom + trackSpacing + trackInset.top, width: width, height: trackHeight)
                if track.superview == nil { scrollView.addSubview(track) }
                height += trackSpacing + trackInset.top + trackHeight + trackInset.bottom
            }
        }
        height += contentInset.bottom
        isUpdatingContentSizeOfScrollView = true
        scrollView.contentSize = CGSize(width: contentInset.left + videoPreviewViewInset.left + width + videoPreviewViewInset.right + contentInset.right, height: height)
        isUpdatingContentSizeOfScrollView = false
    }

    private enum CalculateMode { case recalculate, recalculateFromIndex(Int), scroll }
    private func updateEffectiveArea(mode: CalculateMode) {
        guard !isUpdatingContentSizeOfScrollView else { return }
        switch mode {
        case .recalculate: videoPreviewView.recalculateEffectiveArea()
        case .recalculateFromIndex(let fromIndex): videoPreviewView.recalculateEffectiveArea(fromIndex: fromIndex)
        case .scroll: videoPreviewView.updateEffectiveAreaForScroll()
        }
    }

    private func calculateTime(at contentX: CGFloat) -> Double {
        let videoPreviewX = contentX - videoPreviewView.frame.minX
        let count = dataSource?.numberFragment(in: self) ?? 0
        var accumulatedTime: Double = 0
        for i in 0..<count {
            guard let frame = videoPreviewView.fragmentFrame(at: i) else { continue }
            let duration = dataSource?.timeForFragment(self, index: i) ?? 0
            if videoPreviewX >= frame.minX && videoPreviewX < frame.maxX {
                let progress = (videoPreviewX - frame.minX) / frame.width
                return accumulatedTime + progress * duration
            } else if videoPreviewX < frame.minX {
                return accumulatedTime
            }
            accumulatedTime += duration
        }
        let lastFrameMaxX = videoPreviewView.fragmentFrame(at: count - 1)?.maxX ?? 0
        let remainingX = videoPreviewX - lastFrameMaxX
        let pixelsPerSecond = Double(timeUnit.unitWidth) / timeUnit.unitTime.seconds
        return accumulatedTime + Double(remainingX) / pixelsPerSecond
    }

    private func calculateContentX(at time: Double) -> CGFloat {
        let count = dataSource?.numberFragment(in: self) ?? 0
        var accumulatedTime: Double = 0
        for i in 0..<count {
            let duration = dataSource?.timeForFragment(self, index: i) ?? 0
            if time >= accumulatedTime && time < accumulatedTime + duration {
                guard let frame = videoPreviewView.fragmentFrame(at: i) else { continue }
                let progress = (time - accumulatedTime) / duration
                let xInVideoPreview = frame.minX + CGFloat(progress) * frame.width
                return xInVideoPreview + videoPreviewView.frame.minX
            }
            accumulatedTime += duration
        }
        let lastFrameMaxX = videoPreviewView.fragmentFrame(at: count - 1)?.maxX ?? 0
        let remainingTime = time - accumulatedTime
        let pixelsPerSecond = Double(timeUnit.unitWidth) / timeUnit.unitTime.seconds
        let remainingX = CGFloat(remainingTime * pixelsPerSecond)
        return lastFrameMaxX + remainingX + videoPreviewView.frame.minX
    }
}

extension LHMediaTimeline: UIScrollViewDelegate {
    public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { delegate?.mediaTimelineWillBeginDragging(self) }
    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView == self.scrollView else { return }
        if isPinching {
            timeLineRuler.contentOffset = CGPoint(x: scrollView.contentOffset.x - contentInset.left, y: timeLineRuler.contentOffset.y)
            return
        }
        timeLineRuler.contentOffset = CGPoint(x: scrollView.contentOffset.x - contentInset.left, y: timeLineRuler.contentOffset.y)
        updateMuteButtonPosition()
        updateEffectiveArea(mode: .scroll)
        delegate?.mediaTimelineDidScroll(self)
    }
    public func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) { guard scrollView == self.scrollView else { return }; delegate?.mediaTimelineDidEndScrolling(self) }
    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { guard scrollView == self.scrollView else { return }; delegate?.mediaTimelineDidEndScrolling(self) }
}

extension LHMediaTimeline: UIGestureRecognizerDelegate {
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer == tapGestureRecognizer { return true }
        return false
    }
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer == tapGestureRecognizer, otherGestureRecognizer is UIPanGestureRecognizer { return true }
        return false
    }
}

extension LHMediaTimeline: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    private var effectiveTickInterval: Double {
        let desiredTickWidth = rulerTickInterval.toWidth(timeUnit: timeUnit)
        if desiredTickWidth >= rulerMinTickWidth && desiredTickWidth <= rulerMaxTickWidth { return rulerTickInterval }
        let oneSecondWidth = 1.0.toWidth(timeUnit: timeUnit)
        if desiredTickWidth > rulerMaxTickWidth { return floorToNiceInterval(Double(rulerMaxTickWidth / max(oneSecondWidth, 1))) }
        if desiredTickWidth < rulerMinTickWidth { return ceilToNiceInterval(Double(rulerMinTickWidth / max(oneSecondWidth, 1))) }
        if oneSecondWidth < rulerMinTickWidth { return ceilToNiceInterval(Double(rulerMinTickWidth / max(oneSecondWidth, 1))) }
        if oneSecondWidth > rulerMaxTickWidth { return floorToNiceInterval(Double(rulerMaxTickWidth / max(oneSecondWidth, 1))) }
        return 1.0
    }
    private func ceilToNiceInterval(_ interval: Double) -> Double { if interval <= 1.0 { return 1.0 }; if interval <= 2.0 { return 2.0 }; if interval <= 5.0 { return 5.0 }; if interval <= 10.0 { return 10.0 }; if interval <= 30.0 { return 30.0 }; if interval <= 60.0 { return 60.0 }; return ceil(interval / 60.0) * 60.0 }
    private func floorToNiceInterval(_ interval: Double) -> Double { if interval >= 1.0 { return 1.0 }; if interval >= 0.5 { return 0.5 }; if interval >= 0.2 { return 0.2 }; if interval >= 0.1 { return 0.1 }; return 2.0 / 30.0 }
    private var tickWidth: CGFloat { effectiveTickInterval.toWidth(timeUnit: timeUnit) }

    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        let tickWidth = self.tickWidth
        return Int((videoPreviewView.contentSize.width / tickWidth).rounded(.up))
    }
    public func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "SHVideoTimeCollectionViewCell", for: indexPath) as! SHVideoTimeCollectionViewCell
        let interval = effectiveTickInterval
        let second = Double(indexPath.item) * interval
        let time = second.formatDuration(unitSeconds: interval)
        cell.setTimeLabelText(text: time)
        return cell
    }
    public func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        CGSize(width: tickWidth, height: delegate?.mediaTimeline(self, heightForTrackAt: 0) ?? kTimeLineRulerTrackHeight)
    }
}

extension LHMediaTimeline: LHVideoPreviewViewDataSource {
    public func numberFragment(in videoPreviewView: LHVideoPreviewView) -> Int { dataSource?.numberFragment(in: self) ?? 0 }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, sizeForFragmentAt index: Int) -> CGSize { dataSource?.mediaTimeline(self, sizeForFragmentAt: index) ?? .zero }
    public func fragmentSpacing(in videoPreviewView: LHVideoPreviewView) -> CGFloat { dataSource?.videoFragmentSpacing(in: self) ?? kVideoFragmentSpacing }
    public func createFragmentCell(for videoPreviewView: LHVideoPreviewView) -> LHVideoFragmentCell { dataSource?.createFragmentCell(for: self) ?? LHVideoFragmentCell() }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, configFragmentAt index: Int, fragmentCell: LHVideoFragmentCell) { dataSource?.mediaTimeline(self, configFragmentAt: index, videFragmentCell: fragmentCell) }
    public func videoTime(_ videoPreviewView: LHVideoPreviewView, index: Int) -> Double { dataSource?.timeForFragment(self, index: index) ?? 0 }
}

extension LHMediaTimeline: LHVideoPreviewViewDelegate {
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, didSelectVideoFragmentAt index: Int) { delegate?.mediaTimeline(self, didSelectFragmentAt: index) }
    public func videoPreviewViewDidDeselectFragment(_ videoPreviewView: LHVideoPreviewView) { delegate?.mediaTimelineDidDeselectFragment(self) }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, beginDragSelectBar selectBar: LHElementSelectBar, on barDirection: LHVideoPreviewView.Direction, at videoIndex: Int) { delegate?.mediaTimeline(self, beginDragFragmentAt: videoIndex, direction: barDirection == .left ? .left : .right) }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, endDragSelectBar selectBar: LHElementSelectBar, on barDirection: LHVideoPreviewView.Direction, at videoIndex: Int) { updateContentSize(); timeLineRuler.reloadData(); delegate?.mediaTimeline(self, endDragFragmentAt: videoIndex, direction: barDirection == .left ? .left : .right) }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, willDragFragmentIndexAt index: Int, on barDirection: LHVideoPreviewView.Direction, offset: CGFloat) -> CGFloat { delegate?.mediaTimeline(self, willChangeFragmentAt: index, on: barDirection == .left ? .left : .right, offset: offset) ?? offset }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, didDragFragmentIndexAt index: Int, on barDirection: LHVideoPreviewView.Direction, offset: CGFloat) { delegate?.mediaTimeline(self, didChangeFragmentAt: index, on: barDirection == .left ? .left : .right, offset: offset) }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, selectBarDidEnterScreenEdge edgeDirection: LHVideoPreviewView.Direction, on barDirection: LHVideoPreviewView.Direction, at videoIndex: Int) { startScroll(direction: edgeDirection == .right ? .left : .right) }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, selectBarDidLeaveScreenEdge edgeDirection: LHVideoPreviewView.Direction, on barDirection: LHVideoPreviewView.Direction, at videoIndex: Int) { stopScroll() }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, beginExchangeFragmentIndexAt index: Int) { delegate?.mediaTimeline(self, beginExchangeVideoFragmentIndexAt: index) }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, didExchangeFragmentIndexAt fromIndex: Int, toFragmentIndexAt toIndex: Int) { delegate?.mediaTimeline(self, didExchangeVideoFragmentIndexAt: fromIndex, toVideoFragmentIndexAt: toIndex) }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, finishExchangeFragmentIndexAt fromIndex: Int, toFragmentIndexAt toIndex: Int) { delegate?.mediaTimeline(self, finishExchangeVideoFragmentIndexAt: fromIndex, toVideoFragmentIndexAt: toIndex) }
    public func effectiveFrame(videoPreviewView: LHVideoPreviewView) -> CGRect {
        let widthMultiple: CGFloat = 2
        let width = scrollView.frame.width * widthMultiple
        let centerX = scrollView.contentOffset.x
        return CGRect(x: centerX - width * 0.5, y: 0, width: width, height: videoPreviewView.frame.height)
    }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, didEnterEffectiveArea cell: LHVideoFragmentCell, forFragmentAt index: Int) { delegate?.mediaTimeline(self, didEnterEffectiveArea: cell, forVideoFragmentAt: index) }
    public func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, didExitEffectiveArea cell: LHVideoFragmentCell, forFragmentAt index: Int) { delegate?.mediaTimeline(self, didExitEffectiveArea: cell, forVideoFragmentAt: index) }
}

fileprivate extension Double {
    func formatDuration(unitSeconds: Double) -> String {
        if isNaN { return "00:00" }
        if unitSeconds >= 60 {
            let min = Int(self / 60)
            if min < 60 { return "\(min)m" } else { return String(format: "%dh %02dm", min / 60, min % 60) }
        } else if unitSeconds <= 0.5 {
            let isWholeSecond = abs(self - self.rounded()) < 0.001
            if isWholeSecond {
                let min = Int(self / 60)
                let sec = Int(self.truncatingRemainder(dividingBy: 60))
                return String(format: "%02d:%02d", min, sec)
            } else {
                let fraction = self.truncatingRemainder(dividingBy: 1)
                let frame = Int((fraction * 30).rounded())
                return "\(frame)f"
            }
        } else if unitSeconds < 1 {
            let min = Int(self / 60)
            let sec = self.truncatingRemainder(dividingBy: 60)
            return String(format: "%02d:%04.1f", min, sec)
        } else {
            let min = Int(self / 60)
            let sec = Int(self.truncatingRemainder(dividingBy: 60))
            return String(format: "%02d:%02d", min, sec)
        }
    }
}

fileprivate extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
