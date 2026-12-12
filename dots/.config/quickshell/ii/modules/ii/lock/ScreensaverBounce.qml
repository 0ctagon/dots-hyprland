import QtQuick

/**
 * Screensaver effect: bongo cat bouncing off the screen edges.
 * The bounce box is the cat's own outline, so a corner hit lands flush.
 * Every wall hit slams the paws and draws red impact marks like the cat's own hit marks.
 * Corner hits (a few pixels of mercy) get a bigger burst, set off a rainbow celebration
 * and leave a mark in that corner. The parent keeps which corners are marked, so they last
 * the whole lock.
 */
Item {
    id: root

    property real speed: 1
    // Start in the middle and head straight for a random corner, to try the corner hit
    property bool aimAtCorner: false
    // Right paw hits speed the cat up, left paw hits slow it down. pace is the target,
    // currentPace eases toward it so changes are smooth. Clamped, or the random walk drifts off
    property real pace: 1
    property real currentPace: 1
    readonly property real paceStep: 1.15
    readonly property real minPace: 0.5
    readonly property real maxPace: 2.5
    readonly property real pixelsPerSecond: 150 * Math.max(0.1, speed) * currentPace
    readonly property real cornerTolerance: 6

    // Motion state. vx/vy are a unit direction; speed is applied per frame
    property bool placed: false
    property real px: 0
    property real py: 0
    property real vx: 0
    property real vy: 0

    // Corners hit so far ("tl", "tr", "bl", "br"), kept by the parent
    property list<string> markedCorners: []
    signal cornerHit(string corner)
    // Screen shake after a corner hit, 1 to 0
    property real shake: 0

    // Red of the hit marks in the bongo cat SVGs
    readonly property color accent: "#db3636"

    // Bounds of the cat's top-left corner. Paws slam on the floor, not the table line
    readonly property real maxX: width - cat.width
    readonly property real maxY: height - cat.height - cat.pawDrop
    readonly property bool fits: maxX > 0 && maxY > 0

    function place() {
        if (!fits)
            return;
        placed = true;
        if (aimAtCorner) {
            px = maxX / 2;
            py = maxY / 2;
            const dx = Math.random() < 0.5 ? -maxX : maxX;
            const dy = Math.random() < 0.5 ? -maxY : maxY;
            const length = Math.hypot(dx, dy);
            vx = dx / length;
            vy = dy / length;
            return;
        }
        px = Math.random() * maxX;
        py = Math.random() * maxY;
        const angle = (30 + Math.random() * 30) * Math.PI / 180;
        vx = Math.cos(angle) * (Math.random() < 0.5 ? -1 : 1);
        vy = Math.sin(angle) * (Math.random() < 0.5 ? -1 : 1);
    }

    function step(dt) {
        if (!placed) {
            place();
            return;
        }
        dt = Math.min(dt, 0.05); // No teleporting after a stall
        currentPace += (pace - currentPace) * (1 - Math.exp(-8 * dt));
        if (!fits)
            return;

        let nx = px + vx * pixelsPerSecond * dt;
        let ny = py + vy * pixelsPerSecond * dt;
        let hitX = false, hitY = false;
        if (nx <= 0) { nx = 0; vx = Math.abs(vx); hitX = true; }
        else if (nx >= maxX) { nx = maxX; vx = -Math.abs(vx); hitX = true; }
        if (ny <= 0) { ny = 0; vy = Math.abs(vy); hitY = true; }
        else if (ny >= maxY) { ny = maxY; vy = -Math.abs(vy); hitY = true; }

        // A near miss counts as a corner
        if (hitX && !hitY) {
            if (ny < cornerTolerance) { ny = 0; vy = Math.abs(vy); hitY = true; }
            else if (ny > maxY - cornerTolerance) { ny = maxY; vy = -Math.abs(vy); hitY = true; }
        } else if (hitY && !hitX) {
            if (nx < cornerTolerance) { nx = 0; vx = Math.abs(vx); hitX = true; }
            else if (nx > maxX - cornerTolerance) { nx = maxX; vx = -Math.abs(vx); hitX = true; }
        }

        px = nx;
        py = ny;

        if (hitX || hitY)
            bounce(hitX, hitY);
    }

    function bounce(hitX, hitY) {
        cat.slam();
        for (let i = 0; i < marks.count; i++)
            marks.itemAt(i).pulse();
        const corner = hitX && hitY;
        if (corner)
            celebrate();
        const size = corner ? 1.6 : 1;
        const l = px, t = py, w = cat.width, h = cat.height;

        // One impact mark at an end of the part of the cat touching the wall, pointing away from it.
        // After the flip, velocity points away from the wall that was hit.
        if (hitY) {
            // Top wall: the ears touch. Bottom wall: the slammed paws
            const y = vy > 0 ? 0 : height;
            const normal = vy > 0 ? 90 : -90;
            const leftX = vy > 0 ? l + w * 0.38 - 10 : l + cat.pawLeft;
            const rightX = vy > 0 ? l + w * 0.88 + 10 : l + cat.pawRight;
            // Plain hit: the end the cat moves away from. Corner: the end away from the corner,
            // since the corner end would point off-screen
            const atLeft = corner ? vx < 0 : vx > 0;
            if (atLeft)
                spawnImpact(leftX, y, 180, normal, size);
            else
                spawnImpact(rightX, y, 0, normal, size);
        } else {
            // The side of the cat touches in its lower half
            const x = vx > 0 ? 0 : width;
            const normal = vx > 0 ? 0 : 180;
            if (vy > 0)
                spawnImpact(x, t + h * 0.5, -90, normal, size);
            else
                spawnImpact(x, t + h, 90, normal, size);
        }
    }

    function celebrate() {
        // After the flip, velocity points away from the walls that were hit
        const key = (vy > 0 ? "t" : "b") + (vx > 0 ? "l" : "r");
        burstComponent.createObject(burstLayer, {
            cornerX: vx > 0 ? 0 : width,
            cornerY: vy > 0 ? 0 : height
        });
        shakeAnim.restart();
        cornerHit(key);
        marks.itemAt(["tl", "tr", "bl", "br"].indexOf(key)).celebrate();
    }

    transform: Translate {
        x: root.shake * (Math.random() - 0.5) * 30
        y: root.shake * (Math.random() - 0.5) * 30
    }
    NumberAnimation {
        id: shakeAnim
        target: root
        property: "shake"
        from: 1
        to: 0
        duration: 500
        easing.type: Easing.OutQuad
    }

    // A fan of three dashes starting along the wall (tangent) and turning toward the screen (normal)
    function spawnImpact(x, y, tangent, normal, size) {
        const turn = ((normal - tangent + 540) % 360) - 180 > 0 ? 1 : -1;
        impactComponent.createObject(impactLayer, {
            x: x,
            y: y,
            angles: [tangent + turn * 25, tangent + turn * 50, tangent + turn * 75],
            size: size
        });
    }

    FrameAnimation {
        running: root.visible
        onTriggered: root.step(frameTime)
    }

    Repeater {
        id: marks
        model: ["tl", "tr", "bl", "br"]
        delegate: ScreensaverCornerMark {
            required property string modelData
            corner: modelData
            restColor: root.accent
            lit: root.markedCorners.includes(modelData)
        }
    }

    Item {
        id: impactLayer
        anchors.fill: parent
    }

    Component {
        id: impactComponent
        Item {
            id: impact
            property var angles: []
            property real size: 1
            property real progress: 0
            Repeater {
                model: impact.angles
                delegate: Item {
                    required property real modelData
                    rotation: modelData
                    Rectangle {
                        x: (8 + 10 * impact.progress) * impact.size
                        y: -height / 2
                        width: 20 * impact.size * Math.min(1, impact.progress * 2.5)
                        height: 4
                        radius: 2
                        color: root.accent
                    }
                }
            }
            SequentialAnimation {
                running: true
                NumberAnimation {
                    target: impact
                    property: "progress"
                    from: 0
                    to: 1
                    duration: 150
                    easing.type: Easing.OutCubic
                }
                PauseAnimation {
                    duration: 140
                }
                NumberAnimation {
                    target: impact
                    property: "opacity"
                    to: 0
                    duration: 180
                }
                ScriptAction {
                    script: impact.destroy()
                }
            }
        }
    }

    BongoCat {
        id: cat
        visible: root.placed
        x: root.px
        y: root.py
        noteColor: root.accent
        onPawHit: paw => {
            const factor = paw === "right" ? root.paceStep : 1 / root.paceStep;
            root.pace = Math.max(root.minPace, Math.min(root.maxPace, root.pace * factor));
        }
    }

    Item {
        id: burstLayer
        anchors.fill: parent
    }

    Component {
        id: burstComponent
        ScreensaverCornerBurst {}
    }
}
