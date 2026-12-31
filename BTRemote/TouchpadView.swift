#if os(iOS)
    import SwiftUI
    import UIKit
    import UIKit.UIGestureRecognizerSubclass

    /// 1-finger drag: moves
    /// 1-finger tap: left-clicks
    /// 1-finger hold, then drag: drags
    /// 2-finger tap: right-clicks
    /// 2-finger drag: scrolls vertically or horizontally
    struct TouchpadView: UIViewRepresentable {
        let link: MouseLink
        var moveSensitivity: CGFloat
        var scrollSensitivity: CGFloat
        var coasts = true
        var onTouch: () -> Void = {}

        func makeCoordinator() -> Coordinator {
            Coordinator(link: link)
        }

        func makeUIView(context: Context) -> PadSurface {
            let view = PadSurface()
            view.backgroundColor = .clear
            view.isMultipleTouchEnabled = true
            let c = context.coordinator

            let touches = PadGesture(target: nil, action: nil)
            touches.handler = c
            touches.cancelsTouchesInView = false
            touches.delaysTouchesEnded = false
            view.addGestureRecognizer(touches)
            return view
        }

        func updateUIView(_ uiView: PadSurface, context: Context) {
            let c = context.coordinator
            c.moveSensitivity = moveSensitivity
            c.scrollSensitivity = scrollSensitivity
            c.coasts = coasts
            c.onTouch = onTouch
        }

        static func dismantleUIView(_ uiView: PadSurface, coordinator: Coordinator) {
            coordinator.link.stopCoasting()
            coordinator.link.release(.left)
        }

        @MainActor
        final class Coordinator {
            let link: MouseLink
            var moveSensitivity: CGFloat = 1
            var scrollSensitivity: CGFloat = 1
            var coasts = true
            var onTouch: () -> Void = {}

            private var tracker = PadTracker()
            private var pointer = PointerTracker()
            private var scrollTracker = ScrollTracker()
            private var touchStoppedCoasting = false
            private var hold: Task<Void, Never>?

            init(link: MouseLink) {
                self.link = link
            }

            func fingersDown(isFirst: Bool, total: Int, time: Double) {
                if isFirst {
                    touchStoppedCoasting = link.stopCoasting()
                    pointer.reset()
                    onTouch()
                    _startHold()
                }
                if total == 2 {
                    link.stopCoasting()
                    scrollTracker.reset()
                }
                tracker.fingersDown(total: total, time: time)
            }

            func moved(_ delta: CGPoint, time: Double) {
                _perform(tracker.moved(delta, time: time))
            }

            func fingersUp(remaining: Int, time: Double) {
                if remaining == 0 { hold?.cancel() }
                _perform(tracker.fingersUp(remaining: remaining, time: time))
            }

            func cancel() {
                hold?.cancel()
                _perform(tracker.cancel())
            }

            private func _startHold() {
                hold?.cancel()
                hold = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: UInt64(PadTracker.holdDelay * 1_000_000_000))
                    guard !Task.isCancelled, let self else { return }
                    _perform(tracker.held())
                }
            }

            private func _perform(_ action: PadTracker.Action?) {
                switch action {
                case let .move(delta, speed):
                    let (dX, dY) = pointer.add(delta, speed: speed, sensitivity: moveSensitivity)
                    link.move(dX: dX, dY: dY)
                case let .scroll(delta):
                    let (wheel, horizontal) = scrollTracker.add(delta, sensitivity: scrollSensitivity)
                    link.scroll(wheel: wheel, pan: horizontal)
                case let .scrollEnded(velocity):
                    guard coasts else { return }
                    link.coast(ScrollMomentum(
                        velocity: velocity, tracker: scrollTracker, sensitivity: scrollSensitivity
                    ))
                case let .tap(fingers):
                    // like iOS lists: a tap that stops the glide does not click
                    guard !touchStoppedCoasting else { return }
                    Haptics.tap()
                    link.click(fingers == 2 ? .right : .left)
                case .dragBegan:
                    Haptics.tap()
                    link.press(.left)
                case .dragEnded:
                    link.release(.left)
                case nil:
                    break
                }
            }
        }
    }

    /// owns every touch from the moment it lands, so nothing around the pad can delay or steal it
    final class PadGesture: UIGestureRecognizer {
        weak var handler: TouchpadView.Coordinator?

        private var active: Set<UITouch> = []

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            let isFirst = active.isEmpty
            active.formUnion(touches)
            handler?.fingersDown(isFirst: isFirst, total: active.count, time: event.timestamp)
            state = isFirst ? .began : .changed
        }

        override func touchesMoved(_: Set<UITouch>, with event: UIEvent) {
            guard let view, !active.isEmpty else { return }
            var sum = CGPoint.zero
            for touch in active where touch.phase == .moved {
                let now = touch.location(in: view)
                let before = touch.previousLocation(in: view)
                sum.x += now.x - before.x
                sum.y += now.y - before.y
            }
            let count = CGFloat(active.count)
            handler?.moved(CGPoint(x: sum.x / count, y: sum.y / count), time: event.timestamp)
            state = .changed
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            active.subtract(touches)
            handler?.fingersUp(remaining: active.count, time: event.timestamp)
            state = active.isEmpty ? .ended : .changed
        }

        override func touchesCancelled(_: Set<UITouch>, with _: UIEvent) {
            active.removeAll()
            handler?.cancel()
            state = .cancelled
        }

        override func reset() {
            super.reset()
            guard !active.isEmpty else { return }
            active.removeAll()
            handler?.cancel()
        }

        override func canBePrevented(by _: UIGestureRecognizer) -> Bool {
            false
        }
    }

    /// glows softly under the finger
    final class PadSurface: UIView {
        private static let glowSize: CGFloat = 220

        private let glow: CAGradientLayer = {
            let layer = CAGradientLayer()
            layer.type = .radial
            layer.colors = [UIColor.white.withAlphaComponent(0.16).cgColor, UIColor.clear.cgColor]
            layer.startPoint = CGPoint(x: 0.5, y: 0.5)
            layer.endPoint = CGPoint(x: 1, y: 1)
            layer.frame = CGRect(x: 0, y: 0, width: glowSize, height: glowSize)
            layer.opacity = 0
            return layer
        }()

        override init(frame: CGRect) {
            super.init(frame: frame)
            clipsToBounds = true
            layer.addSublayer(glow)
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            nil
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesBegan(touches, with: event)
            _follow(touches)
            glow.opacity = 1
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesMoved(touches, with: event)
            _follow(touches)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesEnded(touches, with: event)
            _fade(event)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesCancelled(touches, with: event)
            _fade(event)
        }

        private func _follow(_ touches: Set<UITouch>) {
            guard let point = touches.first?.location(in: self) else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            glow.position = point
            CATransaction.commit()
        }

        private func _fade(_ event: UIEvent?) {
            let stillDown = event?.touches(for: self)?.contains { $0.phase != .ended && $0.phase != .cancelled } ?? false
            if !stillDown { glow.opacity = 0 }
        }
    }
#endif
