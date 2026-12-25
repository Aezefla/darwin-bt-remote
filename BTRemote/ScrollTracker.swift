import CoreGraphics
import Foundation

/// turns 2-finger drag deltas into wheel notches, locked to the dominant axis until reset
struct ScrollTracker {
    private enum Axis { case vertical, horizontal }

    private static let step: CGFloat = 6

    private var axis: Axis?
    private var x: CGFloat = 0
    private var y: CGFloat = 0

    mutating func reset() {
        self = ScrollTracker()
    }

    /// drag down: negative wheel, drag right: positive pan
    mutating func add(_ delta: CGPoint, sensitivity: CGFloat) -> (wheel: Int8, pan: Int8) {
        x += delta.x
        y += delta.y
        let step = Self.step / max(sensitivity, 0.1)
        if axis == nil, max(abs(x), abs(y)) >= step {
            axis = abs(x) > abs(y) ? .horizontal : .vertical
        }
        switch axis {
        case .vertical:
            return (HIDInput.clamp(-Self.takeNotches(&y, step)), 0)
        case .horizontal:
            return (0, HIDInput.clamp(Self.takeNotches(&x, step)))
        case nil:
            return (0, 0)
        }
    }

    private static func takeNotches(_ value: inout CGFloat, _ step: CGFloat) -> CGFloat {
        let notches = (value / step).rounded(.towardZero)
        value -= notches * step
        return notches
    }
}
