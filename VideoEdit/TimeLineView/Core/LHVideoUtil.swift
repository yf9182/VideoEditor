import UIKit

enum LHVideoDirection {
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

    func isProperly() -> Bool {
        self == .landscapeRight
    }

    func makeAdjustTransform(natureSize: CGSize) -> CGAffineTransform {
        switch self {
        case .portrait:
            return CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: natureSize.height, ty: 0)
        case .portraitUpsideDown:
            return CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: -natureSize.height, ty: 2 * natureSize.width)
        case .landscapeLeft:
            return CGAffineTransform(a: -1, b: 0, c: 0, d: -1, tx: natureSize.width, ty: natureSize.height)
        case .landscapeRight:
            return .identity
        }
    }
}
