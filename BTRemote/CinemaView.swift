#if os(iOS)
    import BTHIDKit
    import CoreBluetooth
    import SwiftUI

    /// what the skip buttons send, since video apps disagree
    enum SkipMode: String, CaseIterable {
        case arrows, media
    }

    enum CinemaStyle {
        static let accent = Color(red: 1, green: 0.72, blue: 0.35)
        static let button = Color.white.opacity(0.11)
        static let pad = Color.white.opacity(0.055)
        static let edge = Color.white.opacity(0.09)
        static let gap: CGFloat = 12
    }

    /// the whole remote on one dark screen: big touchpad above, big buttons below
    struct CinemaView: View {
        private enum Panel: String, Identifiable {
            case settings, devices, teachBack, teachWindow

            var id: String {
                rawValue
            }
        }

        @EnvironmentObject private var lowEnergy: HIDPeripheral
        @EnvironmentObject private var central: HIDCentral
        @EnvironmentObject private var names: DeviceNameStore
        @Environment(\.hid) private var hid
        @Environment(\.scenePhase) private var scenePhase
        @Environment(\.openURL) private var openURL
        @AppStorage(AppSettings.touchpadSensitivityKey) private var pointerSpeed = AppSettings.defaultPointerSensitivity
        @AppStorage(AppSettings.scrollSensitivityKey) private var scrollSpeed = AppSettings.defaultScrollSensitivity
        @AppStorage(AppSettings.scrollInertiaKey) private var inertia = true
        @AppStorage(AppSettings.skipModeKey) private var skipMode = SkipMode.arrows
        @AppStorage(AppSettings.backModeKey) private var backMode = BackMode.taught
        @AppStorage(AppSettings.homeModeKey) private var homeMode = HomeMode.menu
        @AppStorage(AppSettings.windowModeKey) private var windowMode = WindowMode.miniVideo
        @AppStorage(AppSettings.backSpotKey) private var backSpot = ""
        @AppStorage(AppSettings.windowSpotKey) private var windowSpot = ""
        @AppStorage(AppSettings.hasUsedPadKey) private var hasUsedPad = false
        @AppStorage(HIDSettings.advertisedNameKey) private var advertisedName = L10n.Bluetooth.advertisedName
        @StateObject private var link = MouseLink()
        @StateObject private var screen = ScreenKeeper()
        @StateObject private var shortcuts = ShortcutRunner()
        @State private var panel: Panel?
        @State private var typing = false

        private var isConnected: Bool {
            #if DEBUG
                if UserDefaults.standard.bool(forKey: "demoConnected") { return true }
            #endif
            return hid.isConnected
        }

        var body: some View {
            GeometryReader { geo in
                if geo.size.width > geo.size.height, !typing {
                    HStack(spacing: CinemaStyle.gap) {
                        pad
                        VStack(spacing: CinemaStyle.gap) {
                            header
                            Spacer(minLength: 0)
                            controls
                        }
                        .frame(width: min(geo.size.width * 0.42, 380))
                    }
                } else {
                    VStack(spacing: CinemaStyle.gap) {
                        header
                        pad
                        if typing {
                            CinemaTypingBar(hid: hid) { _setTyping(false) }
                        } else {
                            controls
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.black.ignoresSafeArea())
            .overlay(dimmer)
            .preferredColorScheme(.dark)
            .tint(CinemaStyle.accent)
            .sheet(item: $panel) { _sheet($0) }
            .onAppear {
                link.hid = hid
                screen.update(active: isConnected && scenePhase == .active)
                #if DEBUG
                    panel = UserDefaults.standard.string(forKey: "demoPanel").flatMap { Panel(rawValue: $0) }
                    typing = UserDefaults.standard.bool(forKey: "demoTyping")
                #endif
            }
            .onChange(of: scenePhase) { screen.update(active: isConnected && $0 == .active) }
            .onChange(of: hid.isConnected) { connected in
                screen.update(active: connected && scenePhase == .active)
                if connected { panel = nil }
            }
        }

        // MARK: header

        private var header: some View {
            HStack(spacing: 8) {
                Circle()
                    .fill(isConnected ? Color.green : Color.white.opacity(0.3))
                    .frame(width: 9, height: 9)
                statusText
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.white.opacity(0.75))
                    .lineLimit(1)
                Spacer()
                Button { panel = .settings } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.white.opacity(0.75))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(L10n.Tab.settings)
            }
            .padding(.leading, 6)
            .frame(height: 44)
        }

        private var statusText: Text {
            guard isConnected else { return Text(L10n.Cinema.disconnected) }
            let ids = Array(lowEnergy.connectedCentrals) + Array(central.connected)
            if let name = ids.lazy.compactMap({ names.name(for: $0) }).first { return Text(verbatim: name) }
            if let name = central.discovered.first(where: { central.connected.contains($0.id) && $0.isNamed })?.name {
                return Text(verbatim: name)
            }
            return Text(L10n.Cinema.connected)
        }

        // MARK: touchpad

        private var pad: some View {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous).fill(CinemaStyle.pad)
                if isConnected, !hasUsedPad, !typing {
                    hints.allowsHitTesting(false).transition(.opacity)
                }
                TouchpadView(
                    link: link,
                    moveSensitivity: pointerSpeed,
                    scrollSensitivity: scrollSpeed,
                    coasts: inertia,
                    onTouch: _padTouched
                )
                .accessibilityLabel(L10n.Settings.trackpad)
                if !isConnected { connectCard }
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(CinemaStyle.edge, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }

        private var hints: some View {
            VStack(alignment: .leading, spacing: 18) {
                hint("hand.point.up.left", L10n.Cinema.hintMove)
                hint("hand.tap", L10n.Cinema.hintTap)
                hint("arrow.left.and.right", L10n.Cinema.hintScroll)
                hint("hand.draw", L10n.Cinema.hintDrag)
            }
            .padding(24)
        }

        private func hint(_ icon: String, _ text: LocalizedStringKey) -> some View {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(CinemaStyle.accent)
                    .frame(width: 30)
                Text(text)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        private func _padTouched() {
            screen.touched()
            if isConnected, !hasUsedPad { withAnimation(.easeOut(duration: 0.4)) { hasUsedPad = true } }
        }

        // MARK: connecting

        @ViewBuilder
        private var connectCard: some View {
            switch lowEnergy.state {
            case .unauthorized:
                card(
                    "hand.raised.fill", L10n.Cinema.permissionTitle, Text(L10n.Cinema.permissionMessage),
                    L10n.DirectInput.openSettings
                ) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            case .poweredOff:
                card(
                    "antenna.radiowaves.left.and.right.slash", L10n.Setup.bluetoothOffTitle,
                    Text(L10n.Setup.bluetoothOffMessage), nil
                ) {}
            default:
                card(
                    "ipad", L10n.Cinema.connectTitle, Text(verbatim: L10n.Cinema.connectMessage(advertisedName)),
                    L10n.Cinema.findDevice
                ) { panel = .devices }
            }
        }

        private func card(
            _ icon: String, _ title: LocalizedStringKey, _ message: Text,
            _ action: LocalizedStringKey?, _ perform: @escaping () -> Void
        ) -> some View {
            VStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 44, weight: .light))
                    .foregroundColor(CinemaStyle.accent)
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.white)
                message
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let action {
                    Button(action: perform) {
                        Text(action)
                            .font(.body.weight(.semibold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 24)
                            .frame(minHeight: 48)
                            .background(Capsule().fill(CinemaStyle.accent))
                    }
                    .padding(.top, 4)
                }
            }
            .padding(24)
        }

        // MARK: buttons

        private var controls: some View {
            VStack(spacing: CinemaStyle.gap) {
                HStack(spacing: CinemaStyle.gap) {
                    CinemaButton(
                        icon: "gobackward.10", label: L10n.Cinema.skipBack,
                        onPress: { _skip(.leftArrow, .rewind) }, onRelease: {}
                    )
                    CinemaButton(
                        icon: "playpause.fill", label: L10n.Media.playPause, iconSize: 32,
                        fill: CinemaStyle.accent, tint: .black,
                        onPress: { _tap(.playPause) }, onRelease: {}
                    )
                    CinemaButton(
                        icon: "goforward.10", label: L10n.Cinema.skipForward,
                        onPress: { _skip(.rightArrow, .fastForward) }, onRelease: {}
                    )
                }
                .frame(height: 78)
                HStack(spacing: CinemaStyle.gap) {
                    CinemaButton(
                        icon: "speaker.minus.fill", label: L10n.Media.volumeDown,
                        onPress: { _consumer(ConsumerReport(key: .volumeDown)) }, onRelease: _consumerEnded
                    )
                    CinemaButton(
                        icon: "speaker.slash.fill", label: L10n.Media.mute,
                        onPress: { _tap(.mute) }, onRelease: {}
                    )
                    CinemaButton(
                        icon: "speaker.plus.fill", label: L10n.Media.volumeUp,
                        onPress: { _consumer(ConsumerReport(key: .volumeUp)) }, onRelease: _consumerEnded
                    )
                }
                .frame(height: 68)
                HStack(spacing: CinemaStyle.gap) {
                    CinemaButton(
                        icon: "chevron.backward", label: L10n.Remote.back, showsLabel: true,
                        onPress: _back, onRelease: {}
                    )
                    CinemaButton(
                        icon: "arrow.down.right.and.arrow.up.left", label: L10n.Cinema.shrink, showsLabel: true,
                        onPress: _shrink, onRelease: {}
                    )
                    CinemaButton(
                        icon: "keyboard", label: L10n.Cinema.type, showsLabel: true,
                        onPress: {}, onRelease: { _setTyping(true) }
                    )
                }
                .frame(height: 68)
                HomeBar(label: L10n.Remote.home, onPress: _home)
            }
        }

        private func _skip(_ key: Keycode, _ media: ConsumerKey) {
            screen.touched()
            switch skipMode {
            case .arrows: shortcuts.run(.key(key), on: hid)
            case .media: shortcuts.run(.consumer(ConsumerReport(key: media)), on: hid)
            }
        }

        private var actions: RemoteActions {
            RemoteActions(hid: hid, shortcuts: shortcuts, link: link, backSpot: backSpot, windowSpot: windowSpot)
        }

        private func _back() {
            screen.touched()
            if backMode == .taught, backSpot.isEmpty { panel = .teachBack } else { actions.back(backMode) }
        }

        private func _home() {
            screen.touched()
            actions.home(homeMode)
        }

        private func _shrink() {
            screen.touched()
            if windowMode == .taught, windowSpot.isEmpty { panel = .teachWindow } else { actions.window(windowMode) }
        }

        private func _tap(_ key: ConsumerKey) {
            screen.touched()
            shortcuts.run(.consumer(ConsumerReport(key: key)), on: hid)
        }

        private func _consumer(_ report: ConsumerReport) {
            screen.touched()
            hid.sendConsumer(report)
        }

        private func _consumerEnded() {
            hid.sendConsumer(.zero)
        }

        private func _setTyping(_ on: Bool) {
            screen.touched()
            withAnimation(.easeInOut(duration: 0.25)) { typing = on }
        }

        // MARK: screen

        private var dimmer: some View {
            Color.black
                .opacity(screen.isDimmed ? 0.8 : 0)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .animation(.easeInOut(duration: screen.isDimmed ? 1.5 : 0.15), value: screen.isDimmed)
        }

        private func _teach(_ title: LocalizedStringKey, _ spot: Binding<String>) -> some View {
            NavigationView {
                TeachSpotView(title: title, spot: spot) { panel = nil }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(L10n.Action.cancel) { panel = nil }
                        }
                    }
            }
            .navigationViewStyle(.stack)
            .tint(CinemaStyle.accent)
            .interactiveDismissDisabled()
        }

        @ViewBuilder
        private func _sheet(_ panel: Panel) -> some View {
            switch panel {
            case .settings:
                CinemaSettingsView { self.panel = nil }
            case .teachBack:
                _teach(L10n.Cinema.teachBack, $backSpot)
            case .teachWindow:
                _teach(L10n.Cinema.teachWindow, $windowSpot)
            case .devices:
                NavigationView {
                    DeviceListView()
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(L10n.Action.done) { self.panel = nil }
                            }
                        }
                }
                .navigationViewStyle(.stack)
                .tint(CinemaStyle.accent)
            }
        }
    }

    /// a long centered bar at the bottom, where the iPad has its own
    struct HomeBar: View {
        let label: LocalizedStringKey
        let onPress: () -> Void
        @State private var pressed = false

        var body: some View {
            HStack(spacing: 10) {
                Image(systemName: "house.fill").font(.system(size: 18, weight: .semibold))
                Text(label).font(.subheadline.weight(.semibold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: 260)
            .frame(height: 52)
            .background(Capsule().fill(pressed ? Color.white.opacity(0.32) : Color.white.opacity(0.18)))
            .scaleEffect(pressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: pressed)
            .contentShape(Capsule())
            .modifier(PressGesture(onPress: onPress, onRelease: {}, pressed: $pressed))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onPress() }
        }
    }

    struct CinemaButton: View {
        let icon: String
        let label: LocalizedStringKey
        var showsLabel = false
        var iconSize: CGFloat = 24
        var fill = CinemaStyle.button
        var tint = Color.white
        let onPress: () -> Void
        let onRelease: () -> Void
        @State private var pressed = false

        var body: some View {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(fill)
                if pressed {
                    RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white.opacity(0.18))
                }
                VStack(spacing: 4) {
                    Image(systemName: icon)
                        .font(.system(size: showsLabel ? 20 : iconSize, weight: .semibold))
                        .frame(height: showsLabel ? 24 : nil)
                    if showsLabel {
                        Text(label).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                .foregroundColor(tint)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .scaleEffect(pressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.12), value: pressed)
            .contentShape(Rectangle())
            .modifier(PressGesture(onPress: onPress, onRelease: onRelease, pressed: $pressed))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onPress(); onRelease() }
        }
    }

    /// keeps the phone awake while it is a remote, and dark while nobody touches it
    @MainActor
    final class ScreenKeeper: ObservableObject {
        private static let dimAfter: UInt64 = 25_000_000_000
        /// past this the phone may lock as usual, to spare the battery during a film
        private static let sleepAfter: UInt64 = 300_000_000_000

        @Published private(set) var isDimmed = false

        private var active = false
        private var timer: Task<Void, Never>?

        func update(active: Bool) {
            self.active = active
            touched()
        }

        func touched() {
            timer?.cancel()
            timer = nil
            if isDimmed { isDimmed = false }
            UIApplication.shared.isIdleTimerDisabled = active
            guard active else { return }
            timer = Task { [weak self] in
                try? await Task.sleep(nanoseconds: Self.dimAfter)
                guard !Task.isCancelled else { return }
                self?.isDimmed = true
                try? await Task.sleep(nanoseconds: Self.sleepAfter)
                guard !Task.isCancelled else { return }
                UIApplication.shared.isIdleTimerDisabled = false
            }
        }
    }
#endif
