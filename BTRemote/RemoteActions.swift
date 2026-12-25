#if os(iOS)
    import SwiftUI

    /// how to leave the app
    enum HomeMode: String, CaseIterable {
        case menu, command, globe

        var label: LocalizedStringKey {
            switch self {
            case .menu: L10n.Cinema.homeButton
            case .command: "⌘ H"
            case .globe: "🌐 H"
            }
        }
    }

    /// what the shrink button does to the open app
    enum WindowMode: String, CaseIterable {
        case switcher, fullScreen, minimize

        var label: LocalizedStringKey {
            switch self {
            case .switcher: L10n.Cinema.windowSwitcher
            case .fullScreen: L10n.Cinema.windowShrink
            case .minimize: L10n.Cinema.windowMinimize
            }
        }
    }

    /// iPadOS has no universal back key, so apps differ
    enum BackMode: String, CaseIterable {
        case edgeSwipe, escape, navigation, commandLeft, commandBracket

        var label: LocalizedStringKey {
            switch self {
            case .edgeSwipe: L10n.Cinema.backSwipe
            case .escape: L10n.Cinema.backEscape
            case .navigation: L10n.Cinema.backNavigation
            case .commandLeft: "⌘ ←"
            case .commandBracket: "⌘ ["
            }
        }
    }

    @MainActor
    struct RemoteActions {
        let hid: HIDInput
        let shortcuts: ShortcutRunner
        let link: MouseLink

        func home(_ mode: HomeMode) {
            switch mode {
            case .menu: shortcuts.run(.consumer(ConsumerReport(key: .menu)), on: hid)
            case .command: shortcuts.run(.command(.h), on: hid)
            case .globe: shortcuts.run(.globe(.h), on: hid)
            }
        }

        func window(_ mode: WindowMode) {
            switch mode {
            case .switcher: shortcuts.run(.doubleConsumer(ConsumerReport(key: .menu)), on: hid)
            case .fullScreen: shortcuts.run(.globe(.f), on: hid)
            case .minimize: shortcuts.run(.command(.m), on: hid)
            }
        }

        func back(_ mode: BackMode) {
            switch mode {
            case .edgeSwipe: link.swipeFromLeftEdge()
            case .escape: shortcuts.run(.key(.escape), on: hid)
            case .navigation: shortcuts.run(.consumer(.acBack), on: hid)
            case .commandLeft: shortcuts.run(.command(.leftArrow), on: hid)
            case .commandBracket: shortcuts.run(.command(.leftBracket), on: hid)
            }
        }
    }

    /// tap an option to try it on the device right away; the last one tried stays selected
    struct ButtonTesterView<Mode: RawRepresentable & CaseIterable & Hashable>: View where Mode.RawValue == String {
        let title: LocalizedStringKey
        let label: (Mode) -> LocalizedStringKey
        @Binding var selection: Mode
        let perform: (Mode) -> Void

        var body: some View {
            Form {
                Section(footer: Text(L10n.Cinema.testHint)) {
                    ForEach(Array(Mode.allCases), id: \.self) { mode in
                        Button {
                            Haptics.tap()
                            selection = mode
                            perform(mode)
                        } label: {
                            HStack {
                                Text(label(mode)).foregroundColor(.primary)
                                Spacer()
                                if selection == mode {
                                    Image(systemName: "checkmark").font(.body.weight(.semibold))
                                }
                            }
                            .frame(minHeight: 32)
                            .contentShape(Rectangle())
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
#endif
