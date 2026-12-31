import CoreGraphics
import Foundation

/// tells moves, scrolls, taps and drags apart from raw touches, with almost no dead zone
struct PadTracker {
    enum Action: Equatable {
        case move(CGPoint, speed: CGFloat)
        case scroll(CGPoint)
        case scrollEnded(velocity: CGPoint)
        case tap(fingers: Int)
        case dragBegan
        case dragEnded
    }

    private enum Mode {
        case waiting, moving, dragging, scrolling, done
    }

    static let holdDelay = 0.6
    private static let tapDuration = 0.35
    /// a landing finger rolls a little, a resting one does not
    private static let landingTime = 0.15
    private static let landingSlop: CGFloat = 5
    private static let restingSlop: CGFloat = 2
    private static let scrollSlop: CGFloat = 3
    private static let velocityWindow = 0.08

    private var mode = Mode.done
    private var fingers = 0
    private var mostFingers = 0
    private var startTime = 0.0
    private var lastTime = 0.0
    private var travel = CGPoint.zero
    private var speed: CGFloat = 0
    private var samples: [(time: Double, delta: CGPoint)] = []
    private var hasScrolled = false
    /// a second finger landed while the pointer was moving
    private var interruptsMove = false

    /// `total` counts every finger on the pad
    mutating func fingersDown(total: Int, time: Double) {
        if fingers == 0 {
            mode = .waiting
            mostFingers = 0
            startTime = time
            speed = 0
            hasScrolled = false
            interruptsMove = false
        }
        fingers = total
        mostFingers = max(mostFingers, total)
        lastTime = time
        // a finger that comes back after scrolling scrolls again
        if total == 2, mode == .moving || mode == .waiting || (mode == .done && hasScrolled) {
            interruptsMove = mode == .moving
            mode = .waiting
            travel = .zero
            samples.removeAll()
        } else if total > 2, mode != .dragging {
            mode = .done
        }
    }

    /// `delta` is the average movement of the fingers on the pad
    mutating func moved(_ delta: CGPoint, time: Double) -> Action? {
        let elapsed = max(time - lastTime, 1.0 / 240)
        lastTime = time
        // one shaky sample must not change the pointer speed
        speed += (hypot(delta.x, delta.y) / CGFloat(elapsed) - speed) * 0.25
        switch mode {
        case .waiting:
            // the finger left behind by a two-finger tap must not move the pointer
            guard fingers == 2 || mostFingers == 1 else { return nil }
            travel.x += delta.x
            travel.y += delta.y
            let distance = hypot(travel.x, travel.y)
            let slop = fingers == 2 ? Self.scrollSlop
                : time - startTime < Self.landingTime ? Self.landingSlop : Self.restingSlop
            guard distance > slop else { return nil }
            // only what goes past the dead zone moves, so it starts without a jump
            let rest = (distance - slop) / distance
            let start = CGPoint(x: travel.x * rest, y: travel.y * rest)
            if fingers == 2 {
                mode = .scrolling
                hasScrolled = true
                samples = [(time, delta)]
                return .scroll(start)
            }
            mode = .moving
            return .move(start, speed: speed)
        case .moving, .dragging:
            return .move(delta, speed: speed)
        case .scrolling:
            samples.append((time, delta))
            samples.removeAll { time - $0.time > Self.velocityWindow }
            return .scroll(delta)
        case .done:
            return nil
        }
    }

    /// `remaining` counts the fingers still on the pad
    mutating func fingersUp(remaining: Int, time: Double) -> Action? {
        defer {
            fingers = remaining
            travel = .zero
        }
        switch mode {
        case .scrolling:
            mode = .done
            return .scrollEnded(velocity: _velocity(at: time))
        case .dragging:
            guard remaining == 0 else { return nil }
            mode = .done
            return .dragEnded
        case .waiting:
            // with two fingers, the tap counts once both are up
            guard remaining == 0 else {
                if hasScrolled {
                    mode = .done
                } else if interruptsMove {
                    mode = .moving
                }
                return nil
            }
            mode = .done
            return !hasScrolled && time - startTime < Self.tapDuration ? .tap(fingers: mostFingers) : nil
        case .moving, .done:
            if remaining == 0 { mode = .done }
            return nil
        }
    }

    /// call `holdDelay` after the first finger lands
    mutating func held() -> Action? {
        guard mode == .waiting, mostFingers == 1, fingers == 1 else { return nil }
        mode = .dragging
        return .dragBegan
    }

    mutating func cancel() -> Action? {
        defer {
            mode = .done
            fingers = 0
        }
        return mode == .dragging ? .dragEnded : nil
    }

    private func _velocity(at time: Double) -> CGPoint {
        let recent = samples.filter { time - $0.time <= Self.velocityWindow }
        guard recent.count > 1, let first = recent.first, time > first.time else { return .zero }
        let sum = recent.dropFirst().reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.delta.x, y: $0.y + $1.delta.y) }
        let span = CGFloat(time - first.time)
        return CGPoint(x: sum.x / span, y: sum.y / span)
    }
}
