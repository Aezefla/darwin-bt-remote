#if os(iOS)
    import Foundation

    /// one complete key press, always released on its own
    enum SystemShortcut {
        case key(Keycode)
        case consumer(ConsumerReport)
        case doubleConsumer(ConsumerReport)
        case command(Keycode)
        case globe(Keycode)
    }

    /// plays shortcuts one after another, slowly enough for the device to see each key
    @MainActor
    final class ShortcutRunner: ObservableObject {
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
                    await Self.pause(80)
                    hid.sendConsumer(.zero)
                case let .doubleConsumer(report):
                    hid.sendConsumer(report)
                    await Self.pause(80)
                    hid.sendConsumer(.zero)
                    await Self.pause(80)
                    hid.sendConsumer(report)
                    await Self.pause(80)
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

        private static func pause(_ milliseconds: UInt64 = 50) async {
            try? await Task.sleep(nanoseconds: milliseconds * 1_000_000)
        }
    }
#endif
