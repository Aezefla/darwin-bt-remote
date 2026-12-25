#if os(iOS)
    import SwiftUI

    struct CinemaSettingsView: View {
        let onClose: () -> Void

        @Environment(\.hid) private var hid
        @AppStorage(AppSettings.touchpadSensitivityKey) private var pointerSpeed = AppSettings.defaultPointerSensitivity
        @AppStorage(AppSettings.scrollSensitivityKey) private var scrollSpeed = AppSettings.defaultScrollSensitivity
        @AppStorage(AppSettings.scrollInertiaKey) private var inertia = true
        @AppStorage(AppSettings.skipModeKey) private var skipMode = SkipMode.arrows
        @AppStorage(AppSettings.backModeKey) private var backMode = BackMode.taught
        @AppStorage(AppSettings.homeModeKey) private var homeMode = HomeMode.menu
        @AppStorage(AppSettings.windowModeKey) private var windowMode = WindowMode.miniVideo
        @AppStorage(AppSettings.backSpotKey) private var backSpot = ""
        @AppStorage(AppSettings.windowSpotKey) private var windowSpot = ""
        @State private var teaching: String?
        @AppStorage(AppSettings.hasUsedPadKey) private var hasUsedPad = false
        @StateObject private var link = MouseLink()
        @StateObject private var shortcuts = ShortcutRunner()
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
                        tester(L10n.Remote.home, $homeMode, { $0.label }) { actions.home($0) }
                        tester(L10n.Cinema.shrink, $windowMode, { $0.label }) { actions.window($0) }
                        tester(L10n.Cinema.backButton, $backMode, { $0.label }) { actions.back($0) }
                        teacher(L10n.Cinema.teachBack, "back", $backSpot)
                        if windowMode == .taught { teacher(L10n.Cinema.teachWindow, "window", $windowSpot) }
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
            .onAppear { link.hid = hid }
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

        private var actions: RemoteActions {
            RemoteActions(hid: hid, shortcuts: shortcuts, link: link, backSpot: backSpot, windowSpot: windowSpot)
        }

        private func teacher(_ title: LocalizedStringKey, _ id: String, _ spot: Binding<String>) -> some View {
            NavigationLink(tag: id, selection: $teaching) {
                TeachSpotView(title: title, spot: spot) { teaching = nil }
            } label: {
                Text(title)
            }
        }

        private func tester<Mode: RawRepresentable & CaseIterable & Hashable>(
            _ title: LocalizedStringKey, _ selection: Binding<Mode>,
            _ label: @escaping (Mode) -> LocalizedStringKey, _ perform: @escaping (Mode) -> Void
        ) -> some View where Mode.RawValue == String {
            NavigationLink {
                ButtonTesterView(title: title, label: label, selection: selection, perform: perform)
            } label: {
                HStack {
                    Text(title)
                    Spacer()
                    Text(label(selection.wrappedValue)).foregroundColor(.secondary)
                }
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
