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

    /// velocity along the locked axis, nil before a direction is chosen
    func lockedVelocity(_ velocity: CGPoint) -> CGPoint? {
        switch axis {
        case .vertical: return CGPoint(x: 0, y: velocity.y)
        case .horizontal: return CGPoint(x: velocity.x, y: 0)
        case nil: return nil
        }
    }

    private static func takeNotches(_ value: inout CGFloat, _ step: CGFloat) -> CGFloat {
        let notches = (value / step).rounded(.towardZero)
        value -= notches * step
        return notches
    }
}

/// keeps scrolling after the fingers lift, slowing down on its own
struct ScrollMomentum {
    private static let minimumStart: CGFloat = 150
    private static let minimumSpeed: CGFloat = 30
    /// speed kept per millisecond
    private static let decay = 0.995

    private var velocity: CGPoint
    private var tracker: ScrollTracker
    private let sensitivity: CGFloat

    /// nil when the fingers were nearly still
    init?(velocity: CGPoint, tracker: ScrollTracker, sensitivity: CGFloat) {
        guard let locked = tracker.lockedVelocity(velocity), Self.speed(locked) >= Self.minimumStart else { return nil }
        self.velocity = locked
        self.tracker = tracker
        self.sensitivity = sensitivity
    }

    var isFinished: Bool {
        Self.speed(velocity) < Self.minimumSpeed
    }

    mutating func advance(_ seconds: Double) -> (wheel: Int8, pan: Int8) {
        let delta = CGPoint(x: velocity.x * CGFloat(seconds), y: velocity.y * CGFloat(seconds))
        let factor = CGFloat(pow(Self.decay, seconds * 1000))
        velocity.x *= factor
        velocity.y *= factor
        return tracker.add(delta, sensitivity: sensitivity)
    }

    private static func speed(_ velocity: CGPoint) -> CGFloat {
        max(abs(velocity.x), abs(velocity.y))
    }
}
