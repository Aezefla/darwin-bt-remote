import Foundation
import SwiftUI

extension L10n {
    enum Cinema {
        static var windowMini: LocalizedStringKey {
            "cinema.window_mini"
        }

        static var taughtSpot: LocalizedStringKey {
            "cinema.taught_spot"
        }

        static var teachBack: LocalizedStringKey {
            "cinema.teach_back"
        }

        static var teachWindow: LocalizedStringKey {
            "cinema.teach_window"
        }

        static var teachStep1: LocalizedStringKey {
            "cinema.teach_step1"
        }

        static var teachStep2: LocalizedStringKey {
            "cinema.teach_step2"
        }

        static var teachStep3: LocalizedStringKey {
            "cinema.teach_step3"
        }

        static var teachRestart: LocalizedStringKey {
            "cinema.teach_restart"
        }

        static var teachSave: LocalizedStringKey {
            "cinema.teach_save"
        }

        static var homeButton: LocalizedStringKey {
            "cinema.home_button"
        }

        static var windowSwitcher: LocalizedStringKey {
            "cinema.window_switcher"
        }

        static var testHint: LocalizedStringKey {
            "cinema.test_hint"
        }

        static var shrink: LocalizedStringKey {
            "cinema.shrink"
        }

        static var windowShrink: LocalizedStringKey {
            "cinema.window_shrink"
        }

        static var windowMinimize: LocalizedStringKey {
            "cinema.window_minimize"
        }

        static var connected: LocalizedStringKey {
            "cinema.connected"
        }

        static var disconnected: LocalizedStringKey {
            "cinema.disconnected"
        }

        static var connectTitle: LocalizedStringKey {
            "cinema.connect_title"
        }

        static func connectMessage(_ name: String) -> String {
            String.localizedStringWithFormat(String(localized: "cinema.connect_message"), name)
        }

        static var findDevice: LocalizedStringKey {
            "cinema.find_device"
        }

        static var permissionTitle: LocalizedStringKey {
            "cinema.permission_title"
        }

        static var permissionMessage: LocalizedStringKey {
            "cinema.permission_message"
        }

        static var hintMove: LocalizedStringKey {
            "cinema.hint_move"
        }

        static var hintTap: LocalizedStringKey {
            "cinema.hint_tap"
        }

        static var hintScroll: LocalizedStringKey {
            "cinema.hint_scroll"
        }

        static var hintDrag: LocalizedStringKey {
            "cinema.hint_drag"
        }

        static var skipBack: LocalizedStringKey {
            "cinema.skip_back"
        }

        static var skipForward: LocalizedStringKey {
            "cinema.skip_forward"
        }

        static var type: LocalizedStringKey {
            "cinema.type"
        }

        static var typePrompt: LocalizedStringKey {
            "cinema.type_prompt"
        }

        static var howToConnect: LocalizedStringKey {
            "cinema.how_to_connect"
        }

        static var inertia: LocalizedStringKey {
            "cinema.inertia"
        }

        static var showHints: LocalizedStringKey {
            "cinema.show_hints"
        }

        static var buttons: LocalizedStringKey {
            "cinema.buttons"
        }

        static var buttonsHint: LocalizedStringKey {
            "cinema.buttons_hint"
        }

        static var skipButtons: LocalizedStringKey {
            "cinema.skip_buttons"
        }

        static var skipArrows: LocalizedStringKey {
            "cinema.skip_arrows"
        }

        static var skipMedia: LocalizedStringKey {
            "cinema.skip_media"
        }

        static var backButton: LocalizedStringKey {
            "cinema.back_button"
        }

        static var backEscape: LocalizedStringKey {
            "cinema.back_escape"
        }

        static var backNavigation: LocalizedStringKey {
            "cinema.back_navigation"
        }

        static var advanced: LocalizedStringKey {
            "cinema.advanced"
        }

        static var advancedHint: LocalizedStringKey {
            "cinema.advanced_hint"
        }
    }
}
