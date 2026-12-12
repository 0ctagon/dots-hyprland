import QtQuick
import Quickshell
import qs.modules.common.widgets

/**
 * Bongo cat drumming. Frames from wayland-bongocat (MIT), in assets/bongocat.
 * Paws alternate on their own; slam() brings both down at once and pops a music note.
 */
Item {
    id: root

    property color noteColor: "black"
    // A drum hit from the random pattern (not from slam()); paw is "left" or "right"
    signal pawHit(string paw)

    // The SVGs are 500x277 with empty margins. This box (SVG units) is the outline of the
    // resting cat, so the item's edges are the cat's edges. Slamming paws may poke out of it.
    readonly property rect cropBox: Qt.rect(85, 44, 341, 149)
    readonly property real svgScale: width / cropBox.width
    // Paws down (slam or drum hit) reach this far below the item's bottom edge,
    // between these x bounds (all in item pixels)
    readonly property real pawDrop: 24 * svgScale
    readonly property real pawLeft: (98 - cropBox.x) * svgScale
    readonly property real pawRight: (363 - cropBox.x) * svgScale
    implicitWidth: 260
    implicitHeight: implicitWidth * cropBox.height / cropBox.width

    // "up", "left", "right" or "both"
    property string frame: "up"
    property bool blinking: false

    function slam() {
        drumTimer.restart();
        root.frame = "both";
        noteComponent.createObject(root, {
            x: root.width * (0.3 + Math.random() * 0.4),
            y: root.height * 0.1
        });
    }

    // Random drumming: after each hit the paws lift, then the next beat is picked at random:
    // a single paw or a pause. Both paws at once only happen in slam(), on a wall hit.
    function rand(min, max) {
        return min + Math.random() * (max - min);
    }
    function nextBeat() {
        if (root.frame !== "up") {
            // Lift paws between hits
            root.frame = "up";
            return rand(60, 130);
        }
        const r = Math.random();
        if (r < 0.2) // Pause
            return rand(250, 900);
        // Single paws only: both paws together is kept for slam()
        root.frame = r < 0.6 ? "left" : "right";
        root.pawHit(root.frame);
        return rand(70, 160);
    }
    Timer {
        id: drumTimer
        interval: 150
        running: root.visible
        onTriggered: {
            interval = root.nextBeat();
            restart();
        }
    }

    Timer {
        interval: 3200
        repeat: true
        running: root.visible
        onTriggered: {
            root.blinking = true;
            blinkEnd.restart();
        }
    }
    Timer {
        id: blinkEnd
        interval: 140
        onTriggered: root.blinking = false
    }

    // All frames stay loaded; only visibility switches, so there is no flicker
    Repeater {
        model: [
            { file: "both-up", shown: () => root.frame === "up" },
            { file: "left-down", shown: () => root.frame === "left" },
            { file: "right-down", shown: () => root.frame === "right" },
            { file: "both-down", shown: () => root.frame === "both" },
            { file: "face-blink", shown: () => root.blinking }
        ]
        delegate: Image {
            required property var modelData
            x: -root.cropBox.x * root.svgScale
            y: -root.cropBox.y * root.svgScale
            width: 500 * root.svgScale
            height: 277 * root.svgScale
            visible: modelData.shown()
            source: Quickshell.shellPath(`assets/bongocat/bongo-${modelData.file}.svg`)
            sourceSize.width: width * 2
            sourceSize.height: height * 2
        }
    }

    Component {
        id: noteComponent
        MaterialSymbol {
            id: note
            text: "music_note"
            iconSize: 24
            fill: 1
            color: root.noteColor
            ParallelAnimation {
                running: true
                NumberAnimation { target: note; property: "y"; to: note.y - 50; duration: 900; easing.type: Easing.OutCubic }
                NumberAnimation { target: note; property: "opacity"; from: 1; to: 0; duration: 900; easing.type: Easing.InQuad }
                NumberAnimation { target: note; property: "rotation"; to: (Math.random() - 0.5) * 50; duration: 900 }
                onFinished: note.destroy()
            }
        }
    }
}
