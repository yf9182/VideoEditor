import Foundation
import AVFoundation
import UIKit

struct Project {
    private(set) var clips: [Clip] = []
    var isOriginalSoundMuted: Bool = false

    var count: Int {
        clips.count
    }

    var totalDuration: CMTime {
        guard let last = clips.last else { return .zero }
        let lastDuration = CMTime(seconds: last.clippingDuration, preferredTimescale: 600)
        return CMTimeAdd(last.projectStart, lastDuration)
    }

    mutating func append(_ clip: Clip) {
        var newClip = clip
        newClip.projectStart = totalDuration
        clips.append(newClip)
    }

    mutating func insertClip(_ clip: Clip, at index: Int) {
        let insertIndex = max(0, min(index, clips.count))
        clips.insert(clip, at: insertIndex)
        recomputeStartTimes(startingAt: insertIndex)
    }

    mutating func removeClip(at index: Int) {
        guard clips.indices.contains(index) else { return }
        clips.remove(at: index)
        recomputeStartTimes(startingAt: index)
    }

    mutating func moveClip(from fromIndex: Int, to toIndex: Int) {
        guard clips.indices.contains(fromIndex),
              clips.indices.contains(toIndex),
              fromIndex != toIndex else { return }

        let clip = clips.remove(at: fromIndex)
        clips.insert(clip, at: toIndex)
        recomputeStartTimes(startingAt: min(fromIndex, toIndex))
    }

    mutating func setVolume(_ volume: Float, at index: Int) {
        guard clips.indices.contains(index) else { return }
        clips[index].volume = volume
    }

    mutating func setSpeed(_ speed: Double, at index: Int) {
        guard clips.indices.contains(index) else { return }
        let oldSpeed = clips[index].speed
        let ratio = oldSpeed / max(speed, 0.1)
        clips[index].speed = max(speed, 0.1)
        clips[index].leftInset = clips[index].leftInset * ratio
        clips[index].rightInset = clips[index].rightInset * ratio
        recomputeStartTimes(startingAt: index)
    }

    mutating func setLeftInset(_ inset: Double, at index: Int) {
        guard clips.indices.contains(index) else { return }
        clips[index].leftInset = max(0, inset)
        recomputeStartTimes(startingAt: index)
    }

    mutating func setRightInset(_ inset: Double, at index: Int) {
        guard clips.indices.contains(index) else { return }
        clips[index].rightInset = max(0, inset)
        recomputeStartTimes(startingAt: index)
    }

    func clip(at index: Int) -> Clip? {
        guard clips.indices.contains(index) else { return nil }
        return clips[index]
    }

    mutating func setClips(_ clips: [Clip]) {
        self.clips = clips.sorted { $0.projectStart < $1.projectStart }
        recomputeStartTimes(startingAt: 0)
    }

    mutating func recomputeStartTimes(startingAt index: Int) {
        guard index >= 0 else { return }
        var start = CMTime.zero
        if index > 0, clips.indices.contains(index - 1) {
            let previous = clips[index - 1]
            start = CMTimeAdd(previous.projectStart, CMTime(seconds: previous.clippingDuration, preferredTimescale: 600))
        }

        for i in index..<clips.count {
            clips[i].projectStart = start
            start = CMTimeAdd(start, CMTime(seconds: clips[i].clippingDuration, preferredTimescale: 600))
        }
    }

    func hasClip(with assetURL: URL, excluding index: Int) -> Bool {
        for i in clips.indices where i != index {
            if clips[i].assetURL == assetURL {
                return true
            }
        }
        return false
    }

    func deepCopy() -> Project {
        var copy = Project()
        copy.clips = clips.map { $0.clone() }
        copy.isOriginalSoundMuted = isOriginalSoundMuted
        return copy
    }
}

extension Project {
    func createComposition(videoSize: CGSize) -> (composition: AVMutableComposition, videoComposition: AVMutableVideoComposition, audioMix: AVMutableAudioMix)? {
        guard !clips.isEmpty else { return nil }

        let composition = AVMutableComposition()
        guard let videoTrackA = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
              let videoTrackB = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            return nil
        }

        var instructions: [AVMutableVideoCompositionInstruction] = []
        var audioMixInputParameters: [AVMutableAudioMixInputParameters] = []
        let renderSize = videoSize
        var sourceStartTime = CMTime.zero
        var hasHDRVideo = false

        for (index, clip) in clips.enumerated() {
            let asset = clip.asset
            let targetTrack = index.isMultiple(of: 2) ? videoTrackA : videoTrackB

            guard let videoAssetTrack = asset.tracks(withMediaType: .video).first else {
                continue
            }

            if !hasHDRVideo && videoAssetTrack.isHDRTrack() {
                hasHDRVideo = true
            }

            let preferredTransform = videoAssetTrack.preferredTransform
            let naturalSize = videoAssetTrack.naturalSize
            let naturalRect = CGRect(origin: .zero, size: naturalSize)
            let transformedRect = naturalRect.applying(preferredTransform)
            let videoTrackSize = CGSize(width: abs(transformedRect.width), height: abs(transformedRect.height))
            let scale = min(renderSize.width / max(videoTrackSize.width, 1), renderSize.height / max(videoTrackSize.height, 1))
            let scaledWidth = videoTrackSize.width * scale
            let scaledHeight = videoTrackSize.height * scale
            let centerX = (renderSize.width - scaledWidth) / 2.0
            let centerY = (renderSize.height - scaledHeight) / 2.0
            let scaledOriginX = transformedRect.origin.x * scale
            let scaledOriginY = transformedRect.origin.y * scale

            let left = CMTime(seconds: clip.leftInset * clip.speed, preferredTimescale: asset.duration.timescale)
            let right = CMTime(seconds: clip.rightInset * clip.speed, preferredTimescale: asset.duration.timescale)
            let available = CMTimeSubtract(asset.duration, CMTimeAdd(left, right))
            guard available.seconds > 0 else { continue }

            let timeRange = CMTimeRange(start: left, duration: available)
            var finalDuration = timeRange.duration

            do {
                try targetTrack.insertTimeRange(timeRange, of: videoAssetTrack, at: sourceStartTime)
                if clip.speed != 1.0 {
                    let scaledDuration = CMTimeMultiplyByFloat64(timeRange.duration, multiplier: 1 / clip.speed)
                    print("[COMP_SPEED] clip[\(index)] speed=\(clip.speed) timeRangeDuration=\(timeRange.duration.seconds)s scaledDuration=\(scaledDuration.seconds)s sourceStartTime=\(sourceStartTime.seconds)s")
                    do {
                        try targetTrack.scaleTimeRange(CMTimeRange(start: sourceStartTime, duration: timeRange.duration), toDuration: scaledDuration)
                        finalDuration = scaledDuration
                        print("[COMP_SPEED] scaleTimeRange SUCCESS -> finalDuration=\(finalDuration.seconds)s")
                    } catch {
                        print("[COMP_SPEED] scaleTimeRange FAILED: \(error) -> keeping finalDuration=\(finalDuration.seconds)s")
                    }
                }
            } catch {
                print("[COMP_ERROR] insertTimeRange failed: \(error)")
                return nil
            }

            if let audioAssetTrack = asset.tracks(withMediaType: .audio).first,
               let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                do {
                    try audioTrack.insertTimeRange(timeRange, of: audioAssetTrack, at: sourceStartTime)
                    if clip.speed != 1.0 {
                        let scaledDuration = CMTimeMultiplyByFloat64(timeRange.duration, multiplier: 1 / clip.speed)
                        try? audioTrack.scaleTimeRange(CMTimeRange(start: sourceStartTime, duration: timeRange.duration), toDuration: scaledDuration)
                    }

                    let audioMixInput = AVMutableAudioMixInputParameters(track: audioTrack)
                    let baseVolume = isOriginalSoundMuted ? 0 : clip.volume
                    let volumeRange = CMTimeRange(start: sourceStartTime, duration: finalDuration)
                    audioMixInput.setVolumeRamp(fromStartVolume: baseVolume, toEndVolume: baseVolume, timeRange: volumeRange)
                    audioMixInputParameters.append(audioMixInput)
                } catch {
                    // Ignore audio failures and keep video exportable.
                }
            }

            var transform = CGAffineTransform(
                a: preferredTransform.a * scale,
                b: preferredTransform.b * scale,
                c: preferredTransform.c * scale,
                d: preferredTransform.d * scale,
                tx: preferredTransform.tx * scale,
                ty: preferredTransform.ty * scale
            )
            transform.tx += centerX - scaledOriginX
            transform.ty += centerY - scaledOriginY

            let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: targetTrack)
            layerInstruction.setTransform(transform, at: sourceStartTime)

            let instruction = AVMutableVideoCompositionInstruction()
            instruction.backgroundColor = UIColor.black.cgColor
            instruction.timeRange = CMTimeRange(start: sourceStartTime, duration: finalDuration)
            instruction.layerInstructions = [layerInstruction]
            instructions.append(instruction)

            sourceStartTime = CMTimeAdd(sourceStartTime, finalDuration)
        }

        composition.naturalSize = renderSize

        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = renderSize
        videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
        videoComposition.instructions = instructions

        if hasHDRVideo {
            if #available(iOS 17.0, *) {
                videoComposition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
                videoComposition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
                videoComposition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
            }
        }

        let audioMix = AVMutableAudioMix()
        audioMix.inputParameters = audioMixInputParameters
        return (composition, videoComposition, audioMix)
    }
}
