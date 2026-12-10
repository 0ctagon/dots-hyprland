import qs
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Item {
    id: root
    property bool borderless: Config.options.bar.borderless
    implicitWidth: rowLayout.implicitWidth + rowLayout.spacing * 2
    implicitHeight: rowLayout.implicitHeight

    RowLayout {
        id: rowLayout

        spacing: 4
        anchors.centerIn: parent

        Loader {
            active: Config.options.bar.utilButtons.showScreenSnip
            visible: Config.options.bar.utilButtons.showScreenSnip
            sourceComponent: CircleUtilButton {
                Layout.alignment: Qt.AlignVCenter
                onClicked: Quickshell.execDetached(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "region", "screenshot"]);
                Item {
                    implicitWidth: utilCircle.implicitWidth
                    implicitHeight: utilCircle.implicitHeight
                    BarCircle {
                        id: utilCircle
                        anchors.centerIn: parent
                        icon: "screenshot_region"
                    }
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showScreenRecord
            visible: Config.options.bar.utilButtons.showScreenRecord
            sourceComponent: CircleUtilButton {
                Layout.alignment: Qt.AlignVCenter
                onClicked: Quickshell.execDetached([Directories.recordScriptPath])
                Item {
                    implicitWidth: utilCircle.implicitWidth
                    implicitHeight: utilCircle.implicitHeight
                    BarCircle {
                        id: utilCircle
                        anchors.centerIn: parent
                        icon: "videocam"
                    }
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showColorPicker
            visible: Config.options.bar.utilButtons.showColorPicker
            sourceComponent: CircleUtilButton {
                Layout.alignment: Qt.AlignVCenter
                onClicked: Quickshell.execDetached(["hyprpicker", "-a"])
                Item {
                    implicitWidth: utilCircle.implicitWidth
                    implicitHeight: utilCircle.implicitHeight
                    BarCircle {
                        id: utilCircle
                        anchors.centerIn: parent
                        icon: "colorize"
                    }
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showKeyboardToggle
            visible: Config.options.bar.utilButtons.showKeyboardToggle
            sourceComponent: CircleUtilButton {
                Layout.alignment: Qt.AlignVCenter
                onClicked: GlobalStates.oskOpen = !GlobalStates.oskOpen
                Item {
                    implicitWidth: utilCircle.implicitWidth
                    implicitHeight: utilCircle.implicitHeight
                    BarCircle {
                        id: utilCircle
                        anchors.centerIn: parent
                        icon: "keyboard"
                        value: GlobalStates.oskOpen ? 1 : 0
                    }
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showMicToggle
            visible: Config.options.bar.utilButtons.showMicToggle
            sourceComponent: CircleUtilButton {
                Layout.alignment: Qt.AlignVCenter
                onClicked: Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_SOURCE@", "toggle"])
                Item {
                    implicitWidth: utilCircle.implicitWidth
                    implicitHeight: utilCircle.implicitHeight
                    BarCircle {
                        id: utilCircle
                        anchors.centerIn: parent
                        icon: Pipewire.defaultAudioSource?.audio?.muted ? "mic_off" : "mic"
                        value: Pipewire.defaultAudioSource?.audio?.muted ? 0 : 1
                    }
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showDarkModeToggle
            visible: Config.options.bar.utilButtons.showDarkModeToggle
            sourceComponent: CircleUtilButton {
                Layout.alignment: Qt.AlignVCenter
                onClicked: event => {
                    if (Appearance.m3colors.darkmode) {
                        Quickshell.execDetached(["bash", "-c", `${Directories.wallpaperSwitchScriptPath} --mode light --noswitch`])
                    } else {
                        Quickshell.execDetached(["bash", "-c", `${Directories.wallpaperSwitchScriptPath} --mode dark --noswitch`])
                    }
                }
                Item {
                    implicitWidth: utilCircle.implicitWidth
                    implicitHeight: utilCircle.implicitHeight
                    BarCircle {
                        id: utilCircle
                        anchors.centerIn: parent
                        icon: Appearance.m3colors.darkmode ? "light_mode" : "dark_mode"
                    }
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showPerformanceProfileToggle
            visible: Config.options.bar.utilButtons.showPerformanceProfileToggle
            sourceComponent: CircleUtilButton {
                Layout.alignment: Qt.AlignVCenter
                onClicked: event => {
                    if (PowerProfiles.hasPerformanceProfile) {
                        switch(PowerProfiles.profile) {
                            case PowerProfile.PowerSaver: PowerProfiles.profile = PowerProfile.Balanced
                            break;
                            case PowerProfile.Balanced: PowerProfiles.profile = PowerProfile.Performance
                            break;
                            case PowerProfile.Performance: PowerProfiles.profile = PowerProfile.PowerSaver
                            break;
                        }
                    } else {
                        PowerProfiles.profile = PowerProfiles.profile == PowerProfile.Balanced ? PowerProfile.PowerSaver : PowerProfile.Balanced
                    }
                }
                Item {
                    implicitWidth: utilCircle.implicitWidth
                    implicitHeight: utilCircle.implicitHeight
                    BarCircle {
                        id: utilCircle
                        anchors.centerIn: parent
                        icon: switch(PowerProfiles.profile) {
                            case PowerProfile.PowerSaver: return "energy_savings_leaf"
                            case PowerProfile.Balanced: return "airwave"
                            case PowerProfile.Performance: return "local_fire_department"
                        }
                        color: switch(PowerProfiles.profile) {
                            case PowerProfile.PowerSaver: return "#a5e8a0"
                            case PowerProfile.Performance: return "#ffa59b"
                            default: return Appearance.colors.colOnSecondaryContainer
                        }
                    }
                }
            }
        }
    }
}
