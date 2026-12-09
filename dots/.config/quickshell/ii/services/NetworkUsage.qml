pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Polled network throughput service.
 * Follows the interface holding the default route (lowest metric) and reads its counters from /proc/net/dev.
 */
Singleton {
    id: root

    property string interfaceName: ""
    readonly property bool available: interfaceName.length > 0

    // Bytes per second
    property real downloadSpeed: 0
    property real uploadSpeed: 0
    // Bytes, since the interface came up
    property real totalReceived: 0
    property real totalSent: 0

    // Link info (refreshed less often)
    property real linkRxBitrate: 0 // Mbit/s, 0 if unknown
    property real linkTxBitrate: 0
    property int signalDbm: 0 // 0 if unknown/wired

    // The circle has no natural maximum, so it is relative to the busiest moment in the recent history
    readonly property real minimumScale: 50 * 1000 // Bytes/s, so idle chatter doesn't fill the circle
    property real recentPeakTotal: minimumScale
    readonly property real usagePercentage: available ? Math.min(1, (downloadSpeed + uploadSpeed) / recentPeakTotal) : 0

    readonly property int historyLength: Config?.options.resources.historyLength ?? 60
    property list<real> downloadHistory: []
    property list<real> uploadHistory: []

    property real previousRx: -1
    property real previousTx: -1
    property double previousTimestamp: 0

    function scaled(value, units) {
        let v = Math.max(0, value);
        let i = 0;
        while (v >= 1000 && i < units.length - 1) {
            v /= 1000;
            i++;
        }
        return { value: v, unit: units[i] };
    }

    // "1.2M", "34K", "0B": fits the bar
    function formatSpeedCompact(bytesPerSecond) {
        const s = scaled(bytesPerSecond, ["B", "K", "M", "G"]);
        const text = s.value >= 10 ? Math.round(s.value).toString() : s.value.toFixed(1).replace(/\.0$/, "");
        return text + s.unit;
    }

    // "1.23 MB/s"
    function formatSpeed(bytesPerSecond) {
        const s = scaled(bytesPerSecond, ["B/s", "kB/s", "MB/s", "GB/s"]);
        const precision = (s.unit === "B/s" || s.value >= 100) ? 0 : s.value >= 10 ? 1 : 2;
        return `${s.value.toFixed(precision)} ${s.unit}`;
    }

    // "12.3 GB"
    function formatBytes(bytes) {
        const s = scaled(bytes, ["B", "kB", "MB", "GB", "TB"]);
        return `${s.value.toFixed(s.unit === "B" ? 0 : 1)} ${s.unit}`;
    }

    function formatBitrate(mbit) {
        return mbit >= 1000 ? `${(mbit / 1000).toFixed(1)} Gbit/s` : `${Math.round(mbit)} Mbit/s`;
    }

    function pickInterface(routeText) {
        let best = "";
        let bestMetric = Infinity;
        for (const line of routeText.trim().split("\n").slice(1)) {
            const cols = line.trim().split(/\s+/);
            if (cols.length < 8 || cols[1] !== "00000000" || cols[0] === "lo")
                continue;
            const metric = Number(cols[6]);
            if (metric < bestMetric) {
                bestMetric = metric;
                best = cols[0];
            }
        }
        return best;
    }

    function parseCounters(devText, iface) {
        for (const line of devText.split("\n")) {
            const sep = line.indexOf(":");
            if (sep < 0 || line.slice(0, sep).trim() !== iface)
                continue;
            const fields = line.slice(sep + 1).trim().split(/\s+/);
            if (fields.length < 9)
                return null;
            return { rx: Number(fields[0]), tx: Number(fields[8]) };
        }
        return null;
    }

    function resetCounters() {
        previousRx = -1;
        previousTx = -1;
        previousTimestamp = 0;
        downloadSpeed = 0;
        uploadSpeed = 0;
    }

    function pushHistory() {
        downloadHistory = [...downloadHistory, downloadSpeed];
        uploadHistory = [...uploadHistory, uploadSpeed];
        if (downloadHistory.length > historyLength)
            downloadHistory.shift();
        if (uploadHistory.length > historyLength)
            uploadHistory.shift();
        let peak = minimumScale;
        for (let i = 0; i < downloadHistory.length; i++)
            peak = Math.max(peak, downloadHistory[i] + (uploadHistory[i] ?? 0));
        recentPeakTotal = peak;
    }

    function update() {
        fileRoute.reload();
        fileDev.reload();

        const iface = pickInterface(fileRoute.text());
        if (iface !== interfaceName) {
            interfaceName = iface;
            resetCounters();
            linkRxBitrate = 0;
            linkTxBitrate = 0;
            signalDbm = 0;
            if (iface.length > 0)
                linkInfoProc.running = true;
        }

        const counters = interfaceName.length > 0 ? parseCounters(fileDev.text(), interfaceName) : null;
        if (!counters) {
            resetCounters();
            pushHistory();
            return;
        }

        totalReceived = counters.rx;
        totalSent = counters.tx;

        const now = Date.now();
        if (previousTimestamp > 0) {
            const elapsed = Math.max(1, now - previousTimestamp) / 1000;
            // Negative deltas mean the counters were reset (interface went down/up)
            downloadSpeed = Math.max(0, (counters.rx - previousRx) / elapsed);
            uploadSpeed = Math.max(0, (counters.tx - previousTx) / elapsed);
        }
        previousRx = counters.rx;
        previousTx = counters.tx;
        previousTimestamp = now;

        pushHistory();
    }

    Timer {
        interval: 1
        running: true
        repeat: true
        onTriggered: {
            root.update();
            interval = Config.options?.resources?.updateInterval ?? 3000;
        }
    }

    // Link rate and signal change rarely and need external tools
    Timer {
        interval: 15000
        running: root.available
        repeat: true
        onTriggered: linkInfoProc.running = true
    }

    FileView { id: fileRoute; path: "/proc/net/route" }
    FileView { id: fileDev; path: "/proc/net/dev" }

    Process {
        id: linkInfoProc
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        command: ["bash", "-c", `
            dev="$1"
            if [ -d "/sys/class/net/$dev/wireless" ] && command -v iw >/dev/null; then
                iw dev "$dev" link 2>/dev/null | awk '
                    /rx bitrate:/ {print "rx=" $3}
                    /tx bitrate:/ {print "tx=" $3}
                    /signal:/ {print "signal=" $2}'
            else
                speed=$(cat "/sys/class/net/$dev/speed" 2>/dev/null)
                [ -n "$speed" ] && [ "$speed" -gt 0 ] 2>/dev/null && echo "rx=$speed" && echo "tx=$speed"
            fi
        `, "linkinfo", root.interfaceName]
        stdout: StdioCollector {
            id: linkInfoCollector
            onStreamFinished: {
                const values = {};
                for (const line of linkInfoCollector.text.trim().split("\n")) {
                    const sep = line.indexOf("=");
                    if (sep > 0)
                        values[line.slice(0, sep)] = line.slice(sep + 1);
                }
                root.linkRxBitrate = Number(values.rx ?? 0) || 0;
                root.linkTxBitrate = Number(values.tx ?? 0) || 0;
                root.signalDbm = Number(values.signal ?? 0) || 0;
            }
        }
    }
}
