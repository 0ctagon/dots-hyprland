import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

MouseArea {
    id: root
    property bool borderless: Config.options.bar.borderless
    readonly property var chargeState: Battery.chargeState
    readonly property bool isCharging: Battery.isCharging
    readonly property bool isPluggedIn: Battery.isPluggedIn
    readonly property real percentage: Battery.percentage
    readonly property bool isLow: percentage <= Config.options.battery.low / 100

    implicitWidth: rowLayout.implicitWidth
    implicitHeight: Appearance.sizes.barHeight

    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    RowLayout {
        id: rowLayout
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        BarCircle { // Always full: the icon shows the level
            id: batteryCircle
            Layout.alignment: Qt.AlignVCenter
            icon: {
                if (root.isCharging) return "bolt"; // Filled by the mask below
                const level = Math.round(root.percentage * 7);
                return level >= 7 ? "battery_full" : `battery_${level}_bar`;
            }
            color: (root.isLow && !root.isCharging) ? Appearance.colors.colError : Appearance.colors.colOnSecondaryContainer

            Item {
                id: iconMask
                readonly property real iconHeight: 14 // Visible part, centered in the circle
                anchors.centerIn: parent
                width: batteryCircle.implicitSize
                height: batteryCircle.implicitSize

                Repeater { // When charging, a faint bolt under one that fills up from the bottom
                    model: root.isCharging ? 2 : 1
                    delegate: Item {
                        required property int index
                        readonly property bool faint: root.isCharging && index === 0
                        anchors {
                            left: iconMask.left
                            right: iconMask.right
                            bottom: iconMask.bottom
                        }
                        height: index === 0 ? iconMask.height : (iconMask.height - iconMask.iconHeight) / 2 + iconMask.iconHeight * root.percentage
                        clip: true

                        MaterialSymbol {
                            x: (iconMask.width - width) / 2
                            y: (iconMask.height - height) / 2 - (iconMask.height - parent.height)
                            opacity: parent.faint ? 0.3 : 1
                            font.weight: Font.DemiBold
                            fill: 1
                            text: batteryCircle.icon
                            iconSize: Appearance.font.pixelSize.normal
                        }
                    }
                }
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer1
            text: Math.round(root.percentage * 100)
        }
    }

    BatteryPopup {
        id: batteryPopup
        hoverTarget: root
    }
}
