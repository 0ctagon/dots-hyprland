import QtQuick

/**
 * Corner hit celebration for the bounce screensaver: a flash, shockwave rings and confetti
 * from the hit corner. The rainbow frame on the edges is the corner's mark.
 * Fills its parent and destroys itself when done.
 */
Item {
    id: root

    // The corner that was hit, in this item's coordinates
    required property real cornerX
    required property real cornerY

    readonly property real diagonal: Math.hypot(width, height)
    // Direction pointing from the corner into the screen, in degrees (screen y points down)
    readonly property real inward: Math.atan2(cornerY > height / 2 ? -1 : 1, cornerX > width / 2 ? -1 : 1) * 180 / Math.PI

    property real time: 0 // Seconds since the hit, drives the confetti

    anchors.fill: parent

    // White pop
    Rectangle {
        id: flash
        anchors.fill: parent
        color: "white"
        opacity: 0
    }

    // Shockwave rings, each a different color, chasing the frame's reveal
    Repeater {
        model: ["#ff3b5c", "#f4ff3b", "#2ed8ff", "#a24bff"]
        delegate: Rectangle {
            id: ring
            required property string modelData
            required property int index
            property real r: 0
            x: root.cornerX - r
            y: root.cornerY - r
            width: r * 2
            height: r * 2
            radius: r
            color: "transparent"
            border.color: modelData
            border.width: 10
            opacity: 0
            SequentialAnimation {
                running: true
                PauseAnimation {
                    duration: ring.index * 110
                }
                PropertyAction {
                    target: ring
                    property: "opacity"
                    value: 1
                }
                ParallelAnimation {
                    NumberAnimation {
                        target: ring
                        property: "r"
                        from: 0
                        to: root.diagonal * 0.75
                        duration: 1100
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: ring
                        property: "opacity"
                        to: 0
                        duration: 1100
                        easing.type: Easing.InQuad
                    }
                }
            }
        }
    }

    // Confetti thrown from the corner into the screen, falling under gravity
    Repeater {
        model: 90
        delegate: Rectangle {
            readonly property real angle: (root.inward + (Math.random() - 0.5) * 80) * Math.PI / 180
            readonly property real speed: 500 + Math.random() * 1300
            readonly property real spinRate: (Math.random() - 0.5) * 1440
            readonly property real lifetime: 1.4 + Math.random() * 0.9
            readonly property real t: Math.min(root.time, lifetime)
            x: root.cornerX + Math.cos(angle) * speed * t - width / 2
            y: root.cornerY + Math.sin(angle) * speed * t + 900 * t * t - height / 2
            width: 8 + Math.random() * 12
            height: 5 + Math.random() * 6
            radius: Math.random() < 0.3 ? height / 2 : 1
            rotation: spinRate * t
            color: Qt.hsva(Math.random(), 0.75, 1, 1)
            opacity: root.time >= lifetime ? 0 : Math.min(1, (lifetime - t) / 0.4)
        }
    }

    SequentialAnimation {
        running: true
        ParallelAnimation {
            NumberAnimation {
                target: flash
                property: "opacity"
                from: 0.35
                to: 0
                duration: 400
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: root
                property: "time"
                from: 0
                to: 2.6
                duration: 2600
            }
        }
        ScriptAction {
            script: root.destroy()
        }
    }
}
