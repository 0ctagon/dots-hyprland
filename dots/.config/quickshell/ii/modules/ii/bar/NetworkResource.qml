import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

// Like Resource, but the text shows download/upload speed stacked instead of a percentage
Item {
    id: root
    property string iconName: "import_export"
    property bool shown: true
    clip: true
    visible: width > 0 && height > 0
    implicitWidth: resourceRowLayout.x < 0 ? 0 : resourceRowLayout.implicitWidth
    implicitHeight: Appearance.sizes.barHeight

    component SpeedLine: RowLayout {
        id: speedLine
        required property string arrow
        required property real speed
        spacing: 0

        MaterialSymbol {
            Layout.alignment: Qt.AlignVCenter
            text: speedLine.arrow
            iconSize: Appearance.font.pixelSize.smallest
            color: Appearance.colors.colOnLayer1
        }
        Item {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: speedTextMetrics.width
            implicitHeight: speedText.implicitHeight

            StyledText {
                id: speedText
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                color: Appearance.colors.colOnLayer1
                font.pixelSize: Appearance.font.pixelSize.smallest
                text: NetworkUsage.available ? NetworkUsage.formatSpeedCompact(speedLine.speed) : "--"
            }
        }
    }

    TextMetrics {
        id: speedTextMetrics
        text: "888K"
        font.pixelSize: Appearance.font.pixelSize.smallest
        font.family: Appearance.font.family.main
    }

    RowLayout {
        id: resourceRowLayout
        spacing: 2
        x: shown ? 0 : -resourceRowLayout.width
        anchors.verticalCenter: parent.verticalCenter

        ClippedFilledCircularProgress {
            id: resourceCircProg
            Layout.alignment: Qt.AlignVCenter
            lineWidth: Appearance.rounding.unsharpen
            value: NetworkUsage.usagePercentage
            implicitSize: 20
            colPrimary: Appearance.colors.colOnSecondaryContainer
            accountForLightBleeding: true
            enableAnimation: false

            Item {
                anchors.centerIn: parent
                width: resourceCircProg.implicitSize
                height: resourceCircProg.implicitSize

                MaterialSymbol {
                    anchors.centerIn: parent
                    font.weight: Font.DemiBold
                    fill: 1
                    text: NetworkUsage.available ? root.iconName : "signal_disconnected"
                    iconSize: Appearance.font.pixelSize.normal
                    color: Appearance.m3colors.m3onSecondaryContainer
                }
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: -4

            SpeedLine {
                arrow: "arrow_downward"
                speed: NetworkUsage.downloadSpeed
            }
            SpeedLine {
                arrow: "arrow_upward"
                speed: NetworkUsage.uploadSpeed
            }
        }

        Behavior on x {
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }
    }

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Appearance.animation.elementMove.duration
            easing.type: Appearance.animation.elementMove.type
            easing.bezierCurve: Appearance.animation.elementMove.bezierCurve
        }
    }
}
