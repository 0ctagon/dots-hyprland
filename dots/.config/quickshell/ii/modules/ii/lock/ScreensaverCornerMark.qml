import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

/**
 * Glow on the screen edges around a corner the bounce screensaver's cat has hit.
 * celebrate() sends a rainbow frame racing along every edge from the corner, then pulls it
 * back into the corner while it fades to restColor. It stays there, flush with both edges
 * and fading out along them.
 * pulse() makes it flare briefly. Fills its parent.
 */
Item {
    id: root

    property string corner: "tl" // "tl", "tr", "bl" or "br"
    property bool lit: false
    property color restColor: "#db3636"

    readonly property real cornerX: corner.endsWith("r") ? width : 0
    readonly property real cornerY: corner.startsWith("b") ? height : 0
    readonly property real diagonal: Math.hypot(width, height)

    readonly property real restReach: 420
    readonly property real restThickness: 9

    // How far from the corner the frame shows, and how thick it is
    property real reach: restReach
    property real thickness: restThickness
    property real spin: 0
    property real flare: 0 // pulse(), 1 to 0
    // From rainbow (0) to restColor (1)
    property real settle: 1
    function tinted(c) {
        return Qt.tint(c, Qt.rgba(restColor.r, restColor.g, restColor.b, settle));
    }

    anchors.fill: parent
    visible: lit

    function celebrate() {
        celebration.restart();
    }

    function pulse() {
        if (lit && !celebration.running)
            flareAnim.restart();
    }

    // Frame along the screen edges. Drawn hidden, shown through the mask
    Shape {
        id: frame
        anchors.fill: parent
        visible: false
        preferredRendererType: Shape.CurveRenderer
        readonly property real t: root.thickness + root.flare * 6
        ShapePath {
            strokeWidth: -1
            fillRule: ShapePath.OddEvenFill
            fillGradient: ConicalGradient {
                centerX: root.width / 2
                centerY: root.height / 2
                angle: root.spin
                GradientStop { position: 0.0; color: root.tinted("#ff3b5c") }
                GradientStop { position: 0.17; color: root.tinted("#ffae1f") }
                GradientStop { position: 0.33; color: root.tinted("#f4ff3b") }
                GradientStop { position: 0.5; color: root.tinted("#3bff8a") }
                GradientStop { position: 0.67; color: root.tinted("#2ed8ff") }
                GradientStop { position: 0.83; color: root.tinted("#a24bff") }
                GradientStop { position: 1.0; color: root.tinted("#ff3b5c") }
            }
            // Outer edge
            startX: 0; startY: 0
            PathLine { x: root.width; y: 0 }
            PathLine { x: root.width; y: root.height }
            PathLine { x: 0; y: root.height }
            PathLine { x: 0; y: 0 }
            // Inner edge
            PathMove { x: frame.t; y: frame.t }
            PathLine { x: root.width - frame.t; y: frame.t }
            PathLine { x: root.width - frame.t; y: root.height - frame.t }
            PathLine { x: frame.t; y: root.height - frame.t }
            PathLine { x: frame.t; y: frame.t }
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
        blurMax: 64
        blur: 1
        brightness: 0.25 + root.flare * 0.3
        saturation: 0.3
    }
    MultiEffect {
        anchors.fill: parent
        source: frame
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
        brightness: root.flare * 0.4
    }

    NumberAnimation {
        id: flareAnim
        target: root
        property: "flare"
        from: 1
        to: 0
        duration: 450
        easing.type: Easing.OutQuad
    }

    SequentialAnimation {
        id: celebration
        PropertyAction {
            target: root
            property: "flare"
            value: 0
        }
        PropertyAction {
            target: root
            property: "settle"
            value: 0
        }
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
                property: "spin"
                from: 0
                to: 900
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
                    NumberAnimation {
                        target: root
                        property: "settle"
                        to: 1
                        duration: 1500
                        easing.type: Easing.InOutCubic
                    }
                }
            }
        }
    }
}
