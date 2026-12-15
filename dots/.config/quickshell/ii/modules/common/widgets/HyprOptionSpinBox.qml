import QtQuick
import qs.services
import qs.modules.common.models.hyprland

/**
 * Spin box bound to a live Hyprland option. `factor` scales the stored value
 * for display (e.g. 10 shows 0.7 as 7). Writes are debounced.
 */
ConfigSpinBox {
    id: root
    required property string optionKey
    property real factor: 1
    property bool syncing: false

    // Pushed imperatively: StyledSpinBox breaks a declarative binding on init.
    // Guarded so rounding/clamping of the read value is never written back.
    function sync() {
        if (option.value === undefined)
            return;
        root.syncing = true;
        root.value = Math.round(Number(option.value) * root.factor);
        root.syncing = false;
    }
    onValueChanged: if (!root.syncing && option.value !== undefined) writeTimer.restart()
    Component.onDestruction: if (writeTimer.running) root.write() // settings window closed mid-debounce
    function write() {
        writeTimer.stop();
        HyprlandConfig.set(root.optionKey.replace(/-/g, "_"), String(root.value / root.factor));
    }
    Connections {
        target: option
        function onValueChanged() {
            root.sync();
        }
    }

    Timer {
        id: writeTimer
        interval: 500
        onTriggered: root.write()
    }

    HyprlandConfigOption {
        id: option
        key: root.optionKey
    }
}
