#if os(iOS)
    import QuartzCore
    import SwiftUI

    /// sends mouse input every screen frame, waiting for the radio instead of dropping reports
    @MainActor
    final class MouseLink: NSObject, ObservableObject {
        private static let maxBlockedFrames = 15

        var hid: HIDInput = .unavailable

        private var queue = MouseQueue()
        private var momentum: ScrollMomentum?
        private var displayLink: CADisplayLink?
        private var blockedFrames = 0
        private var lastFastRequest = -Double.infinity
        private var script: [MouseReport] = []
        private var recorder: SpotRecorder?

        private var isIdle: Bool {
            queue.isEmpty && momentum == nil && script.isEmpty && !(recorder?.hasPending ?? false)
        }

        func move(dX: Int, dY: Int) {
            if recorder != nil {
                // the corner has to be reached before counting
                if script.isEmpty { recorder?.push(dX: dX, dY: dY) }
            } else {
                queue.add(dX: dX, dY: dY)
            }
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

        /// sends prepared reports one per frame, before anything else
        func play(_ reports: [MouseReport]) {
            guard script.isEmpty else { return }
            stopCoasting()
            script = reports
            _wake()
        }

        /// parks the pointer in the corner, then counts every step it takes from there
        func startRecording() {
            script.removeAll()
            play(ScreenSpot.cornerReports)
            recorder = SpotRecorder()
        }

        func finishRecording() -> ScreenSpot? {
            defer { recorder = nil }
            return recorder?.spot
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

        /// asks again now and then, since iOS may slow the connection down when idle
        func keepFast(_ request: () -> Void) {
            let now = CACurrentMediaTime()
            guard now - lastFastRequest > 20 else { return }
            lastFastRequest = now
            request()
        }

        private func _wake() {
            guard displayLink == nil else { return }
            _flush()
            guard !isIdle else { return }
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
            if isIdle {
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
            if !script.isEmpty {
                hid.sendMouse(script.removeFirst())
            } else if let report = recorder?.next() ?? queue.next() {
                hid.sendMouse(report)
                // a fast flick outgrows one report per frame, and the pointer would trail behind the finger
                if recorder == nil, queue.isBacklogged, hid.canSend(), let extra = queue.next() {
                    hid.sendMouse(extra)
                }
            }
        }
    }
#endif
