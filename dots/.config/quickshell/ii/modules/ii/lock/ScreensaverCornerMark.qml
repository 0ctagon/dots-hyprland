import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

/**
 * Rainbow glow on the screen edges around a corner the bounce screensaver's cat has hit:
 * a piece of the finale's frame, with the same gradient turned by the same spin.
 * celebrate() sends it racing along every edge from the corner, then pulls it back into
 * the corner. It stays there, flush with both edges and fading out along them.
 * Fills its parent.
 */
Item {
    id: root

    property string corner: "tl" // "tl", "tr", "bl" or "br"
    property bool lit: false
    // Shared with the finale's frame, so the pieces line up
    property real spin: 0
    required property list<color> colors

    readonly property real cornerX: corner.endsWith("r") ? width : 0
    readonly property real cornerY: corner.startsWith("b") ? height : 0
    readonly property real diagonal: Math.hypot(width, height)

    property real restReach: 150
    readonly property real restThickness: 4

    // How far from the corner the frame shows, and how thick it is
    property real reach: restReach
    property real thickness: restThickness
    // Extra spin while celebrating, a whole number of turns so it ends lined up
    property real boost: 0

    anchors.fill: parent
    visible: lit

    function celebrate() {
        celebration.restart();
    }

    // Frame along the screen edges. Drawn hidden, shown through the mask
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

    // Solid near the corner, fading out toward the reach
    Shape {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: root.cornerX
                centerY: root.cornerY
                centerRadius: Math.max(1, root.reach)
                focalX: root.cornerX
                focalY: root.cornerY
                GradientStop { position: 0.0; color: "white" }
                GradientStop { position: 0.45; color: "white" }
                GradientStop { position: 1.0; color: "transparent" }
            }
            startX: 0; startY: 0
            PathLine { x: root.width; y: 0 }
            PathLine { x: root.width; y: root.height }
            PathLine { x: 0; y: root.height }
            PathLine { x: 0; y: 0 }
        }
    }

    // Glow, then the sharp frame on top
    MultiEffect {
        anchors.fill: parent
        source: frame
        maskEnabled: true
        maskSource: mask
        // Follow the mask's alpha smoothly, for a soft fade
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
        blurEnabled: true
        blurMax: 32
        blur: 1
        brightness: 0.25
        saturation: 0.3
    }
    MultiEffect {
        anchors.fill: parent
        source: frame
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }

    SequentialAnimation {
        id: celebration
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "reach"
                from: 0
                to: root.diagonal * 1.6
                duration: 750
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: root
                property: "thickness"
                from: 0
                to: 34
                duration: 260
                easing.type: Easing.OutBack
                easing.overshoot: 3
            }
            NumberAnimation {
                target: root
                property: "boost"
                from: 0
                to: 720
                duration: 2600
                easing.type: Easing.OutQuad
            }
            SequentialAnimation {
                PauseAnimation {
                    duration: 1000
                }
                // Pull back into the corner
                ParallelAnimation {
                    NumberAnimation {
                        target: root
                        property: "reach"
                        to: root.restReach
                        duration: 1500
                        easing.type: Easing.InOutCubic
                    }
                    NumberAnimation {
                        target: root
                        property: "thickness"
                        to: root.restThickness
                        duration: 1500
                        easing.type: Easing.InOutCubic
                    }
                }
            }
        }
    }
}
