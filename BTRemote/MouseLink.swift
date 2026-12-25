#if os(iOS)
    import QuartzCore
    import SwiftUI

    /// sends mouse input once per screen frame, waiting for the radio instead of dropping reports
    @MainActor
    final class MouseLink: NSObject, ObservableObject {
        private static let maxBlockedFrames = 15

        var hid: HIDInput = .unavailable

        private var queue = MouseQueue()
        private var momentum: ScrollMomentum?
        private var displayLink: CADisplayLink?
        private var blockedFrames = 0
        private var swipe: Task<Void, Never>?

        func move(dX: Int, dY: Int) {
            queue.add(dX: dX, dY: dY)
            _wake()
        }

        func scroll(wheel: Int8, pan: Int8) {
            queue.add(wheel: Int(wheel), pan: Int(pan))
            _wake()
        }

        func press(_ button: MouseButtons) {
            queue.setButtons(queue.buttons.union(button))
            _wake()
        }

        func release(_ button: MouseButtons) {
            queue.setButtons(queue.buttons.subtracting(button))
            _wake()
        }

        func click(_ button: MouseButtons) {
            press(button)
            release(button)
        }

        /// pushes the pointer to the left edge, then drags inwards, like the back gesture
        func swipeFromLeftEdge() {
            guard swipe == nil else { return }
            stopCoasting()
            swipe = Task {
                defer { swipe = nil }
                for _ in 0 ..< 16 {
                    move(dX: -127, dY: 0)
                    try? await Task.sleep(nanoseconds: 17_000_000)
                }
                press(.left)
                try? await Task.sleep(nanoseconds: 60_000_000)
                for _ in 0 ..< 16 {
                    move(dX: 45, dY: 0)
                    try? await Task.sleep(nanoseconds: 17_000_000)
                }
                release(.left)
            }
        }

        func coast(_ momentum: ScrollMomentum?) {
            self.momentum = momentum
            _wake()
        }

        /// true when there was something to stop
        @discardableResult
        func stopCoasting() -> Bool {
            defer { momentum = nil }
            return momentum != nil
        }

        private func _wake() {
            guard displayLink == nil else { return }
            _flush()
            guard !queue.isEmpty || momentum != nil else { return }
            let link = CADisplayLink(target: self, selector: #selector(_tick(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        @objc private func _tick(_ link: CADisplayLink) {
            if var current = momentum {
                let (wheel, pan) = current.advance(link.targetTimestamp - link.timestamp)
                queue.add(wheel: Int(wheel), pan: Int(pan))
                momentum = current.isFinished ? nil : current
            }
            _flush()
            if queue.isEmpty, momentum == nil {
                link.invalidate()
                displayLink = nil
            }
        }

        private func _flush() {
            if !hid.canSend(), blockedFrames < Self.maxBlockedFrames {
                blockedFrames += 1
                return
            }
            blockedFrames = 0
            if let report = queue.next() { hid.sendMouse(report) }
        }
    }
#endif
