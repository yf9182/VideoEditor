import UIKit
import AVFoundation

extension CGFloat {
    func toSeconds(pointsPerSecond: CGFloat) -> Double {
        guard pointsPerSecond > 0 else { return 0 }
        return Double(self / pointsPerSecond)
    }
}

extension Double {
    func toWidth(timeUnit: LHTimeUnit) -> CGFloat {
        guard timeUnit.unitTime.seconds > 0 else { return 0 }
        return CGFloat(self / timeUnit.unitTime.seconds) * timeUnit.unitWidth
    }

    func toPoints(pointsPerSecond: CGFloat) -> CGFloat {
        CGFloat(self) * pointsPerSecond
    }
}

extension CGFloat {
    func toDuration(timeUnit: LHTimeUnit) -> Double {
        guard timeUnit.unitWidth > 0 else { return 0 }
        return Double(self) / timeUnit.unitWidth * timeUnit.unitTime.seconds
    }
}

extension TimeInterval {
    var asSecondsString: String {
        let total = max(0, Int(self.rounded()))
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

extension AVURLAsset {
    var editorVideoSize: CGSize? {
        guard let track = tracks(withMediaType: .video).first else { return nil }
        let size = track.videoSize()
        return size.width > 0 && size.height > 0 ? size : nil
    }
}

extension AVAssetTrack {
    func isHDRTrack() -> Bool {
        guard mediaType == .video, let formatDescriptions = formatDescriptions as? [CMFormatDescription] else {
            return false
        }

        for formatDescription in formatDescriptions {
            if let extensions = CMFormatDescriptionGetExtensions(formatDescription) as? [String: Any] {
                if let transferFunction = extensions[kCVImageBufferTransferFunctionKey as String] as? String,
                   transferFunction == kCVImageBufferTransferFunction_SMPTE_ST_2084_PQ as String ||
                   transferFunction == kCVImageBufferTransferFunction_ITU_R_2100_HLG as String ||
                   transferFunction == kCVImageBufferTransferFunction_Linear as String {
                    return true
                }

                if let colorPrimaries = extensions[kCVImageBufferColorPrimariesKey as String] as? String,
                   colorPrimaries == kCVImageBufferColorPrimaries_ITU_R_2020 as String {
                    return true
                }
            }
        }

        return false
    }

    func videoSize() -> CGSize {
        let naturalSize = naturalSize
        if abs(preferredTransform.b) == 1 {
            return .init(width: naturalSize.height, height: naturalSize.width)
        }
        return naturalSize
    }
}

enum VideoEditorTrackDirection {
    case portrait
    case portraitUpsideDown
    case landscapeRight
    case landscapeLeft

    init(transform: CGAffineTransform) {
        if transform.a == 0 && transform.b == 1.0 && transform.c == -1.0 && transform.d == 0 {
            self = .portrait
        } else if transform.a == 0 && transform.b == -1.0 && transform.c == 1.0 && transform.d == 0 {
            self = .portraitUpsideDown
        } else if transform.a == 1.0 && transform.b == 0 && transform.c == 0 && transform.d == 1.0 {
            self = .landscapeRight
        } else if transform.a == -1.0 && transform.b == 0 && transform.c == 0 && transform.d == -1.0 {
            self = .landscapeLeft
        } else {
            self = .landscapeRight
        }
    }
}
