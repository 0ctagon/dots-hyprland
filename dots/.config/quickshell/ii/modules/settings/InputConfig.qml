import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Values are read live from Hyprland and written to
// ~/.config/hypr/hyprland/shellOverrides/main.lua, which wins over general.lua.
ContentPage {
    forceWidth: true

    ContentSection {
        icon: "keyboard"
        title: Translation.tr("Keyboard")

        HyprOptionText {
            optionKey: "input:kb_layout"
            icon: "language"
            text: Translation.tr("Layout")
            placeholderText: Translation.tr("e.g. us, jp, us,fr")
        }
        HyprOptionText {
            optionKey: "input:kb_variant"
            icon: "keyboard_alt"
            text: Translation.tr("Variant")
            placeholderText: Translation.tr("e.g. intl, dvorak")
        }
        HyprOptionText {
            optionKey: "input:kb_options"
            icon: "keyboard_command_key"
            text: Translation.tr("Options")
            placeholderText: Translation.tr("e.g. caps:escape")
        }
        HyprOptionSpinBox {
            optionKey: "input:repeat_delay"
            icon: "keyboard_return"
            text: Translation.tr("Repeat delay (ms)")
            from: 100
            to: 1000
            stepSize: 25
        }
        HyprOptionSpinBox {
            optionKey: "input:repeat_rate"
            icon: "speed"
            text: Translation.tr("Repeat rate (per second)")
            from: 10
            to: 100
            stepSize: 5
        }
        HyprOptionSwitch {
            optionKey: "input:numlock_by_default"
            buttonIcon: "pin"
            text: Translation.tr("Numlock on at startup")
        }

        ContentSubsection {
            title: Translation.tr("Focus follows mouse")
            HyprOptionSelection {
                optionKey: "input:follow_mouse"
                options: [
                    {
                        displayName: Translation.tr("Off"),
                        icon: "block",
                        value: 0
                    },
                    {
                        displayName: Translation.tr("Always"),
                        icon: "open_with",
                        value: 1
                    },
                    {
                        displayName: Translation.tr("Loose"),
                        icon: "drag_pan",
                        value: 2
                    },
                    {
                        displayName: Translation.tr("Keyboard only"),
                        icon: "ads_click",
                        value: 3
                    }
                ]
            }
        }
    }

    ContentSection {
        icon: "mouse"
        title: Translation.tr("Mouse")

        HyprOptionSpinBox {
            optionKey: "input:sensitivity"
            icon: "speed"
            text: Translation.tr("Pointer speed (-10 to 10)")
            factor: 10
            from: -10
            to: 10
            stepSize: 1
        }
        HyprOptionSwitch {
            optionKey: "input:force_no_accel"
            buttonIcon: "trending_flat"
            text: Translation.tr("Disable acceleration (raw input)")
        }
        HyprOptionSwitch {
            optionKey: "input:left_handed"
            buttonIcon: "front_hand"
            text: Translation.tr("Left-handed buttons")
        }
        HyprOptionSwitch {
            optionKey: "misc:middle_click_paste"
            buttonIcon: "content_paste"
            text: Translation.tr("Middle click pastes")
        }

        ContentSubsection {
            title: Translation.tr("Acceleration profile")
            HyprOptionSelection {
                optionKey: "input:accel_profile"
                options: [
                    {
                        displayName: Translation.tr("Default"),
                        icon: "settings_backup_restore",
                        value: ""
                    },
                    {
                        displayName: Translation.tr("Flat"),
                        icon: "horizontal_rule",
                        value: "flat"
                    },
                    {
                        displayName: Translation.tr("Adaptive"),
                        icon: "show_chart",
                        value: "adaptive"
                    }
                ]
            }
        }
    }

    ContentSection {
        icon: "trackpad_input"
        title: Translation.tr("Touchpad")

        HyprOptionSwitch {
            optionKey: "input:touchpad:natural_scroll"
            buttonIcon: "swap_vert"
            text: Translation.tr("Natural scrolling")
        }
        HyprOptionSpinBox {
            optionKey: "input:touchpad:scroll_factor"
            icon: "swipe"
            text: Translation.tr("Scroll speed (x0.1)")
            factor: 10
            from: 1
            to: 30
            stepSize: 1
        }
        HyprOptionSwitch {
            optionKey: "input:touchpad:disable_while_typing"
            buttonIcon: "keyboard_hide"
            text: Translation.tr("Disable while typing")
        }
        HyprOptionSwitch {
            optionKey: "input:touchpad:tap-to-click"
            buttonIcon: "touch_app"
            text: Translation.tr("Tap to click")
        }
        HyprOptionSwitch {
            optionKey: "input:touchpad:tap-and-drag"
            buttonIcon: "drag_pan"
            text: Translation.tr("Tap and drag")
        }
        HyprOptionSwitch {
            optionKey: "input:touchpad:clickfinger_behavior"
            buttonIcon: "ads_click"
            text: Translation.tr("Right/middle click with 2/3 fingers")
            StyledToolTip {
                text: Translation.tr("When off, the click button depends on where you press the pad")
            }
        }
        HyprOptionSwitch {
            optionKey: "input:touchpad:middle_button_emulation"
            buttonIcon: "mouse"
            text: Translation.tr("Middle click by pressing left and right together")
        }
    }
}
