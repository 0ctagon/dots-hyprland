import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.models.hyprland

/**
 * Text field bound to a live string Hyprland option. Commits after typing
 * stops or focus leaves; clearing the field removes the override.
 */
RowLayout {
    id: root
    required property string optionKey
    property string text: ""
    property string icon: ""
    property string placeholderText: ""
    readonly property string current: (option.value === undefined || option.value === "[[EMPTY]]") ? "" : String(option.value)

    spacing: 10
    Layout.leftMargin: 8
    Layout.rightMargin: 8

    function commit() {
        commitTimer.stop();
        // Keep it a plain value: the configurator runs through a shell
        const value = field.text.replace(/["`$\\]/g, "").trim();
        if (value === root.current)
            return;
        const key = root.optionKey.replace(/-/g, "_");
        if (value === "")
            HyprlandConfig.reset(key);
        else
            HyprlandConfig.set(key, value);
    }

    onCurrentChanged: if (!field.activeFocus) field.text = root.current
    Component.onDestruction: if (commitTimer.running) root.commit() // settings window closed mid-debounce

    OptionalMaterialSymbol {
        icon: root.icon
        opacity: root.enabled ? 1 : 0.4
    }
    StyledText {
        Layout.fillWidth: true
        text: root.text
        color: Appearance.colors.colOnSecondaryContainer
    }
    MaterialTextField {
        id: field
        Layout.preferredWidth: 260
        placeholderText: root.placeholderText
        Component.onCompleted: text = root.current
        onTextEdited: commitTimer.restart()
        onEditingFinished: root.commit()
    }

    Timer {
        id: commitTimer
        interval: 1200
        onTriggered: root.commit()
    }

    HyprlandConfigOption {
        id: option
        key: root.optionKey
    }
}
