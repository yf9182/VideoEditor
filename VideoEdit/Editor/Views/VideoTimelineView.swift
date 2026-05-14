import UIKit
import AVFoundation
import SnapKit

protocol VideoTimelineViewDelegate: AnyObject {
    func videoTimelineViewDidScroll(_ timelineView: VideoTimelineView, currentTime: Double)
    func videoTimelineViewDidSelectClip(_ timelineView: VideoTimelineView, index: Int?)
    func videoTimelineView(_ timelineView: VideoTimelineView, didRequestMoveFrom fromIndex: Int, to toIndex: Int)
    func videoTimelineView(_ timelineView: VideoTimelineView, didRequestTrimAt index: Int, side: VideoTimelineCell.TrimSide, translation: CGFloat, state: UIGestureRecognizer.State)
    func videoTimelineViewDidBeginDragging(_ timelineView: VideoTimelineView)
    func videoTimelineViewDidEndDragging(_ timelineView: VideoTimelineView)
}

final class VideoTimelineView: UIView {
    weak var delegate: VideoTimelineViewDelegate?

    private let rulerHeight: CGFloat = 18
    private let minPointsPerSecond: CGFloat = 24
    private let maxPointsPerSecond: CGFloat = 120
    private var pointsPerSecond: CGFloat = 44
    private var initialPointsPerSecond: CGFloat = 44
    private var pinchStartTime: Double = 0
    private var isZooming = false

    private let rulerCollectionView: UICollectionView
    private let collectionView: UICollectionView
    private let centerLine = UIView()
    private let playheadLabel = UILabel()

    private var clips: [Clip] = []
    private var selectedIndex: Int?
    private var isUpdatingSelection = false
    private lazy var clipTapGestureRecognizer: UITapGestureRecognizer = {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleClipTap(_:)))
        tap.cancelsTouchesInView = true
        tap.requiresExclusiveTouchType = false
        tap.delegate = self
        return tap
    }()

    override init(frame: CGRect) {
        let rulerLayout = UICollectionViewFlowLayout()
        rulerLayout.scrollDirection = .horizontal
        rulerLayout.minimumLineSpacing = 0
        rulerLayout.minimumInteritemSpacing = 0
        rulerCollectionView = UICollectionView(frame: .zero, collectionViewLayout: rulerLayout)

        let clipLayout = UICollectionViewFlowLayout()
        clipLayout.scrollDirection = .horizontal
        clipLayout.minimumLineSpacing = 6
        clipLayout.minimumInteritemSpacing = 6
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: clipLayout)

        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let clipTop = rulerHeight
        rulerCollectionView.contentInset = .init(top: 0, left: bounds.width * 0.5, bottom: 0, right: bounds.width * 0.5)
        collectionView.contentInset = .init(top: 0, left: bounds.width * 0.5, bottom: 0, right: bounds.width * 0.5)
        rulerCollectionView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: rulerHeight)
        collectionView.frame = CGRect(x: 0, y: clipTop, width: bounds.width, height: max(0, bounds.height - clipTop))
        centerLine.frame = CGRect(x: bounds.width / 2 - 1, y: clipTop, width: 2, height: max(0, bounds.height - clipTop))
        playheadLabel.frame = CGRect(x: bounds.width / 2 - 42, y: 0, width: 84, height: rulerHeight)
    }

    func setClips(_ clips: [Clip], selectedIndex: Int? = nil) {
        self.clips = clips
        self.selectedIndex = selectedIndex
        collectionView.reloadData()
        rulerCollectionView.reloadData()
        restoreSelection()
    }

    func reloadKeepingSelection() {
        let currentSelection = selectedIndex
        collectionView.reloadData()
        rulerCollectionView.reloadData()
        selectedIndex = currentSelection
        restoreSelection()
    }

    func updateSelection(_ index: Int?) {
        let old = selectedIndex
        selectedIndex = index
        if let old = old, old != index, old < clips.count {
            collectionView.reloadItems(at: [IndexPath(item: old, section: 0)])
        }
        if let index = index, index < clips.count {
            collectionView.reloadItems(at: [IndexPath(item: index, section: 0)])
        }
        delegate?.videoTimelineViewDidSelectClip(self, index: index)
    }

    func scrollToTime(_ time: Double, animated: Bool) {
        let x = time.toPoints(pointsPerSecond: pointsPerSecond) - collectionView.contentInset.left
        collectionView.setContentOffset(CGPoint(x: x, y: 0), animated: animated)
        rulerCollectionView.setContentOffset(CGPoint(x: x, y: 0), animated: animated)
    }

    func currentTime() -> Double {
        max(0, collectionView.contentOffset.x + collectionView.contentInset.left).toSeconds(pointsPerSecond: pointsPerSecond)
    }

    func timeOffsetX(for time: Double) -> CGFloat {
        time.toPoints(pointsPerSecond: pointsPerSecond)
    }

    func setCurrentTime(_ time: Double) {
        let x = time.toPoints(pointsPerSecond: pointsPerSecond) - collectionView.contentInset.left
        collectionView.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        rulerCollectionView.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        playheadLabel.text = time.asSecondsString
    }

    func clip(at index: Int) -> Clip? {
        guard clips.indices.contains(index) else { return nil }
        return clips[index]
    }

    private func setupUI() {
        backgroundColor = .clear

        rulerCollectionView.backgroundColor = .clear
        rulerCollectionView.dataSource = self
        rulerCollectionView.delegate = self
        rulerCollectionView.register(SHVideoTimeCollectionViewCell.self, forCellWithReuseIdentifier: "SHVideoTimeCollectionViewCell")
        rulerCollectionView.showsHorizontalScrollIndicator = false
        rulerCollectionView.alwaysBounceHorizontal = true
        rulerCollectionView.isScrollEnabled = false
        addSubview(rulerCollectionView)
        rulerCollectionView.translatesAutoresizingMaskIntoConstraints = false

        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.allowsSelection = true
        collectionView.register(VideoTimelineCell.self, forCellWithReuseIdentifier: "VideoTimelineCell")
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.alwaysBounceHorizontal = true
        addSubview(collectionView)
        collectionView.translatesAutoresizingMaskIntoConstraints = false

        centerLine.backgroundColor = .white
        centerLine.layer.cornerRadius = 1
        addSubview(centerLine)
        centerLine.translatesAutoresizingMaskIntoConstraints = false

        playheadLabel.font = .systemFont(ofSize: 11, weight: .medium)
        playheadLabel.textColor = UIColor.white.withAlphaComponent(0.7)
        playheadLabel.textAlignment = .center
        playheadLabel.text = "00:00"
        addSubview(playheadLabel)
        playheadLabel.translatesAutoresizingMaskIntoConstraints = false

        rulerCollectionView.snp.makeConstraints { make in
            make.top.leading.trailing.equalToSuperview()
            make.height.equalTo(rulerHeight)
        }

        collectionView.snp.makeConstraints { make in
            make.top.equalTo(rulerCollectionView.snp.bottom)
            make.leading.trailing.bottom.equalToSuperview()
        }

        centerLine.snp.makeConstraints { make in
            make.centerX.equalToSuperview()
            make.top.equalTo(rulerCollectionView.snp.bottom)
            make.bottom.equalToSuperview()
            make.width.equalTo(2)
        }

        playheadLabel.snp.makeConstraints { make in
            make.centerX.equalToSuperview()
            make.top.equalToSuperview()
            make.width.equalTo(84)
            make.height.equalTo(rulerHeight)
        }

        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        collectionView.addGestureRecognizer(longPress)
        collectionView.addGestureRecognizer(clipTapGestureRecognizer)

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        addGestureRecognizer(pinch)
    }

    private func restoreSelection() {
        guard let index = selectedIndex, index < clips.count else { return }
        collectionView.selectItem(at: IndexPath(item: index, section: 0), animated: false, scrollPosition: [])
        if let cell = collectionView.cellForItem(at: IndexPath(item: index, section: 0)) as? VideoTimelineCell {
            cell.setNeedsLayout()
        }
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        let location = gesture.location(in: collectionView)
        switch gesture.state {
        case .began:
            guard let indexPath = collectionView.indexPathForItem(at: location) else { return }
            collectionView.beginInteractiveMovementForItem(at: indexPath)
        case .changed:
            collectionView.updateInteractiveMovementTargetPosition(location)
        case .ended:
            collectionView.endInteractiveMovement()
        default:
            collectionView.cancelInteractiveMovement()
        }
    }

    @objc private func handleClipTap(_ gesture: UITapGestureRecognizer) {
        let location = gesture.location(in: collectionView)
        if let indexPath = collectionView.indexPathForItem(at: location) {
            updateSelection(indexPath.item)
        } else if selectedIndex != nil {
            updateSelection(nil)
        }
    }

    @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        switch gesture.state {
        case .began:
            initialPointsPerSecond = pointsPerSecond
            pinchStartTime = currentTime()
            isZooming = true
            collectionView.isScrollEnabled = false
        case .changed:
            let newPoints = max(minPointsPerSecond, min(maxPointsPerSecond, initialPointsPerSecond * gesture.scale))
            guard abs(newPoints - pointsPerSecond) > 0.1 else { return }
            pointsPerSecond = newPoints
            collectionView.collectionViewLayout.invalidateLayout()
            rulerCollectionView.collectionViewLayout.invalidateLayout()
            collectionView.reloadData()
            rulerCollectionView.reloadData()
            let x = pinchStartTime.toPoints(pointsPerSecond: pointsPerSecond) - collectionView.contentInset.left
            collectionView.setContentOffset(CGPoint(x: x, y: 0), animated: false)
            rulerCollectionView.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        case .ended, .cancelled, .failed:
            isZooming = false
            collectionView.isScrollEnabled = true
        default:
            break
        }
    }

    private var effectiveTickInterval: Double {
        let desiredTickWidth = 2.0.toPoints(pointsPerSecond: pointsPerSecond)
        if desiredTickWidth >= 44 && desiredTickWidth <= 88 {
            return 2.0
        }

        let oneSecondWidth = 1.0.toPoints(pointsPerSecond: pointsPerSecond)
        if desiredTickWidth > 88 {
            return floorToNiceInterval(Double(88.0 / max(oneSecondWidth, 1)))
        }

        if desiredTickWidth < 44 {
            return ceilToNiceInterval(Double(44.0 / max(oneSecondWidth, 1)))
        }

        return 1.0
    }

    private func ceilToNiceInterval(_ interval: Double) -> Double {
        if interval <= 1.0 { return 1.0 }
        if interval <= 2.0 { return 2.0 }
        if interval <= 5.0 { return 5.0 }
        if interval <= 10.0 { return 10.0 }
        if interval <= 30.0 { return 30.0 }
        if interval <= 60.0 { return 60.0 }
        return ceil(interval / 60.0) * 60.0
    }

    private func floorToNiceInterval(_ interval: Double) -> Double {
        if interval >= 1.0 { return 1.0 }
        if interval >= 0.5 { return 0.5 }
        if interval >= 0.2 { return 0.2 }
        if interval >= 0.1 { return 0.1 }
        return 2.0 / 30.0
    }

    private var tickWidth: CGFloat {
        effectiveTickInterval.toPoints(pointsPerSecond: pointsPerSecond)
    }
}

extension VideoTimelineView: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        if collectionView == rulerCollectionView {
            let duration = max(1.0, clips.reduce(0) { $0 + $1.clippingDuration })
            let width = tickWidth
            return Int((duration.toPoints(pointsPerSecond: pointsPerSecond) / width).rounded(.up)) + 1
        }
        return clips.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if collectionView == rulerCollectionView {
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "SHVideoTimeCollectionViewCell", for: indexPath) as! SHVideoTimeCollectionViewCell
            let interval = effectiveTickInterval
            let second = Double(indexPath.item) * interval
            cell.setTimeLabelText(text: second.formatDuration(unitSeconds: interval))
            return cell
        }

        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "VideoTimelineCell", for: indexPath) as? VideoTimelineCell else {
            return UICollectionViewCell()
        }

        let clip = clips[indexPath.item]
        let durationText = clip.clippingDuration.asSecondsString
        let selected = indexPath.item == selectedIndex
        cell.configure(clip: clip, selected: selected, durationText: durationText)
        cell.onTrim = { [weak self] cell, side, translation, state in
            guard let self = self, let indexPath = self.collectionView.indexPath(for: cell) else { return }
            switch state {
            case .began:
                self.collectionView.isScrollEnabled = false
            case .ended, .cancelled, .failed:
                self.collectionView.isScrollEnabled = true
            default:
                break
            }
            self.delegate?.videoTimelineView(self, didRequestTrimAt: indexPath.item, side: side, translation: translation, state: state)
        }

        let asset = clip.asset
        let targetSize = CGSize(width: max(120, cell.bounds.width), height: max(80, cell.bounds.height))
        let requestTime = CMTime(seconds: max(0, clip.leftInset), preferredTimescale: 600)
        VideoThumbnailStore.shared.thumbnail(for: asset, time: requestTime, maxSize: targetSize) { [weak cell] image in
            guard let cell = cell else { return }
            if let currentIndexPath = collectionView.indexPath(for: cell), currentIndexPath.item == indexPath.item {
                cell.setThumbnail(image)
            }
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        if collectionView == rulerCollectionView {
            return CGSize(width: tickWidth, height: rulerHeight)
        }

        let clip = clips[indexPath.item]
        let width = max(72, clip.clippingDuration.toPoints(pointsPerSecond: pointsPerSecond))
        return CGSize(width: width, height: max(88, bounds.height - rulerHeight - 8))
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard collectionView == self.collectionView else { return }
        updateSelection(indexPath.item)
    }

    func collectionView(_ collectionView: UICollectionView, canMoveItemAt indexPath: IndexPath) -> Bool {
        collectionView == self.collectionView
    }

    func collectionView(_ collectionView: UICollectionView, moveItemAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        guard collectionView == self.collectionView, sourceIndexPath.item != destinationIndexPath.item else { return }
        let clip = clips.remove(at: sourceIndexPath.item)
        clips.insert(clip, at: destinationIndexPath.item)
        selectedIndex = destinationIndexPath.item
        delegate?.videoTimelineView(self, didRequestMoveFrom: sourceIndexPath.item, to: destinationIndexPath.item)
    }
}

extension VideoTimelineView: UIScrollViewDelegate {
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        guard scrollView == collectionView else { return }
        delegate?.videoTimelineViewDidBeginDragging(self)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView == collectionView else { return }
        if isZooming {
            rulerCollectionView.contentOffset = CGPoint(x: scrollView.contentOffset.x, y: rulerCollectionView.contentOffset.y)
            return
        }

        rulerCollectionView.contentOffset = CGPoint(x: scrollView.contentOffset.x, y: rulerCollectionView.contentOffset.y)
        let currentTime = scrollView.contentOffset.x + scrollView.contentInset.left
        playheadLabel.text = max(0.0, currentTime).toSeconds(pointsPerSecond: pointsPerSecond).asSecondsString
        delegate?.videoTimelineViewDidScroll(self, currentTime: max(0.0, currentTime).toSeconds(pointsPerSecond: pointsPerSecond))
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        guard scrollView == collectionView else { return }
        delegate?.videoTimelineViewDidEndDragging(self)
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        guard scrollView == collectionView else { return }
        if !decelerate {
            delegate?.videoTimelineViewDidEndDragging(self)
        }
    }
}

extension VideoTimelineView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        gestureRecognizer == clipTapGestureRecognizer
    }
}

private extension Double {
    func formatDuration(unitSeconds: Double) -> String {
        if isNaN {
            return "00:00"
        }

        if unitSeconds >= 60 {
            let min = Int(self / 60)
            if min < 60 {
                return "\(min)m"
            } else {
                let hour = min / 60
                let remainMin = min % 60
                return String(format: "%dh %02dm", hour, remainMin)
            }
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
