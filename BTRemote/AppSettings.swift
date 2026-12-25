import Foundation

enum AppSettings {
    static let touchpadSensitivityKey = "touchpadSensitivity"
    static let scrollSensitivityKey = "scrollSensitivity"
    static let autoAdvertiseKey = "autoAdvertise"
    static let deviceNamesKey = "deviceNames"
    static let hasSeenWelcomeKey = "hasSeenWelcome"
    static let liveTypingKey = "liveTyping"
    static let remoteModeKey = "remoteMode"
    static let transportKey = "transport"
    static let scrollInertiaKey = "scrollInertia"
    static let skipModeKey = "skipMode"
    static let backModeKey = "backStyle"
    static let backSpotKey = "backSpot"
    static let windowSpotKey = "windowSpot"
    static let homeModeKey = "homeAction"
    static let windowModeKey = "windowStyle"
    static let hasUsedPadKey = "hasUsedPad"

    static let maxAdvertisedNameLength = 26

    static let repoURL = URL(string: "https://github.com/jqssun/darwin-bt-remote")!
    static let instructionsURL = URL(string: "https://github.com/jqssun/darwin-bt-remote/blob/main/README.md")!

    static let defaultPointerSensitivity = 5.0
    static let pointerSensitivityRange = 0.5 ... 10.0
    static let defaultScrollSensitivity = 1.0
    static let scrollSensitivityRange = 0.5 ... 3.0
}
