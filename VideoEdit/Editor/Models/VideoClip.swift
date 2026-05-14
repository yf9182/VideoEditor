import Foundation
import AVFoundation

final class Clip: Identifiable {
    let id: UUID
    var assetURL: URL
    var duration: CMTime
    var projectStart: CMTime
    var volume: Float
    var leftInset: Double
    var rightInset: Double
    var speed: Double

    var asset: AVURLAsset {
        AVURLAsset(url: assetURL)
    }

    init(
        id: UUID = UUID(),
        assetURL: URL,
        duration: CMTime,
        projectStart: CMTime,
        volume: Float = 0.5,
        leftInset: Double = 0,
        rightInset: Double = 0,
        speed: Double = 1.0
    ) {
        self.id = id
        self.assetURL = assetURL
        self.duration = duration
        self.projectStart = projectStart
        self.volume = volume
        self.leftInset = leftInset
        self.rightInset = rightInset
        self.speed = speed
    }

    var completeDuration: Double {
        CMTimeGetSeconds(duration)
    }

    var clippingDuration: Double {
        max(0, completeDuration / max(speed, 0.0001) - leftInset - rightInset)
    }

    func clone() -> Clip {
        Clip(
            id: id,
            assetURL: assetURL,
            duration: duration,
            projectStart: projectStart,
            volume: volume,
            leftInset: leftInset,
            rightInset: rightInset,
            speed: speed
        )
    }
}

extension Clip: LHMediaTimelineVideoSource {}
