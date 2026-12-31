#if os(iOS)
    import SwiftUI

    /// a text field that types on the connected device as you go
    struct CinemaTypingBar: View {
        let hid: HIDInput
        let onClose: () -> Void

        @State private var text = ""
        @State private var sent = ""
        @FocusState private var focused: Bool
        @StateObject private var typist = KeyTypist()

        var body: some View {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(.white.opacity(0.5))
                    TextField(L10n.Cinema.typePrompt, text: $text)
                        .focused($focused)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .submitLabel(.search)
                        .onChange(of: text) { _sync($0) }
                        .onSubmit {
                            _type(HIDInput.keyReports(for: .return))
                            onClose()
                        }
                    if !text.isEmpty {
                        Button { text = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.white.opacity(0.5))
                        }
                        .accessibilityLabel(L10n.Keyboard.clear)
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: 52)
                .background(Capsule().fill(CinemaStyle.button))
                Button(L10n.Action.done, action: onClose)
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 52)
            }
            .padding(.bottom, 4)
            .onAppear { focused = true }
        }

        private func _sync(_ new: String) {
            let typed = Self.typeable(new)
            let kept = typed.commonPrefix(with: sent).count
            var reports: [KeyboardReport] = []
            for _ in 0 ..< (sent.count - kept) {
                reports += HIDInput.keyReports(for: .backspace)
            }
            for character in typed.dropFirst(kept) {
                reports += HIDInput.keyReports(for: character)
            }
            _type(reports)
            sent = typed
        }

        private func _type(_ reports: [KeyboardReport]) {
            typist.send = hid.sendKeyboard
            typist.enqueue(reports)
        }

        /// the iPhone keyboard curls quotes and joins dashes on its own
        private static let plainPunctuation: [Character: String] = [
            "\u{2018}": "'", "\u{2019}": "'", "\u{201C}": "\"", "\u{201D}": "\"",
            "\u{2013}": "-", "\u{2014}": "-", "\u{2026}": "..."
        ]

        /// a Bluetooth keyboard has no accented letters, and searches work without them
        static func typeable(_ text: String) -> String {
            text.folding(options: .diacriticInsensitive, locale: nil)
                .map { plainPunctuation[$0] ?? String($0) }
                .joined()
                .filter { !HIDInput.keyReports(for: $0).isEmpty }
        }
    }
#endif
