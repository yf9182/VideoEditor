import UIKit
import AVFoundation
import Photos
import UniformTypeIdentifiers
import SnapKit

final class VideoEditorViewController: UIViewController {
    private let initialVideoURL: URL

    private var project = Project()
    private let undoRedoManager = UndoRedoManager()
    private var isTrackingProjectChange = false
    private var didSetupInitialClip = false

    private var player: AVPlayer = AVPlayer()
    private var playerItem: AVPlayerItem?
    private var timeObserverToken: Any?
    private var isPlaying = false
    private var isApplyingProgrammaticSeek = false

    private var selectedClipIndex: Int?
    private var projectSnapshotBeforeVolume: Project?
    private var currentVolumeAdjustmentClipIndex: Int?
    private var currentVolumeAdjustmentView: VideoEditorVolumeView?
    private var originalVolume: Float?
    private var isVolumePanelPresented = false
    private var currentSpeedAdjustmentClipIndex: Int?
    private var currentSpeedAdjustmentView: VideoEditorSpeedView?
    private var originalSpeed: Double?
    private var isSpeedPanelPresented = false
    private var projectSnapshotBeforeSpeed: Project?
    private let timelineTimeUnit = LHTimeUnit(unitTime: CMTime(seconds: 1, preferredTimescale: 30), unitWidth: 44)

    private let contentView = UIView()
    private let topBar = UIView()
    private let previewContainer = UIView()
    private let controlsContainer = UIView()
    private let timelineContainer = UIView()
    private let bottomBar = UIView()

    private let previewView = VideoPreviewPlayerView()
    private lazy var timelineView = LHMediaTimeline(frame: .zero, timeUnit: timelineTimeUnit)

    private let timeLabel = UILabel()
    private let playButton = UIButton(type: .system)
    private let undoButton = UIButton(type: .system)
    private let redoButton = UIButton(type: .system)
    private let splitButton = VerticalButton(type: .system)
    private let volumeButton = VerticalButton(type: .system)
    private let speedButton = VerticalButton(type: .system)
    private let deleteButton = VerticalButton(type: .system)
    private let addButton = VerticalButton(type: .system)
    private let addVideoButton = UIButton(type: .system)
    private let closeButton = UIButton(type: .system)
    private let exportButton = UIButton(type: .system)

    init(videoURL: URL) {
        self.initialVideoURL = videoURL
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if let timeObserverToken = timeObserverToken {
            player.removeTimeObserver(timeObserverToken)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupAudioSession()
        setupUI()
        setupPlayer()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        loadInitialVideoIfNeeded()
    }

    private func setupAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            debugPrint("Audio session setup failed: \(error.localizedDescription)")
        }
    }

    private func setupUI() {
        view.backgroundColor = .black
        navigationController?.setNavigationBarHidden(true, animated: false)

        view.addSubview(contentView)
        contentView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        topBar.backgroundColor = .black
        previewContainer.backgroundColor = .black
        controlsContainer.backgroundColor = UIColor(red: 0.09, green: 0.09, blue: 0.10, alpha: 1)
        timelineContainer.backgroundColor = UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1)
        bottomBar.backgroundColor = UIColor(red: 0.08, green: 0.08, blue: 0.09, alpha: 1)

        [topBar, previewContainer, controlsContainer, timelineContainer, bottomBar].forEach {
            contentView.addSubview($0)
        }

        previewContainer.addSubview(previewView)

        timelineContainer.addSubview(timelineView)
        addVideoButton.setImage(UIImage(systemName: "plus")?.withTintColor(.black, renderingMode: .alwaysOriginal), for: .normal)
        addVideoButton.backgroundColor = .white
        addVideoButton.layer.cornerRadius = 4
        addVideoButton.addTarget(self, action: #selector(addTapped), for: .touchUpInside)
        timelineContainer.addSubview(addVideoButton)
        timelineView.dataSource = self
        timelineView.delegate = self
        timelineView.setLongPressExchangeEnabled(true)
        timelineView.setDeselectOnBlankAreaEnabled(true)

        setupTopBar()
        setupControls()
        setupBottomBar()

        layoutContainers()
    }

    private func setupTopBar() {
        closeButton.setImage(systemImage("xmark"), for: .normal)
        closeButton.tintColor = .white
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        exportButton.setTitle("Export", for: .normal)
        exportButton.setTitleColor(.white, for: .normal)
        exportButton.backgroundColor = .systemBlue
        exportButton.layer.cornerRadius = 10
        exportButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        exportButton.contentEdgeInsets = .init(top: 8, left: 14, bottom: 8, right: 14)
        exportButton.addTarget(self, action: #selector(exportTapped), for: .touchUpInside)
        topBar.addSubview(exportButton)
        topBar.addSubview(closeButton)

        topBar.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.top.equalTo(view.safeAreaLayoutGuide.snp.top)
            make.height.equalTo(44)
        }

        closeButton.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.size.equalTo(CGSize(width: 32, height: 32))
        }

        exportButton.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.size.equalTo(CGSize(width: 72, height: 28))
        }
    }

    private func setupControls() {
        timeLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        timeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        updateTimeLabel(currentSeconds: 0, totalSeconds: 0)

        playButton.setImage(systemImage("play.fill"), for: .normal)
        playButton.setImage(systemImage("pause.fill"), for: .selected)
        playButton.tintColor = .white
        playButton.addTarget(self, action: #selector(playTapped), for: .touchUpInside)

        undoButton.setImage(systemImage("arrow.uturn.backward"), for: .normal)
        undoButton.tintColor = .white
        undoButton.addTarget(self, action: #selector(undoTapped), for: .touchUpInside)

        redoButton.setImage(systemImage("arrow.uturn.forward"), for: .normal)
        redoButton.tintColor = .white
        redoButton.addTarget(self, action: #selector(redoTapped), for: .touchUpInside)

        controlsContainer.addSubview(timeLabel)
        controlsContainer.addSubview(playButton)
        controlsContainer.addSubview(undoButton)
        controlsContainer.addSubview(redoButton)
    }

    private func setupBottomBar() {
        splitButton.configure(image: systemImage("scissors"), title: "Split")
        splitButton.addTarget(self, action: #selector(splitTapped), for: .touchUpInside)

        volumeButton.configure(image: systemImage("speaker.wave.2.fill"), title: "Volume")
        volumeButton.addTarget(self, action: #selector(volumeTapped), for: .touchUpInside)

        speedButton.configure(image: systemImage("speedometer"), title: "Speed")
        speedButton.addTarget(self, action: #selector(speedTapped), for: .touchUpInside)

        deleteButton.configure(image: systemImage("trash"), title: "Delete")
        deleteButton.addTarget(self, action: #selector(deleteTapped), for: .touchUpInside)

        let actionStack = UIStackView(arrangedSubviews: [splitButton, volumeButton, speedButton, deleteButton])
        actionStack.axis = .horizontal
        actionStack.distribution = .fillEqually
        actionStack.spacing = 0
        bottomBar.addSubview(actionStack)
        actionStack.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(8)
            make.bottom.equalTo(bottomBar.safeAreaLayoutGuide.snp.bottom).offset(-10)
        }
    }

    private func layoutContainers() {
        previewContainer.snp.makeConstraints { make in
            make.top.equalTo(topBar.snp.bottom)
            make.leading.trailing.equalToSuperview()
            make.bottom.equalTo(controlsContainer.snp.top)
        }

        controlsContainer.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.bottom.equalTo(timelineContainer.snp.top)
            make.height.equalTo(40)
        }

        timelineContainer.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.bottom.equalTo(bottomBar.snp.top)
            make.height.equalTo(150)
        }

        bottomBar.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.bottom.equalToSuperview()
            make.top.equalTo(view.safeAreaLayoutGuide.snp.bottom).offset(-62)
        }

        previewView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        timelineView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        addVideoButton.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(16)
            make.centerY.equalTo(timelineView)
            make.size.equalTo(CGSize(width: 28, height: 28))
        }

        timeLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(10)
            make.centerY.equalToSuperview()
        }

        playButton.snp.makeConstraints { make in
            make.centerX.equalToSuperview()
            make.centerY.equalToSuperview()
            make.size.equalTo(CGSize(width: 40, height: 40))
        }

        undoButton.snp.makeConstraints { make in
            make.trailing.equalTo(redoButton.snp.leading)
            make.centerY.equalToSuperview()
            make.size.equalTo(CGSize(width: 40, height: 40))
        }

        redoButton.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(10)
            make.centerY.equalToSuperview()
            make.size.equalTo(CGSize(width: 40, height: 40))
        }
    }

    private func systemImage(_ name: String) -> UIImage? {
        UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold))
    }

    private func loadInitialVideoIfNeeded() {
        guard !didSetupInitialClip else { return }
        didSetupInitialClip = true
        addClipToProject(url: initialVideoURL, selectInsertedClip: true, insertAt: project.count)
        undoRedoManager.captureInitialState(project)
        updateUndoRedoButtons()
    }

    private func addClipToProject(url: URL, selectInsertedClip: Bool, insertAt index: Int?) {
        let asset = AVURLAsset(url: url)
        guard asset.tracks(withMediaType: .video).first != nil else { return }

        let clip = Clip(
            assetURL: url,
            duration: asset.duration,
            projectStart: project.totalDuration,
            volume: 0.5
        )

        beginProjectChangeIfNeeded()
        if let index = index, index < project.count {
            let insertIndex = max(0, min(index, project.count))
            var snapshot = project
            snapshot.insertClip(clip, at: insertIndex)
            project = snapshot
            selectedClipIndex = selectInsertedClip ? insertIndex : selectedClipIndex
        } else {
            project.append(clip)
            selectedClipIndex = selectInsertedClip ? project.count - 1 : selectedClipIndex
        }
        completeProjectChangeIfNeeded()
        refreshAfterProjectChange(seekTo: project.clip(at: selectedClipIndex ?? 0)?.projectStart.seconds ?? 0)
    }

    private func beginProjectChangeIfNeeded() {
        guard !isTrackingProjectChange else { return }
        undoRedoManager.beginOperation(with: project)
        isTrackingProjectChange = true
    }

    private func completeProjectChangeIfNeeded() {
        guard isTrackingProjectChange else { return }
        undoRedoManager.endOperation(with: project)
        isTrackingProjectChange = false
        updateUndoRedoButtons()
    }

    private func refreshAfterProjectChange(seekTo time: Double) {
        view.layoutIfNeeded()
        timelineView.setClips(project.clips, selectedIndex: selectedClipIndex)
        let clampedTime = max(0, min(time, currentTotalDurationSeconds()))
        isApplyingProgrammaticSeek = true
        timelineView.setCurrentTime(clampedTime, animated: false)
        updateTimeLabel(currentSeconds: clampedTime, totalSeconds: project.totalDuration.seconds)
        rebuildPlayerItem(seekTo: clampedTime)
        updateButtonStates()
        timelineView.updateMuteOriginalSoundButtonState(isMuted: project.isOriginalSoundMuted)
        timelineView.updateMuteOriginalSoundButtonEnabled(!project.clips.isEmpty)
    }

    private func updateButtonStates() {
        let hasClips = !project.clips.isEmpty
        [splitButton, volumeButton, speedButton, deleteButton].forEach { button in
            button.isEnabled = hasClips
            button.alpha = hasClips ? 1 : 0.45
        }
        exportButton.isEnabled = hasClips
        exportButton.alpha = hasClips ? 1 : 0.45
        timelineView.updateMuteOriginalSoundButtonState(isMuted: project.isOriginalSoundMuted)
        timelineView.updateMuteOriginalSoundButtonEnabled(hasClips)
    }

    private func rebuildPlayerItem(seekTo time: Double) {
        guard let firstClip = project.clips.first,
              let sourceSize = firstClip.asset.editorVideoSize else {
            player.replaceCurrentItem(with: nil)
            playerItem = nil
            isApplyingProgrammaticSeek = false
            return
        }

        let renderSize = calculateRenderSize(for: sourceSize)
        guard let (composition, videoComposition, audioMix) = project.createComposition(videoSize: renderSize) else {
            player.replaceCurrentItem(with: nil)
            playerItem = nil
            isApplyingProgrammaticSeek = false
            return
        }

        let item = AVPlayerItem(asset: composition)
        item.videoComposition = videoComposition
        item.audioMix = audioMix
        item.audioTimePitchAlgorithm = .timeDomain
        player.replaceCurrentItem(with: item)
        playerItem = item
        seekPlayer(to: time)
    }

    private func calculateRenderSize(for sourceSize: CGSize) -> CGSize {
        let aspectRatio = sourceSize.width / max(sourceSize.height, 1)
        let baseLength: CGFloat = 1080
        let targetWidth: CGFloat
        let targetHeight: CGFloat

        if aspectRatio >= 1 {
            targetHeight = baseLength
            targetWidth = targetHeight * aspectRatio
        } else {
            targetWidth = baseLength
            targetHeight = targetWidth / max(aspectRatio, 0.1)
        }

        let evenWidth = max(2, (targetWidth / 2).rounded(.toNearestOrAwayFromZero) * 2)
        let evenHeight = max(2, (targetHeight / 2).rounded(.toNearestOrAwayFromZero) * 2)
        return CGSize(width: evenWidth, height: evenHeight)
    }

    private func seekPlayer(to time: Double, playAfter: Bool = false) {
        guard let playerItem = playerItem else { return }
        let total = playerItem.duration.seconds
        let clampedTime = max(0, min(time, total.isFinite ? total : time))
        let targetTime = CMTime(seconds: clampedTime, preferredTimescale: 600)
        isApplyingProgrammaticSeek = true
        player.seek(to: targetTime, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            guard let self = self else { return }
            self.isApplyingProgrammaticSeek = false
            if playAfter {
                self.player.play()
                self.isPlaying = true
            }
        }
    }

    private func updateTimeLabel(currentSeconds: Double, totalSeconds: Double) {
        let current = max(0, currentSeconds).asSecondsString
        let total = max(0, totalSeconds).asSecondsString
        timeLabel.text = "\(current) / \(total)"
    }

    private func updateUndoRedoButtons() {
        undoButton.isEnabled = undoRedoManager.canUndo
        redoButton.isEnabled = undoRedoManager.canRedo
        undoButton.alpha = undoButton.isEnabled ? 1 : 0.45
        redoButton.alpha = redoButton.isEnabled ? 1 : 0.45
    }

    private func currentTotalDurationSeconds() -> Double {
        project.totalDuration.seconds
    }

    private func clipIndex(at time: Double) -> Int? {
        for (index, clip) in project.clips.enumerated() {
            let start = clip.projectStart.seconds
            let end = start + clip.clippingDuration
            if time >= start && time < end {
                return index
            }
        }
        return project.clips.isEmpty ? nil : project.clips.count - 1
    }

    private func selectedOrPlayheadIndex() -> Int? {
        if let selectedClipIndex, project.clips.indices.contains(selectedClipIndex) {
            return selectedClipIndex
        }
        return clipIndex(at: timelineView.currentTime())
    }

    private func splitTargetIndex() -> Int? {
        if let currentIndex = clipIndex(at: timelineView.currentTime()) {
            return currentIndex
        }
        return selectedClipIndex
    }

    private func showVolumePanel(for index: Int) {
        guard currentVolumeAdjustmentView == nil, let clip = project.clip(at: index) else { return }

        isVolumePanelPresented = true
        currentVolumeAdjustmentClipIndex = index
        originalVolume = clip.volume
        projectSnapshotBeforeVolume = project.deepCopy()
        beginProjectChangeIfNeeded()

        let volumeView = VideoEditorVolumeView()
        volumeView.volume = clip.volume
        volumeView.onValueChanged = { [weak self] volume in
            guard let self = self, let index = self.currentVolumeAdjustmentClipIndex else { return }
            self.project.setVolume(volume, at: index)
            self.refreshAfterProjectChange(seekTo: self.timelineView.currentTime())
        }
        volumeView.onCancel = { [weak self] in
            guard let self = self else { return }
            if let snapshot = self.projectSnapshotBeforeVolume {
                self.project = snapshot
            }
            self.endVolumeEdit(shouldKeepCurrentSelection: false)
        }
        volumeView.onConfirm = { [weak self] volume in
            guard let self = self else { return }
            self.project.setVolume(volume, at: index)
            self.endVolumeEdit(shouldKeepCurrentSelection: true)
        }

        view.addSubview(volumeView)
        volumeView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            volumeView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            volumeView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            volumeView.topAnchor.constraint(equalTo: view.topAnchor),
            volumeView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        volumeView.alpha = 0
        UIView.animate(withDuration: 0.2) {
            volumeView.alpha = 1
        }
        currentVolumeAdjustmentView = volumeView
    }

    private func showSpeedPanel(for index: Int) {
        guard currentSpeedAdjustmentView == nil, let clip = project.clip(at: index) else { return }

        print("[SPEED_BEFORE] clip[\(index)] completeDuration=\(clip.completeDuration) speed=\(clip.speed) leftInset=\(clip.leftInset) rightInset=\(clip.rightInset) clippingDuration=\(clip.clippingDuration) projectStart=\(clip.projectStart.seconds)")

        isSpeedPanelPresented = true
        currentSpeedAdjustmentClipIndex = index
        originalSpeed = clip.speed
        projectSnapshotBeforeSpeed = project.deepCopy()
        beginProjectChangeIfNeeded()

        let speedView = VideoEditorSpeedView()
        speedView.speed = Float(clip.speed)
        speedView.onCancel = { [weak self] in
            guard let self = self else { return }
            if let snapshot = self.projectSnapshotBeforeSpeed {
                self.project = snapshot
            }
            self.endSpeedEdit(shouldKeepCurrentSelection: false)
        }
        speedView.onConfirm = { [weak self] speed in
            guard let self = self else { return }
            print("[SPEED_CONFIRM] sliderValue=\(speed)")
            self.project.setSpeed(Double(speed), at: index)
            if let clip = self.project.clip(at: index) {
                print("[SPEED_AFTER]  clip[\(index)] completeDuration=\(clip.completeDuration) speed=\(clip.speed) leftInset=\(clip.leftInset) rightInset=\(clip.rightInset) clippingDuration=\(clip.clippingDuration) projectStart=\(clip.projectStart.seconds)")
            }
            self.endSpeedEdit(shouldKeepCurrentSelection: true)
        }

        view.addSubview(speedView)
        speedView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            speedView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            speedView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            speedView.topAnchor.constraint(equalTo: view.topAnchor),
            speedView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        speedView.alpha = 0
        UIView.animate(withDuration: 0.2) {
            speedView.alpha = 1
        }
        currentSpeedAdjustmentView = speedView
    }

    private func endSpeedEdit(shouldKeepCurrentSelection: Bool) {
        guard let speedView = currentSpeedAdjustmentView else { return }
        let targetIndex = currentSpeedAdjustmentClipIndex
        let resolvedIndex = shouldKeepCurrentSelection ? targetIndex : selectedClipIndex
        UIView.animate(withDuration: 0.2, animations: {
            speedView.alpha = 0
        }, completion: { _ in
            speedView.removeFromSuperview()
        })
        isSpeedPanelPresented = false
        currentSpeedAdjustmentView = nil
        projectSnapshotBeforeSpeed = nil
        currentSpeedAdjustmentClipIndex = nil
        originalSpeed = nil
        selectedClipIndex = resolvedIndex
        completeProjectChangeIfNeeded()
        refreshAfterProjectChange(seekTo: timelineView.currentTime())
    }

    private func endVolumeEdit(shouldKeepCurrentSelection: Bool) {
        guard let volumeView = currentVolumeAdjustmentView else { return }
        let targetIndex = currentVolumeAdjustmentClipIndex
        UIView.animate(withDuration: 0.2, animations: {
            volumeView.alpha = 0
        }, completion: { _ in
            volumeView.removeFromSuperview()
        })
        isVolumePanelPresented = false
        currentVolumeAdjustmentView = nil
        projectSnapshotBeforeVolume = nil
        currentVolumeAdjustmentClipIndex = nil
        originalVolume = nil
        timelineView.setClips(project.clips, selectedIndex: shouldKeepCurrentSelection ? targetIndex : selectedClipIndex)
        completeProjectChangeIfNeeded()
        refreshAfterProjectChange(seekTo: timelineView.currentTime())
    }

    private func splitCurrentClip() {
        guard let index = splitTargetIndex(),
              let clip = project.clip(at: index) else { return }

        let currentTime = timelineView.currentTime()
        let clipStart = clip.projectStart.seconds
        let localTime = currentTime - clipStart
        let minDuration = 0.1
        guard localTime > minDuration, clip.clippingDuration - localTime > minDuration else { return }

        beginProjectChangeIfNeeded()

        let originalRightInset = clip.rightInset
        project.setRightInset(clip.rightInset + (clip.clippingDuration - localTime), at: index)
        let newClip = Clip(
            assetURL: clip.assetURL,
            duration: clip.duration,
            projectStart: .zero,
            volume: clip.volume,
            leftInset: clip.leftInset + localTime,
            rightInset: originalRightInset,
            speed: clip.speed
        )
        project.insertClip(newClip, at: index + 1)
        selectedClipIndex = index + 1

        completeProjectChangeIfNeeded()
        refreshAfterProjectChange(seekTo: currentTime)
    }

    private func deleteSelectedClip() {
        guard let index = selectedClipIndex ?? clipIndex(at: timelineView.currentTime()),
              project.clips.indices.contains(index) else { return }

        beginProjectChangeIfNeeded()
        project.removeClip(at: index)
        selectedClipIndex = project.clips.isEmpty ? nil : min(index, project.clips.count - 1)
        completeProjectChangeIfNeeded()
        refreshAfterProjectChange(seekTo: min(timelineView.currentTime(), currentTotalDurationSeconds()))
    }

    private func openPickerForAddingClip() {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.mediaTypes = [UTType.movie.identifier]
        picker.delegate = self
        picker.videoExportPreset = AVAssetExportPresetPassthrough
        present(picker, animated: true)
    }

    private func undoProjectChange() {
        guard let snapshot = undoRedoManager.undo() else { return }
        project = snapshot
        selectedClipIndex = project.clips.isEmpty ? nil : min(selectedClipIndex ?? 0, project.clips.count - 1)
        refreshAfterProjectChange(seekTo: min(timelineView.currentTime(), currentTotalDurationSeconds()))
        updateUndoRedoButtons()
    }

    private func redoProjectChange() {
        guard let snapshot = undoRedoManager.redo() else { return }
        project = snapshot
        selectedClipIndex = project.clips.isEmpty ? nil : min(selectedClipIndex ?? 0, project.clips.count - 1)
        refreshAfterProjectChange(seekTo: min(timelineView.currentTime(), currentTotalDurationSeconds()))
        updateUndoRedoButtons()
    }

    private func toggleOriginalSound() {
        beginProjectChangeIfNeeded()
        project.isOriginalSoundMuted.toggle()
        completeProjectChangeIfNeeded()
        refreshAfterProjectChange(seekTo: timelineView.currentTime())
    }

    private func beginPlaybackIfNeeded() {
        guard playerItem != nil else { return }
        if timelineView.currentTime() >= currentTotalDurationSeconds() - 0.1 {
            seekPlayer(to: 0, playAfter: true)
        } else {
            seekPlayer(to: timelineView.currentTime(), playAfter: true)
        }
    }

    private func pausePlayback() {
        player.pause()
        isPlaying = false
        playButton.isSelected = false
    }

    private func refreshSelectionAfterTimelineChange() {
        timelineView.setClips(project.clips, selectedIndex: selectedClipIndex)
    }

    @objc private func closeTapped() {
        if !project.clips.isEmpty {
            let alert = UIAlertController(title: "Discard changes?", message: "Your edits will be lost.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            alert.addAction(UIAlertAction(title: "Discard", style: .destructive, handler: { [weak self] _ in
                self?.navigationController?.popToRootViewController(animated: true)
            }))
            present(alert, animated: true)
            return
        }
        navigationController?.popToRootViewController(animated: true)
    }

    @objc private func exportTapped() {
        pausePlayback()
        let exportVC = VideoEditorExportViewController(project: project.deepCopy(), renderSize: exportRenderSize())
        navigationController?.pushViewController(exportVC, animated: true)
    }

    @objc private func playTapped() {
        guard !project.clips.isEmpty else { return }
        if playButton.isSelected {
            pausePlayback()
        } else {
            playButton.isSelected = true
            beginPlaybackIfNeeded()
        }
    }

    @objc private func undoTapped() {
        undoProjectChange()
    }

    @objc private func redoTapped() {
        redoProjectChange()
    }

    @objc private func splitTapped() {
        pausePlayback()
        splitCurrentClip()
    }

    @objc private func volumeTapped() {
        pausePlayback()
        guard let index = selectedOrPlayheadIndex() else { return }
        if currentVolumeAdjustmentView != nil {
            return
        }
        showVolumePanel(for: index)
    }

    @objc private func speedTapped() {
        pausePlayback()
        guard let index = selectedOrPlayheadIndex() else { return }
        if currentSpeedAdjustmentView != nil {
            return
        }
        showSpeedPanel(for: index)
    }

    @objc private func deleteTapped() {
        pausePlayback()
        deleteSelectedClip()
    }

    @objc private func addTapped() {
        pausePlayback()
        openPickerForAddingClip()
    }

    private func exportRenderSize() -> CGSize {
        guard let firstClip = project.clips.first?.asset.editorVideoSize else {
            return CGSize(width: 1080, height: 1920)
        }
        return calculateRenderSize(for: firstClip)
    }
}

extension VideoEditorViewController: LHMediaTimelineDataSource {
    func numberFragment(in mediaTimeline: LHMediaTimeline) -> Int {
        project.count
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, sizeForFragmentAt index: Int) -> CGSize {
        guard let clip = project.clip(at: index) else {
            return CGSize(width: 88, height: mediaTimeline.timeUnit.unitWidth)
        }
        let w = clip.clippingDuration.toWidth(timeUnit: mediaTimeline.timeUnit)
        print("[SIZE_FRAGMENT] index=\(index) clippingDuration=\(clip.clippingDuration) width=\(w) projectStart=\(clip.projectStart.seconds) totalDuration=\(project.totalDuration.seconds)")
        return CGSize(width: w, height: mediaTimeline.timeUnit.unitWidth)
    }

    func createFragmentCell(for mediaTimeline: LHMediaTimeline) -> LHVideoFragmentCell {
        LHVideoFragmentCell()
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, configFragmentAt index: Int, videFragmentCell: LHVideoFragmentCell) {
        guard let clip = project.clip(at: index) else { return }
        videFragmentCell.timeUnit = mediaTimeline.timeUnit
        videFragmentCell.videoSource = clip
    }

    func timeForFragment(_ mediaTimeLine: LHMediaTimeline, index: Int) -> Double {
        project.clip(at: index)?.clippingDuration ?? 0
    }
}

extension VideoEditorViewController: LHMediaTimelineDelegate {
    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didSelectFragmentAt index: Int) {
        pausePlayback()
        selectedClipIndex = index
        updateButtonStates()
        guard let clip = project.clip(at: index) else { return }
        let currentTime = mediaTimeline.currentTime()
        let clipStart = clip.projectStart.seconds
        let clipEnd = clipStart + clip.clippingDuration
        if currentTime < clipStart || currentTime >= clipEnd {
            mediaTimeline.scrollToVideoFragment(at: index, at: currentTime < clipStart ? .left : .right, animated: true)
        }
    }

    func mediaTimelineDidDeselectFragment(_ mediaTimeline: LHMediaTimeline) {
        selectedClipIndex = nil
        updateButtonStates()
    }

    func mediaTimelineWillBeginDragging(_ mediaTimeline: LHMediaTimeline) {
        pausePlayback()
    }

    func mediaTimelineDidScroll(_ mediaTimeline: LHMediaTimeline) {
        let currentTime = mediaTimeline.currentTime()
        updateTimeLabel(currentSeconds: currentTime, totalSeconds: currentTotalDurationSeconds())
        guard !isApplyingProgrammaticSeek, !isPlaying else { return }
        seekPlayer(to: currentTime)
    }

    func mediaTimelineDidEndScrolling(_ mediaTimeline: LHMediaTimeline) {
        if !isPlaying {
            seekPlayer(to: mediaTimeline.currentTime())
        }
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, beginDragFragmentAt index: Int, direction: LHMediaTimeline.Direction) {
        pausePlayback()
        beginProjectChangeIfNeeded()
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, willChangeFragmentAt index: Int, on direction: LHMediaTimeline.Direction, offset: CGFloat) -> CGFloat {
        guard let clip = project.clip(at: index) else { return offset }
        let delta = offset.toDuration(timeUnit: mediaTimeline.timeUnit)
        let minimumDuration = 0.1
        switch direction {
        case .left:
            let newInset = clip.leftInset + delta
            let maxInset = clip.completeDuration / max(clip.speed, 0.1) - clip.rightInset - minimumDuration
            let clamped = max(0, min(maxInset, newInset))
            return (clamped - clip.leftInset).toWidth(timeUnit: mediaTimeline.timeUnit)
        case .right:
            let newInset = clip.rightInset - delta
            let maxInset = clip.completeDuration / max(clip.speed, 0.1) - clip.leftInset - minimumDuration
            let clamped = max(0, min(maxInset, newInset))
            return (clip.rightInset - clamped).toWidth(timeUnit: mediaTimeline.timeUnit)
        }
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didChangeFragmentAt index: Int, on direction: LHMediaTimeline.Direction, offset: CGFloat) {
        guard let clip = project.clip(at: index) else { return }
        let delta = offset.toDuration(timeUnit: mediaTimeline.timeUnit)
        let minimumDuration = 0.1
        switch direction {
        case .left:
            let newInset = clip.leftInset + delta
            let maxInset = clip.completeDuration / max(clip.speed, 0.1) - clip.rightInset - minimumDuration
            let clamped = max(0, min(maxInset, newInset))
            project.setLeftInset(clamped, at: index)
        case .right:
            let newInset = clip.rightInset - delta
            let maxInset = clip.completeDuration / max(clip.speed, 0.1) - clip.leftInset - minimumDuration
            let clamped = max(0, min(maxInset, newInset))
            project.setRightInset(clamped, at: index)
        }
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, endDragFragmentAt index: Int, direction: LHMediaTimeline.Direction) {
        completeProjectChangeIfNeeded()
        refreshAfterProjectChange(seekTo: mediaTimeline.currentTime())
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, beginExchangeVideoFragmentIndexAt index: Int) {
        pausePlayback()
        beginProjectChangeIfNeeded()
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didExchangeVideoFragmentIndexAt fromIndex: Int, toVideoFragmentIndexAt toIndex: Int) {
        project.moveClip(from: fromIndex, to: toIndex)
        selectedClipIndex = toIndex
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, finishExchangeVideoFragmentIndexAt fromIndex: Int, toVideoFragmentIndexAt toIndex: Int) {
        completeProjectChangeIfNeeded()
        refreshAfterProjectChange(seekTo: mediaTimeline.currentTime())
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didEnterEffectiveArea videoFragmentCell: LHVideoFragmentCell, forVideoFragmentAt index: Int) {}

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didExitEffectiveArea videoFragmentCell: LHVideoFragmentCell, forVideoFragmentAt index: Int) {}

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didTapMuteOriginalSoundButton button: VerticalButton) {
        toggleOriginalSound()
    }

    func mediaTimeline(_ mediaTimeline: LHMediaTimeline, didChangeTimeUnit timeUnit: LHTimeUnit) {
        updateTimeLabel(currentSeconds: mediaTimeline.currentTime(), totalSeconds: currentTotalDurationSeconds())
    }
}

extension VideoEditorViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)
        guard let url = info[.mediaURL] as? URL else { return }
        let insertIndex = selectedClipIndex.map { $0 + 1 } ?? project.count
        addClipToProject(url: url, selectInsertedClip: true, insertAt: insertIndex)
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
}

extension VideoEditorViewController {
    private func setupPlayer() {
        let interval = CMTime(value: 1, timescale: 30)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self = self, self.isPlaying else { return }
            let current = time.seconds
            let total = self.currentTotalDurationSeconds()
            self.updateTimeLabel(currentSeconds: current, totalSeconds: total)
            self.timelineView.setCurrentTime(current, animated: false)
            if current >= total - 0.1 {
                self.pausePlayback()
                self.seekPlayer(to: total)
            }
        }

        previewView.player = player
    }

    private func rebuildAfterProjectUpdate() {
        refreshAfterProjectChange(seekTo: timelineView.currentTime())
    }

    private func seekPlayer(to time: Double) {
        seekPlayer(to: time, playAfter: false)
    }
}
