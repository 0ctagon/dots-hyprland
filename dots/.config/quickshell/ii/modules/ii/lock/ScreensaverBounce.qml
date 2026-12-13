import QtQuick

/**
 * Screensaver effect: bongo cat bouncing off the screen edges.
 * The bounce box is the cat's own outline, so a corner hit lands flush.
 * Every wall hit slams the paws, draws a red impact mark like the cat's own hit marks, and
 * leaves a thin line of paint on the edge where the cat touched.
 * A corner hit (a few pixels of mercy) is a hit on both walls, with bigger impact marks. It
 * also sets off a burst and a rainbow celebration, resets the speed, and leaves a small
 * rainbow glow in that corner: a piece of the finale's frame. The parent keeps which corners
 * are marked, so they last the whole lock. Marking all four corners plays the finale.
 */
Item {
    id: root

    property real speed: 1
    // Start in the middle and head straight for a corner not hit yet, to try the corner hit
    property bool aimAtCorner: false
    // Every paw hit speeds the cat up, with no limit; a corner hit starts over.
    // pace is the target, currentPace eases toward it so changes are smooth
    property real pace: 1
    property real currentPace: 1
    readonly property real paceStep: 1.005
    readonly property real pixelsPerSecond: 150 * Math.max(0.1, speed) * currentPace
    readonly property real cornerTolerance: 2

    // Motion state. vx/vy are a unit direction; speed is applied per frame
    property bool placed: false
    property real px: 0
    property real py: 0
    property real vx: 0
    property real vy: 0

    // Corners hit so far ("tl", "tr", "bl", "br"), kept by the parent
    property list<string> markedCorners: []
    readonly property list<string> corners: ["tl", "tr", "bl", "br"]
    readonly property bool allCorners: corners.every(c => markedCorners.includes(c))
    signal cornerHit(string corner)

    // Slow turn of the rainbow, shared by the corner marks and the finale's frame
    property real rainbowSpin: 0
    NumberAnimation on rainbowSpin {
        running: root.visible
        from: 0
        to: 360
        duration: 9000
        loops: Animation.Infinite
    }
    // Once all corners are hit, the cat takes the rainbow frame's color in its direction.
    // That direction swings fast when the cat passes near the screen's center, so the color
    // angle chases it smoothly instead of jumping across colors
    property real tintAngle: 0
    property bool tintPlaced: false
    function updateTint(dt) {
        if (!allCorners) {
            tintPlaced = false;
            return;
        }
        const target = finale.gradientAngle(px + cat.width / 2, py + cat.height / 2);
        if (!tintPlaced) {
            tintAngle = target;
            tintPlaced = true;
            return;
        }
        // Shortest way around the color wheel
        const diff = ((((target - tintAngle) % 360) + 540) % 360) - 180;
        tintAngle += diff * (1 - Math.exp(-dt / 0.35));
    }

    // Screen shake after a corner hit, eases from shakeScreen()'s strength to 0
    property real shake: 0

    // Red of the hit marks in the bongo cat SVGs
    readonly property color accent: "#db3636"
    // Rainbow of the corner marks, the finale's frame, the paint lines and the drum roll's notes
    readonly property list<color> rainbow: ["#ff3b5c", "#ffae1f", "#f4ff3b", "#3bff8a", "#2ed8ff", "#a24bff"]
    // How far a lit corner's glow reaches along its edges; paint stays out of it
    readonly property real glowReach: 150

    // Bounds of the cat's top-left corner. Paws slam on the floor, not the table line.
    // On the left the slammed paw touches the wall: once the raised paw reaches it the cat
    // slams early (cat.holdSlam) and goes on until the slammed paw touches
    readonly property real minX: -cat.slamInset
    readonly property real maxX: width - cat.width
    readonly property real maxY: height - cat.height - cat.pawDrop
    readonly property bool fits: maxX > minX && maxY > 0

    function place() {
        if (!fits)
            return;
        placed = true;
        if (aimAtCorner) {
            px = (minX + maxX) / 2;
            py = maxY / 2;
            const left = corners.filter(c => !markedCorners.includes(c));
            const pool = left.length > 0 ? left : corners;
            const target = pool[Math.floor(Math.random() * pool.length)];
            const dx = (target.endsWith("l") ? -1 : 1) * (maxX - minX);
            const dy = target.startsWith("t") ? -maxY : maxY;
            const length = Math.hypot(dx, dy);
            vx = dx / length;
            vy = dy / length;
            return;
        }
        px = minX + Math.random() * (maxX - minX);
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
        updateTint(dt);
        currentPace += (pace - currentPace) * (1 - Math.exp(-8 * dt));
        if (!fits)
            return;

        let nx = px + vx * pixelsPerSecond * dt;
        let ny = py + vy * pixelsPerSecond * dt;
        let hitX = false, hitY = false;
        if (nx <= minX) { nx = minX; vx = Math.abs(vx); hitX = true; }
        else if (nx >= maxX) { nx = maxX; vx = -Math.abs(vx); hitX = true; }
        if (ny <= 0) { ny = 0; vy = Math.abs(vy); hitY = true; }
        else if (ny >= maxY) { ny = maxY; vy = -Math.abs(vy); hitY = true; }

        // A near miss counts as a corner
        if (hitX && !hitY) {
            if (ny < cornerTolerance) { ny = 0; vy = Math.abs(vy); hitY = true; }
            else if (ny > maxY - cornerTolerance) { ny = maxY; vy = -Math.abs(vy); hitY = true; }
        } else if (hitY && !hitX) {
            if (nx < minX + cornerTolerance) { nx = minX; vx = Math.abs(vx); hitX = true; }
            else if (nx > maxX - cornerTolerance) { nx = maxX; vx = -Math.abs(vx); hitX = true; }
        }

        px = nx;
        py = ny;

        if (hitX || hitY)
            bounce(hitX, hitY);
    }

    function isHorizontal(wall) {
        return wall === "top" || wall === "bottom";
    }

    // Where the cat touches a wall: the wall's coordinate, and the touching spans along it
    // (from, to), from the cat's measured outline
    function contact(wall) {
        const l = px, t = py;
        switch (wall) {
        case "top":
            return { at: 0, spans: [[l + cat.earX, l + cat.earX]] };
        case "bottom":
            return { at: height, spans: [[l + cat.leftPawFrom, l + cat.leftPawTo], [l + cat.rightPawFrom, l + cat.rightPawTo]] };
        case "left":
            return { at: 0, spans: [[t + cat.leftSideFrom, t + cat.leftSideTo]] };
        default:
            return { at: width, spans: [[t + cat.rightSideFrom, t + cat.rightSideTo]] };
        }
    }

    function bounce(hitX, hitY) {
        cat.slam();
        const corner = hitX && hitY;
        const paint = rainbow[Math.floor(Math.random() * rainbow.length)];
        // After the flip, velocity points away from the walls that were hit
        if (hitY)
            markWall(vy > 0 ? "top" : "bottom", corner, paint);
        if (hitX)
            markWall(vx > 0 ? "left" : "right", corner, paint);
        if (corner)
            celebrate();
    }

    function markWall(wall, corner, paint) {
        const horizontal = isHorizontal(wall);
        const c = contact(wall);
        // In a corner, only the part nearest the corner counts (the paw on that side).
        // After the flip, velocity points away from the corner
        let spans = c.spans;
        if (corner)
            spans = (horizontal ? vx > 0 : vy > 0) ? [spans[0]] : [spans[spans.length - 1]];
        const from = spans[0][0];
        const to = spans[spans.length - 1][1];
        const normal = {top: 90, bottom: -90, left: 0, right: 180}[wall];
        const along = horizontal ? vx : vy;

        // One impact mark at an end of the touching part, pointing along the wall.
        // Plain hit: the end the cat moves away from. Corner: the end away from the corner,
        // since the corner end would point off-screen
        const atStart = corner ? along < 0 : along > 0;
        const pos = atStart ? from : to;
        const tangent = horizontal ? (atStart ? 180 : 0) : (atStart ? -90 : 90);
        const size = corner ? 1.6 : 1;
        if (horizontal)
            spawnImpact(pos, c.at, tangent, normal, size);
        else
            spawnImpact(c.at, pos, tangent, normal, size);

        // A corner's mark is its glow, not paint
        if (corner)
            return;
        // Paw lines are longer than the ear's or the sides'
        for (const span of spans) {
            const length = span[1] - span[0] + (wall === "bottom" ? 40 + Math.random() * 40 : 16 + Math.random() * 16);
            spawnSplash(wall, (span[0] + span[1]) / 2, length, paint);
        }
    }

    // Thin line of paint on the edge where the cat touched. The newest ones stay; past
    // maxSplashes the oldest fade away. Paint stays out of the glow of lit corners
    readonly property int maxSplashes: 60
    property var splashes: []
    function spawnSplash(wall, middle, length, paint) {
        if (corners.some(c => markedCorners.includes(c) && inCorner(c, wall, middle, length)))
            return;
        const horizontal = isHorizontal(wall);
        const at = {top: 0, bottom: height, left: 0, right: width}[wall];
        const splash = splashComponent.createObject(splashLayer, {
            x: horizontal ? middle : at,
            y: horizontal ? at : middle,
            rotation: {top: 0, bottom: 180, left: -90, right: 90}[wall],
            wall: wall,
            middle: middle,
            length: length,
            paint: paint
        });
        splashes.push(splash);
        while (splashes.length > maxSplashes)
            splashes.shift().fadeOut();
    }

    // Whether a line on a wall reaches into a corner's glow
    function inCorner(corner, wall, middle, length) {
        const wallCorners = {top: ["tl", "tr"], bottom: ["bl", "br"], left: ["tl", "bl"], right: ["tr", "br"]}[wall];
        if (!wallCorners.includes(corner))
            return false;
        const horizontal = isHorizontal(wall);
        const atStart = horizontal ? corner.endsWith("l") : corner.startsWith("t");
        const end = atStart ? 0 : (horizontal ? width : height);
        return Math.abs(middle - end) - length / 2 < glowReach;
    }

    // Paint under a newly lit corner's glow goes away
    function clearCorner(corner) {
        splashes = splashes.filter(splash => {
            if (!inCorner(corner, splash.wall, splash.middle, splash.length))
                return true;
            splash.fadeOut();
            return false;
        });
    }

    function celebrate() {
        // After the flip, velocity points away from the walls that were hit
        const key = (vy > 0 ? "t" : "b") + (vx > 0 ? "l" : "r");
        const wasWon = allCorners;
        burstComponent.createObject(burstLayer, {
            cornerX: vx > 0 ? 0 : width,
            cornerY: vy > 0 ? 0 : height
        });
        pace = 1;
        currentPace = 1;
        cornerHit(key);
        clearCorner(key);
        marks.itemAt(corners.indexOf(key)).celebrate();
        if (allCorners && !wasWon) {
            finale.play();
            cat.drumRoll(2600);
            shakeScreen(2, 1400);
        } else {
            shakeScreen(1, 500);
        }
    }

    function shakeScreen(strength, duration) {
        shakeAnim.from = strength;
        shakeAnim.duration = duration;
        shakeAnim.restart();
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

    Item {
        id: splashLayer
        anchors.fill: parent
    }

    Component {
        id: splashComponent
        // Sits on the hit point, turned so x runs along the wall and y goes into the screen
        Item {
            id: splash
            property string wall: "top"
            property real middle: 0 // Along the wall
            property real length: 80
            property color paint: "white"
            // 0 to 1 as it lands
            property real grow: 0

            function fadeOut() {
                fade.start();
            }

            Rectangle {
                x: -width / 2
                y: 0
                width: splash.length * splash.grow
                height: 2
                radius: 1
                color: splash.paint
            }

            NumberAnimation on grow {
                from: 0
                to: 1
                duration: 220
                easing.type: Easing.OutCubic
            }
            SequentialAnimation {
                id: fade
                NumberAnimation {
                    target: splash
                    property: "opacity"
                    to: 0
                    duration: 1200
                }
                ScriptAction {
                    script: splash.destroy()
                }
            }
        }
    }

    Repeater {
        id: marks
        model: root.corners
        delegate: ScreensaverCornerMark {
            required property string modelData
            corner: modelData
            colors: root.rainbow
            spin: root.rainbowSpin
            restReach: root.glowReach
            lit: root.markedCorners.includes(modelData)
            // The finale's rainbow frame takes over from the corner glows
            opacity: root.allCorners ? 0 : 1
            visible: lit && opacity > 0
            Behavior on opacity {
                NumberAnimation {
                    duration: 600
                }
            }
        }
    }

    ScreensaverFinale {
        id: finale
        colors: root.rainbow
        won: root.allCorners
        spin: root.rainbowSpin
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
        rollColors: root.rainbow
        tint: root.allCorners ? 1 : 0
        Behavior on tint {
            NumberAnimation {
                duration: 600
            }
        }
        tintColor: root.allCorners ? finale.colorAt(root.tintAngle) : "white"
        holdSlam: root.px < 0
        onPawHit: root.pace *= root.paceStep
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
