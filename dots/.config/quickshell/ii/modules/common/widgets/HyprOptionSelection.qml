import QtQuick
import qs.services
import qs.modules.common.models.hyprland

/**
 * Button group bound to a live Hyprland option.
 * Empty string values come back from hyprctl as "[[EMPTY]]"; an option
 * with value "" resets the override instead of writing it.
 */
ConfigSelectionArray {
    id: root
    required property string optionKey

    currentValue: option.value === "[[EMPTY]]" ? "" : option.value
    onSelected: newValue => {
        const key = root.optionKey.replace(/-/g, "_");
        if (newValue === "")
            HyprlandConfig.reset(key);
        else
            HyprlandConfig.set(key, String(newValue));
    }

    HyprlandConfigOption {
        id: option
        key: root.optionKey
    }
}
