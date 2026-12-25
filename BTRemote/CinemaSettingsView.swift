#if os(iOS)
    import SwiftUI

    struct CinemaSettingsView: View {
        let onClose: () -> Void

        @Environment(\.hid) private var hid
        @AppStorage(AppSettings.touchpadSensitivityKey) private var pointerSpeed = AppSettings.defaultPointerSensitivity
        @AppStorage(AppSettings.scrollSensitivityKey) private var scrollSpeed = AppSettings.defaultScrollSensitivity
        @AppStorage(AppSettings.scrollInertiaKey) private var inertia = true
        @AppStorage(AppSettings.skipModeKey) private var skipMode = SkipMode.arrows
        @AppStorage(AppSettings.backModeKey) private var backMode = BackMode.back
        @AppStorage(AppSettings.homeModeKey) private var homeMode = HomeMode.command
        @AppStorage(AppSettings.windowModeKey) private var windowMode = WindowMode.shrink
        @AppStorage(AppSettings.hasUsedPadKey) private var hasUsedPad = false
        @State private var showsAdvanced = false

        var body: some View {
            NavigationView {
                Form {
                    Section(header: Text(L10n.Section.connection)) {
                        NavigationLink { DeviceListView() } label: {
                            Label(L10n.Cinema.findDevice, systemImage: "ipad")
                        }
                        NavigationLink { GuideView(transport: .lowEnergy) } label: {
                            Label(L10n.Cinema.howToConnect, systemImage: "questionmark.circle")
                        }
                    }
                    Section(header: Text(L10n.Settings.trackpad)) {
                        speed(L10n.Settings.trackingSpeed, $pointerSpeed, AppSettings.pointerSensitivityRange)
                        speed(L10n.Settings.scrollSpeed, $scrollSpeed, AppSettings.scrollSensitivityRange)
                        Toggle(L10n.Cinema.inertia, isOn: $inertia)
                        Button(L10n.Cinema.showHints) {
                            hasUsedPad = false
                            onClose()
                        }
                    }
                    Section(header: Text(L10n.Cinema.buttons), footer: Text(L10n.Cinema.buttonsHint)) {
                        Picker(L10n.Cinema.skipButtons, selection: $skipMode) {
                            Text(L10n.Cinema.skipArrows).tag(SkipMode.arrows)
                            Text(L10n.Cinema.skipMedia).tag(SkipMode.media)
                        }
                        Picker(L10n.Cinema.backButton, selection: $backMode) {
                            Text(L10n.Cinema.backEscape).tag(BackMode.escape)
                            Text(L10n.Cinema.backNavigation).tag(BackMode.back)
                            Text(verbatim: "⌘ ←").tag(BackMode.commandLeft)
                        }
                        Picker(L10n.Remote.home, selection: $homeMode) {
                            Text(verbatim: "⌘ H").tag(HomeMode.command)
                            Text(verbatim: "🌐 H").tag(HomeMode.globe)
                        }
                        Picker(L10n.Cinema.shrink, selection: $windowMode) {
                            Text(L10n.Cinema.windowShrink).tag(WindowMode.shrink)
                            Text(L10n.Cinema.windowMinimize).tag(WindowMode.minimize)
                        }
                    }
                    Section(footer: Text(L10n.Cinema.advancedHint)) {
                        Button { showsAdvanced = true } label: {
                            Label(L10n.Cinema.advanced, systemImage: "slider.horizontal.3")
                        }
                    }
                }
                .navigationTitle(L10n.Tab.settings)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L10n.Action.done, action: onClose)
                    }
                }
            }
            .navigationViewStyle(.stack)
            .tint(CinemaStyle.accent)
            .sheet(isPresented: $showsAdvanced) {
                VStack(spacing: 0) {
                    HStack {
                        Spacer()
                        Button(L10n.Action.done) { showsAdvanced = false }
                            .font(.body.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    ContentView()
                }
                .tint(CinemaStyle.accent)
            }
        }

        private func speed(_ title: LocalizedStringKey, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                Slider(value: value, in: range, step: 0.1) {
                    Text(title)
                } minimumValueLabel: {
                    Image(systemName: "tortoise.fill").foregroundColor(.secondary)
                } maximumValueLabel: {
                    Image(systemName: "hare.fill").foregroundColor(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }
#endif
