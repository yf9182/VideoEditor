import UIKit

public protocol LHVideoPreviewViewDataSource: AnyObject {
    func numberFragment(in videoPreviewView: LHVideoPreviewView) -> Int
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, sizeForFragmentAt index: Int) -> CGSize
    func fragmentSpacing(in videoPreviewView: LHVideoPreviewView) -> CGFloat
    func createFragmentCell(for videoPreviewView: LHVideoPreviewView) -> LHVideoFragmentCell
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, configFragmentAt index: Int, fragmentCell: LHVideoFragmentCell)
    func videoTime(_ videoPreviewView: LHVideoPreviewView, index: Int) -> Double
}

public protocol LHVideoPreviewViewDelegate: AnyObject {
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, didSelectVideoFragmentAt index: Int)
    func videoPreviewViewDidDeselectFragment(_ videoPreviewView: LHVideoPreviewView)
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, beginDragSelectBar selectBar: LHElementSelectBar, on barDirection: LHVideoPreviewView.Direction, at videoIndex: Int)
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, endDragSelectBar selectBar: LHElementSelectBar, on barDirection: LHVideoPreviewView.Direction, at videoIndex: Int)
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, willDragFragmentIndexAt index: Int, on barDirection: LHVideoPreviewView.Direction, offset: CGFloat) -> CGFloat
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, didDragFragmentIndexAt index: Int, on barDirection: LHVideoPreviewView.Direction, offset: CGFloat)
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, selectBarDidEnterScreenEdge edgeDirection: LHVideoPreviewView.Direction, on barDirection: LHVideoPreviewView.Direction, at videoIndex: Int)
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, selectBarDidLeaveScreenEdge edgeDirection: LHVideoPreviewView.Direction, on barDirection: LHVideoPreviewView.Direction, at videoIndex: Int)
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, beginExchangeFragmentIndexAt index: Int)
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, didExchangeFragmentIndexAt fromIndex: Int, toFragmentIndexAt toIndex: Int)
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, finishExchangeFragmentIndexAt fromIndex: Int, toFragmentIndexAt toIndex: Int)
    func effectiveFrame(videoPreviewView: LHVideoPreviewView) -> CGRect
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, didEnterEffectiveArea cell: LHVideoFragmentCell, forFragmentAt index: Int)
    func videoPreviewView(_ videoPreviewView: LHVideoPreviewView, didExitEffectiveArea cell: LHVideoFragmentCell, forFragmentAt index: Int)
}

public final class LHVideoPreviewView: UIView {
    public enum SelectionStyle { case editable, handleLess }
    public enum Direction { case left, right }

    public lazy var selectBar = LHElementSelectBar()
    public weak var dataSource: LHVideoPreviewViewDataSource?
    public weak var delegate: LHVideoPreviewViewDelegate?

    public var timeUnit: LHTimeUnit
    public var triggerScrollingScreenEdgeSpacing: CGFloat = 65
    public private(set) var selectedIndex: Int?
    public var contentSize: CGSize { CGSize(width: itemInfos.last?.frame.maxX ?? 0, height: bounds.height) }
    public private(set) var draggingBarDirection: Direction?
    public private(set) var inEdgeDirectionOfScreen: Direction?
    public var selectionStyle: SelectionStyle = .editable {
        didSet { guard oldValue != selectionStyle else { return }; updateSelectBarStyle() }
    }
    public var isLongPressExchangePositionEnabled: Bool = true
    public var isLongPressing: Bool = false
    public var itemSpacingInLongPress: CGFloat = 5
    public var isDeselectOnBlankAreaEnabled: Bool = true
    public var filterNames: [Int: String] = [:]
    public var isFilterNameLabelsVisible: Bool = false

    private var itemInfos: [ItemInfo] = []
    private var fragmentCellSet: Set<LHVideoFragmentCell> = Set()
    private var effectiveArea: EffectiveArea?
    private var splitMarkerReusableSet: Set<LHSplitMarkerView> = Set()
    private var activeSplitMarkers: [Int: LHSplitMarkerView] = [:]
    private var filterNameLabelReusableSet: Set<LHFilterNameLabel> = Set()
    private var activeFilterNameLabels: [Int: LHFilterNameLabel] = [:]
    private var pressingOriginalIndex: Int?
    private var pressingIndex: Int?
    private var pressingOriginalLoc: CGPoint?
    private var pressingLastLoc: CGPoint?
    private var leftDragLastTranslationX: CGFloat = 0
    private var rightDragLastTranslationX: CGFloat = 0
    private lazy var tapGestureRecognizer: UITapGestureRecognizer = {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(ges:)))
        tap.delegate = self
        tap.cancelsTouchesInView = false
        tap.requiresExclusiveTouchType = false
        return tap
    }()

    public required init(frame: CGRect, timeUnit: LHTimeUnit) {
        self.timeUnit = timeUnit
        super.init(frame: frame)
        setupUI()
        addNotification()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        let leftGes = UIPanGestureRecognizer(target: self, action: #selector(dragLeftBar(ges:)))
        selectBar.leftBar.addGestureRecognizer(leftGes)
        let rightGes = UIPanGestureRecognizer(target: self, action: #selector(dragRightBar(ges:)))
        selectBar.rightBar.addGestureRecognizer(rightGes)
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(longPressHandler(ges:)))
        longPress.delegate = self
        addGestureRecognizer(longPress)
        addGestureRecognizer(tapGestureRecognizer)
        updateSelectBarStyle()
    }

    private func addNotification() {
        NotificationCenter.default.addObserver(self, selector: #selector(receivedMemoryWarningNotification), name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
    }

    @objc private func receivedMemoryWarningNotification() {
        fragmentCellSet.removeAll()
        splitMarkerReusableSet.removeAll()
        filterNameLabelReusableSet.removeAll()
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
    }

    public func reloadData() {
        selectFragment(at: nil)
        clearEffectiveArea()
        reclaimAllSplitMarkers()
        let number = dataSource?.numberFragment(in: self) ?? 0
        var x: CGFloat = 0
        for index in 0..<min(number, itemInfos.count) {
            let size = dataSource?.videoPreviewView(self, sizeForFragmentAt: index) ?? .zero
            itemInfos[index].frame = CGRect(x: x, y: 0, width: size.width, height: size.height)
            x += size.width
        }
        let difference = itemInfos.count - number
        if difference < 0 {
            for index in itemInfos.count..<number {
                let size = dataSource?.videoPreviewView(self, sizeForFragmentAt: index) ?? .zero
                let itemInfo = ItemInfo()
                itemInfo.frame = CGRect(x: x, y: 0, width: size.width, height: size.height)
                itemInfos.append(itemInfo)
                x += size.width
            }
        } else if difference > 0 {
            itemInfos.removeLast(difference)
        }
        relayoutFragmentsPosition()
        recalculateEffectiveArea()
    }

    public func insertFragment(at index: Int) {
        let size = dataSource?.videoPreviewView(self, sizeForFragmentAt: index) ?? .zero
        let itemInfo = ItemInfo()
        itemInfo.frame = CGRect(origin: .zero, size: size)
        if index < itemInfos.count {
            itemInfos.insert(itemInfo, at: index)
        } else {
            itemInfos.append(itemInfo)
        }
        relayoutFragmentsPosition()
        recalculateEffectiveArea(fromIndex: index)
    }

    public func deleteFragment(at index: Int) {
        if let selectedIndex = selectedIndex, index >= selectedIndex {
            selectFragment(at: nil)
        }
        guard itemInfos.indices.contains(index) else { return }
        if itemInfos[index].cell != nil {
            reclaimCell(for: index)
        }
        itemInfos.remove(at: index)
        relayoutFragmentsPosition()
        recalculateEffectiveArea()
    }

    public func replaceFragment(at index: Int, toFragmentCount fragmentCount: Int) {
        guard fragmentCount > 0 else { return }
        selectFragment(at: nil)
        reclaimCell(for: index)
        guard itemInfos.indices.contains(index) else { return }
        let size = dataSource?.videoPreviewView(self, sizeForFragmentAt: index) ?? .zero
        itemInfos[index].frame = CGRect(origin: .zero, size: size)
        if fragmentCount > 1 {
            for number in 1..<fragmentCount {
                let newIndex = index + number
                let itemInfo = ItemInfo()
                itemInfo.frame.size = dataSource?.videoPreviewView(self, sizeForFragmentAt: newIndex) ?? .zero
                if newIndex < itemInfos.count { itemInfos.insert(itemInfo, at: newIndex) } else { itemInfos.append(itemInfo) }
            }
        }
        relayoutFragmentsPosition()
        recalculateEffectiveArea(fromIndex: index)
    }

    public func reconfigureFragments(at indexs: [Int]) {
        indexs.forEach { index in
            guard itemInfos.indices.contains(index) else { return }
            if itemInfos[index].cell != nil { reclaimCell(for: index) }
            itemInfos[index].frame.size = dataSource?.videoPreviewView(self, sizeForFragmentAt: index) ?? .zero
        }
        relayoutFragmentsPosition()
        recalculateEffectiveArea()
    }

    public func selectFragment(at index: Int?) {
        let hadSelection = selectedIndex != nil
        if let lastSelectedIndex = selectedIndex, itemInfos.indices.contains(lastSelectedIndex), let cell = itemInfos[lastSelectedIndex].cell {
            cell.isSelected = false
            cell.updateTailPseudoSpacing(dataSource?.fragmentSpacing(in: self) ?? 0, isLastFragment: lastSelectedIndex == itemInfos.count - 1)
        }
        selectBar.removeFromSuperview()
        selectedIndex = nil

        guard let selectIndex = index, itemInfos.indices.contains(selectIndex), let selectCell = itemInfos[selectIndex].cell else {
            updateSplitMarkersVisibility(selectedIndex: nil)
            if hadSelection { delegate?.videoPreviewViewDidDeselectFragment(self) }
            return
        }
        selectCell.isSelected = true
        selectBar.updateLayout(with: itemInfos[selectIndex].frame)
        selectBar.videoTime = dataSource?.videoTime(self, index: selectIndex) ?? 0
        updateSelectBarStyle()
        addSubview(selectBar)
        bringSubviewToFront(selectBar)
        selectedIndex = selectIndex
        updateSplitMarkersVisibility(selectedIndex: selectIndex)
        delegate?.videoPreviewView(self, didSelectVideoFragmentAt: selectIndex)
    }

    public func updateFragmentOffset(at index: Int) {
        if let cell = fragmentCell(at: index) { cell.updateOffset() }
    }

    public func updateTimeUnitLayoutPreservingVisibleContent() {
        guard let dataSource = dataSource else { return }

        let number = dataSource.numberFragment(in: self)
        var x: CGFloat = 0
        for index in 0..<min(number, itemInfos.count) {
            let size = dataSource.videoPreviewView(self, sizeForFragmentAt: index)
            let itemInfo = itemInfos[index]
            let newFrame = CGRect(x: x, y: 0, width: size.width, height: size.height)
            itemInfo.update(frame: newFrame)
            if let cell = itemInfo.cell {
                cell.frame = newFrame
                cell.timeUnit = timeUnit
            }
            x += size.width
        }
        let difference = itemInfos.count - number
        if difference < 0 {
            for index in itemInfos.count..<number {
                let size = dataSource.videoPreviewView(self, sizeForFragmentAt: index)
                let itemInfo = ItemInfo()
                itemInfo.frame = CGRect(x: x, y: 0, width: size.width, height: size.height)
                itemInfos.append(itemInfo)
                x += size.width
            }
        } else if difference > 0 {
            itemInfos.removeLast(difference)
        }
        relayoutFragmentsPosition()
        updateAllSplitMarkersPosition()
        updateFilterNameLabelsPosition()
    }

    public func canScroll(offset: CGFloat) -> CGFloat {
        if isLongPressing { return longPressCanScroll(offset: offset) }
        guard let draggingBarDirection = draggingBarDirection, let selectedIndex = selectedIndex else { return 0 }
        return delegate?.videoPreviewView(self, willDragFragmentIndexAt: selectedIndex, on: draggingBarDirection, offset: offset) ?? 0
    }

    @objc private func dragLeftBar(ges: UIPanGestureRecognizer) {
        handleDragBar(ges: ges, direction: .left)
    }

    @objc private func dragRightBar(ges: UIPanGestureRecognizer) {
        handleDragBar(ges: ges, direction: .right)
    }

    private func handleDragBar(ges: UIPanGestureRecognizer, direction: Direction) {
        guard let selectedIndex = selectedIndex else { return }
        switch ges.state {
        case .began:
            draggingBarDirection = direction
            switch direction {
            case .left:
                leftDragLastTranslationX = 0
            case .right:
                rightDragLastTranslationX = 0
            }
            delegate?.videoPreviewView(self, beginDragSelectBar: selectBar, on: direction, at: selectedIndex)
        case .changed:
            let translationX = ges.translation(in: self).x
            let lastTranslationX: CGFloat
            switch direction {
            case .left:
                lastTranslationX = leftDragLastTranslationX
                leftDragLastTranslationX = translationX
            case .right:
                lastTranslationX = rightDragLastTranslationX
                rightDragLastTranslationX = translationX
            }
            layoutSelectedFragmentView(indexAt: selectedIndex, onDragging: direction, offset: translationX - lastTranslationX)
        case .ended, .cancelled, .failed:
            draggingBarDirection = nil
            leftDragLastTranslationX = 0
            rightDragLastTranslationX = 0
            delegate?.videoPreviewView(self, endDragSelectBar: selectBar, on: direction, at: selectedIndex)
        default:
            break
        }
    }

    func finishScroll(offset: CGFloat) {
        if isLongPressing {
            updatePressingFragmentsPosition(offset: offset)
            return
        }
        guard let selectedIndex = selectedIndex, let direction = draggingBarDirection else { return }
        layoutSelectedFragmentView(indexAt: selectedIndex, onDragging: direction, offset: offset)
        updateAllSplitMarkersPosition()
        selectBar.updateLayout(with: itemInfos[selectedIndex].frame)
        delegate?.videoPreviewView(self, didDragFragmentIndexAt: selectedIndex, on: direction, offset: offset)
    }

    private func layoutSelectedFragmentView(indexAt selectedIndex: Int, onDragging direction: Direction, offset: CGFloat) {
        guard itemInfos.indices.contains(selectedIndex), offset != 0 else { return }
        let currentFrame = itemInfos[selectedIndex].frame
        let actualOffset = delegate?.videoPreviewView(self, willDragFragmentIndexAt: selectedIndex, on: direction, offset: offset) ?? offset
        guard actualOffset != 0 else { return }
        var newFrame = currentFrame
        switch direction {
        case .left:
            newFrame.origin.x += actualOffset
            newFrame.size.width -= actualOffset
        case .right:
            newFrame.size.width += actualOffset
        }
        guard newFrame.width > 8 else { return }
        itemInfos[selectedIndex].frame = newFrame
        itemInfos[selectedIndex].cell?.frame = newFrame
        selectBar.updateLayout(with: newFrame)
        delegate?.videoPreviewView(self, didDragFragmentIndexAt: selectedIndex, on: direction, offset: actualOffset)
    }

    public func fragmentCell(at index: Int) -> LHVideoFragmentCell? {
        guard itemInfos.indices.contains(index) else { return nil }
        return itemInfos[index].cell
    }

    public func fragmentCell(at offset: CGFloat) -> LHVideoFragmentCell? {
        itemInfos.first { offset >= $0.frame.minX && offset <= $0.frame.maxX }?.cell
    }

    public func fragmentFrame(at index: Int) -> CGRect? {
        guard itemInfos.indices.contains(index) else { return nil }
        return itemInfos[index].frame
    }

    public func isPointOnAnyFragment(_ point: CGPoint) -> Bool {
        itemInfos.contains { $0.frame.contains(point) }
    }

    public func firstIndex(of cell: LHVideoFragmentCell) -> Int? {
        itemInfos.firstIndex { $0.cell === cell }
    }

    public func indexOfOwningRegion(at offset: CGFloat) -> Int? {
        guard offset >= 0, !itemInfos.isEmpty else { return nil }
        for index in 0..<itemInfos.count {
            if offset <= itemInfos[index].frame.maxX { return index }
        }
        return nil
    }

    func recalculateEffectiveArea() {
        guard let effectiveFrame = delegate?.effectiveFrame(videoPreviewView: self), !itemInfos.isEmpty else {
            effectiveArea = nil
            return
        }
        let oldArea = effectiveArea
        var start: Int?
        var end: Int?
        for index in 0..<itemInfos.count {
            let itemInfo = itemInfos[index]
            if effectiveFrame.intersects(itemInfo.frame) {
                if itemInfo.cell == nil { applyForCell(with: index, offset: nil) } else { updateActiveArea(for: index, offset: nil) }
                if start == nil { start = index }
                end = index
            } else if itemInfo.cell != nil {
                reclaimCell(for: index)
            }
        }
        if let start = start, let end = end {
            effectiveArea = EffectiveArea(indexRange: start...end, effectiveFrame: effectiveFrame)
        } else {
            effectiveArea = nil
        }
        updateSplitMarkersInEffectiveArea(oldArea: oldArea, newArea: effectiveArea)
        updateFilterNameLabelsPosition()
    }

    func recalculateEffectiveArea(fromIndex: Int) {
        guard let effectiveFrame = delegate?.effectiveFrame(videoPreviewView: self) else { return }
        let oldArea = effectiveArea
        var start: Int?
        var end: Int?
        var beginIndex = fromIndex
        if let lastIndexRange = effectiveArea?.indexRange {
            start = lastIndexRange.lowerBound
        } else {
            beginIndex = 0
        }
        for index in beginIndex..<itemInfos.count {
            let itemInfo = itemInfos[index]
            if effectiveFrame.intersects(itemInfo.frame) {
                if itemInfo.cell == nil { applyForCell(with: index, offset: nil) } else { updateActiveArea(for: index, offset: nil) }
                if start == nil { start = index }
                end = index
            } else if itemInfo.cell != nil {
                reclaimCell(for: index)
            }
        }
        if let start = start, let end = end {
            effectiveArea = EffectiveArea(indexRange: start...end, effectiveFrame: effectiveFrame)
        } else {
            effectiveArea = nil
        }
        updateSplitMarkersInEffectiveArea(oldArea: oldArea, newArea: effectiveArea)
        updateFilterNameLabelsPosition()
    }

    func updateEffectiveAreaForScroll() {
        recalculateEffectiveArea()
    }

    private func clearEffectiveArea() {
        guard let lastEffectiveArea = effectiveArea else { return }
        for index in lastEffectiveArea.indexRange where itemInfos[index].cell != nil {
            reclaimCell(for: index)
        }
        effectiveArea = nil
    }

    private func applyForCell(with index: Int, offset: CGFloat?) {
        let itemInfo = itemInfos[index]
        guard itemInfo.cell == nil else { return }
        let cell = _getCell()
        cell.frame = itemInfo.frame
        addSubview(cell)
        sendSubviewToBack(cell)
        itemInfo.cell = cell
        dataSource?.videoPreviewView(self, configFragmentAt: index, fragmentCell: cell)
        enterEffectiveArea(for: cell, index: index)
        updateActiveArea(for: index, offset: offset)
        cell.isSelected = index == selectedIndex
        cell.updateTailPseudoSpacing(dataSource?.fragmentSpacing(in: self) ?? 0, isLastFragment: index == itemInfos.count - 1)
    }

    private func _getCell() -> LHVideoFragmentCell {
        let cell = fragmentCellSet.popFirst() ?? dataSource?.createFragmentCell(for: self) ?? LHVideoFragmentCell()
        cell.sequenceView.imageViewManager = self
        cell.sequenceView.itemSize = CGSize(width: timeUnit.unitWidth, height: timeUnit.unitWidth)
        cell.timeUnit = timeUnit
        return cell
    }

    private func reclaimCell(for index: Int) {
        guard itemInfos.indices.contains(index), let cell = itemInfos[index].cell else { return }
        cell.removeFromSuperview()
        fragmentCellSet.insert(cell)
        itemInfos[index].cell = nil
        leaveEffectiveArea(for: cell, index: index)
    }

    private func updateActiveArea(for index: Int, offset: CGFloat?) {
        guard let effectiveFrame = delegate?.effectiveFrame(videoPreviewView: self) else { return }
        let itemInfo = itemInfos[index]
        var activeAreaFrame = effectiveFrame.intersection(itemInfo.frame)
        activeAreaFrame.origin.x -= itemInfo.frame.minX
        itemInfo.cell?.updateActiveArea(areaFrame: activeAreaFrame, offset: offset)
    }

    private func enterEffectiveArea(for cell: LHVideoFragmentCell, index: Int) {
        cell.isWithinEffectiveArea = true
        delegate?.videoPreviewView(self, didEnterEffectiveArea: cell, forFragmentAt: index)
    }

    private func leaveEffectiveArea(for cell: LHVideoFragmentCell, index: Int) {
        cell.isWithinEffectiveArea = false
        delegate?.videoPreviewView(self, didExitEffectiveArea: cell, forFragmentAt: index)
    }

    private func updateSplitMarkersInEffectiveArea(oldArea: EffectiveArea?, newArea: EffectiveArea?) {
        guard let newArea = newArea else { reclaimAllSplitMarkers(); return }
        let fragmentCount = itemInfos.count
        guard fragmentCount > 1 else { reclaimAllSplitMarkers(); return }
        if let oldArea = oldArea {
            let oldRange = oldArea.indexRange
            let newRange = newArea.indexRange
            if newRange.lowerBound > oldRange.lowerBound {
                for clipIndex in (oldRange.lowerBound + 1)...min(newRange.lowerBound, oldRange.upperBound + 1) {
                    reclaimSplitMarker(at: clipIndex)
                }
            }
            if newRange.upperBound < oldRange.upperBound {
                for clipIndex in max(newRange.upperBound + 1, oldRange.lowerBound + 1)...(oldRange.upperBound + 1) {
                    reclaimSplitMarker(at: clipIndex)
                }
            }
            if newRange.lowerBound < oldRange.lowerBound {
                for clipIndex in (newRange.lowerBound + 1)...min(oldRange.lowerBound, newRange.upperBound + 1) {
                    applyOrUpdateMarker(at: clipIndex)
                }
            }
            if newRange.upperBound > oldRange.upperBound {
                for clipIndex in max(oldRange.upperBound + 1, newRange.lowerBound + 1)...(newRange.upperBound + 1) {
                    applyOrUpdateMarker(at: clipIndex)
                }
            }
        } else {
            let newRange = newArea.indexRange
            for clipIndex in (newRange.lowerBound + 1)...(newRange.upperBound + 1) where clipIndex < fragmentCount {
                applyOrUpdateMarker(at: clipIndex)
            }
        }
        updateSplitMarkersVisibility(selectedIndex: selectedIndex)
    }

    private func applyOrUpdateMarker(at clipIndex: Int) {
        guard clipIndex > 0 && clipIndex < itemInfos.count else { return }
        if let existingMarker = activeSplitMarkers[clipIndex] {
            updateSplitMarkerPosition(at: clipIndex, marker: existingMarker)
        } else {
            applyForSplitMarker(at: clipIndex)
        }
    }

    private func applyForSplitMarker(at clipIndex: Int) {
        guard activeSplitMarkers[clipIndex] == nil else { return }
        let marker = splitMarkerReusableSet.popFirst() ?? LHSplitMarkerView()
        updateSplitMarkerPosition(at: clipIndex, marker: marker)
        addSubview(marker)
        activeSplitMarkers[clipIndex] = marker
    }

    private func reclaimSplitMarker(at clipIndex: Int) {
        guard let marker = activeSplitMarkers[clipIndex] else { return }
        marker.removeFromSuperview()
        splitMarkerReusableSet.insert(marker)
        activeSplitMarkers.removeValue(forKey: clipIndex)
    }

    private func reclaimAllSplitMarkers() {
        for (_, marker) in activeSplitMarkers {
            marker.removeFromSuperview()
            splitMarkerReusableSet.insert(marker)
        }
        activeSplitMarkers.removeAll()
    }

    private func updateSplitMarkerPosition(at clipIndex: Int, marker: LHSplitMarkerView? = nil) {
        guard clipIndex > 0 && clipIndex < itemInfos.count else { return }
        let markerView = marker ?? activeSplitMarkers[clipIndex]
        guard let marker = markerView else { return }
        let previousItemInfo = itemInfos[clipIndex - 1]
        marker.updatePosition(x: previousItemInfo.frame.maxX, y: 0, clipHeight: bounds.height)
    }

    private func updateSplitMarkersVisibility(selectedIndex: Int?) {
        guard let selectedIndex = selectedIndex else {
            for (_, marker) in activeSplitMarkers { marker.isHidden = false }
            return
        }
        for (clipIndex, marker) in activeSplitMarkers {
            marker.isHidden = clipIndex == selectedIndex || clipIndex == selectedIndex + 1
        }
    }

    func updateAllSplitMarkersPosition() {
        for (clipIndex, marker) in activeSplitMarkers {
            updateSplitMarkerPosition(at: clipIndex, marker: marker)
        }
    }

    private func rebuildAllSplitMarkers() {
        reclaimAllSplitMarkers()
    }

    private func relayoutFragmentsPosition() {
        var maxX: CGFloat = 0
        itemInfos.forEach { itemInfo in
            let frame = CGRect(x: maxX, y: itemInfo.frame.minY, width: itemInfo.frame.width, height: itemInfo.frame.height)
            itemInfo.update(frame: frame)
            maxX += frame.width
        }
        if let selectedIndex = selectedIndex {
            selectBar.updateLayout(with: itemInfos[selectedIndex].frame)
            selectBar.videoTime = dataSource?.videoTime(self, index: selectedIndex) ?? 0
            updateSelectBarStyle()
            bringSubviewToFront(selectBar)
        }
    }

    private func updateSelectBarStyle() {
        selectBar.apply(style: selectionStyle == .editable ? .editable : .indicator)
        if let selectedIndex = selectedIndex {
            selectBar.updateLayout(with: itemInfos[selectedIndex].frame)
        }
    }

    private var visibleRect: CGRect {
        guard let superview = superview else { return bounds }
        return superview.convert(superview.bounds, to: self)
    }

    private func getOrCreateFilterNameLabel() -> LHFilterNameLabel {
        if let label = filterNameLabelReusableSet.popFirst() {
            if label.superview == nil { addSubview(label) }
            return label
        }
        let label = LHFilterNameLabel()
        addSubview(label)
        return label
    }

    private func reclaimFilterNameLabel(_ label: LHFilterNameLabel) {
        label.isHidden = true
        label.removeFromSuperview()
        filterNameLabelReusableSet.insert(label)
    }

    public func updateFilterNameLabels() {
        guard isFilterNameLabelsVisible else { hideFilterNameLabels(); return }
        let visibleRect = self.visibleRect
        let visibleClipIndices = Set(filterNames.keys)
        let currentClipIndices = Set(activeFilterNameLabels.keys)
        for clipIndex in currentClipIndices.subtracting(visibleClipIndices) {
            if let label = activeFilterNameLabels.removeValue(forKey: clipIndex) {
                reclaimFilterNameLabel(label)
            }
        }
        for (clipIndex, filterName) in filterNames.sorted(by: { $0.key > $1.key }) {
            guard itemInfos.indices.contains(clipIndex) else { continue }
            let itemInfo = itemInfos[clipIndex]
            let clipFrame = itemInfo.frame
            if !clipFrame.intersects(visibleRect) {
                activeFilterNameLabels[clipIndex]?.isHidden = true
                continue
            }
            let label = activeFilterNameLabels[clipIndex] ?? getOrCreateFilterNameLabel()
            activeFilterNameLabels[clipIndex] = label
            if label.superview == nil { addSubview(label) }
            updateFilterNameLabelPosition(for: clipIndex, label: label, itemInfo: itemInfo, visibleRect: visibleRect, filterName: filterName)
        }
        for (_, label) in activeFilterNameLabels.sorted(by: { $0.key < $1.key }) { bringSubviewToFront(label) }
        if selectedIndex != nil { bringSubviewToFront(selectBar) }
    }

    private func updateFilterNameLabelPosition(for clipIndex: Int, label: LHFilterNameLabel, itemInfo: ItemInfo, visibleRect: CGRect, filterName: String) {
        let clipFrame = itemInfo.frame
        let fixedWidth: CGFloat = 44
        var labelX = max(clipFrame.minX, visibleRect.minX)
        if labelX + fixedWidth > clipFrame.maxX {
            labelX = clipFrame.maxX - fixedWidth
        }
        if labelX < clipFrame.minX { labelX = clipFrame.minX }
        let labelY = clipFrame.maxY - 14
        label.update(frame: CGRect(x: labelX, y: labelY, width: fixedWidth, height: 14), filterName: filterName, maxWidth: fixedWidth)
        label.isHidden = false
    }

    public func hideFilterNameLabels() {
        for (_, label) in activeFilterNameLabels { reclaimFilterNameLabel(label) }
        activeFilterNameLabels.removeAll()
    }

    public func updateFilterNameLabelsPosition() {
        guard isFilterNameLabelsVisible, !activeFilterNameLabels.isEmpty else { return }
        let visibleRect = self.visibleRect
        for (clipIndex, label) in activeFilterNameLabels {
            guard itemInfos.indices.contains(clipIndex), let filterName = filterNames[clipIndex] else { continue }
            let itemInfo = itemInfos[clipIndex]
            if !itemInfo.frame.intersects(visibleRect) {
                label.isHidden = true
                continue
            }
            if label.superview == nil { addSubview(label) }
            updateFilterNameLabelPosition(for: clipIndex, label: label, itemInfo: itemInfo, visibleRect: visibleRect, filterName: filterName)
        }
        for (_, label) in activeFilterNameLabels.sorted(by: { $0.key < $1.key }) { bringSubviewToFront(label) }
    }

    @objc func longPressHandler(ges: UILongPressGestureRecognizer) {
        switch ges.state {
        case .began:
            selectFragment(at: nil)
            let loc = ges.location(in: self)
            guard let selectedIndex = itemInfos.firstIndex(where: { $0.frame.contains(loc) }) else { return }
            isLongPressing = true
            UIView.animate(withDuration: 0.25) {
                let itemInfo = self.itemInfos[selectedIndex]
                let width: CGFloat = itemInfo.frame.height
                let frame = CGRect(x: loc.x - 25, y: itemInfo.frame.minY, width: width, height: itemInfo.frame.height)
                itemInfo.update(frame: frame, shouldHideSplitLine: true)
                for index in (0..<selectedIndex).reversed() {
                    let itemInfo = self.itemInfos[index]
                    let nextItemInfo = self.itemInfos[index + 1]
                    let frame = CGRect(x: nextItemInfo.frame.minX - width - self.itemSpacingInLongPress, y: itemInfo.frame.minY, width: width, height: itemInfo.frame.height)
                    itemInfo.update(frame: frame, shouldHideSplitLine: true)
                }
                for index in (selectedIndex + 1)..<self.itemInfos.count {
                    let itemInfo = self.itemInfos[index]
                    let preItemInfo = self.itemInfos[index - 1]
                    let frame = CGRect(x: preItemInfo.frame.maxX + self.itemSpacingInLongPress, y: itemInfo.frame.minY, width: width, height: itemInfo.frame.height)
                    itemInfo.update(frame: frame, shouldHideSplitLine: true)
                }
                self.recalculateEffectiveArea()
            }
            pressingOriginalIndex = selectedIndex
            pressingIndex = selectedIndex
            pressingOriginalLoc = loc
            pressingLastLoc = loc
            delegate?.videoPreviewView(self, beginExchangeFragmentIndexAt: selectedIndex)
        case .changed:
            let loc = ges.location(in: self)
            guard let pressingIndex = pressingIndex, let lastLoc = pressingLastLoc, loc.x != lastLoc.x else { return }
            let offset = loc.x - lastLoc.x
            updatePressingFragmentsPosition(offset: offset)
            if itemInfos.count > 1 {
                if offset > 0, inEdgeDirectionOfScreen == .left {
                    inEdgeDirectionOfScreen = nil
                    delegate?.videoPreviewView(self, selectBarDidLeaveScreenEdge: .left, on: .left, at: pressingIndex)
                } else if loc.x < lastLoc.x, inEdgeDirectionOfScreen == .right {
                    inEdgeDirectionOfScreen = nil
                    delegate?.videoPreviewView(self, selectBarDidLeaveScreenEdge: .right, on: .left, at: pressingIndex)
                }
                let pointInScreen = convert(loc, to: superview?.superview)
                let itemInfo = itemInfos[pressingIndex]
                if offset < 0 {
                    if pointInScreen.x - itemInfo.frame.width * 0.5 <= triggerScrollingScreenEdgeSpacing {
                        inEdgeDirectionOfScreen = .left
                        delegate?.videoPreviewView(self, selectBarDidEnterScreenEdge: .left, on: .left, at: pressingIndex)
                    }
                } else if offset > 0 {
                    if pointInScreen.x + itemInfo.frame.width * 0.5 >= UIScreen.main.bounds.width - triggerScrollingScreenEdgeSpacing {
                        inEdgeDirectionOfScreen = .right
                        delegate?.videoPreviewView(self, selectBarDidEnterScreenEdge: .right, on: .left, at: pressingIndex)
                    }
                }
            }
        default:
            guard let pressOriginalIndex = pressingOriginalIndex, let pressingIndex = pressingIndex, let pressingOriginalLoc = pressingOriginalLoc else { return }
            UIView.animate(withDuration: 0.1, animations: {
                var centerX: CGFloat = pressingOriginalLoc.x
                if self.itemInfos.count > 1 {
                    if pressingIndex > 0 {
                        let preItemInfo = self.itemInfos[pressingIndex - 1]
                        centerX = preItemInfo.frame.midX + preItemInfo.frame.width + self.itemSpacingInLongPress
                    } else {
                        let nextItemInfo = self.itemInfos[pressingIndex + 1]
                        centerX = nextItemInfo.frame.midX - nextItemInfo.frame.width - self.itemSpacingInLongPress
                    }
                }
                let itemInfo = self.itemInfos[pressingIndex]
                var newFrame = itemInfo.frame
                newFrame.origin.x = centerX - itemInfo.frame.width * 0.5
                itemInfo.update(frame: newFrame, shouldHideSplitLine: false)
            }, completion: { _ in
                self.delegate?.videoPreviewView(self, finishExchangeFragmentIndexAt: pressOriginalIndex, toFragmentIndexAt: pressingIndex)
                self.pressingOriginalIndex = nil
                self.pressingIndex = nil
                self.pressingOriginalLoc = nil
                self.pressingLastLoc = nil
                self.isLongPressing = false
                var x: CGFloat = 0
                for index in 0..<self.itemInfos.count {
                    let size = self.dataSource?.videoPreviewView(self, sizeForFragmentAt: index) ?? .zero
                    let itemInfo = self.itemInfos[index]
                    let frame = CGRect(x: x, y: 0, width: size.width, height: size.height)
                    itemInfo.update(frame: frame, shouldHideSplitLine: false)
                    x += size.width
                }
                self.rebuildAllSplitMarkers()
                self.effectiveArea = nil
                self.recalculateEffectiveArea()
            })
        }
    }

    @objc private func handleTap(ges: UITapGestureRecognizer) {
        let loc = ges.location(in: self)
        if let selectedIndex = itemInfos.firstIndex(where: { $0.frame.contains(loc) }) {
            selectFragment(at: selectedIndex)
        } else if isDeselectOnBlankAreaEnabled {
            selectFragment(at: nil)
        }
    }

    private func updatePressingFragmentsPosition(offset: CGFloat) {
        guard let pressingIndex = pressingIndex, offset != 0 else { return }
        let itemInfo = itemInfos[pressingIndex]
        var newFrame = itemInfo.frame
        newFrame.origin.x += offset
        itemInfo.update(frame: newFrame)
        UIView.animate(withDuration: 0.15, delay: 0, options: .curveEaseIn) {
            if offset > 0, pressingIndex < self.itemInfos.count - 1 {
                let nexItemInfo = self.itemInfos[pressingIndex + 1]
                if newFrame.maxX > nexItemInfo.frame.midX {
                    var newNexFrame = nexItemInfo.frame
                    newNexFrame.origin.x -= newNexFrame.width + self.itemSpacingInLongPress
                    nexItemInfo.update(frame: newNexFrame)
                    let toIndex = pressingIndex + 1
                    self.delegate?.videoPreviewView(self, didExchangeFragmentIndexAt: pressingIndex, toFragmentIndexAt: toIndex)
                    self.itemInfos[pressingIndex] = nexItemInfo
                    self.itemInfos[toIndex] = itemInfo
                    self.pressingIndex = toIndex
                    self.updateAllSplitMarkersPosition()
                }
            } else if offset < 0, pressingIndex > 0 {
                let preItemInfo = self.itemInfos[pressingIndex - 1]
                if newFrame.minX < preItemInfo.frame.midX {
                    var newPreFrame = preItemInfo.frame
                    newPreFrame.origin.x += newPreFrame.width + self.itemSpacingInLongPress
                    preItemInfo.update(frame: newPreFrame)
                    let toIndex = pressingIndex - 1
                    self.delegate?.videoPreviewView(self, didExchangeFragmentIndexAt: pressingIndex, toFragmentIndexAt: toIndex)
                    self.itemInfos[pressingIndex] = preItemInfo
                    self.itemInfos[toIndex] = itemInfo
                    self.pressingIndex = toIndex
                    self.updateAllSplitMarkersPosition()
                }
            }
        }
        self.pressingLastLoc = CGPoint(x: newFrame.midX, y: 0)
    }

    private func longPressCanScroll(offset: CGFloat) -> CGFloat {
        guard let pressingIndex = pressingIndex, itemInfos.count > 1 else { return 0 }
        let maxSpace: CGFloat = 150
        if offset > 0 && pressingIndex == itemInfos.count - 1 {
            if itemInfos[pressingIndex].frame.minX - itemInfos[pressingIndex - 1].frame.maxX >= maxSpace { return 0 }
        } else if offset < 0 && pressingIndex == 0 {
            if itemInfos[pressingIndex + 1].frame.minX - itemInfos[pressingIndex].frame.maxX >= maxSpace { return 0 }
        }
        return min(abs(offset), 5) * (offset > 0 ? 1 : -1)
    }

    public override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        let loc = gestureRecognizer.location(in: self)
        return !selectBar.convert(selectBar.leftBar.frame, to: self).contains(loc) &&
        !selectBar.convert(selectBar.rightBar.frame, to: self).contains(loc) &&
        bounds.contains(loc)
    }

    public override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        for view in subviews.reversed() {
            if !view.isHidden, view.alpha > 0, let view = view.hitTest(convert(point, to: view), with: event) {
                return view
            }
        }
        return bounds.contains(point) ? self : nil
    }

    private final class ItemInfo {
        var frame: CGRect = .zero
        var cell: LHVideoFragmentCell?
        func update(frame: CGRect, shouldHideSplitLine: Bool? = nil) {
            self.frame = frame
            cell?.frame = frame
            if let shouldHideSplitLine = shouldHideSplitLine {
                cell?.updateTailPseudoSpacing(0, isLastFragment: shouldHideSplitLine)
            }
        }
    }

    private struct EffectiveArea {
        var indexRange: ClosedRange<Int>
        var effectiveFrame: CGRect
    }
}

extension LHVideoPreviewView: LHVideoFrameSequenceViewImageViewManagerProtocol {
    func requestImageView(in sequenceView: LHVideoFrameSequenceView) -> LHVideoFrameImageView {
        return LHVideoFrameImageView()
    }

    func abandonImageView(in sequenceView: LHVideoFrameSequenceView, imageViews: [LHVideoFrameImageView]) {
        imageViews.forEach { $0.frameInfo = nil }
    }
}

extension LHVideoPreviewView: UIGestureRecognizerDelegate {}
