#if os(iOS)
    import SwiftUI

    /// teaches the remote where a button of the app is, so it can press it later
    struct TeachSpotView: View {
        let title: LocalizedStringKey
        @Binding var spot: String
        let onDone: () -> Void

        @Environment(\.hid) private var hid
        @StateObject private var link = MouseLink()

        var body: some View {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    step(1, L10n.Cinema.teachStep1)
                    step(2, L10n.Cinema.teachStep2)
                    step(3, L10n.Cinema.teachStep3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous).fill(CinemaStyle.pad)
                    TouchpadView(link: link, moveSensitivity: 2, scrollSensitivity: 1, coasts: false)
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(CinemaStyle.edge, lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                HStack(spacing: 12) {
                    Button { link.startRecording() } label: {
                        Text(L10n.Cinema.teachRestart)
                            .font(.body.weight(.semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Capsule().fill(CinemaStyle.button))
                    }
                    Button {
                        if let recorded = link.finishRecording() { spot = recorded.text }
                        onDone()
                    } label: {
                        Text(L10n.Cinema.teachSave)
                            .font(.body.weight(.semibold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Capsule().fill(CinemaStyle.accent))
                    }
                }
            }
            .padding(16)
            .background(Color.black.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                link.hid = hid
                link.startRecording()
            }
            .onDisappear { _ = link.finishRecording() }
        }

        private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(verbatim: "\(number)")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(CinemaStyle.accent)
                Text(text)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
#endif
