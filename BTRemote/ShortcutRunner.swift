#if os(iOS)
    import Foundation

    /// one complete key press, always released on its own
    enum SystemShortcut {
        case key(Keycode)
        case consumer(ConsumerReport)
        case command(Keycode)
        case globe(Keycode)
    }

    /// plays shortcuts one after another, slowly enough for the device to see each key
    @MainActor
    final class ShortcutRunner: ObservableObject {
        private static let step: UInt64 = 50_000_000

        private var last: Task<Void, Never>?

        func run(_ shortcut: SystemShortcut, on hid: HIDInput) {
            let previous = last
            last = Task {
                await previous?.value
                switch shortcut {
                case let .key(key):
                    hid.sendKeyboard(KeyboardReport(keys: [key]))
                    await Self.pause()
                    hid.sendKeyboard(.zero)
                case let .consumer(report):
                    hid.sendConsumer(report)
                    await Self.pause()
                    hid.sendConsumer(.zero)
                case let .command(key):
                    hid.sendKeyboard(KeyboardReport(modifiers: .leftGUI))
                    await Self.pause()
                    hid.sendKeyboard(KeyboardReport(modifiers: .leftGUI, keys: [key]))
                    await Self.pause()
                    hid.sendKeyboard(KeyboardReport(modifiers: .leftGUI))
                    await Self.pause()
                    hid.sendKeyboard(.zero)
                case let .globe(key):
                    hid.sendConsumer(.globe)
                    await Self.pause()
                    hid.sendKeyboard(KeyboardReport(keys: [key]))
                    await Self.pause()
                    hid.sendKeyboard(.zero)
                    await Self.pause()
                    hid.sendConsumer(.zero)
                }
                await Self.pause()
            }
        }

        private static func pause() async {
            try? await Task.sleep(nanoseconds: step)
        }
    }
#endif
