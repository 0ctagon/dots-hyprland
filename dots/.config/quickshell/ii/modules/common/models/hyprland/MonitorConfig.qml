pragma ComponentBehavior: Bound
import QtQml
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.modules.common
import qs.modules.common.functions
import "../"

/**
 * Reads monitors from `hyprctl monitors all -j` and writes per-output
 * hl.monitor({...}) blocks to ~/.config/hypr/monitors.lua (which hyprland.lua
 * requires when present), then reloads Hyprland to apply them.
 * Adapted from pctrade/end4-pC.
 */
NestableObject {
    id: root

    property var monitors: []
    // Bumped after each fetch so views can rebuild their bindings
    property int revision: 0
    property var _dirty: ({})

    readonly property string configuratorScriptPath: Quickshell.shellPath("scripts/hyprland/monitor_configurator.py")
    readonly property string monitorsLuaPath: FileUtils.trimFileProtocol(`${Directories.config}/hypr/monitors.lua`)

    Component.onCompleted: fetch()

    function fetch() {
        // Don't overwrite edits that aren't saved yet, and don't drop the
        // request if a fetch is already running: try again shortly
        if (fetchProc.running || saveProc.running || saveTimer.running) {
            refreshTimer.restart();
            return;
        }
        fetchProc.running = true;
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["monitoradded", "monitoraddedv2", "monitorremoved", "monitorremovedv2", "configreloaded"].includes(event.name))
                refreshTimer.restart();
        }
    }

    Timer {
        id: refreshTimer
        interval: 300
        onTriggered: root.fetch()
    }

    function scaleOf(m) {
        return m.scale > 0 ? m.scale : 1;
    }
    // Size in layout coordinates (what positions are measured in)
    function logicalWidth(m) {
        const w = (m.transform % 2 === 1) ? m.height : m.width;
        return Math.round(w / scaleOf(m));
    }
    function logicalHeight(m) {
        const h = (m.transform % 2 === 1) ? m.width : m.height;
        return Math.round(h / scaleOf(m));
    }

    // Scales Hyprland accepts for a mode: the logical size must be whole
    // pixels in both directions and the scale a multiple of 1/120
    // (wp_fractional_scale). Returns ascending list within [0.5, 3].
    function validScales(width, height) {
        let result = [];
        if (!(width > 0 && height > 0))
            return result;
        for (let w = Math.ceil(width / 3); w <= width * 2; w++) {
            if ((height * w) % width !== 0)
                continue;
            if ((width * 120) % w !== 0)
                continue;
            result.push(width / w);
        }
        return result.reverse();
    }

    function nearestValidScale(width, height, scale) {
        const options = root.validScales(width, height);
        if (options.length === 0)
            return scale;
        return options.reduce((best, s) => Math.abs(s - scale) < Math.abs(best - scale) ? s : best, options[0]);
    }

    function _patch(index, changes) {
        let m = root.monitors.slice();
        m[index] = Object.assign({}, m[index], changes);
        root.monitors = m;
        let d = Object.assign({}, root._dirty);
        d[m[index].name] = true;
        root._dirty = d;
    }

    // Change one monitor and schedule a save
    function updateMonitor(index, changes) {
        const old = root.monitors[index];
        if (!old)
            return;
        root._patch(index, changes);
        if (!root.monitors[index].disabled && (root.logicalWidth(old) !== root.logicalWidth(root.monitors[index]) || root.logicalHeight(old) !== root.logicalHeight(root.monitors[index])))
            root._keepAttached(index, old);
        saveTimer.restart();
    }

    // After a size change (scale, mode, rotation), move the monitor so the
    // edges it shared with its neighbours still touch, instead of leaving a
    // gap or overlapping them (Hyprland warns about overlaps). Then shift
    // everything back to non-negative coordinates.
    function _keepAttached(index, old) {
        const cur = root.monitors[index];
        const oldW = root.logicalWidth(old), oldH = root.logicalHeight(old);
        const newW = root.logicalWidth(cur), newH = root.logicalHeight(cur);
        let x = cur.x, y = cur.y;
        for (let i = 0; i < root.monitors.length; i++) {
            const b = root.monitors[i];
            if (i === index || b.disabled)
                continue;
            const bw = root.logicalWidth(b), bh = root.logicalHeight(b);
            const sharesX = old.x < b.x + bw && old.x + oldW > b.x;
            const sharesY = old.y < b.y + bh && old.y + oldH > b.y;
            // Neighbour below or to the right: keep that edge in place
            if (sharesX && old.y + oldH === b.y)
                y = old.y + oldH - newH;
            if (sharesY && old.x + oldW === b.x)
                x = old.x + oldW - newW;
        }
        let positions = {};
        positions[cur.name] = { x: x, y: y };
        let minX = x, minY = y;
        for (const m of root.monitors) {
            if (m.disabled || m.name === cur.name)
                continue;
            minX = Math.min(minX, m.x);
            minY = Math.min(minY, m.y);
        }
        for (const m of root.monitors) {
            const p = positions[m.name] ?? { x: m.x, y: m.y };
            positions[m.name] = { x: p.x - Math.min(0, minX), y: p.y - Math.min(0, minY) };
        }
        root.setPositions(positions);
    }

    // Replace all positions at once (canvas drag)
    function setPositions(positions) {
        let d = Object.assign({}, root._dirty);
        let changed = false;
        const updated = root.monitors.map(mon => {
            const p = positions[mon.name];
            if (!p || (p.x === mon.x && p.y === mon.y))
                return mon;
            d[mon.name] = true;
            changed = true;
            return Object.assign({}, mon, { x: p.x, y: p.y });
        });
        if (!changed)
            return;
        root.monitors = updated;
        root._dirty = d;
        saveTimer.restart();
    }

    function _modeToLua(m) {
        const parts = m.currentMode.match(/(\d+)x(\d+)@([\d.]+)Hz/);
        // Disabled outputs can report a 0x0 mode, which isn't a valid mode to write back
        if (!parts || parts[1] === "0" || parts[2] === "0")
            return "preferred";
        return `${parts[1]}x${parts[2]}@${parseFloat(parts[3])}`;
    }

    // Debounced so spin box clicks don't reload Hyprland on every step
    Timer {
        id: saveTimer
        interval: 600
        onTriggered: root._saveDirty()
    }

    function _saveDirty() {
        if (saveProc.running) {
            saveTimer.restart();
            return;
        }
        const names = Object.keys(root._dirty);
        if (names.length === 0)
            return;

        let changes = {};
        for (const name of names) {
            const m = root.monitors.find(mon => mon.name === name);
            if (!m)
                continue;
            changes[name] = {
                mode: root._modeToLua(m),
                position: `${m.x}x${m.y}`,
                scale: m.scale,
                transform: m.transform ?? 0,
                disabled: m.disabled ? true : null // null removes the key
            };
        }
        saveProc.savingNames = names;
        root._dirty = {};
        // One call for all screens: the file is read and written once
        saveProc.command = ["python3", root.configuratorScriptPath, "--file", root.monitorsLuaPath, "--apply", JSON.stringify(changes)];
        saveProc.running = true;
    }

    Process {
        id: saveProc
        property var savingNames: []
        stdout: StdioCollector {}
        stderr: StdioCollector {
            onStreamFinished: if (text.length > 0) console.warn("[MonitorConfig] save:", text)
        }
        onExited: exitCode => {
            if (exitCode === 0) {
                Quickshell.execDetached(["hyprctl", "reload"]);
                return;
            }
            // Keep the failed screens dirty so the next change retries them
            let d = Object.assign({}, root._dirty);
            for (const name of savingNames)
                d[name] = true;
            root._dirty = d;
        }
    }

    Process {
        id: fetchProc
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.monitors = JSON.parse(text).map(m => ({
                        name: m.name,
                        description: m.description,
                        width: m.width,
                        height: m.height,
                        refreshRate: m.refreshRate,
                        x: m.x,
                        y: m.y,
                        scale: m.scale,
                        transform: m.transform ?? 0,
                        disabled: m.disabled,
                        availableModes: m.availableModes ?? [],
                        currentMode: `${m.width}x${m.height}@${m.refreshRate.toFixed(2)}Hz`
                    }));
                    root.revision++;
                } catch (e) {
                    console.warn("[MonitorConfig] Couldn't parse hyprctl output:", e);
                }
            }
        }
    }
}
