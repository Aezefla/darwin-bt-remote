#if os(iOS)
    import SwiftUI
    import UIKit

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
            view.onTouchDown = { [weak c] in c?.touchDown() }

            let move = UIPanGestureRecognizer(target: c, action: #selector(Coordinator.handleMove(_:)))
            move.minimumNumberOfTouches = 1
            move.maximumNumberOfTouches = 1
            move.delegate = c

            let scroll = UIPanGestureRecognizer(target: c, action: #selector(Coordinator.handleScroll(_:)))
            scroll.minimumNumberOfTouches = 2
            scroll.maximumNumberOfTouches = 2
            scroll.delegate = c

            let left = UITapGestureRecognizer(target: c, action: #selector(Coordinator.handleLeft))
            left.numberOfTouchesRequired = 1
            left.delegate = c

            let right = UITapGestureRecognizer(target: c, action: #selector(Coordinator.handleRight))
            right.numberOfTouchesRequired = 2
            right.delegate = c

            let hold = UILongPressGestureRecognizer(target: c, action: #selector(Coordinator.handleHold(_:)))
            hold.minimumPressDuration = 0.5
            hold.allowableMovement = 6
            hold.delegate = c

            [move, scroll, left, right, hold].forEach { view.addGestureRecognizer($0) }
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
        final class Coordinator: NSObject, UIGestureRecognizerDelegate {
            let link: MouseLink
            var moveSensitivity: CGFloat = 1
            var scrollSensitivity: CGFloat = 1
            var coasts = true
            var onTouch: () -> Void = {}

            private var pointer = PointerTracker()
            private var scrollTracker = ScrollTracker()
            private var touchStoppedCoasting = false

            init(link: MouseLink) {
                self.link = link
            }

            func touchDown() {
                touchStoppedCoasting = link.stopCoasting()
                onTouch()
            }

            @objc func handleMove(_ pan: UIPanGestureRecognizer) {
                guard let view = pan.view else { return }
                if pan.state == .began { pointer.reset() }
                let t = pan.translation(in: view)
                let v = pan.velocity(in: view)
                pan.setTranslation(.zero, in: view)
                let (dX, dY) = pointer.add(t, speed: hypot(v.x, v.y), sensitivity: moveSensitivity)
                link.move(dX: dX, dY: dY)
            }

            @objc func handleScroll(_ pan: UIPanGestureRecognizer) {
                guard let view = pan.view else { return }
                if pan.state == .began { scrollTracker.reset() }
                let t = pan.translation(in: view)
                pan.setTranslation(.zero, in: view)
                let (wheel, horizontal) = scrollTracker.add(t, sensitivity: scrollSensitivity)
                link.scroll(wheel: wheel, pan: horizontal)
                if pan.state == .ended, coasts {
                    link.coast(ScrollMomentum(
                        velocity: pan.velocity(in: view),
                        tracker: scrollTracker,
                        sensitivity: scrollSensitivity
                    ))
                }
            }

            @objc func handleLeft() {
                // like iOS lists: a tap that stops the glide does not click
                guard !touchStoppedCoasting else { return }
                Haptics.tap()
                link.click(.left)
            }

            @objc func handleRight() {
                Haptics.tap()
                link.click(.right)
            }

            @objc func handleHold(_ press: UILongPressGestureRecognizer) {
                switch press.state {
                case .began:
                    Haptics.tap()
                    link.press(.left)
                case .ended, .cancelled, .failed:
                    link.release(.left)
                default:
                    break
                }
            }

            nonisolated func gestureRecognizer(
                _ gestureRecognizer: UIGestureRecognizer,
                shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
            ) -> Bool {
                true
            }
        }
    }

    /// reports touches as they land and glows softly under the finger
    final class PadSurface: UIView {
        private static let glowSize: CGFloat = 220

        var onTouchDown: () -> Void = {}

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
            onTouchDown()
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
