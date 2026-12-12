pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.models
import qs.modules.common.widgets

/**
 * Page switcher styled like the bar's workspace indicator: occupied pages get a merged
 * background pill and a big dot, empty ones a small dot, and the active page gets a
 * sliding pill with a notepad icon.
 */
MouseArea {
    id: root

    required property int count
    required property int currentIndex
    required property var occupied // list of bool, one per page
    signal pageSelected(int index)

    property real cellSize: 22
    property real activeMargin: 2
    readonly property real activeSize: cellSize - activeMargin * 2

    implicitWidth: cellSize * count
    implicitHeight: cellSize

    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    readonly property int hoverIndex: Math.max(0, Math.min(count - 1, Math.floor(mouseX / cellSize)))
    onClicked: root.pageSelected(root.hoverIndex)
    onWheel: event => {
        const step = event.angleDelta.y < 0 ? 1 : -1;
        root.pageSelected((root.currentIndex + step + root.count) % root.count);
    }

    // Occupied backgrounds: stretch towards occupied neighbours so runs merge into one pill
    Repeater {
        model: root.count
        delegate: Item {
            id: bg
            required property int index
            readonly property bool current: root.occupied[index] ?? false
            readonly property bool previous: index > 0 && (root.occupied[index - 1] ?? false)
            readonly property bool next: index < root.count - 1 && (root.occupied[index + 1] ?? false)
            x: index * root.cellSize
            width: root.cellSize
            height: root.cellSize

            Pill {
                anchors.verticalCenter: parent.verticalCenter
                property real length: root.cellSize * (1 + 0.5 * bg.previous + 0.5 * bg.next) * bg.current
                property real offset: (!bg.current ? 0.5 : -0.5 * bg.previous) * root.cellSize
                x: offset
                width: length
                height: root.cellSize * bg.current
                color: Appearance.colors.colSecondaryContainer

                Behavior on length {
                    animation: Appearance.animation.elementMoveSmall.numberAnimation.createObject(this)
                }
                Behavior on offset {
                    animation: Appearance.animation.elementMoveSmall.numberAnimation.createObject(this)
                }
                Behavior on height {
                    animation: Appearance.animation.elementMoveSmall.numberAnimation.createObject(this)
                }
            }
        }
    }

    // Active indicator, with the bar's trailing stretch animation
    AnimatedTabIndexPair {
        id: idxPair
        index: root.currentIndex
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: Math.min(idxPair.idx1, idxPair.idx2) * root.cellSize + root.activeMargin
        width: Math.abs(idxPair.idx1 - idxPair.idx2) * root.cellSize + root.activeSize
        height: root.activeSize
        radius: height / 2
        color: Appearance.colors.colPrimary
    }

    // Hover highlight
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: root.hoverIndex * root.cellSize + root.activeMargin
        width: root.activeSize
        height: root.activeSize
        radius: height / 2
        color: Appearance.colors.colOnLayer1
        opacity: root.containsMouse ? (root.pressed ? 0.2 : 0.1) : 0
        Behavior on opacity {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
    }

    // Dots, and a notepad icon on the active pill
    Repeater {
        model: root.count
        delegate: Item {
            id: cell
            required property int index
            readonly property bool active: index === root.currentIndex
            readonly property bool used: root.occupied[index] ?? false
            x: index * root.cellSize
            width: root.cellSize
            height: root.cellSize

            Circle {
                anchors.centerIn: parent
                diameter: root.cellSize * (cell.used ? 0.32 : 0.18)
                color: cell.used ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1Inactive
                opacity: cell.active ? 0 : 1
                Behavior on diameter {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
                Behavior on opacity {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }
            MaterialSymbol {
                anchors.centerIn: parent
                text: "edit_note"
                iconSize: root.cellSize * 0.65
                color: Appearance.colors.colOnPrimary
                opacity: cell.active ? 1 : 0
                Behavior on opacity {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }
        }
    }
}
