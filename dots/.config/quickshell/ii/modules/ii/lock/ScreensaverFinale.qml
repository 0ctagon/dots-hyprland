import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.modules.common.widgets

/**
 * Bounce screensaver finale, for when the cat has hit all four corners.
 * play() blows a rainbow frame out of every edge, fires all four corner bursts and sends a
 * storm of music notes up the screen. Once won, a thin rainbow frame keeps turning around the
 * screen; gradientAngle() and colorAt() give its color in any direction, to paint things
 * to match.
 * Fills its parent.
 */
Item {
    id: root

    // All four corners are marked: the frame stays
    property bool won: false
    required property list<color> colors

    readonly property real restThickness: 6
    property real thickness: restThickness
    // Set by the parent, shared with the corner marks
    property real spin: 0
    property real boost: 0 // Extra spin while playing
    property bool playing: false
    property real time: 0 // Seconds since play(), drives the notes

    anchors.fill: parent

    // Where the direction of (x, y) from the screen's center falls in the frame's gradient,
    // in degrees. Same as the ConicalGradient: positions run counter-clockwise from its angle
    function gradientAngle(x, y) {
        return Math.atan2(height / 2 - y, x - width / 2) * 180 / Math.PI - spin - boost;
    }
    // The frame's color at a gradient angle
    function colorAt(angle) {
        const t = ((angle % 360) + 360) % 360 / 360 * colors.length;
        const i = Math.floor(t) % colors.length;
        const f = t - Math.floor(t);
        const a = colors[i], b = colors[(i + 1) % colors.length];
        return Qt.rgba(a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f, a.b + (b.b - a.b) * f, 1);
    }

    function play() {
        show.restart();
    }

    Item {
        id: frameArea
        anchors.fill: parent
        visible: root.won || root.playing

        Shape {
            id: frame
            anchors.fill: parent
            visible: false
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillRule: ShapePath.OddEvenFill
                fillGradient: ScreensaverRainbowGradient {
                    colors: root.colors
                    centerX: root.width / 2
                    centerY: root.height / 2
                    angle: root.spin + root.boost
                }
                // Outer edge
                startX: 0; startY: 0
                PathLine { x: root.width; y: 0 }
                PathLine { x: root.width; y: root.height }
                PathLine { x: 0; y: root.height }
                PathLine { x: 0; y: 0 }
                // Inner edge
                PathMove { x: root.thickness; y: root.thickness }
                PathLine { x: root.width - root.thickness; y: root.thickness }
                PathLine { x: root.width - root.thickness; y: root.height - root.thickness }
                PathLine { x: root.thickness; y: root.height - root.thickness }
                PathLine { x: root.thickness; y: root.thickness }
            }
        }
        // Glow, then the sharp frame on top
        MultiEffect {
            anchors.fill: parent
            source: frame
            blurEnabled: true
            blurMax: 64
            blur: 1
            brightness: 0.25
            saturation: 0.3
        }
        MultiEffect {
            anchors.fill: parent
            source: frame
        }
    }

    // White pop
    Rectangle {
        id: flash
        anchors.fill: parent
        color: "white"
        opacity: 0
    }

    // Notes rising from the bottom over the whole screen
    Repeater {
        model: root.playing ? 80 : 0
        delegate: MaterialSymbol {
            readonly property real delay: Math.random() * 1.6
            readonly property real riseSpeed: 350 + Math.random() * 500
            readonly property real sway: 20 + Math.random() * 40
            readonly property real phase: Math.random() * Math.PI * 2
            readonly property real startX: Math.random() * root.width
            readonly property real t: Math.max(0, root.time - delay)
            text: Math.random() < 0.7 ? "music_note" : "queue_music"
            iconSize: 28 + Math.random() * 40
            fill: 1
            color: root.colors[Math.floor(Math.random() * root.colors.length)]
            x: startX + Math.sin(phase + t * 4) * sway - width / 2
            y: root.height + 40 - riseSpeed * t
            rotation: Math.sin(phase + t * 3) * 20
            opacity: root.time < delay ? 0 : Math.min(1, (3.2 - t) / 0.6)
        }
    }

    Component {
        id: burstComponent
        ScreensaverCornerBurst {}
    }
    function burst(x, y) {
        burstComponent.createObject(root, { cornerX: x, cornerY: y });
    }

    SequentialAnimation {
        id: show
        PropertyAction { target: root; property: "playing"; value: true }
        PropertyAction { target: root; property: "time"; value: 0 }
        ParallelAnimation {
            NumberAnimation { target: flash; property: "opacity"; from: 0.6; to: 0; duration: 900; easing.type: Easing.OutQuad }
            NumberAnimation { target: frameArea; property: "opacity"; from: 0; to: 1; duration: 200 }
            NumberAnimation { target: root; property: "time"; from: 0; to: 4.8; duration: 4800 }
            NumberAnimation { target: root; property: "boost"; from: 0; to: 1440; duration: 4000; easing.type: Easing.OutCubic }
            SequentialAnimation {
                NumberAnimation { target: root; property: "thickness"; from: 0; to: 70; duration: 450; easing.type: Easing.OutBack; easing.overshoot: 3 }
                PauseAnimation { duration: 900 }
                NumberAnimation { target: root; property: "thickness"; to: root.restThickness; duration: 1600; easing.type: Easing.InOutCubic }
            }
            // The four corners go off one after the other, around the screen
            SequentialAnimation {
                ScriptAction { script: root.burst(0, 0) }
                PauseAnimation { duration: 180 }
                ScriptAction { script: root.burst(root.width, 0) }
                PauseAnimation { duration: 180 }
                ScriptAction { script: root.burst(root.width, root.height) }
                PauseAnimation { duration: 180 }
                ScriptAction { script: root.burst(0, root.height) }
            }
        }
        PropertyAction { target: root; property: "playing"; value: false }
    }
}
