pragma Singleton
pragma ComponentBehavior: Bound

// Took many bits from https://github.com/caelestia-dots/shell (GPLv3)

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.network

/**
 * Network service with nmcli.
 */
Singleton {
    id: root

    property bool wifi: true
    property bool ethernet: false
    property bool vpn: false
    property list<string> vpnNames: [] // e.g. ["Tailscale"]
    property bool internetReachable: true
    onInternetReachableChanged: updateConnectionType.startCheck()

    property bool wifiEnabled: false
    property bool wifiScanning: false
    property bool wifiConnecting: connectProc.running
    property WifiAccessPoint wifiConnectTarget
    readonly property list<WifiAccessPoint> wifiNetworks: []
    readonly property WifiAccessPoint active: wifiNetworks.find(n => n.active) ?? null
    readonly property list<var> friendlyWifiNetworks: [...wifiNetworks].sort((a, b) => {
        if (a.active && !b.active)
            return -1;
        if (!a.active && b.active)
            return 1;
        return b.strength - a.strength;
    })
    property string wifiStatus: "disconnected"

    property string networkName: ""
    property int networkStrength
    property string materialSymbol: root.ethernet
        ? "lan"
        : (root.wifiEnabled && root.wifiStatus === "connected")
            ? (
                (root.active?.strength ?? 0) > 83 ? "signal_wifi_4_bar" :
                (root.active?.strength ?? 0) > 67 ? "network_wifi" :
                (root.active?.strength ?? 0) > 50 ? "network_wifi_3_bar" :
                (root.active?.strength ?? 0) > 33 ? "network_wifi_2_bar" :
                (root.active?.strength ?? 0) > 17 ? "network_wifi_1_bar" :
                "signal_wifi_0_bar"
            )
            : (root.wifiStatus === "connecting")
                ? "signal_wifi_statusbar_not_connected"
                : (root.wifiStatus === "disconnected")
                    ? "wifi_find"
                    : (root.wifiStatus === "disabled")
                        ? "signal_wifi_off"
                        : "signal_wifi_bad"

    // Control
    function enableWifi(enabled = true): void {
        const cmd = enabled ? "on" : "off";
        enableWifiProc.exec(["nmcli", "radio", "wifi", cmd]);
    }

    function toggleWifi(): void {
        enableWifi(!wifiEnabled);
    }

    function rescanWifi(): void {
        wifiScanning = true;
        rescanProcess.running = true;
    }

    function connectToWifiNetwork(accessPoint: WifiAccessPoint): void {
        accessPoint.askingPassword = false;
        root.wifiConnectTarget = accessPoint;
        // We use this instead of `nmcli connection up SSID` because this also creates a connection profile
        connectProc.exec(["nmcli", "dev", "wifi", "connect", accessPoint.ssid])

    }

    function disconnectWifiNetwork(): void {
        if (active) disconnectProc.exec(["nmcli", "connection", "down", active.ssid]);
    }

    function openPublicWifiPortal() {
        Quickshell.execDetached(["xdg-open", "https://nmcheck.gnome.org/"]) // From some StackExchange thread, seems to work
    }

    function changePassword(network: WifiAccessPoint, password: string, username = ""): void {
        // TODO: enterprise wifi with username
        network.askingPassword = false;
        changePasswordProc.exec({
            "environment": {
                "PASSWORD": password,
                "SSID": network.ssid
            },
            "command": ["bash", "-c", 'nmcli connection modify "$SSID" wifi-sec.psk "$PASSWORD"']
        })
    }

    Process {
        id: enableWifiProc
    }

    Process {
        id: connectProc
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        stdout: SplitParser {
            onRead: line => {
                // print(line)
                getNetworks.running = true
            }
        }
        stderr: SplitParser {
            onRead: line => {
                // print("err:", line)
                if (line.includes("Secrets were required")) {
                    root.wifiConnectTarget.askingPassword = true
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.wifiConnectTarget.askingPassword = (exitCode !== 0)
            root.wifiConnectTarget = null
        }
    }

    Process {
        id: disconnectProc
        stdout: SplitParser {
            onRead: getNetworks.running = true
        }
    }

    Process {
        id: changePasswordProc
        onExited: { // Re-attempt connection after changing password
            connectProc.running = false
            connectProc.running = true
        }
    }

    Process {
        id: rescanProcess
        command: ["nmcli", "dev", "wifi", "list", "--rescan", "yes"]
        stdout: SplitParser {
            onRead: {
                wifiScanning = false;
                getNetworks.running = true;
            }
        }
    }

    // Status update
    function update() {
        updateConnectionType.startCheck();
        internetCheck.request();
        wifiStatusProcess.running = true
        updateNetworkName.running = true;
        updateNetworkStrength.running = true;
    }

    Process {
        id: subscriber
        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser {
            onRead: root.update()
        }
    }

    // Tunnel daemons like tailscaled keep their tun device "connected" while the tunnel is down,
    // and taking it down only drops addresses, which nmcli monitor doesn't report
    Process {
        running: true
        command: ["ip", "-o", "monitor", "address"]
        stdout: SplitParser {
            onRead: updateConnectionType.startCheck()
        }
    }

    // Known VPN clients, matched on interface or connection name. Others show their connection name
    readonly property var knownVpns: [
        { pattern: /tailscale/, label: "Tailscale" },
        { pattern: /nordlynx|nordtun|nordvpn/, label: "NordVPN" },
        { pattern: /mullvad/, label: "Mullvad" },
        { pattern: /proton/, label: "Proton VPN" },
        { pattern: /^zt[0-9a-z]{8}$/, label: "ZeroTier" },
    ]
    function vpnLabel(conn): string {
        const known = knownVpns.find(k => k.pattern.test(conn.device) || k.pattern.test(conn.name.toLowerCase()));
        return known?.label ?? (conn.name || conn.device);
    }

    Process {
        id: updateConnectionType
        property string buffer
        property bool pending: false
        // Device lines, then a "vpn-conn:TYPE:DEVICE:NAME" line per active VPN.
        // A tun/tap device only counts with a global address
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE d status; nmcli -t -f TYPE,DEVICE,NAME c show --active | while IFS=: read -r type dev name; do case \"$type\" in vpn|wireguard) ;; tun|tap) ip -o addr show dev \"$dev\" scope global 2>/dev/null | grep -q . || continue;; *) continue;; esac; printf 'vpn-conn:%s:%s:%s\\n' \"$type\" \"$dev\" \"$name\"; done"]
        running: true
        function startCheck() {
            if (running) { // Re-run once this one ends, so the last event of a burst isn't missed
                pending = true;
                return;
            }
            buffer = "";
            running = true;
        }
        stdout: SplitParser {
            onRead: data => {
                updateConnectionType.buffer += data + "\n";
            }
        }
        onExited: (exitCode, exitStatus) => {
            const lines = updateConnectionType.buffer.trim().split('\n');
            const vpnConns = lines.filter(l => l.startsWith("vpn-conn:")).map(l => {
                const [, type, device, ...name] = l.split(":");
                return { type, device, name: name.join(":").replace(/\\(.)/g, "$1") }; // nmcli escapes ':' and '\'
            });
            // A NetworkManager VPN plugin connection also brings up a tun device that shows up as its
            // own connection named after the device, so leave that one out
            const hasPluginVpn = vpnConns.some(c => c.type === "vpn");
            const vpnLabels = vpnConns
                .filter(c => !(hasPluginVpn && ["tun", "tap"].includes(c.type) && root.vpnLabel(c) === c.device))
                .map(c => root.vpnLabel(c));
            root.vpnNames = [...new Set(vpnLabels)];
            const hasVpn = vpnConns.length > 0;
            let hasEthernet = false;
            let hasWifi = false;
            let wifiStatus = "disconnected";
            lines.filter(l => !l.startsWith("vpn-conn:")).forEach(line => {
                if (line.includes("ethernet") && line.includes("connected"))
                    hasEthernet = true;
                else if (line.includes("wifi:")) {
                    if (line.includes("disconnected")) {
                        wifiStatus = "disconnected"
                    }
                    else if (line.includes("connected")) {
                        hasWifi = true;
                        wifiStatus = "connected"

                        if (!root.internetReachable) {
                            hasWifi = false;
                            wifiStatus = "limited"
                        }
                    }
                    else if (line.includes("connecting")) {
                        wifiStatus = "connecting"
                    }
                    else if (line.includes("unavailable")) {
                        wifiStatus = "disabled"
                    }
                }
            });
            root.wifiStatus = wifiStatus;
            root.ethernet = hasEthernet;
            root.wifi = hasWifi;
            root.vpn = hasVpn;
            if (pending) {
                pending = false;
                startCheck();
            }
        }
    }

    // NetworkManager's own connectivity check binds to the physical device, so a VPN kill switch
    // makes it time out or report "limited" even while the tunnel works. Probe over the default
    // route instead: that goes through the tunnel when it's up and is blocked when it isn't.
    Process {
        id: internetCheck
        property double lastRun: 0
        command: ["curl", "-sf", "-m", "5", "https://nmcheck.gnome.org/check_network_status.txt"]
        function request() { // Rate limited, since network events can come in bursts
            const now = Date.now();
            if (running || now - lastRun < 5000)
                return;
            lastRun = now;
            running = true;
        }
        // Only decided from stdout: a failed curl ends with empty output, which reads as offline
        stdout: StdioCollector {
            onStreamFinished: root.internetReachable = (text.trim() === "NetworkManager is online")
        }
    }

    Timer { // Catches the kill switch cutting traffic without any NetworkManager event
        interval: 20000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: internetCheck.request()
    }

    Process {
        id: updateNetworkName
        command: ["sh", "-c", "nmcli -t -f NAME c show --active | head -1"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                root.networkName = data;
            }
        }
    }

    Process {
        id: updateNetworkStrength
        running: true
        command: ["sh", "-c", "nmcli -f IN-USE,SIGNAL,SSID device wifi | awk '/^\\*/{if (NR!=1) {print $2}}'"]
        stdout: SplitParser {
            onRead: data => {
                root.networkStrength = parseInt(data);
            }
        }
    }

    Process {
        id: wifiStatusProcess
        command: ["nmcli", "radio", "wifi"]
        Component.onCompleted: running = true
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiEnabled = text.trim() === "enabled";
            }
        }
    }

    Process {
        id: getNetworks
        running: true
        command: ["nmcli", "-g", "ACTIVE,SIGNAL,FREQ,SSID,BSSID,SECURITY", "d", "w"]
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        stdout: StdioCollector {
            onStreamFinished: {
                const PLACEHOLDER = "STRINGWHICHHOPEFULLYWONTBEUSED";
                const rep = new RegExp("\\\\:", "g");
                const rep2 = new RegExp(PLACEHOLDER, "g");

                const allNetworks = text.trim().split("\n").map(n => {
                    const net = n.replace(rep, PLACEHOLDER).split(":");
                    return {
                        active: net[0] === "yes",
                        strength: parseInt(net[1]),
                        frequency: parseInt(net[2]),
                        ssid: net[3],
                        bssid: net[4]?.replace(rep2, ":") ?? "",
                        security: net[5] || ""
                    };
                }).filter(n => n.ssid && n.ssid.length > 0);

                // Group networks by SSID and prioritize connected ones
                const networkMap = new Map();
                for (const network of allNetworks) {
                    const existing = networkMap.get(network.ssid);
                    if (!existing) {
                        networkMap.set(network.ssid, network);
                    } else {
                        // Prioritize active/connected networks
                        if (network.active && !existing.active) {
                            networkMap.set(network.ssid, network);
                        } else if (!network.active && !existing.active) {
                            // If both are inactive, keep the one with better signal
                            if (network.strength > existing.strength) {
                                networkMap.set(network.ssid, network);
                            }
                        }
                        // If existing is active and new is not, keep existing
                    }
                }

                const wifiNetworks = Array.from(networkMap.values());

                const rNetworks = root.wifiNetworks;

                const destroyed = rNetworks.filter(rn => !wifiNetworks.find(n => n.frequency === rn.frequency && n.ssid === rn.ssid && n.bssid === rn.bssid));
                for (const network of destroyed)
                    rNetworks.splice(rNetworks.indexOf(network), 1).forEach(n => n.destroy());

                for (const network of wifiNetworks) {
                    const match = rNetworks.find(n => n.frequency === network.frequency && n.ssid === network.ssid && n.bssid === network.bssid);
                    if (match) {
                        match.lastIpcObject = network;
                    } else {
                        rNetworks.push(apComp.createObject(root, {
                            lastIpcObject: network
                        }));
                    }
                }
            }
        }
    }

    Component {
        id: apComp

        WifiAccessPoint {}
    }
}
