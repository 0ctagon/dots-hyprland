pragma Singleton
// Low-battery notifications for accessories (Bluetooth/USB mice, keyboards,
// headphones, controllers...). Adapted from pctrade/end4-pC.
// Notifies once at each of 10%, 5% and 1% while draining; resets once the
// device charges or goes back above 10%.

import qs.services
import qs.modules.common
import Quickshell
import Quickshell.Services.UPower
import QtQuick

Singleton {
    id: root

    readonly property list<int> thresholds: [1, 5, 10] // ascending
    readonly property var kinds: [UPowerDeviceType.Mouse, UPowerDeviceType.Keyboard, UPowerDeviceType.Headset,
        UPowerDeviceType.Headphones, UPowerDeviceType.GamingInput, UPowerDeviceType.Touchpad,
        UPowerDeviceType.Tablet, UPowerDeviceType.Phone]

    readonly property var devices: UPower.devices.values.filter(dev => dev.isPresent && root.kinds.includes(dev.type))

    function load() {} // Referenced from shell.qml so the singleton starts

    function isDraining(dev) {
        return dev.state !== UPowerDeviceState.Charging && dev.state !== UPowerDeviceState.FullyCharged;
    }

    Instantiator {
        model: ScriptModel {
            values: root.devices
            objectProp: "nativePath"
        }
        delegate: QtObject {
            id: tracker
            required property var modelData
            readonly property string name: modelData.model || Translation.tr("Device")
            readonly property int percent: Math.round(modelData.percentage * 100)
            readonly property bool draining: root.isDraining(modelData)
            // Lowest threshold already notified for this discharge
            property int notifiedLevel: 101

            onPercentChanged: check()
            onDrainingChanged: check()
            Component.onCompleted: check()

            function check() {
                if (!tracker.draining || tracker.percent > root.thresholds[root.thresholds.length - 1]) {
                    tracker.notifiedLevel = 101;
                    return;
                }
                if (tracker.percent <= 0 || !Config.options.battery.peripheralNotify)
                    return; // 0 usually means "unknown"
                // Smallest threshold crossed, so a jump from 20% to 3% only notifies once
                const level = root.thresholds.find(t => tracker.percent <= t);
                if (level === undefined || level >= tracker.notifiedLevel)
                    return;
                tracker.notifiedLevel = level;
                Quickshell.execDetached([
                    "notify-send",
                    Translation.tr("%1 battery low").arg(tracker.name),
                    Translation.tr("%1% remaining").arg(tracker.percent),
                    "-u", level <= 5 ? "critical" : "normal",
                    "-a", "Shell",
                    "--hint=int:transient:1",
                ]);
            }
        }
    }
}
