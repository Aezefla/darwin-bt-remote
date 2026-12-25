import CoreGraphics
import Foundation

/// turns 1-finger drag deltas into pointer counts: slower than linear for aiming, faster for crossing the screen
struct PointerTracker {
    private static let slowGain: CGFloat = 0.45
    private static let fastGain: CGFloat = 1.6
    /// finger speed, in points per second, where `fastGain` is reached
    private static let fastSpeed: CGFloat = 1000

    /// fractions not sent yet, so slow drags are never rounded away
    private var x: CGFloat = 0
    private var y: CGFloat = 0

    static func gain(forSpeed speed: CGFloat) -> CGFloat {
        let t = min(max(speed / fastSpeed, 0), 1)
        return slowGain + (fastGain - slowGain) * t * t * (3 - 2 * t)
    }

    mutating func reset() {
        self = PointerTracker()
    }

    mutating func add(_ delta: CGPoint, speed: CGFloat, sensitivity: CGFloat) -> (dx: Int, dy: Int) {
        let factor = sensitivity * Self.gain(forSpeed: speed)
        x += delta.x * factor
        y += delta.y * factor
        let whole = (x.rounded(.towardZero), y.rounded(.towardZero))
        x -= whole.0
        y -= whole.1
        return (Int(whole.0), Int(whole.1))
    }
}
