import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

/**
 * Settings row with -/+ buttons that step through a fixed list of options,
 * styled like StyledSpinBox. Options: [{ display: string, value: any }].
 */
RowLayout {
    id: root
    property string text: ""
    property string icon: ""
    property var options: []
    property int currentIndex: 0

    property real baseHeight: 35
    property real radius: Appearance.rounding.small
    property real innerButtonRadius: Appearance.rounding.unsharpen

    signal selected(var newValue)

    spacing: 10
    Layout.leftMargin: 8
    Layout.rightMargin: 8

    function step(delta) {
        const next = Math.max(0, Math.min(root.options.length - 1, root.currentIndex + delta));
        if (next !== root.currentIndex)
            root.selected(root.options[next].value);
    }

    OptionalMaterialSymbol {
        icon: root.icon
        opacity: root.enabled ? 1 : 0.4
    }
    StyledText {
        Layout.fillWidth: true
        text: root.text
        color: Appearance.colors.colOnSecondaryContainer
        opacity: root.enabled ? 1 : 0.4
    }

    component StepButton: Rectangle {
        id: stepButton
        required property int delta
        required property string symbol
        readonly property bool canStep: root.enabled && (delta < 0 ? root.currentIndex > 0 : root.currentIndex < root.options.length - 1)
        implicitHeight: root.baseHeight
        implicitWidth: root.baseHeight
        opacity: canStep ? 1 : 0.4
        color: mouseArea.pressed ? Appearance.colors.colLayer2Active : //
            mouseArea.containsMouse ? Appearance.colors.colLayer2Hover : //
            ColorUtils.transparentize(Appearance.colors.colLayer2)
        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }
        MaterialSymbol {
            anchors.centerIn: parent
            text: stepButton.symbol
            iconSize: 20
            color: Appearance.colors.colOnLayer2
        }
        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: stepButton.canStep
            onClicked: root.step(stepButton.delta)
        }
    }

    Rectangle {
        color: Appearance.colors.colLayer2
        radius: root.radius
        implicitHeight: root.baseHeight
        implicitWidth: stepRow.implicitWidth
        opacity: root.enabled ? 1 : 0.4

        RowLayout {
            id: stepRow
            anchors.fill: parent
            spacing: 0

            StepButton {
                delta: -1
                symbol: "remove"
                topLeftRadius: root.radius
                bottomLeftRadius: root.radius
                topRightRadius: root.innerButtonRadius
                bottomRightRadius: root.innerButtonRadius
            }
            StyledText {
                Layout.preferredWidth: Math.max(implicitWidth, 64)
                horizontalAlignment: Text.AlignHCenter
                text: root.options[root.currentIndex]?.display ?? ""
                color: Appearance.colors.colOnLayer2
                font.family: Appearance.font.family.numbers
                font.variableAxes: Appearance.font.variableAxes.numbers
                font.pixelSize: Appearance.font.pixelSize.small
            }
            StepButton {
                delta: 1
                symbol: "add"
                topRightRadius: root.radius
                bottomRightRadius: root.radius
                topLeftRadius: root.innerButtonRadius
                bottomLeftRadius: root.innerButtonRadius
            }
        }
    }
}
