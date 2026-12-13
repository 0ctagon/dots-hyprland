import QtQuick
import QtQuick.Effects
import Quickshell
import qs.modules.common.widgets

/**
 * Bongo cat drumming. Frames from wayland-bongocat (MIT), in assets/bongocat.
 * Paws alternate on their own; slam() brings both down at once and pops a music note,
 * without breaking the drumming, so paw hits keep coming however often it slams.
 * tint (0 to 1) colors the white of the cat with tintColor, keeping the outlines black.
 * drumRoll() plays a fast left-right roll spraying notes, for a while.
 * The slam frame (bongo-both-down) has no red hit marks: slams happen on wall hits, and the
 * screensaver draws its own marks where the cat touches the wall.
 */
Item {
    id: root

    property color noteColor: "black"
    property real tint: 0
    property color tintColor: "white"
    // A drum hit from the random pattern (not from slam()); paw is "left" or "right"
    signal pawHit(string paw)

    // The SVGs are 500x277 with empty margins. This box (SVG units) is the outline of the
    // resting cat, so the item's edges are the cat's edges. Slamming paws may poke out of it.
    readonly property rect cropBox: Qt.rect(85, 44, 341, 149)
    readonly property real svgScale: width / cropBox.width
    // Where the cat touches each edge of the box in the slam frame, measured on the SVGs
    // (item pixels). Paws down (slam or drum hit) reach pawDrop below the bottom edge.
    readonly property real pawDrop: 24 * svgScale
    // With the left paw down, the cat's left edge is this far inside the box (the raised
    // paw is what reaches the box's left edge)
    readonly property real slamInset: (98 - cropBox.x) * svgScale
    // Top: only the left ear tip, the right ear sits lower
    readonly property real earX: (209 - cropBox.x) * svgScale
    // Bottom: the tips of the slammed paws
    readonly property real leftPawFrom: (110 - cropBox.x) * svgScale
    readonly property real leftPawTo: (126 - cropBox.x) * svgScale
    readonly property real rightPawFrom: (302 - cropBox.x) * svgScale
    readonly property real rightPawTo: (319 - cropBox.x) * svgScale
    // Left: the slammed left paw. Right: the body's lower corner
    readonly property real leftSideFrom: (183 - cropBox.y) * svgScale
    readonly property real leftSideTo: (202 - cropBox.y) * svgScale
    readonly property real rightSideFrom: (185 - cropBox.y) * svgScale
    readonly property real rightSideTo: (191 - cropBox.y) * svgScale
    implicitWidth: 260
    implicitHeight: implicitWidth * cropBox.height / cropBox.width

    // Drumming frame: "up", "left" or "right"
    property string frame: "up"
    // Shown frame: a slam covers the drumming for a moment, holdSlam for as long as it is set
    property bool slamming: false
    property bool holdSlam: false
    // drumRoll(): fast alternating paws, over the slams and drumming
    property bool rolling: false
    property string rollFrame: "left"
    property int rollBeats: 0
    // Notes of the roll take these colors in turn
    property list<color> rollColors: [noteColor]
    readonly property string shownFrame: rolling ? rollFrame : slamming || holdSlam ? "both" : frame
    property bool blinking: false

    function slam() {
        root.slamming = true;
        slamEnd.restart();
        popNote(root.noteColor);
    }

    function popNote(color) {
        noteComponent.createObject(root, {
            x: root.width * (0.3 + Math.random() * 0.4),
            y: root.height * 0.1,
            color: color
        });
    }

    function drumRoll(duration) {
        rollBeats = 0;
        rolling = true;
        rollTimer.restart();
        rollEnd.interval = duration;
        rollEnd.restart();
    }
    Timer {
        id: rollTimer
        interval: 55
        repeat: true
        running: root.rolling
        onTriggered: {
            root.rollFrame = root.rollFrame === "left" ? "right" : "left";
            if (root.rollBeats++ % 2 === 0)
                root.popNote(root.rollColors[Math.floor(root.rollBeats / 2) % root.rollColors.length]);
        }
    }
    Timer {
        id: rollEnd
        onTriggered: root.rolling = false
    }

    Timer {
        id: slamEnd
        interval: 130
        onTriggered: root.slamming = false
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

    // All frames stay loaded; only visibility switches, so there is no flicker.
    // They cover the whole SVG, so the tint reaches the paws outside the box
    Item {
        x: -root.cropBox.x * root.svgScale
        y: -root.cropBox.y * root.svgScale
        width: 500 * root.svgScale
        height: 277 * root.svgScale
        layer.enabled: root.tint > 0
        layer.effect: MultiEffect {
            colorization: root.tint
            colorizationColor: root.tintColor
        }
        Repeater {
            model: [
                { file: "both-up", shown: () => root.shownFrame === "up" },
                { file: "left-down", shown: () => root.shownFrame === "left" },
                { file: "right-down", shown: () => root.shownFrame === "right" },
                { file: "both-down", shown: () => root.shownFrame === "both" },
                { file: "face-blink", shown: () => root.blinking }
            ]
            delegate: Image {
                required property var modelData
                anchors.fill: parent
                visible: modelData.shown()
                source: Quickshell.shellPath(`assets/bongocat/bongo-${modelData.file}.svg`)
                sourceSize.width: width * 2
                sourceSize.height: height * 2
            }
        }
    }

    Component {
        id: noteComponent
        MaterialSymbol {
            id: note
            text: "music_note"
            iconSize: 24
            fill: 1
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
