import QtQuick
import qs.services
import qs.modules.common.models.hyprland

/**
 * Switch bound to a live Hyprland option. Reads with `hyprctl getoption`,
 * writes to the shell overrides file (Hyprland autoreloads it).
 * Lua config keys use underscores where hyprctl uses dashes (tap-to-click).
 */
ConfigSwitch {
    id: root
    required property string optionKey
    readonly property bool ready: option.value !== undefined

    checked: Boolean(option.value)
    onCheckedChanged: {
        if (!root.ready || root.checked === Boolean(option.value))
            return;
        HyprlandConfig.set(root.optionKey.replace(/-/g, "_"), root.checked ? "true" : "false");
    }
    // ConfigSwitch's click handler breaks the binding above: keep following Hyprland
    Connections {
        target: option
        function onValueChanged() {
            root.checked = Boolean(option.value);
        }
    }

    HyprlandConfigOption {
        id: option
        key: root.optionKey
    }
}
